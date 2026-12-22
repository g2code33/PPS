extends Node
## OnlineManager — connectivity state, backend endpoints and the offline-first
## sync queue. Registered as an autoload (ADR-017); consumers reach it through
## the guarded `/root/OnlineManager` path lookup (the Speech pattern), never a
## bare identifier, so a stale editor session degrades to "offline" instead of
## failing to parse.
##
## What this node is for
## ---------------------
##   * one honest answer to "what network mode am I in?" (OFFLINE,
##     ONLINE_READY, LAN_HOST, LAN_CLIENT) for the status badge and menus;
##   * one place that knows the backend endpoints from data/network_config.json;
##   * a durable queue (user://pending_sync_queue.json) so completed scenario
##     results survive being offline and flush later;
##   * strict request timeouts so no gameplay path ever waits on the network.
##
## Offline-first rules enforced here
## ---------------------------------
##   * Nothing in `_ready()` touches the network. Launching PPS with the
##     default config (backend enabled=false) makes zero requests, ever.
##   * `flush_queue()` and `probe_connectivity()` refuse to start while the
##     backend is disabled or the state is OFFLINE; they return false rather
##     than throwing, so callers in single-player never see an error path.
##   * A failed or malformed response keeps the queued entry. Losing a student's
##     result to a flaky connection would be a data-loss bug, not a network bug.

## Connectivity changed. Payloads are STATE_NAMES strings so UI code switches
## on readable values without importing the enum.
signal connection_state_changed(previous: String, current: String)
## A queued entry was accepted by the backend and removed from the queue.
signal sync_completed(entry_type: String, entry_id: String)
## A queued entry could not be delivered (transport error, timeout, malformed
## 2xx body). The entry stays queued; `reason` is a short machine token.
signal sync_failed(entry_type: String, entry_id: String, reason: String)
## A daily challenge payload arrived — from the server, or from the
## deterministic local fallback when offline. Always a Dictionary; check
## `source` ("server" or "local_fallback").
signal challenge_fetched(payload: Dictionary)
## Emitted whenever the queue grows or shrinks, for UI counters.
signal queue_changed(pending: int)

enum State { OFFLINE, ONLINE_READY, LAN_HOST, LAN_CLIENT }

const STATE_NAMES := {
	State.OFFLINE: "OFFLINE",
	State.ONLINE_READY: "ONLINE_READY",
	State.LAN_HOST: "LAN_HOST",
	State.LAN_CLIENT: "LAN_CLIENT",
}

const CONFIG_PATH := "res://data/network_config.json"
const QUEUE_PATH := "user://pending_sync_queue.json"
const DEFAULT_TIMEOUT_SECONDS := 5.0

## Used when data/network_config.json is missing or unreadable — the packaged
## export trap (data/*.json needs an export filter) must never brick networking,
## and the fallback is deliberately offline: disabled backend, LAN defaults.
const DEFAULT_CONFIG := {
	"schema_version": 1,
	"backend": {
		"enabled": false,
		"base_url": "http://127.0.0.1:8090",
		"timeout_seconds": DEFAULT_TIMEOUT_SECONDS,
		"endpoints": {
			"sync_results": "/api/v1/results",
			"daily_challenge": "/api/v1/challenge/daily",
			"leaderboard": "/api/v1/leaderboard",
		},
	},
	"lan": {"port": 7777, "max_players": 2},
	"auth": {"mode": "none"},
}

var config: Dictionary = {}

var _state: State = State.OFFLINE
var _http: HTTPRequest
var _queue: Array = []
var _flush_in_progress := false
## Which in-flight request `_on_request_completed` should resolve:
## "flush" | "probe" | "challenge" | "".
var _pending_op := ""
var _challenge_fallback: Callable = Callable()
var _seq: int = 0


func _ready() -> void:
	config = _load_config()
	_http = HTTPRequest.new()
	_http.timeout = float(_backend().get("timeout_seconds", DEFAULT_TIMEOUT_SECONDS))
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_queue = _load_queue()
	# Deliberately no probe here: booting the game must not touch the network.


# --- state ----------------------------------------------------------------

func get_state() -> State:
	return _state


func state_name() -> String:
	return STATE_NAMES[_state]


func set_state(next: State) -> void:
	if next == _state:
		return
	var previous := state_name()
	_state = next
	connection_state_changed.emit(previous, STATE_NAMES[next])


func is_online() -> bool:
	return _state == State.ONLINE_READY


func is_lan() -> bool:
	return _state == State.LAN_HOST or _state == State.LAN_CLIENT


## LAN transitions, called by CoopSessionManager through the guarded path
## lookup so this node never has to know who hosts the session.
func enter_lan_host() -> void:
	set_state(State.LAN_HOST)


func enter_lan_client() -> void:
	set_state(State.LAN_CLIENT)


func leave_lan() -> void:
	set_state(State.OFFLINE)


# --- configuration --------------------------------------------------------

func backend_enabled() -> bool:
	return bool(_backend().get("enabled", false))


func base_url() -> String:
	return str(_backend().get("base_url", ""))


## Resolve a named endpoint (keys of `backend.endpoints`) to a full URL.
## Returns "" when the endpoint or base is unset; callers treat that as
## "nothing to call" rather than an error.
func endpoint_url(key: String) -> String:
	var endpoints: Dictionary = _backend().get("endpoints", {})
	var path := str(endpoints.get(key, ""))
	var base := base_url()
	if path == "" or base == "":
		return ""
	return base.rstrip("/") + "/" + path.lstrip("/")


func lan_port() -> int:
	var lan: Dictionary = config.get("lan", DEFAULT_CONFIG["lan"])
	return int(lan.get("port", 7777))


func _backend() -> Dictionary:
	var backend: Dictionary = config.get("backend", DEFAULT_CONFIG["backend"])
	return backend


func _load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("OnlineManager: %s missing; using offline defaults" % CONFIG_PATH)
		return DEFAULT_CONFIG.duplicate(true)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("OnlineManager: %s is not a JSON object; using offline defaults"
			% CONFIG_PATH)
		return DEFAULT_CONFIG.duplicate(true)
	return parsed


# --- offline queue --------------------------------------------------------

## Append an entry to the durable queue and persist it. Returns the entry id,
## or "" when the manager is not in a state to accept work (never happens in
## practice — the queue accepts while offline; that is the point).
func enqueue_sync(entry_type: String, payload: Dictionary) -> String:
	if entry_type == "":
		return ""
	_seq += 1
	var entry := {
		"id": "sync_%d_%03d" % [Time.get_ticks_msec(), _seq],
		"type": entry_type,
		"queued_at": Time.get_datetime_string_from_system(true) + "Z",
		"attempts": 0,
		"payload": payload,
	}
	_queue.append(entry)
	_save_queue()
	queue_changed.emit(_queue.size())
	return str(entry["id"])


func pending_count() -> int:
	return _queue.size()


## Copy of the queue for tests and diagnostics; entries are the persisted
## envelope shape (id / type / queued_at / attempts / payload).
func get_queue() -> Array:
	return _queue.duplicate(true)


## Remove one entry permanently — used after a permanent rejection and by
## tests to clean up after themselves.
func discard_sync(entry_id: String) -> bool:
	for i in _queue.size():
		if str((_queue[i] as Dictionary).get("id", "")) == entry_id:
			_queue.remove_at(i)
			_save_queue()
			queue_changed.emit(_queue.size())
			return true
	return false


## Start delivering the oldest queued entry. Returns true when a request was
## actually started. Refuses (false, no side effects) while OFFLINE, while the
## backend is disabled, while another request is in flight, or when empty —
## every refusal is a normal offline condition, not an error.
func flush_queue() -> bool:
	if _flush_in_progress or _queue.is_empty():
		return false
	if _state == State.OFFLINE or not backend_enabled():
		return false
	var url := endpoint_url("sync_results")
	if url == "":
		return false
	var entry := _queue[0] as Dictionary
	var err := _http.request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(entry))
	if err != OK:
		sync_failed.emit(str(entry.get("type", "")), str(entry.get("id", "")),
			"request_not_started_%d" % err)
		return false
	_flush_in_progress = true
	_pending_op = "flush"
	return true


## Ask the backend whether it is reachable. Success promotes OFFLINE →
## ONLINE_READY and starts a queue flush. Failure is silent unless the state
## changes. Refuses while the backend is disabled (offline-first).
func probe_connectivity() -> bool:
	if not backend_enabled() or _pending_op != "":
		return false
	var url := base_url()
	if url == "":
		return false
	var err := _http.request(url)
	if err != OK:
		return false
	_pending_op = "probe"
	return true


## Fetch today's clinical challenge. Offline (or disabled backend) resolves
## immediately through the registered deterministic fallback provider, so the
## UI always gets a payload from `challenge_fetched` — server or seed.
func request_daily_challenge() -> bool:
	if not backend_enabled():
		_emit_fallback_challenge()
		return false
	if _pending_op != "":
		return false
	var url := endpoint_url("daily_challenge")
	if url == "":
		_emit_fallback_challenge()
		return false
	var err := _http.request(url)
	if err != OK:
		_emit_fallback_challenge()
		return false
	_pending_op = "challenge"
	return true


## clinical_online_service.gd registers its deterministic UTC-date seed
## generator here so challenge fallback logic lives with the service that
## owns the seed format, not in the transport node.
func set_challenge_fallback_provider(provider: Callable) -> void:
	_challenge_fallback = provider


# --- response routing -----------------------------------------------------

func _on_request_completed(result: int, response_code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	var op := _pending_op
	_pending_op = ""
	var transport_ok := result == HTTPRequest.RESULT_SUCCESS
	var http_ok := transport_ok and response_code >= 200 and response_code < 300
	# Promotion requires a configured backend: with the shipped disabled
	# config no request can be in flight, so no reply — synthetic or not —
	# may move the state machine out of OFFLINE.
	if http_ok and _state == State.OFFLINE and backend_enabled():
		set_state(State.ONLINE_READY)
	match op:
		"flush":
			_complete_flush(http_ok, transport_ok, response_code, result, body)
		"probe":
			if http_ok:
				flush_queue()
			elif _state == State.ONLINE_READY and not transport_ok:
				# The one signal that connectivity is genuinely gone.
				set_state(State.OFFLINE)
		"challenge":
			if http_ok:
				_emit_server_challenge(body)
			else:
				_emit_fallback_challenge()
		_:
			pass  # stray response (cancelled request): nothing to resolve


func _complete_flush(http_ok: bool, transport_ok: bool, response_code: int,
		result: int, body: PackedByteArray) -> void:
	_flush_in_progress = false
	if _queue.is_empty():
		return
	var entry := _queue[0] as Dictionary
	if not http_ok:
		entry["attempts"] = int(entry.get("attempts", 0)) + 1
		_save_queue()
		var reason := ("http_%d" % response_code) if transport_ok else ("transport_%d" % result)
		sync_failed.emit(str(entry.get("type", "")), str(entry.get("id", "")), reason)
		return
	# 2xx is not proof of acceptance when the body cannot be read: keep the
	# entry, report it, and let the backend deduplicate on the entry id when a
	# later flush retries. Dropping a result on an unparseable reply would risk
	# silent data loss; retrying at worst costs one duplicate submission.
	var text := body.get_string_from_utf8().strip_edges()
	if text != "" and JSON.parse_string(text) == null:
		entry["attempts"] = int(entry.get("attempts", 0)) + 1
		_save_queue()
		sync_failed.emit(str(entry.get("type", "")), str(entry.get("id", "")),
			"malformed_response")
		return
	_queue.remove_at(0)
	_save_queue()
	queue_changed.emit(_queue.size())
	sync_completed.emit(str(entry.get("type", "")), str(entry.get("id", "")))
	if not _queue.is_empty():
		flush_queue()


func _emit_server_challenge(body: PackedByteArray) -> void:
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) == TYPE_DICTIONARY and not str(parsed.get("seed", "")).is_empty():
		parsed["source"] = "server"
		challenge_fetched.emit(parsed)
	else:
		# Reachable but unusable payload: the deterministic seed still runs.
		_emit_fallback_challenge()


func _emit_fallback_challenge() -> void:
	var date_utc := Time.get_datetime_string_from_system(true).split("T")[0]
	if _challenge_fallback.is_valid():
		challenge_fetched.emit(_challenge_fallback.call(date_utc))
	else:
		challenge_fetched.emit({
			"schema_version": 1,
			"challenge_type": "daily",
			"date": date_utc,
			"source": "unavailable",
			"error": "no_fallback_provider",
		})


# --- persistence ----------------------------------------------------------

func _load_queue() -> Array:
	if not FileAccess.file_exists(QUEUE_PATH):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("OnlineManager: %s unreadable; starting an empty queue"
			% QUEUE_PATH)
		return []
	var entries: Array = (parsed as Dictionary).get("entries", [])
	var clean: Array = []
	for entry in entries:
		if typeof(entry) == TYPE_DICTIONARY and not str(entry.get("id", "")).is_empty():
			clean.append(entry)
	return clean


func _save_queue() -> void:
	var file := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("OnlineManager: cannot write %s (queue kept in memory)"
			% QUEUE_PATH)
		return
	file.store_string(JSON.stringify({"schema_version": 1, "entries": _queue}))
