extends SceneTree
## Network & online tests. Run with:
##   godot --headless --path . --script res://tests/network_test.gd
##
## Coverage, mapped to the scaffold's promises:
##   1. OnlineManager boots OFFLINE with the shipped config (backend disabled,
##      zero requests) and reports its state honestly.
##   2. Offline result queuing writes valid JSON to user://; flush refuses
##      without a backend; timeout and malformed 2xx responses fail loudly,
##      keep the entry, and never crash.
##   3. The daily challenge seed is deterministic for a UTC date — identical
##      offline and online, with golden values pinned so an accidental
##      algorithm change fails here instead of silently splitting cohorts.
##   4. CoopSessionManager binds a loopback ENet server, exposes the three
##      host-authoritative event RPCs with the contract annotations, and
##      closes cleanly without leaking the peer.
##
## Honesty rule: these run in one process against loopback. Passing them does
## NOT prove two machines can play together — that needs a real-network
## session test, which this file does not claim to be.

const OnlineManagerScript := preload("res://scripts/network/online_manager.gd")
const ClinicalServiceScript := preload("res://scripts/network/clinical_online_service.gd")
const CoopScript := preload("res://scripts/network/coop_session_manager.gd")

const QUEUE_PATH := "user://pending_sync_queue.json"

var _checks := 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _test_manager_boots_offline()
	await _test_offline_queue_roundtrip()
	await _test_timeout_and_malformed_responses()
	await _test_deterministic_challenge_seed()
	await _test_challenge_fallback_through_manager()
	await _test_leaderboard_schema_parsers()
	await _test_attempt_validation_and_serialization()
	await _test_coop_session_lifecycle()
	_finish()


# --- 1. offline boot ------------------------------------------------------

func _test_manager_boots_offline() -> void:
	var manager := OnlineManagerScript.new()
	root.add_child(manager)
	await process_frame
	_check(manager.call("state_name") == "OFFLINE",
		"OnlineManager boots in OFFLINE with no server reachable")
	_check(not manager.call("backend_enabled"),
		"shipped network_config disables the backend (offline-first default)")
	_check(manager.call("base_url") != "",
		"endpoint config still exposes the stub URL for when it is switched on")
	_check(manager.call("endpoint_url", "sync_results").ends_with("/api/v1/results"),
		"named endpoints resolve against the configured base URL")
	_check(manager.call("endpoint_url", "no_such_endpoint") == "",
		"unknown endpoints resolve to empty, not to a crash")
	_check(manager.call("flush_queue") == false,
		"flush refuses while OFFLINE instead of touching the network")
	_check(manager.call("probe_connectivity") == false,
		"probe refuses while the backend is disabled")
	manager.free()


# --- 2. queue round trip --------------------------------------------------

func _test_offline_queue_roundtrip() -> void:
	var manager := OnlineManagerScript.new()
	root.add_child(manager)
	await process_frame
	var attempt := {
		"attempt_id": "att_network_test_01",
		"scenario_id": "lern_network_smoke",
		"mode": "guided",
		"level": "foundation",
		"score": 81.5,
		"safety_capped": false,
		"critical_failure": null,
		"competency": {"patient_safety": 90.0},
		"weak_criteria": [],
		"timestamp": "2026-12-20T10:00:00Z",
	}
	var service := ClinicalServiceScript.new()
	service.setup(manager)
	var entry_id: String = service.call("queue_result", attempt)
	_check(entry_id != "", "a schema-valid attempt queues for sync")
	_check(manager.call("pending_count") >= 1, "the queue holds the entry")

	var text := FileAccess.get_file_as_string(QUEUE_PATH)
	var parsed = JSON.parse_string(text)
	_check(typeof(parsed) == TYPE_DICTIONARY,
		"pending_sync_queue.json is a valid JSON document")
	var entries: Array = []
	if typeof(parsed) == TYPE_DICTIONARY:
		entries = parsed.get("entries", [])
	var found := false
	for envelope in entries:
		if (typeof(envelope) == TYPE_DICTIONARY
				and str((envelope as Dictionary).get("id", "")) == entry_id):
			found = true
	_check(found, "the queued entry is what the file contains")
	if not entries.is_empty() and typeof(entries[0]) == TYPE_DICTIONARY:
		var envelope: Dictionary = entries[0]
		_check(envelope.has("type") and envelope.has("payload")
				and envelope.has("queued_at") and envelope.has("attempts"),
			"queue envelopes carry id/type/queued_at/attempts/payload")

	_check(manager.call("flush_queue") == false,
		"offline flush is a refusal, not a crash")
	_check(manager.call("pending_count") >= 1,
		"a refused flush keeps the entry")

	# Rejected attempts never reach the queue.
	var bad_attempt := attempt.duplicate()
	bad_attempt["score"] = 150.0
	_check(service.call("queue_result", bad_attempt) == "",
		"an out-of-range score is rejected before the queue")

	var before_discard: int = manager.call("pending_count")
	manager.call("discard_sync", entry_id)
	_check(manager.call("pending_count") == before_discard - 1,
		"discard_sync removes exactly the test entry again")
	manager.free()


# --- 3. failure paths -----------------------------------------------------

func _test_timeout_and_malformed_responses() -> void:
	var manager := OnlineManagerScript.new()
	root.add_child(manager)
	await process_frame
	var entry_id: String = manager.call("enqueue_sync", "scenario_result",
		{"attempt_id": "att_network_test_02", "score": 70.0})
	_check(entry_id != "", "entry queued before the failure drill")
	var queued: int = manager.call("pending_count")

	var failed := {"count": 0, "reason": ""}
	manager.connect("sync_failed",
		func(_type: String, _id: String, reason: String) -> void:
			failed["count"] = int(failed["count"]) + 1
			failed["reason"] = reason)
	var completed := {"count": 0}
	manager.connect("sync_completed",
		func(_type: String, _id: String) -> void:
			completed["count"] = int(completed["count"]) + 1)

	# Simulate HTTPRequest reporting a timeout on the flush in flight.
	manager.set("_pending_op", "flush")
	manager.set("_flush_in_progress", true)
	manager.call("_on_request_completed", HTTPRequest.RESULT_TIMEOUT, 0,
		PackedStringArray(), PackedByteArray())
	_check(int(failed["count"]) == 1 and str(failed["reason"]).begins_with("transport_"),
		"a timeout reports sync_failed with a transport reason")
	_check(manager.call("pending_count") == queued,
		"a timeout keeps the queue entry count unchanged (nothing dropped)")
	_check(not manager.get("_flush_in_progress"),
		"a timeout releases the flush lock")

	# Simulate a 200 whose body is not JSON: accepted-but-unreadable must not
	# silently drop a student's result.
	manager.set("_pending_op", "flush")
	manager.call("_on_request_completed", HTTPRequest.RESULT_SUCCESS, 200,
		PackedStringArray(), "definitely not json {{{".to_utf8_buffer())
	_check(int(failed["count"]) == 2 and str(failed["reason"]) == "malformed_response",
		"a malformed 2xx body reports sync_failed(malformed_response)")
	_check(manager.call("pending_count") == queued,
		"a malformed 2xx body keeps every entry (retry, server-side dedupe)")
	_check(manager.call("state_name") == "OFFLINE",
		"the disabled backend never promotes state, even on a synthetic 200")

	manager.call("discard_sync", entry_id)
	manager.free()


# --- 4. deterministic challenge seed --------------------------------------

func _test_deterministic_challenge_seed() -> void:
	var golden := ClinicalServiceScript.daily_seed_for("2026-12-20")
	_check(golden == ClinicalServiceScript.daily_seed_for("2026-12-20"),
		"the same UTC date always yields the same seed")
	_check(golden == "4824318e",
		"golden seed for 2026-12-20 is pinned (got %s)" % golden)
	var other := ClinicalServiceScript.daily_seed_for("2026-12-21")
	_check(other == "49243321" and other != golden,
		"a different UTC date yields a different pinned seed")

	var a: Dictionary = ClinicalServiceScript.daily_challenge_fallback("2026-12-20")
	var b: Dictionary = ClinicalServiceScript.daily_challenge_fallback("2026-12-20")
	_check(JSON.stringify(a) == JSON.stringify(b),
		"the offline challenge payload is byte-identical for a date")
	_check(str(a.get("source", "")) == "local_fallback",
		"the fallback payload declares its source")
	_check(str(a.get("seed", "")) == "ppd_4824318e",
		"fallback seed matches the pinned golden value")
	_check(str(a.get("modifier", "")) == "resource_limited",
		"fallback modifier is deterministic (golden)")
	_check(str(a.get("date", "")) == "2026-12-20",
		"fallback payload carries the date it was derived from")


func _test_challenge_fallback_through_manager() -> void:
	var manager := OnlineManagerScript.new()
	root.add_child(manager)
	await process_frame
	var service := ClinicalServiceScript.new()
	service.setup(manager)   # registers the deterministic fallback provider
	var got := {"payload": {}}
	manager.connect("challenge_fetched",
		func(payload: Dictionary) -> void: got["payload"] = payload)
	var requested: bool = manager.call("request_daily_challenge")
	_check(requested == false,
		"challenge fetch refuses (returns false) with the backend disabled")
	var payload: Dictionary = got["payload"]
	_check(not payload.is_empty() and str(payload.get("source", "")) == "local_fallback",
		"offline, challenge_fetched still delivers the deterministic seed")
	_check(str(payload.get("seed", "")).begins_with("ppd_"),
		"the delivered payload carries a well-formed seed")
	manager.free()
	service.free()


# --- 5. leaderboard schema ------------------------------------------------

func _test_leaderboard_schema_parsers() -> void:
	var request: Dictionary = ClinicalServiceScript.build_leaderboard_request(
		"cohort_a100", 50)
	_check(str(request.get("op", "")) == "leaderboard"
			and int(request.get("limit", 0)) == 50
			and str(request.get("sort", "")) == "score_desc",
		"leaderboard requests carry op/cohort/limit/sort")
	_check(int(ClinicalServiceScript.build_leaderboard_request("c", 5000).get("limit")) == 100,
		"leaderboard limit clamps to the schema maximum")

	var good := JSON.stringify({"entries": [
		{"rank": 1, "student_id": "stu_kofi_gh", "score": 92.5,
			"scenario_id": "lern_headache_guided_foundation"},
		{"rank": 2, "student_id": "stu_ama_gh", "score": 88.0},
	]})
	var parsed: Dictionary = ClinicalServiceScript.parse_leaderboard_response(good)
	_check(bool(parsed.get("ok", false)) and (parsed["entries"] as Array).size() == 2,
		"a valid leaderboard response parses to two entries")
	_check(int((parsed["entries"] as Array)[0].get("rank", 0)) == 1,
		"ranks survive parsing")

	_check(not bool(ClinicalServiceScript.parse_leaderboard_response(
		"not json at all").get("ok", true)),
		"malformed JSON is rejected, not crashed on")
	_check(str(ClinicalServiceScript.parse_leaderboard_response(
		"not json at all").get("error", "")) == "malformed_json",
		"malformed JSON reports malformed_json")
	_check(not bool(ClinicalServiceScript.parse_leaderboard_response(
		JSON.stringify({"entries": "nope"})).get("ok", true)),
		"a missing entries array is rejected")
	_check(not bool(ClinicalServiceScript.parse_leaderboard_response(
		JSON.stringify({"entries": [
			{"rank": 1, "student_id": "Kofi real-name", "score": 90.0}]})).get("ok", true)),
		"a non-pseudonymous student id is rejected (privacy gate)")
	_check(not bool(ClinicalServiceScript.parse_leaderboard_response(
		JSON.stringify({"entries": [
			{"rank": 1, "student_id": "stu_kofi_gh", "score": 150.0}]})).get("ok", true)),
		"an out-of-range score is rejected")


# --- 6. attempt validation & serialization --------------------------------

func _test_attempt_validation_and_serialization() -> void:
	var attempt := {
		"attempt_id": "att_serialise_me",
		"scenario_id": "lern_network_smoke",
		"mode": "independent",
		"level": "advanced",
		"score": 66.0,
		"safety_capped": true,
		"critical_failure": "crit_danger_sign",
		"competency": {"clinical_reasoning": 55.0},
		"weak_criteria": ["crit_danger_sign"],
		"dispensing_completed": true,
		"timestamp": "2026-12-20T09:30:00Z",
		# A field the progress schema does not approve: must not cross the wire.
		"student_email": "should-not-leave@example.com",
	}
	_check(ClinicalServiceScript.attempt_rejection(attempt) == "",
		"a schema-shaped attempt passes validation")
	var payload: Dictionary = ClinicalServiceScript.serialize_result(attempt)
	_check(str(payload.get("entry_type", "")) == "scenario_result"
			and int(payload.get("schema_version", 0)) == 1,
		"serialized results declare schema_version and entry_type")
	_check(not str(JSON.stringify(payload)).contains("should-not-leave"),
		"unapproved attempt keys are stripped before serialization")
	var inner: Dictionary = payload.get("attempt", {})
	_check(float(inner.get("score", -1.0)) == 66.0
			and bool(inner.get("safety_capped", false)) == true,
		"approved attempt fields survive serialization")

	_check(ClinicalServiceScript.attempt_rejection(
		{"mode": "guided"}) == "missing_attempt_id",
		"missing attempt_id is rejected with a reason")
	_check(ClinicalServiceScript.attempt_rejection({
		"attempt_id": "att_x_1", "scenario_id": "lern_x",
		"mode": "speedrun", "level": "foundation",
		"score": 10.0, "timestamp": "2026-12-20T09:30:00Z",
	}) == "invalid_mode", "an unknown mode is rejected")
	_check(ClinicalServiceScript.attempt_rejection({
		"attempt_id": "att_x_1", "scenario_id": "lern_x",
		"mode": "guided", "level": "foundation",
		"score": 10.0, "timestamp": "20-12-2026 09:30",
	}) == "invalid_timestamp", "a non-ISO timestamp is rejected")


# --- 7. co-op session lifecycle -------------------------------------------

func _test_coop_session_lifecycle() -> void:
	var coop := CoopScript.new()
	root.add_child(coop)
	await process_frame
	_check(int(coop.get("port")) == 7777,
		"session port defaults from network_config.json (7777)")
	_check(coop.call("get_state_name") == "IDLE",
		"session starts IDLE")
	_check(not coop.call("has_active_peer"),
		"no peer exists before a session starts")

	# Contract: three public event RPCs, any_peer + call_local + reliable,
	# plus three authority-gated apply RPCs. Source-checked because the
	# annotation is the contract, not just the method name.
	var source := FileAccess.get_file_as_string(
		"res://scripts/network/coop_session_manager.gd")
	_check(source.count("@rpc(\"any_peer\", \"call_local\", \"reliable\")") == 3,
		"exactly three host-authoritative event RPCs are annotated")
	_check(source.count("@rpc(\"authority\", \"reliable\")") == 3,
		"exactly three authority-gated apply RPCs are annotated")
	for method_name in ["request_patient_triage", "sync_prescription_dispensed",
			"sync_shift_summary"]:
		_check(coop.has_method(method_name) and ("func %s(" % method_name) in source,
			"event RPC %s exists and is declared" % method_name)

	_check(CoopScript.is_valid_instance_id("pat_abc-01"),
		"instance id charset accepts patient-style ids")
	_check(not CoopScript.is_valid_instance_id("bad id with spaces"),
		"instance id rejects spaces")
	_check(not CoopScript.is_valid_instance_id(""),
		"instance id rejects empty strings")
	_check(CoopScript.is_valid_score_data({"score": 88.5}),
		"score data accepts an in-range score")
	_check(not CoopScript.is_valid_score_data({"score": 400.0}),
		"score data rejects an out-of-range score")
	_check(not CoopScript.is_valid_score_data({}),
		"score data rejects a missing score")

	var result: Dictionary = coop.call("host_game")
	_check(bool(result.get("ok", false)),
		"host_game binds a loopback ENet server (%s)" % str(result.get("reason", "")))
	_check(coop.call("get_state_name") == "HOSTING",
		"state advances to HOSTING")
	_check(coop.call("has_active_peer"),
		"the ENet peer stays attached while hosting")

	coop.call("close_session")
	_check(coop.call("get_state_name") == "IDLE",
		"close_session returns to IDLE")
	_check(not coop.call("has_active_peer"),
		"close_session releases the peer (no leaked bound port)")
	coop.call("close_session")
	_check(coop.call("get_state_name") == "IDLE",
		"close_session is idempotent")

	coop.free()   # _exit_tree closes defensively; a second free is harmless


# --- report ----------------------------------------------------------------

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("TEST %s PASS" % description)
	else:
		_failures.append(description)
		push_error("TEST %s FAIL" % description)


func _finish() -> void:
	print("NETWORK TESTS — %d checks, %d failed" % [_checks, _failures.size()])
	for failure in _failures:
		print("  FAILED: %s" % failure)
	quit(1 if _failures.size() > 0 else 0)
