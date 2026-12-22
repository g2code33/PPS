class_name CoopSessionManager
extends Node
## CoopSessionManager — the 2-player LAN shift co-op (Pharmacist Host +
## Intern/Dispenser Client) over ENetMultiplayerPeer.
##
## Design contract
## ---------------
##   * Two players total. ENet's create_server max_clients counts *connecting*
##     clients, so the session caps that at MAX_PLAYERS - 1 = 1.
##   * Discrete clinical events only. No per-frame transforms, no positions:
##     this scaffold synchronises triage, dispensing verdicts and shift
##     summaries — the things a shared pharmacy state must agree on. Player
##     movement sync is a later milestone with its own interpolation plan.
##   * Host-authoritative. The three public event RPCs are client→host
##     requests (`any_peer`, `call_local`, `reliable`). The host validates
##     every payload, stamps the *sender's* peer id (a client-supplied peer id
##     is a claim to verify, never a fact to trust), applies locally, then
##     broadcasts the matching internal `_apply_*` RPC (`authority`,
##     `reliable`) which only the node authority — peer 1, the host — may send
##     and only clients execute. Clients therefore never apply unvalidated
##     state, and no client can impersonate another peer.
##   * Same scene tree path on both peers. RPCs address this node by path
##     (…/PauseMenu/LanCoopPanel/CoopSession), so both players must be in the
##     pharmacy play scene for the session to carry events. This is a
##     documented scaffold limitation, not an accident.
##
## Offline-first: nothing here starts unless a player presses Host or Join in
## the LAN Co-op test panel, and every entry point degrades cleanly when no
## network exists.

signal session_state_changed(previous: String, current: String)
signal session_error(reason: String)
## A counterpart arrived (host: the client's id; client: the host's id 1).
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
## Authoritative clinical events, applied on both peers after host validation.
signal triage_applied(patient_id: String, peer_id: int)
signal prescription_dispensed(patient_id: String, item_id: String,
	is_correct: bool, peer_id: int)
signal shift_summary_accepted(score_data: Dictionary, peer_id: int)

enum SessionState { IDLE, HOSTING, CONNECTING, CONNECTED }

const STATE_NAMES := {
	SessionState.IDLE: "IDLE",
	SessionState.HOSTING: "HOSTING",
	SessionState.CONNECTING: "CONNECTING",
	SessionState.CONNECTED: "CONNECTED",
}

const DEFAULT_PORT := 7777
## Total players in one session (host + intern). ENet's server argument counts
## clients only, hence MAX_PLAYERS - 1 at create_server time.
const MAX_PLAYERS := 2
const DEFAULT_ADDRESS := "127.0.0.1"
## Longest acceptable id string for patient/item ids on the wire.
const MAX_ID_LENGTH := 64
## Shift summaries travel as one dict; cap the serialised size so a hostile
## peer cannot push unbounded payloads through the reliable channel.
const MAX_SCORE_DATA_BYTES := 4096

## Port a new session will bind or join. Defaults from data/network_config.json
## (resolved in _ready; DEFAULT_PORT when the config is absent).
var port: int = DEFAULT_PORT
var _state: SessionState = SessionState.IDLE


func _ready() -> void:
	var mp := multiplayer
	mp.peer_connected.connect(_on_peer_connected)
	mp.peer_disconnected.connect(_on_peer_disconnected)
	mp.connected_to_server.connect(_on_connected_to_server)
	mp.connection_failed.connect(_on_connection_failed)
	mp.server_disconnected.connect(_on_server_disconnected)
	# Config wins, constant as fallback — data/network_config.json is the one
	# place a deployer changes the port.
	var configured := _port_from_config()
	if configured > 0:
		port = configured


func _exit_tree() -> void:
	# The SceneMultiplayer lives with the SceneTree, not with this node: a
	# session that outlives its play scene would keep a bound port in the
	# menus. Leaving the tree ends the session, always.
	close_session()


func get_state() -> SessionState:
	return _state


func get_state_name() -> String:
	return STATE_NAMES[_state]


func set_state(next: SessionState) -> void:
	if next == _state:
		return
	var previous := get_state_name()
	_state = next
	session_state_changed.emit(previous, STATE_NAMES[next])


## True while a real (non-offline) peer is attached to the scene's multiplayer.
func has_active_peer() -> bool:
	return multiplayer.multiplayer_peer != null


# --- session lifecycle ----------------------------------------------------

## Bind a LAN host on `port` (negative → configured port, 0 → any free port).
## Returns {"ok": bool, "port": int, "reason": String}.
func host_game(bind_port: int = -1) -> Dictionary:
	if _state != SessionState.IDLE:
		return {"ok": false, "port": port, "reason": "session_active"}
	if bind_port < 0:
		bind_port = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(bind_port, MAX_PLAYERS - 1)
	if err != OK:
		session_error.emit("bind_failed_%d" % err)
		return {"ok": false, "port": bind_port, "reason": "bind_failed_%d" % err}
	multiplayer.multiplayer_peer = peer
	port = bind_port if bind_port > 0 else port
	set_state(SessionState.HOSTING)
	_online("enter_lan_host")
	return {"ok": true, "port": port if bind_port > 0 else 0, "reason": ""}


## Join `address:port` (defaults to loopback — the documented local test
## path). Connection outcomes arrive via peer_joined / session_error.
func join_game(address: String = DEFAULT_ADDRESS, join_port: int = -1) -> Dictionary:
	if _state != SessionState.IDLE:
		return {"ok": false, "port": port, "reason": "session_active"}
	if join_port < 0:
		join_port = port
	if address.strip_edges() == "":
		address = DEFAULT_ADDRESS
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, join_port)
	if err != OK:
		session_error.emit("client_failed_%d" % err)
		return {"ok": false, "port": join_port, "reason": "client_failed_%d" % err}
	multiplayer.multiplayer_peer = peer
	set_state(SessionState.CONNECTING)
	_online("enter_lan_client")
	return {"ok": true, "port": join_port, "reason": ""}


## Close the session and release the peer. Idempotent: closing twice is a
## no-op, so a disconnect button cannot leak a bound port.
func close_session() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	var was := _state
	_state = SessionState.IDLE
	if was != SessionState.IDLE:
		session_state_changed.emit(STATE_NAMES[was], STATE_NAMES[SessionState.IDLE])
	_online("leave_lan")


# --- event RPCs (client → host requests) ----------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_patient_triage(patient_id: String, peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender_or_host()
	if not is_valid_instance_id(patient_id):
		push_warning("CoopSession: triage rejected — bad patient_id")
		return
	if peer_id != 0 and peer_id != sender:
		session_error.emit("peer_id_spoof_triage")
		return
	_apply_patient_triage.rpc(patient_id, sender)
	triage_applied.emit(patient_id, sender)


@rpc("any_peer", "call_local", "reliable")
func sync_prescription_dispensed(patient_id: String, item_id: String,
		is_correct: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender_or_host()
	if not is_valid_instance_id(patient_id) or not is_valid_instance_id(item_id):
		push_warning("CoopSession: dispense rejected — bad ids")
		return
	_apply_prescription_dispensed.rpc(patient_id, item_id, is_correct, sender)
	prescription_dispensed.emit(patient_id, item_id, is_correct, sender)


@rpc("any_peer", "call_local", "reliable")
func sync_shift_summary(score_data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender_or_host()
	if not is_valid_score_data(score_data):
		session_error.emit("invalid_shift_summary")
		return
	_apply_shift_summary.rpc(score_data, sender)
	shift_summary_accepted.emit(score_data, sender)


# --- internal apply RPCs (host → clients, authority only) ------------------

@rpc("authority", "reliable")
func _apply_patient_triage(patient_id: String, peer_id: int) -> void:
	triage_applied.emit(patient_id, peer_id)


@rpc("authority", "reliable")
func _apply_prescription_dispensed(patient_id: String, item_id: String,
		is_correct: bool, peer_id: int) -> void:
	prescription_dispensed.emit(patient_id, item_id, is_correct, peer_id)


@rpc("authority", "reliable")
func _apply_shift_summary(score_data: Dictionary, peer_id: int) -> void:
	shift_summary_accepted.emit(score_data, peer_id)


# --- validation (host side) -----------------------------------------------

## Patient / item instance ids: 1..MAX_ID_LENGTH chars of [A-Za-z0-9_-].
## Deliberately conservative: the host is the only place this gate exists, so
## the wire vocabulary stays boring.
static func is_valid_instance_id(value: String) -> bool:
	if value.is_empty() or value.length() > MAX_ID_LENGTH:
		return false
	for i in value.length():
		var c := value[i]
		var ok := ((c >= "a" and c <= "z") or (c >= "A" and c <= "Z")
			or (c >= "0" and c <= "9") or c == "_" or c == "-")
		if not ok:
			return false
	return true


## Shift summary shape: score 0–100 is mandatory; everything else optional.
## `is_correct` on dispensed items is recomputed by the host from its own
## dispensing state in a later milestone — for now the scaffold validates the
## shape and records the sender, and says so in the networking doc.
static func is_valid_score_data(data: Dictionary) -> bool:
	if JSON.stringify(data).length() > MAX_SCORE_DATA_BYTES:
		return false
	var score = data.get("score", null)
	if typeof(score) != TYPE_FLOAT and typeof(score) != TYPE_INT:
		return false
	return float(score) >= 0.0 and float(score) <= 100.0


# --- multiplayer signal handlers ------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	if _state == SessionState.HOSTING:
		peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if _state == SessionState.IDLE:
		return  # already torn down (e.g. server_disconnected won the race)
	peer_left.emit(peer_id)
	# The host keeps hosting after a client drop; the intern side tears down
	# because there is nobody left to talk to.
	if _state == SessionState.CONNECTED:
		close_session()


func _on_connected_to_server() -> void:
	set_state(SessionState.CONNECTED)
	peer_joined.emit(1)


func _on_connection_failed() -> void:
	close_session()
	session_error.emit("connection_failed")


func _on_server_disconnected() -> void:
	var was := _state
	_state = SessionState.IDLE
	if was != SessionState.IDLE:
		session_state_changed.emit(STATE_NAMES[was], STATE_NAMES[SessionState.IDLE])
	_online("leave_lan")
	peer_left.emit(1)


# --- helpers ---------------------------------------------------------------

func _sender_or_host() -> int:
	var sender := multiplayer.get_remote_sender_id()
	# 0 means "we are executing our own local call": that is the host acting
	# on its own behalf, and the host's id is always 1.
	return 1 if sender == 0 else sender


## OnlineManager is reached by path, not identifier — the Speech pattern —
## so this script parses and runs even where the autoload is not registered.
func _online(action: String) -> void:
	var manager := get_node_or_null("/root/OnlineManager")
	if manager != null and manager.has_method(action):
		manager.call(action)


func _port_from_config() -> int:
	var text := FileAccess.get_file_as_string("res://data/network_config.json")
	if text == "":
		return DEFAULT_PORT
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return DEFAULT_PORT
	var lan = parsed.get("lan", null)
	if typeof(lan) != TYPE_DICTIONARY:
		return DEFAULT_PORT
	return int((lan as Dictionary).get("port", DEFAULT_PORT))
