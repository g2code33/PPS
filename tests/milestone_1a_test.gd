extends SceneTree
## Milestone 1A regression: state legality, duplicate suppression, physical handover,
## inspection close, and restoration of movement/look/gameplay controls.

const PlaySessionScript := preload("res://scripts/gameplay/play_session.gd")
const DocumentScript := preload("res://scripts/interaction/prescription_document.gd")
const PharmacyScene := preload("res://scenes/gameplay/pharmacy_play.tscn")

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_legal_state_flow()
	_test_document_action_guards()

	var pharmacy := PharmacyScene.instantiate()
	# This regression targets the original patient-spawner reception path. The
	# shipped scene now defaults to the prescription-station walk-up flow, so turn
	# that path off on the instance before _ready() to keep this test explicit.
	var station := pharmacy.get_node("PrescriptionStation")
	station.set("patient_walkup_enabled", false)
	root.add_child(pharmacy)
	await process_frame
	var spawner := pharmacy.get_node("Patients")
	var deadline := Time.get_ticks_msec() + 18000
	var session: Node = null
	while Time.get_ticks_msec() < deadline:
		session = spawner.call("current_session") as Node
		if pharmacy.call("reception_state_name") == "WAITING_FOR_PLAYER" \
				and session != null and session.call("is_live"):
			break
		await create_timer(0.1).timeout
	_check(session != null and session.call("is_live"),
		"first approved patient reaches a live counter session")
	_check(pharmacy.call("reception_state_name") == "WAITING_FOR_PLAYER",
		"patient reaches waiting-for-player state")

	if session != null and session.call("is_live"):
		# The default spawn faces away from the customer side of the counter. Turn
		# the existing rig as a player would before activating the addressed patient.
		var rig := pharmacy.get("_camera_rig") as Node
		if rig != null:
			rig.set("yaw", PI)
			await create_timer(0.5).timeout
		await process_frame
		_capture_gameplay("01_patient_at_counter.png")
		var target_deadline := Time.get_ticks_msec() + 4000
		while Time.get_ticks_msec() < target_deadline \
				and not bool(pharmacy.call("_patient_is_targeted")):
			await create_timer(0.1).timeout
		_check(bool(pharmacy.call("_patient_is_targeted")),
			"existing interaction sensor addresses the patient at the counter")
		await _press_action("interact")
		var started_state := str(pharmacy.call("reception_state_name"))
		_check(bool(pharmacy.get("_greeting_started")) and started_state in [
			"DIALOGUE_ACTIVE", "PRESCRIPTION_HANDOVER", "PRESCRIPTION_RECEIVED",
			"PRESCRIPTION_INSPECTION", "READY_FOR_NEXT_STEP"],
			"player-initiated interaction starts the greeting and advances the reception flow")
		await _press_action("interact")
		_check(pharmacy.get("_greeting_started"),
			"duplicate interaction does not restart greeting")
		var receive_deadline := Time.get_ticks_msec() + 18000
		while Time.get_ticks_msec() < receive_deadline \
				and pharmacy.call("reception_state_name") != "PRESCRIPTION_RECEIVED":
			await create_timer(0.1).timeout
		var document := pharmacy.get("_prescription_document") as Node3D
		var interaction := pharmacy.get("_interaction_system") as Node
		_check(pharmacy.call("reception_state_name") == "PRESCRIPTION_RECEIVED",
			"approved handover animation completes and reception state advances")
		_check(document != null and document.call("is_received"),
			"one physical prescription is received and held")
		_check(interaction != null and interaction.get("carried") == document,
			"prescription uses the existing carry anchor and interaction system")
		_check(_count_documents(pharmacy) == 1,
			"duplicate input creates exactly one document")
		await process_frame
		_capture_gameplay("02_prescription_received.png")

		if document != null and interaction != null:
			var router := pharmacy.get("_input_router") as Node
			var move_before := bool(router.get("move_enabled"))
			var look_before := bool(router.get("look_enabled"))
			var actions_before := bool(router.get("gameplay_actions_enabled"))
			# Keep the normal horizon while clearing any addressed world target. The same
			# Interact input then reaches the carried-item path in the existing arbiter.
			if rig != null:
				rig.set("pitch", 0.0)
			var unaddressed_deadline := Time.get_ticks_msec() + 3000
			while Time.get_ticks_msec() < unaddressed_deadline \
					and interaction.get("target") != null:
				await create_timer(0.1).timeout
			_check(interaction.get("target") == null,
				"aiming away from world items clears the interaction target")
			await _press_action("interact")
			_check(bool(pharmacy.get("_inspection_open")),
				"Interact opens inspection on the held physical document")
			_check(not bool(router.get("move_enabled"))
				and not bool(router.get("look_enabled"))
				and not bool(router.get("gameplay_actions_enabled")),
				"inspection temporarily suppresses movement, look and discrete actions")
			await process_frame
			_capture_gameplay("03_document_inspection.png")
			await _press_action("pause")
			_check(not bool(pharmacy.get("_inspection_open")), "inspection closes")
			_check(bool(router.get("move_enabled")) == move_before
					and bool(router.get("look_enabled")) == look_before
					and bool(router.get("gameplay_actions_enabled")) == actions_before,
				"inspection restores prior controls")
			_check(pharmacy.call("reception_state_name") == "READY_FOR_NEXT_STEP",
				"closed inspection leaves encounter ready for assessment")
			_check(interaction.get("carried") == document,
				"closing inspection returns the same document to the existing carry anchor")
			pharmacy.call("_close_inspection")
			_check(pharmacy.call("reception_state_name") == "READY_FOR_NEXT_STEP",
				"repeated close is harmless")
			await process_frame
			_capture_gameplay("04_ready_for_assessment.png")

	pharmacy.queue_free()
	await process_frame
	if _failures.is_empty():
		print("Milestone 1A integration: PASS (%d checks)" % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error("FAIL: " + failure)
		push_error("Milestone 1A integration: FAIL (%d/%d checks)" % [
			_failures.size(), _checks])
		quit(1)


func _test_legal_state_flow() -> void:
	var flow := PlaySessionScript.new()
	_check(flow.call("reception_state_name") == "PATIENT_APPROACHING",
		"state machine starts with the patient approaching")
	_check(not flow.call("_set_reception_state", 6),
		"illegal initial transition is refused")
	var expected_states := ["WAITING_FOR_PLAYER", "INTERACTION_STARTED",
		"DIALOGUE_ACTIVE", "PRESCRIPTION_HANDOVER", "PRESCRIPTION_RECEIVED",
		"PRESCRIPTION_INSPECTION", "READY_FOR_NEXT_STEP"]
	for index in expected_states.size():
		_check(flow.call("_set_reception_state", index + 1),
			"legal transition to " + str(expected_states[index]))
		_check(flow.call("reception_state_name") == expected_states[index],
			"state name is " + str(expected_states[index]))
	flow.free()


func _test_document_action_guards() -> void:
	var document := DocumentScript.new()
	_check(not document.call("is_carryable"),
		"document cannot be carried before handover")
	var accepted: Dictionary = document.call("perform", null, "accept")
	_check(bool(accepted.get("ok", false)), "one accept request is recorded")
	var duplicate: Dictionary = document.call("perform", null, "accept")
	_check(not bool(duplicate.get("ok", true)), "duplicate accept is refused")
	document.call("set_handover_in_progress", true)
	_check(document.call("actions").is_empty(),
		"document is not receivable during handover")
	_check(not document.call("is_carryable"), "mid-handover pickup is refused")
	document.call("set_handover_ready", true)
	_check(bool(document.call("is_carryable")),
		"document becomes carryable only when presented")
	var picked_up: Dictionary = document.call("perform", null, "pick_up")
	_check(bool(picked_up.get("ok", false)) and bool(document.call("is_received")),
		"receive action marks the same document as held")
	document.call("set_inspection_open", true)
	_check(not document.call("actions").is_empty(),
		"inspection action state remains available")
	document.free()


func _count_documents(node: Node) -> int:
	var count := 1 if node.name == "OpeningPrescription" else 0
	for child in node.get_children():
		count += _count_documents(child)
	return count


func _press_action(action_name: String) -> void:
	var pressed := InputEventAction.new()
	pressed.action = action_name
	pressed.pressed = true
	Input.parse_input_event(pressed)
	await process_frame
	var released := InputEventAction.new()
	released.action = action_name
	released.pressed = false
	Input.parse_input_event(released)
	await process_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)


func _capture_gameplay(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var output_dir := ProjectSettings.globalize_path("res://build/visual/milestone_1a")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var image := root.get_texture().get_image()
	var error := image.save_png(output_dir.path_join(filename))
	_check(error == OK, "gameplay evidence saved: " + filename)
