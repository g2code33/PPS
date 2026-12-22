extends SceneTree
## Production-flow regression for the station walk-up actor and projected dialogue.
## Run: godot --headless --path . --script res://tests/pharmacy_patient_walkup_test.gd

const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const CHECKS := {
	"patient_allergy_check": true,
	"drug_strength_match": true,
	"dosage_interaction_safe": true,
}

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("PHARMACY PATIENT WALK-UP TESTS")
	var patient_scene := load("res://scenes/characters/pharmacy_patient.tscn") as PackedScene
	_check("reusable patient scene loads with the procedural fallback slot", patient_scene != null)
	if patient_scene == null:
		_report_and_quit()
		return
	var sample_patient := patient_scene.instantiate() as Node3D
	_check("patient actor exposes HeadAnchor and a built humanoid placeholder",
		sample_patient != null and sample_patient.get_node_or_null("HeadAnchor") is Marker3D)
	if sample_patient != null:
		root.add_child(sample_patient)
		await process_frame
		_check("fallback silhouette builds torso, head and limbs",
			sample_patient.find_child("Torso", true, false) is MeshInstance3D
				and sample_patient.find_child("Head", true, false) is MeshInstance3D
				and sample_patient.find_child("Leg_L", true, false) is MeshInstance3D)
		sample_patient.queue_free()
		await process_frame
	var animated_patient := patient_scene.instantiate() as Node
	animated_patient.set("visual_scene", load(
		"res://production_assets/exports/characters/PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14.glb"))
	root.add_child(animated_patient)
	await process_frame
	var matched_clips: Dictionary = animated_patient.get("_animation_names") as Dictionary
	_check("Mixamo-style imported model auto-matches idle, walk and talk clips",
		not str(matched_clips.get("idle", "")).is_empty()
			and not str(matched_clips.get("walk", "")).is_empty()
			and not str(matched_clips.get("talk", "")).is_empty())
	animated_patient.queue_free()
	await process_frame

	var packed := load(PLAY_SCENE) as PackedScene
	_check("production pharmacy scene loads for the walk-up run", packed != null)
	if packed == null:
		_report_and_quit()
		return
	var world := packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	var station := world.get_node_or_null("PrescriptionStation")
	var hud := world.get_node_or_null("Hud")
	_check("production station enables its prescription-linked patient walk-up",
		station != null and bool(station.get("patient_walkup_enabled")))
	var legacy_spawner := world.get_node_or_null("Patients")
	var legacy_console := world.get_node_or_null("PatientConsole") as CanvasLayer
	var legacy_sessions: Array = legacy_spawner.get("sessions") as Array if legacy_spawner != null else []
	var legacy_views_hidden := true
	var legacy_colliders_disabled := true
	for legacy_session_value in legacy_sessions:
		var legacy_session := legacy_session_value as Node
		var legacy_actor := legacy_session.get("actor") as Node3D if legacy_session != null else null
		var legacy_view := legacy_actor.get_parent() as Node3D if legacy_actor != null else null
		if legacy_view == null or legacy_view.is_visible_in_tree():
			legacy_views_hidden = false
		if legacy_actor == null or int(legacy_actor.get("collision_layer")) != 0 \
				or int(legacy_actor.get("collision_mask")) != 0:
			legacy_colliders_disabled = false
		var legacy_shape_count := 0
		if legacy_actor != null:
			for actor_child in legacy_actor.get_children():
				if actor_child is CollisionShape3D:
					legacy_shape_count += 1
					if not (actor_child as CollisionShape3D).disabled:
						legacy_colliders_disabled = false
		if legacy_shape_count == 0:
			legacy_colliders_disabled = false
	var legacy_current := legacy_spawner.call("current_session") as Node if legacy_spawner != null else null
	_check("production station hides and de-collides duplicate legacy actors",
		legacy_spawner != null and bool(legacy_spawner.call("is_suppressed_for_station_walkup"))
			and legacy_views_hidden and legacy_colliders_disabled and legacy_current == null)
	if world.has_method("_toggle_patient_console"):
		world.call("_toggle_patient_console")
	_check("legacy PatientConsole cannot open over projected walk-up dialogue",
		legacy_console != null and not legacy_console.visible)
	if station == null or hud == null:
		world.queue_free()
		await process_frame
		_report_and_quit()
		return
	var case_records: Array = station.get("_case_records") as Array
	var all_seven_have_dialogue := case_records.size() == 7
	for case_value in case_records:
		var case_data := case_value as Dictionary
		var patient: Dictionary = case_data.get("patient", {}) as Dictionary
		if str(case_data.get("opening_line", "")).is_empty() \
				or str(case_data.get("allergy_reply", "")).is_empty() \
				or str(case_data.get("meds_reply", "")).is_empty() \
				or str(case_data.get("symptoms_reply", "")).is_empty() \
				or str(patient.get("name", "")).is_empty():
			all_seven_have_dialogue = false
	_check("all seven training cases provide patient-specific dialogue for every clinical question",
		all_seven_have_dialogue)

	var actor := station.call("get_patient_actor") as Node3D
	_check("first patient is spawned and follows the entrance-to-counter route",
		actor != null and actor.has_method("walk_path")
			and actor.global_position.distance_to(Vector3(actor.call("get_dialogue_anchor_world_pos"))) > 1.0)
	await _wait_until(Callable(station, "is_patient_at_counter"), 480)
	actor = station.call("get_patient_actor") as Node3D
	var bubble := station.call("get_patient_dialogue_bubble") as Control
	var prescription: Dictionary = hud.get("_active_prescription_data") as Dictionary
	_check("counter arrival loads the active case into ShiftHUD and opens dialogue",
		bool(station.call("is_patient_at_counter")) and prescription.get("rx_id", "") == "RX-7101"
			and bubble != null and bool(bubble.call("is_showing")))
	world.call("_refresh_patient_state")
	await process_frame
	var hud_queue: Array = hud.get("_queue_data") as Array
	_check("ShiftHUD keeps the prescription queue when PlaySession refreshes patient state",
		not hud_queue.is_empty() and str(hud_queue[0].get("id", "")) == "RX-7101")
	_check("dialogue header shows patient name and age badge",
		bubble != null and str(bubble.call("get_patient_header")).contains("AMA NYARKO")
			and str(bubble.call("get_patient_header")).contains("34F"))
	_check("dialogue card has the prescription drop-off complaint tag",
		bubble != null and bubble.find_child("ChiefComplaint", true, false) is Label
			and (bubble.find_child("ChiefComplaint", true, false) as Label).text == "PRESCRIPTION DROP-OFF")
	_check("opening line and all three clinical question chips are rendered",
		bubble != null and str(bubble.call("get_speech_text")).contains("sore throat")
			and bubble.find_child("Question_Allergies", true, false) is Button
			and bubble.find_child("Question_Meds", true, false) is Button
			and bubble.find_child("Question_Symptoms", true, false) is Button)
	var bubble_panel := bubble.find_child("PatientDialogueCard", true, false) as Control if bubble != null else null
	var prescription_card := hud.find_child("PrescriptionCard", true, false) as Control
	if bubble_panel != null and prescription_card != null:
		var bubble_rect := bubble_panel.get_global_rect()
		var rx_rect := prescription_card.get_global_rect()
		_check("projected dialogue is clamped on-screen and avoids the prescription clipboard",
			get_root().get_viewport().get_visible_rect().encloses(bubble_rect)
				and not bubble_rect.intersects(rx_rect))

	if bubble != null:
		var allergy_key := InputEventKey.new()
		allergy_key.keycode = KEY_1
		allergy_key.physical_keycode = KEY_1
		allergy_key.pressed = true
		bubble.call("_unhandled_key_input", allergy_key)
		await process_frame
		bubble.call("complete_typewriter")
		_check("[1] keyboard shortcut reveals the case-specific allergy reply",
			str(bubble.call("get_speech_text")).contains("no known allergies"))
		var meds_button := bubble.find_child("Question_Meds", true, false) as Button
		if meds_button != null:
			meds_button.pressed.emit()
		await process_frame
		bubble.call("complete_typewriter")
		_check("[2] question chip reveals the case-specific current-medicines reply",
			str(bubble.call("get_speech_text")).contains("usual vitamins"))
		var symptoms_key := InputEventKey.new()
		symptoms_key.keycode = KEY_3
		symptoms_key.physical_keycode = KEY_3
		symptoms_key.pressed = true
		bubble.call("_unhandled_key_input", symptoms_key)
		await process_frame
		bubble.call("complete_typewriter")
		_check("[3] keyboard shortcut reveals the case-specific symptom reply",
			str(bubble.call("get_speech_text")).contains("throat discomfort"))
		bubble.call("set_speech", "The typewriter should finish immediately when Space is pressed.")
		var space_key := InputEventKey.new()
		space_key.keycode = KEY_SPACE
		space_key.physical_keycode = KEY_SPACE
		space_key.pressed = true
		bubble.call("_unhandled_key_input", space_key)
		var speech_label := bubble.find_child("PatientSpeech", true, false) as Label
		_check("Space completes the patient typewriter text instantly",
			speech_label != null and bool(bubble.call("is_typewriter_complete"))
			and speech_label.visible_characters == speech_label.text.length())
		if hud.has_method("open_formulary_for_drug"):
			hud.call("open_formulary_for_drug", "amoxicillin")
			await process_frame
			var before_blocked_key := str(bubble.call("get_speech_text"))
			var blocked_key := InputEventKey.new()
			blocked_key.keycode = KEY_2
			blocked_key.physical_keycode = KEY_2
			blocked_key.pressed = true
			bubble.call("_unhandled_key_input", blocked_key)
			_check("question shortcuts are ignored while the Formulary is open",
				str(bubble.call("get_speech_text")) == before_blocked_key)
			var formulary := hud.get("_formulary_overlay") as CanvasLayer
			if formulary != null:
				formulary.call("close_formulary")
			await process_frame

	var amoxicillin := _find_bottle(get_nodes_in_group("interactable_medication"),
		"amoxicillin", "500 mg", false)
	station.set("_staged_medication", amoxicillin)
	station.call("_on_dispense_submitted", "RX-7101", CHECKS)
	var first_actor_exiting := Callable(self, "_is_current_patient_exiting").bind(station)
	await _wait_until(first_actor_exiting, 300)
	actor = station.call("get_patient_actor") as Node3D
	_check("verified order plays a closing line and sends the patient toward the exit",
		actor != null and bool(actor.call("is_exiting"))
			and bubble != null and not bool(bubble.call("is_showing")))

	var next_case_arrived := Callable(self, "_is_case_at_counter").bind(station, hud, "RX-7102")
	await _wait_until(next_case_arrived, 600)
	bubble = station.call("get_patient_dialogue_bubble") as Control
	if bubble != null:
		bubble.call("request_question", "allergies")
		await process_frame
		bubble.call("complete_typewriter")
	_check("next patient is spawned after exit and reveals the Penicillin allergy clue",
		bool(station.call("is_patient_at_counter")) and bubble != null
			and str(bubble.call("get_speech_text")).contains("hives")
			and int(station.call("get_case_index")) == 1)

	world.queue_free()
	await process_frame
	_report_and_quit()


func _is_current_patient_exiting(station: Node) -> bool:
	var live_actor := station.call("get_patient_actor") as Node3D
	return live_actor != null and bool(live_actor.call("is_exiting"))


func _is_case_at_counter(station: Node, hud: Node, rx_id: String) -> bool:
	var active_case: Dictionary = hud.get("_active_prescription_data") as Dictionary
	return bool(station.call("is_patient_at_counter")) \
		and str(active_case.get("rx_id", "")) == rx_id


func _find_bottle(bottles: Array[Node], drug_id: String, strength: String,
		expired: bool) -> Node3D:
	for value in bottles:
		if value is Node3D and str(value.get("drug_id")) == drug_id \
				and str(value.get("strength")) == strength \
				and bool(value.get("is_expired")) == expired:
			return value as Node3D
	return null


func _wait_until(condition: Callable, max_frames: int) -> void:
	for _frame in range(max_frames):
		if condition.call():
			return
		await process_frame


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("PHARMACY PATIENT WALK-UP TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
