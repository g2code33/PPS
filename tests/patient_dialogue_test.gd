extends SceneTree
## GDScript-side tests for the patient systems.
##
## **These have never been executed.** There is no Godot binary in the build
## environment for this phase, so this file is written against the engine's API
## and reviewed by hand, but no run has happened. Do not cite it as passing.
## Its Python counterpart `tools/patient/test_dialogue.py` *has* run and covers the
## same disclosure rules; this file exists so the rules can be re-checked the
## moment a Godot binary is available, and so a divergence is caught then.
##
## Run (when Godot exists):
##   godot --headless --script tests/patient_dialogue_test.gd
## and expect `PATIENT TESTS: PASS`.

const ENGINE := "res://scripts/dialogue/dialogue_engine.gd"
const SESSION := "res://scripts/patient/patient_session.gd"
const SCN_DIR := "res://data/scenarios/records"

var _checks := 0
var _failures: Array[String] = []


func _init() -> void:
	var paths := _scenario_paths()
	if paths.is_empty():
		_fail("no scenario records found in %s" % SCN_DIR)
		_finish()
		return
	_test_every_scenario(paths)
	_test_dialogue_rules()
	_test_session_lifecycle()
	_finish()


func _scenario_paths() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(SCN_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".json"):
			out.append(SCN_DIR + "/" + f)
	out.sort()
	return out


func _load_engine(path: String) -> Node:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary:
		_fail("%s did not parse to a Dictionary" % path)
		return null
	var eng: Variant = load(ENGINE).new()
	root.add_child(eng)
	var err: String = eng.call("load_scenario", doc)
	if err != "":
		_fail("%s refused to load: %s" % [path, err])
		eng.queue_free()
		return null
	return eng


func _test_every_scenario(paths: Array[String]) -> void:
	for path in paths:
		var eng := _load_engine(path)
		if eng == null:
			continue
		_check(eng.get("scenario") is Dictionary, "%s did not retain its scenario" % path)
		# nothing disclosed before a question
		_check(eng.call("disclosed_facts") is Array, "disclosed_facts is not an Array")
		_check((eng.call("disclosed_facts") as Array).is_empty(),
			"%s discloses facts before any question" % path)
		# unmatched text deflects and teaches nothing
		var t: Dictionary = eng.call("ask", "", "xyzzy plugh")
		_check(bool(t.get("disclosed_new", true)) == false,
			"%s disclosed a fact for unmatched free text" % path)
		_check(String(t.get("text", "")) != "", "deflection line was empty")
		# every intent is offered
		var intents: Array = eng.call("available_intents")
		_check(intents.size() >= 10, "%s offers only %d intents" % [path, intents.size()])
		# exhausting every intent completes the scenario
		for item in intents:
			for _i in range(3):
				eng.call("ask", String(item.get("intent_id", "")), "")
		_check(bool(eng.call("check_completion")),
			"%s cannot be completed by asking everything" % path)
		var summ: Dictionary = eng.call("summary")
		_check(summ.has("required_missing"), "summary lacks required_missing")
		_check(not summ.has("score"), "summary exposes a score; that is the excluded phase")
		_check(not summ.has("grade"), "summary exposes a grade")
		eng.queue_free()


func _test_dialogue_rules() -> void:
	var paths := _scenario_paths()
	if paths.is_empty():
		return
	var eng := _load_engine(paths[0])
	if eng == null:
		return
	eng.call("ask", "q_greet")
	var first: Dictionary = eng.call("ask", "q_greet")
	_check(first.get("disclosed_new") is bool, "turn lacks disclosed_new")
	# intent must win over typed text
	var routed: Dictionary = eng.call("ask", "q_greet", "are you allergic to anything")
	_check(String(routed.get("intent_id", "")) == "q_greet",
		"free text overrode the selected intent")
	# word-boundary: a short keyword must not match inside a longer word
	var got: String = eng.call("match_free_text", "are you allergic to anything")
	_check(got == "q_allergy", "short keyword matched inside another word (got '%s')" % got)
	eng.queue_free()


func _test_session_lifecycle() -> void:
	var paths := _scenario_paths()
	if paths.is_empty():
		return
	var eng := _load_engine(paths[0])
	if eng == null:
		return
	var session: Variant = load(SESSION).new()
	root.add_child(session)
	var phases: Array[String] = []
	session.connect("phase_changed", func(p: String) -> void: phases.append(p))
	session.set("engine", eng)
	session.set("auto_leave_on_complete", true)
	session.set("close_delay", 0.0)

	session.call("place_waiting", Vector3.ZERO)
	_check(String(session.call("status").get("phase", "")) == "QUEUED",
		"place_waiting did not queue the patient")
	# asking while queued must not talk
	var early: Dictionary = session.call("ask", "q_open", "")
	_check(bool(early.get("spoken", true)) == false, "a queued patient answered a question")

	_check(bool(session.call("call_to_counter")), "call_to_counter was refused from QUEUED")
	# no actor is assigned in this harness, so drive the transition directly
	session.call("begin_consultation")
	_check(bool(session.call("is_live")), "begin_consultation did not start consulting")
	# closing is refused before the requirements are met
	_check(bool(session.call("request_close")) == false,
		"the consultation closed with requirements unmet")

	var intents: Array = eng.call("available_intents")
	for item in intents:
		for _i in range(3):
			session.call("ask", String(item.get("intent_id", "")), "")
	_check(bool(eng.call("check_completion")), "session could not reach completion")
	_check(bool(session.call("status").get("complete", false)),
		"session status does not report completion")
	_check(phases.size() >= 2, "phase_changed never fired")
	session.queue_free()
	eng.queue_free()


func _check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fail(what)


func _fail(what: String) -> void:
	_failures.append(what)
	print("  FAIL ", what)


func _finish() -> void:
	if _failures.is_empty():
		print("PATIENT TESTS: PASS (%d checks)" % _checks)
	else:
		print("PATIENT TESTS: FAIL (%d checks, %d failures)" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
