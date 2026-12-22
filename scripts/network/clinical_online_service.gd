class_name ClinicalOnlineService
extends RefCounted
## ClinicalOnlineService — asynchronous online services for clinical progress.
##
## Three responsibilities, all decoupled from transport and from 3D scenes:
##
##   1. Scenario result & XP sync — serialise a completed attempt (the same
##      attempt shape user://progress.json stores, schema_version 1) into a
##      clean payload and hand it to OnlineManager's durable queue. Nothing
##      here talks HTTP itself; the queue owner owns the socket.
##   2. Daily / weekly clinical challenge — a deterministic seed derived from
##      the UTC date, so two students on the same date compete on the identical
##      patient case even when one of them is offline. The server may override
##      it; the fallback is never worse than "no challenge today".
##   3. Leaderboard payload schema — request builders and response parsers
##      that validate before trusting, so a malformed or hostile payload is a
##      rejected parse, not a crash and never a rendered lie.
##
## Privacy: payloads carry only what data/learning/schema/progress.schema.json
## already approves — pseudonymous ids, scores, competency numbers. No name,
## no contact detail, nothing new invented for the network.

## Emitted when a result has been handed to the sync queue.
signal result_queued(entry_id: String)
## Emitted by request_daily_challenge() fallback paths when no manager exists
## to own the canonical signal. With a manager wired, listen there instead.
signal challenge_fetched(payload: Dictionary)

const SCHEMA_VERSION := 1
const RESULT_ENTRY_TYPE := "scenario_result"
const CHALLENGE_TYPE := "daily"

## Fixed modifier vocabulary for daily challenges. The list is closed on
## purpose: a server that invents new modifier strings on the fly would break
## deterministic replay on clients that have not shipped the new string.
const CHALLENGE_MODIFIERS := [
	"standard",
	"time_pressure",
	"high_acuity",
	"resource_limited",
]

var _manager: Node = null


## Wire the transport. Without a manager this service still produces seeds
## and schemas; it just cannot queue or fetch.
func setup(online_manager: Node) -> void:
	_manager = online_manager
	if _manager != null and _manager.has_method("set_challenge_fallback_provider"):
		_manager.call("set_challenge_fallback_provider", _provide_challenge_fallback)


## Instance-method wrapper around the static seed generator: the manager holds
## a Callable, and an instance-bound method is the least surprising shape for
## one. The manager calls `is_valid()` before invoking, so a released service
## degrades to "no fallback" instead of crashing a network callback.
func _provide_challenge_fallback(date_utc: String) -> Dictionary:
	return daily_challenge_fallback(date_utc)


# --- scenario result sync -------------------------------------------------

## Validate the attempt against the progress record's shape before it goes
## anywhere near a queue or a wire. Returns "" when acceptable, otherwise a
## short reason token for logs and tests. One return by design: the checks run
## as an ordered chain so the FIRST failing rule is the reported reason, and
## the function stays inside the project's lint budget.
static func attempt_rejection(attempt: Dictionary) -> String:
	var reason := ""
	if str(attempt.get("attempt_id", "")).is_empty():
		reason = "missing_attempt_id"
	elif str(attempt.get("scenario_id", "")).is_empty():
		reason = "missing_scenario_id"
	elif not _valid_mode(str(attempt.get("mode", ""))):
		reason = "invalid_mode"
	elif not _valid_level(str(attempt.get("level", ""))):
		reason = "invalid_level"
	elif not _valid_score(attempt.get("score", null)):
		reason = "invalid_score"
	elif not _iso_utc_timestamp(str(attempt.get("timestamp", ""))):
		reason = "invalid_timestamp"
	return reason


static func _valid_mode(value: String) -> bool:
	return value == "guided" or value == "independent"


static func _valid_level(value: String) -> bool:
	return value == "foundation" or value == "intermediate" or value == "advanced"


static func _valid_score(value: Variant) -> bool:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return false
	return float(value) >= 0.0 and float(value) <= 100.0


## The wire payload. Only schema-approved fields cross over; unknown attempt
## keys are dropped rather than forwarded, so the progress store's privacy
## gate and this serializer cannot disagree.
static func serialize_result(attempt: Dictionary) -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"entry_type": RESULT_ENTRY_TYPE,
		"attempt": {
			"attempt_id": str(attempt.get("attempt_id", "")),
			"scenario_id": str(attempt.get("scenario_id", "")),
			"mode": str(attempt.get("mode", "")),
			"level": str(attempt.get("level", "")),
			"score": float(attempt.get("score", 0.0)),
			"safety_capped": bool(attempt.get("safety_capped", false)),
			"critical_failure": attempt.get("critical_failure", null),
			"competency": attempt.get("competency", {}),
			"weak_criteria": attempt.get("weak_criteria", []),
			"dispensing_completed": bool(attempt.get("dispensing_completed", false)),
			"timestamp": str(attempt.get("timestamp", "")),
		},
		"client": {
			"game_version": str(ProjectSettings.get_setting(
				"application/config/version", "0")),
		},
	}


## Validate, serialise and enqueue. Returns the queue entry id, or "" when the
## attempt is rejected or no manager is wired — callers treat "" as "not
## queued", never as an error dialog in the player's face.
func queue_result(attempt: Dictionary) -> String:
	if attempt_rejection(attempt) != "":
		return ""
	if _manager == null or not _manager.has_method("enqueue_sync"):
		return ""
	var entry_id: String = _manager.call(
		"enqueue_sync", RESULT_ENTRY_TYPE, serialize_result(attempt))
	if entry_id != "":
		result_queued.emit(entry_id)
		# Opportunistic flush: the manager decides whether the network is in a
		# state to deliver. Offline it is a no-op that returns false.
		_manager.call("flush_queue")
	return entry_id


# --- daily challenge seed -------------------------------------------------

## FNV-1a (32-bit) over the UTF-8 bytes of the date, rendered as 8 hex chars.
## Pure integer arithmetic on both sides of a 32-bit mask, so the same date
## yields the same seed on Windows, Ubuntu, Android and iOS — that identity is
## the whole feature: identical patient cases for every student that day.
static func daily_seed_for(date_utc: String) -> String:
	var h := 0x811C9DC5
	for byte in date_utc.to_utf8_buffer():
		h = (h ^ int(byte)) & 0xFFFFFFFF
		h = (h * 0x01000193) & 0xFFFFFFFF
	return "%08x" % h


## Deterministic offline challenge payload for a UTC date. `source` is always
## "local_fallback" — the UI must be able to say where the seed came from.
static func daily_challenge_fallback(date_utc: String) -> Dictionary:
	var seed := daily_seed_for(date_utc)
	var modifier := CHALLENGE_MODIFIERS[
		daily_seed_for(date_utc + "|modifier").hex_to_int() % CHALLENGE_MODIFIERS.size()]
	return {
		"schema_version": SCHEMA_VERSION,
		"challenge_type": CHALLENGE_TYPE,
		"date": date_utc,
		"seed": "ppd_" + seed,
		"modifier": modifier,
		"source": "local_fallback",
	}


## Ask the wired manager for today's challenge. Offline the manager answers
## with the deterministic fallback through its own signal; with no manager the
## fallback is emitted locally so the feature degrades instead of vanishing.
func request_daily_challenge() -> bool:
	if _manager != null and _manager.has_method("request_daily_challenge"):
		return bool(_manager.call("request_daily_challenge"))
	var date_utc := Time.get_datetime_string_from_system(true).split("T")[0]
	challenge_fetched.emit(daily_challenge_fallback(date_utc))
	return false


# --- leaderboard schema ---------------------------------------------------

static func build_leaderboard_request(cohort: String, limit: int = 50) -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"op": "leaderboard",
		"cohort": cohort,
		"limit": clampi(limit, 1, 100),
		"sort": "score_desc",
	}


## Parse and validate a leaderboard response. Never throws, never trusts:
## every entry is checked (integer rank ≥ 1, pseudonymous student id, score
## 0–100) and the first violation rejects the whole payload with `ok:false`
## and an `error` token — a partly-wrong ranking is a wrong ranking.
static func parse_leaderboard_response(body: String) -> Dictionary:
	var parsed = JSON.parse_string(body)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "entries": [], "error": "malformed_json"}
	var raw = parsed.get("entries", null)
	if typeof(raw) != TYPE_ARRAY:
		return {"ok": false, "entries": [], "error": "missing_entries"}
	var entries: Array = []
	for item in raw:
		var error := _leaderboard_entry_error(item)
		if error != "":
			return {"ok": false, "entries": [], "error": error}
		entries.append({
			"rank": int((item as Dictionary).get("rank", 0)),
			"student_id": str(item.get("student_id", "")),
			"score": float(item.get("score", 0.0)),
			"scenario_id": str(item.get("scenario_id", "")),
			"timestamp": str(item.get("timestamp", "")),
		})
	return {"ok": true, "entries": entries, "error": ""}


## Why one leaderboard entry cannot be trusted — "" when it can.
static func _leaderboard_entry_error(item: Variant) -> String:
	if typeof(item) != TYPE_DICTIONARY:
		return "malformed_entry"
	var entry: Dictionary = item
	if typeof(entry.get("rank", null)) != TYPE_INT or int(entry.get("rank", 0)) < 1:
		return "invalid_rank"
	var student_id = entry.get("student_id", null)
	if typeof(student_id) != TYPE_STRING or not _pseudonymous_id(str(student_id)):
		return "invalid_student_id"
	if not _valid_score(entry.get("score", null)):
		return "invalid_score"
	return ""


# --- helpers --------------------------------------------------------------

static func _iso_utc_timestamp(value: String) -> bool:
	# Shape check for YYYY-MM-DDTHH:MM:SSZ — the exact format the progress
	# store's TIMESTAMP_RE accepts. Digit positions validated without regex so
	# the rule is readable here and identical there.
	if value.length() != 20:
		return false
	if not (value[4] == "-" and value[7] == "-" and value[10] == "T"
			and value[13] == ":" and value[16] == ":" and value[19] == "Z"):
		return false
	for i in [0, 1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18]:
		if value[i] < "0" or value[i] > "9":
			return false
	return true


static func _pseudonymous_id(value: String) -> bool:
	# Matches progress_store.STUDENT_ID_RE: ^stu_[a-z0-9_]{3,32}$
	if not value.begins_with("stu_"):
		return false
	var rest := value.substr(4)
	if rest.length() < 3 or rest.length() > 32:
		return false
	for i in rest.length():
		var c := rest[i]
		var ok := (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_"
		if not ok:
			return false
	return true
