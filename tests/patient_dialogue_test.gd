extends SceneTree
## GDScript-side tests for the patient systems.
##
## Run with Godot 4.7.2 or newer:
##   godot --headless --path . --script res://tests/patient_dialogue_test.gd

const ENGINE := "res://scripts/dialogue/dialogue_engine.gd"
const SESSION := "res://scripts/patient/patient_session.gd"
const ACTOR := "res://scripts/patient/patient_actor.gd"
const VIEW := "res://scripts/patient/patient_view.gd"
const SPAWNER := "res://scripts/patient/patient_spawner.gd"
const SCN_DIR := "res://data/scenarios/records"

var _checks := 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var paths := _scenario_paths()
	if paths.is_empty():
		_fail("no scenario records found in %s" % SCN_DIR)
		_finish()
		return
	_test_every_scenario(paths)
	_test_dialogue_rules()
	_test_headache_dialogue_regressions()
	_test_session_lifecycle()
	_test_patient_identity_guard()
	_test_customer_v14_identity_guard()
	_test_spawner_identity_staging()
	await _test_patient_interaction_adapter()
	await _test_patient_speech_animation()
	_finish()


func _test_patient_identity_guard() -> void:
	var view := Node3D.new()
	view.set_script(load(VIEW))
	root.add_child(view)
	var err: String = view.call("bind", "PPS_CHAR_PATIENT_ADULT_M", {
		"sex": "female", "age": 22, "age_unit": "years"})
	_check(err != "", "adult-male character refuses an incompatible female profile")
	_check(not bool(view.call("has_model")),
		"incompatible patient profile does not instance a stand-in model")
	err = view.call("bind", "PPS_CHAR_PATIENT_ADULT_M", {
		"sex": "male", "age": 34, "age_unit": "years"})
	_check(err == "" and bool(view.call("has_model")),
		"adult-male character binds for a matching adult-male profile")
	var player := view.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(player != null and player.has_animation("PPS_CHAR_ANIM_IDLE")
		and player.has_animation("PPS_CHAR_ANIM_WALK")
		and player.has_animation("PPS_CHAR_ANIM_TALKING")
		and player.has_animation("PPS_CHAR_ANIM_LISTENING"),
		"imported patient model exposes idle, walk, talk and listen clips")
	view.free()


func _test_customer_v14_identity_guard() -> void:
	var view := Node3D.new()
	view.set_script(load(VIEW))
	root.add_child(view)
	var customer_id := "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14"
	var err: String = view.call("bind", customer_id, {
		"sex": "female", "age": 34, "age_unit": "years"})
	_check(err != "" and not bool(view.call("has_model")),
		"V14 customer refuses an incompatible female profile")
	err = view.call("bind", customer_id, {
		"sex": "male", "age": 65, "age_unit": "years"})
	_check(err != "", "V14 customer refuses an age outside the adult-male gate")
	err = view.call("bind", customer_id, {
		"sex": "male", "age": 34, "age_unit": "years"})
	_check(err == "" and bool(view.call("has_model")),
		"V14 customer binds for the matching male-34 headache profile")
	var player := view.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(player != null and player.has_animation("PPS_CHAR_ANIM_IDLE")
		and player.has_animation("PPS_CHAR_ANIM_WALK")
		and player.has_animation("PPS_CHAR_ANIM_TALKING")
		and player.has_animation("PPS_CHAR_ANIM_LISTENING"),
		"V14 customer exposes the patient idle, walk, talk and listen clips")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(
		SCN_DIR + "/scn_headache_adult.json"))
	_check(doc is Dictionary and str(doc.get("hero_character", "")) == customer_id,
		"headache scenario is bound to the explicit V14 customer")
	view.free()


func _test_spawner_identity_staging() -> void:
	var console := CanvasLayer.new()
	console.name = "PatientConsole"
	console.set_script(load("res://scripts/ui/patient_console.gd"))
	root.add_child(console)
	var spawner := Node3D.new()
	spawner.set_script(load(SPAWNER))
	spawner.set("slots_root", NodePath("Markers"))
	spawner.set("counter_speaker_path", NodePath("Speaker"))
	spawner.set("scenarios", PackedStringArray([
		"scn_headache_adult", "scn_cough_adult", "scn_headache_adult"]))
	spawner.set("use_selected_encounter_context", false)
	var markers := Node3D.new()
	markers.name = "Markers"
	spawner.add_child(markers)
	for slot_name in ["CharSlot_PATIENT_ADULT_M", "CharSlot_PATIENT_ADULT_F"]:
		var marker := Node3D.new()
		marker.name = slot_name
		markers.add_child(marker)
	# The doorway a customer actually walks in through, 3 m from the counter.
	var door := Node3D.new()
	door.name = "PlayerSpawn_SP01"
	door.position = Vector3(0.0, 0.0, 3.0)
	markers.add_child(door)
	var speaker := Node3D.new()
	speaker.name = "Speaker"
	spawner.add_child(speaker)
	var blocked: Array[String] = []
	spawner.connect("patient_blocked", func(
		_slot: String, character_id: String, _reason: String) -> void:
			blocked.append(character_id))
	root.add_child(spawner)
	var sessions: Array = spawner.get("sessions")
	_check(sessions.size() == 2,
		"staging includes compatible patients and excludes the mismatched profile")
	var staged_actor: Node3D = sessions[0].get("actor")
	var staged_view: Node3D = staged_actor.get_parent()
	_check(staged_view.get_node_or_null("Model") != null,
		"compatible patient staging instances the imported 3D model")
	var staged_model := staged_view.get_node_or_null("Model") as Node3D
	if staged_model != null:
		staged_actor.global_position += Vector3(0.25, 0.0, 0.10)
		staged_actor.sync_visual_transform()
		_check(staged_model.position.is_equal_approx(staged_actor.position),
			"the visible patient follows the collision actor without root motion")
		staged_actor.global_position -= Vector3(0.25, 0.0, 0.10)
		staged_actor.sync_visual_transform()
	_check(blocked == ["PPS_CHAR_PATIENT_ADULT_M"],
		"staging reports the incompatible adult-male model without substituting it")
	var reception: Label = console.get("_reception_label")
	_check(reception != null and "Not staged:" in reception.text
		and "adult male" in reception.text,
		"reception UI explains why the incompatible patient is not staged")
	var queue_finished := [false]
	spawner.connect("queue_finished", func() -> void: queue_finished[0] = true)
	for index in range(2):
		_check(bool(spawner.call("call_next")),
			"queue refused compatible patient %d" % (index + 1))
		var current: Node = spawner.call("current_session")
		var actor := current.get("actor") as CharacterBody3D
		if index == 0:
			# The customer walks in: they start at the door and are steered to the
			# counter, instead of being dropped onto the counter marker.
			_check(actor.global_position.distance_to(door.global_position) < 0.01,
				"a called patient enters at the doorway")
			_check(str(actor.call("_state_name", actor.state)) == "APPROACHING",
				"the entering patient is walking to the counter, not standing at it")
			_check(actor.global_position.distance_to(
				Vector3(current.get("counter_point"))) > 1.0,
				"the entering patient does not start on the counter marker")
		actor.global_position = current.get("exit_point")
		current.call("_begin_leaving")
		actor.call("_step_travel", 0.1)
		_check(bool(current.call("is_done")),
			"exit arrival did not complete patient session %d" % (index + 1))
		spawner.call("_process", 0.1)
		if index == 0:
			_check(not queue_finished[0] and spawner.call("current_session") == null,
				"first exit did not release the counter for the next patient")
		else:
			_check(queue_finished[0] and spawner.call("current_session") == null,
				"queue did not finish after the last patient's exit")
	spawner.free()
	console.free()


func _test_patient_interaction_adapter() -> void:
	var paths := _scenario_paths()
	if paths.is_empty():
		return
	var eng := _load_engine(paths[0])
	if eng == null:
		return
	var actor := CharacterBody3D.new()
	actor.set_script(load(ACTOR))
	root.add_child(actor)
	var session: Node = load(SESSION).new()
	root.add_child(session)
	session.set("engine", eng)
	session.set("actor", actor)
	session.call("place_waiting", Vector3.ZERO)
	session.call("begin_consultation")
	var interaction := Node3D.new()
	interaction.set_script(load("res://scripts/patient/patient_interactable.gd"))
	interaction.set("session", session)
	actor.add_child(interaction)
	var requested: Array[Node] = []
	interaction.connect("talk_requested", func(s: Node) -> void: requested.append(s))
	var actions: Array = interaction.call("actions")
	_check(actions.size() == 1 and str(actions[0].get("id", "")) == "talk",
		"a live patient exposes one explicit talk action")
	var probe := interaction.get_node_or_null("Probe") as StaticBody3D
	_check(probe != null and probe.collision_layer == 4 and probe.collision_mask == 0,
		"patient interaction uses a non-physical layer-4 detection probe")
	var result: Dictionary = interaction.call("activate", actor, "talk")
	_check(bool(result.get("ok", false)) and requested == [session],
		"talk activation requests the owning patient session")
	interaction.call("set_active", false)
	_check((interaction.call("actions") as Array).is_empty(),
		"a departing patient no longer offers talk")
	interaction.queue_free()
	session.queue_free()
	actor.queue_free()
	eng.queue_free()
	await process_frame


func _test_patient_speech_animation() -> void:
	var actor := CharacterBody3D.new()
	actor.set_script(load(ACTOR))
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	for clip in [
		"PPS_CHAR_ANIM_IDLE", "PPS_CHAR_ANIM_GREETING",
		"PPS_CHAR_ANIM_TALKING", "PPS_CHAR_ANIM_LISTENING",
	]:
		var animation := Animation.new()
		animation.length = 1.0
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(StringName(clip), animation)
	player.add_animation_library("", library)
	actor.add_child(player)
	root.add_child(actor)
	await process_frame
	actor.call("begin_consultation", null)
	actor.call("on_patient_speaking", "Hello there")
	actor.call("on_turn_end")
	_check(player.current_animation == "PPS_CHAR_ANIM_TALKING",
		"patient remains in the talking pose after the response is returned")
	await create_timer(0.15).timeout
	_check(player.current_animation == "PPS_CHAR_ANIM_TALKING",
		"patient speech animation is not immediately overwritten")
	await create_timer(0.9).timeout
	_check(player.current_animation == "PPS_CHAR_ANIM_LISTENING",
		"short patient response automatically returns to listening")
	actor.call("on_student_speaking")
	_check(player.current_animation == "PPS_CHAR_ANIM_LISTENING",
		"patient switches to listening when the student speaks")
	actor.call("on_patient_speaking", "I have taken medicine since last week")
	await create_timer(1.0).timeout
	_check(player.current_animation == "PPS_CHAR_ANIM_TALKING",
		"longer response holds the talking animation longer than a short response")
	await create_timer(1.8).timeout
	_check(player.current_animation == "PPS_CHAR_ANIM_LISTENING",
		"longer patient response eventually returns to listening")
	actor.free()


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


func _test_headache_dialogue_regressions() -> void:
	var eng := _load_engine(SCN_DIR + "/scn_headache_adult.json")
	if eng == null:
		return
	var greeting: Dictionary = eng.call("ask", "q_greet")
	_check(String(greeting.get("text", "")) == "Good morning. Yes — it's my head.",
		"headache greeting must not join the overlapping complaint text")
	_check(not (eng.call("disclosed_facts") as Array).has("f_complaint"),
		"the detailed complaint is left for the open-question route")
	var opening: Dictionary = eng.call("ask", "q_open")
	_check(bool(opening.get("disclosed_new", false))
		and String(opening.get("text", "")).contains("It's been pounding since Tuesday"),
		"the open question still discloses the complete headache complaint")
	var follow_up: Dictionary = eng.call("ask", "q_open")
	_check(String(follow_up.get("text", "")) == "Like a band around the front of my head.",
		"the first repeated open question uses the complaint follow-up")
	var repeated: Dictionary = eng.call("ask", "q_open")
	_check(String(repeated.get("text", "")) in [
		"That's all I can tell you about it.", "I've told you what I know."],
		"after the follow-up, repeats use a neutral line instead of looping")
	_check(String(repeated.get("text", "")) != String(follow_up.get("text", "")),
		"a follow-up is not returned indefinitely")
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
	var actor := Node3D.new()
	root.add_child(actor)
	var phases: Array[String] = []
	session.connect("phase_changed", func(p: String) -> void: phases.append(p))
	session.set("engine", eng)
	session.set("actor", actor)
	session.set("auto_leave_on_complete", true)
	session.set("close_delay", 0.0)

	session.call("place_waiting", Vector3.ZERO)
	_check(String(session.call("status").get("phase", "")) == "QUEUED",
		"place_waiting did not queue the patient")
	# asking while queued must not talk
	var early: Dictionary = session.call("ask", "q_open", "")
	_check(bool(early.get("spoken", true)) == false, "a queued patient answered a question")

	_check(bool(session.call("call_to_counter")), "call_to_counter was refused from QUEUED")
	# The lightweight actor has no movement API, so drive arrival directly.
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
	actor.queue_free()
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
