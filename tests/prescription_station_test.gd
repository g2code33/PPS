extends SceneTree
## Runtime smoke/regression checks for the 3D prescription station.
## Run: godot --headless --path . --script res://tests/prescription_station_test.gd

const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const CHECKS := {
	"patient_allergy_check": true,
	"drug_strength_match": true,
	"dosage_interaction_safe": true,
}

var _checks := 0
var _failures := 0
var _world: Node
var _station: Node
var _hud: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("PRESCRIPTION STATION TESTS")
	var packed := load(PLAY_SCENE) as PackedScene
	_check("production pharmacy scene loads", packed != null)
	if packed == null:
		_report_and_quit()
		return
	_world = packed.instantiate()
	var station_before_ready := _world.get_node_or_null("PrescriptionStation")
	if station_before_ready != null:
		station_before_ready.set("patient_walkup_enabled", false)
	root.add_child(_world)
	current_scene = _world
	await process_frame
	await process_frame
	await process_frame
	_station = _world.get_node_or_null("PrescriptionStation")
	_hud = _world.get_node_or_null("Hud")
	_check("main 3D scene wires PrescriptionStationController", _station != null)
	_check("station connects to production ShiftHUD", _hud != null and _station != null
		and _hud.is_connected("dispense_submitted", Callable(_station, "_on_dispense_submitted"))
		and _hud.is_connected("issue_flagged", Callable(_station, "_on_issue_flagged")))
	if _station == null or _hud == null:
		_report_and_quit()
		return

	var saved_profile: Dictionary = _hud.call("get_profile_data")
	_check("production ShiftHUD receives the persistent career profile",
		int(saved_profile.get("shift_day", 0)) >= 1
			and int(saved_profile.get("level", 0)) >= 1)
	var bottles := get_nodes_in_group("interactable_medication")
	_check("fallback shelf spawns clickable medication bottles", bottles.size() >= 8)
	_check("demo queue has at least five varied prescription cases",
		int(_station.call("get_case_count")) >= 5)
	var rx_label := _hud.get_node(
		"Root/PrescriptionCard/CardLayout/RxHeader/RxNumber") as Label
	_check("first case loads into the active ShiftHUD clipboard",
		str(_station.call("get_active_case").get("rx_id", "")) == "RX-7101"
			and str(_hud.get("_active_prescription_data").get("rx_id", "")) == "RX-7101"
			and rx_label.text == "RX-7101")
	var input_router := _world.get_node("Player/Body/InputRouter")
	var input_state_before_review := {
		"move": bool(input_router.get("move_enabled")),
		"look": bool(input_router.get("look_enabled")),
		"actions": bool(input_router.get("gameplay_actions_enabled")),
	}
	_hud.call("set_prescription_open", true, false)
	await process_frame
	_check("prescription review locks the player without pausing the live shift",
		bool(_hud.call("is_prescription_review_open")) and not paused
			and not bool(input_router.get("move_enabled"))
			and not bool(input_router.get("look_enabled"))
			and not bool(input_router.get("gameplay_actions_enabled")))
	_hud.call("set_prescription_open", false, false)
	await process_frame
	_check("closing review restores all pre-modal player input flags",
		not bool(_hud.call("is_prescription_review_open")) and not paused
			and bool(input_router.get("move_enabled")) == input_state_before_review["move"]
			and bool(input_router.get("look_enabled")) == input_state_before_review["look"]
			and bool(input_router.get("gameplay_actions_enabled")) == input_state_before_review["actions"])
	var inspect_bound := false
	if InputMap.has_action("inspect_item"):
		for event in InputMap.action_get_events("inspect_item"):
			if event is InputEventKey and ((event as InputEventKey).keycode == KEY_R
					or (event as InputEventKey).physical_keycode == KEY_R):
				inspect_bound = true
		_check("R auto-registers inspect_item without removing camera_reset", inspect_bound
			and InputMap.has_action("camera_reset"))

	var amoxicillin := _find_bottle(bottles, "amoxicillin", "500 mg", false)
	var amoxicillin_875 := _find_bottle(bottles, "amoxicillin", "875 mg", false)
	var lisinopril_10 := _find_bottle(bottles, "lisinopril", "10 mg", false)
	var wrong_strength := _find_bottle(bottles, "lisinopril", "20 mg", false)
	var fresh_metformin := _find_bottle(bottles, "metformin", "500 mg", false)
	var expired_metformin := _find_bottle(bottles, "metformin", "500 mg", true)
	_check("fallback shelf includes strength alternatives and an expired lot",
		amoxicillin != null and amoxicillin_875 != null
			and lisinopril_10 != null and wrong_strength != null
			and fresh_metformin != null and expired_metformin != null)

	# Aim the active camera directly at the placeholder shelf, then verify the
	# same reticle ray reaches the tray and the 3D-to-HUD staging state changes.
	var camera := _station.get("_camera") as Camera3D
	if camera != null and amoxicillin != null:
		var center := camera.get_viewport().get_visible_rect().size * 0.5
		camera.look_at(amoxicillin.global_position + Vector3.UP * 0.19, Vector3.UP)
		var bottle_hit: Dictionary = _station.call("_raycast", center)
		_check("center-reticle ray resolves a tagged medicine bottle",
			bottle_hit.get("medication") == amoxicillin)
		_station.call("_set_hover", bottle_hit.get("medication"), bottle_hit.get("zone"))
		var context_label := _hud.get("_context_label") as Label
		_check("bottle hover feeds the pickup prompt into ShiftHUD",
			context_label != null and "Pick Up" in context_label.text)
		_station.call("_handle_world_target", bottle_hit)
		_check("left-click pickup state carries the selected bottle",
			_station.get("_held_medication") == amoxicillin)
		var tray_target := _station.get("_tray_target") as Marker3D
		if tray_target != null:
			camera.look_at(tray_target.global_position, Vector3.UP)
			var tray_hit: Dictionary = _station.call("_raycast", center)
			_check("camera ray resolves the named dispensing tray",
				str((tray_hit.get("zone") as Node3D).name) == "DispensingTray"
					if tray_hit.get("zone") is Node3D else false)
			_station.call("_handle_world_target", tray_hit)
			for _frame in range(30):
				await process_frame
			_check("tray placement completes with a staged bottle",
				_station.get("_staged_medication") == amoxicillin)
			_station.call("_start_case", 0)
			var bottle_home_parent := amoxicillin.get_parent()
			_station.call("_pick_up_medication", amoxicillin)
			_station.call("_stage_held_medication")
			await process_frame
			_station.call("_start_case", 0)
			await process_frame
			_check("case reset cancels in-flight tray motion and restores the bottle",
				_station.get("_moving_medication") == null
					and _station.get("_staged_medication") == null
					and amoxicillin.get_parent() == bottle_home_parent)

	# Verify R opens the label overlay, then F follows the bottle-to-Formulary route.
	if amoxicillin != null:
		_station.call("_set_hover", amoxicillin, null)
		var r_event := InputEventKey.new()
		r_event.keycode = KEY_R
		r_event.physical_keycode = KEY_R
		r_event.pressed = true
		_station.call("_input", r_event)
		var inspector := _station.get("_label_overlay") as CanvasLayer
		var generic_label := inspector.find_child("GenericName", true, false) as Label if inspector != null else null
		var brand_label := inspector.find_child("BrandName", true, false) as Label if inspector != null else null
		var class_label := inspector.find_child("DrugClass", true, false) as Label if inspector != null else null
		_check("R label inspector shows Formulary-backed generic, brand and drug class",
			inspector != null and inspector.call("is_open") and generic_label != null
				and generic_label.text == "Amoxicillin" and brand_label != null
				and not brand_label.text.ends_with("Not listed") and class_label != null
				and not class_label.text.ends_with("Not listed in training formulary") and paused)
		if inspector != null:
			var f_event := InputEventKey.new()
			f_event.keycode = KEY_F
			f_event.physical_keycode = KEY_F
			f_event.pressed = true
			inspector.call("_input", f_event)
		await process_frame
		var formulary := _hud.get_node_or_null("FormularyOverlay")
		_check("[F] from a bottle opens the focused Formulary and seeds the checker",
			formulary != null and bool(formulary.call("is_open")) and paused
				and str(formulary.get("_selected_drug_id")) == "amoxicillin"
				and "amoxicillin" in formulary.get("_regimen_ids"))
		if formulary != null:
			formulary.call("close_formulary")
		await process_frame
		_check("closing bottle/Drug Formulary modals restores gameplay pause state", not paused)

	if expired_metformin != null:
		_station.call("_open_label_inspector", expired_metformin)
		var expired_inspector := _station.get("_label_overlay") as CanvasLayer
		var expiry_label := expired_inspector.find_child("ExpiryValue", true, false) as Label if expired_inspector != null else null
		var expired_badge := expired_inspector.find_child("ExpiredNotice", true, false) as Label if expired_inspector != null else null
		_check("expired bottle label uses explicit red expired-state styling",
			expired_inspector != null and expiry_label != null
				and "EXPIRED" in expiry_label.text and expired_badge != null
				and expired_badge.visible)
		if expired_inspector != null:
			var close_event := InputEventKey.new()
			close_event.keycode = KEY_R
			close_event.physical_keycode = KEY_R
			close_event.pressed = true
			expired_inspector.call("_input", close_event)
		await process_frame
		_check("R closes the label and restores gameplay pause state",
			expired_inspector != null and not bool(expired_inspector.call("is_open")) and not paused)

	# A missed safety check must not advance the prescription; a true allergy flag
	# earns the documented catch reward and advances the case queue.
	_station.call("_start_case", 1)
	var prior_index := int(_station.call("get_case_index"))
	_station.call("_on_dispense_submitted", "RX-7102", {})
	_check("dispense handler independently enforces the three checkboxes",
		int(_station.call("get_case_index")) == prior_index)
	var toast_title := _hud.get("_toast_title") as Label
	var toast_detail := _hud.get("_toast_detail") as Label
	_check("incomplete checklist displays actionable ShiftHUD feedback",
		toast_title != null and toast_title.text == "CHECKLIST INCOMPLETE"
			and toast_detail != null and "three verification checks" in toast_detail.text)
	_station.call("_on_issue_flagged", "RX-7102")
	_check("Penicillin allergy trap rewards +200 XP and advances",
		int(_station.call("get_xp_earned")) == 200
			and int(_station.call("get_completed_orders")) == 1
			and int(_station.call("get_case_index")) == 2)
	_station.call("_on_issue_flagged", "RX-7103")
	_check("false-positive flag is penalized once but leaves the safe case for correction",
		int(_station.call("get_case_index")) == 2
			and int(_station.call("get_xp_earned")) == 150
			and int(_station.get("_accuracy_percent")) == 80)

	# Exercise the matching, strength, expiry, interaction and invalid-dose paths.
	_station.call("_start_case", 0)
	_station.set("_staged_medication", lisinopril_10)
	var wrong_drug_reason := str(_station.call("_validate_staged_medication",
		_station.call("get_active_case")))
	_check("wrong drug selection is rejected before strength or expiry checks",
		wrong_drug_reason.begins_with("Selected bottle does not match the order"))
	_station.set("_staged_medication", amoxicillin)
	var safe_result := str(_station.call("_validate_staged_medication",
		_station.call("get_active_case")))
	_check("correct unexpired Amoxicillin 500 mg validates", safe_result.is_empty())
	_station.call("_on_dispense_submitted", "RX-7101", CHECKS)
	_check("accurate dispense awards +150 XP and advances the case",
		int(_station.call("get_xp_earned")) == 300
			and int(_station.call("get_completed_orders")) == 2
			and int(_station.call("get_case_index")) == 1)

	_station.call("_start_case", 2)
	_station.set("_staged_medication", wrong_strength)
	var mismatch := str(_station.call("_validate_staged_medication",
		_station.call("get_active_case")))
	_check("wrong-strength selection is rejected with a specific reason",
		mismatch.begins_with("Wrong strength selected:"))
	_station.call("_on_dispense_submitted", "RX-7103", CHECKS)
	_check("unsafe strength blocks sign-off and preserves this case for retry",
		int(_station.call("get_case_index")) == 2
			and _station.call("get_staged_medication") == wrong_strength
			and int(_station.get("_accuracy_percent")) == 80)
	_check("unsafe-strength rejection produces a corrective toast",
		toast_title != null and toast_title.text == "DISPENSE ON HOLD"
			and toast_detail != null and "Wrong strength selected" in toast_detail.text)
	_station.call("_pick_up_medication", lisinopril_10)
	_station.call("_stage_held_medication")
	for _frame in range(30):
		await process_frame
	_station.call("_on_dispense_submitted", "RX-7103", CHECKS)
	_check("correct strength can be staged and dispensed on retry",
		int(_station.call("get_case_index")) == 3
			and int(_station.call("get_completed_orders")) == 3)

	# Re-run the order with the wrong stock to verify that the flag path also
	# recognizes the wrong-strength selection as a caught clinical hazard.
	_station.call("_start_case", 2)
	_station.set("_staged_medication", wrong_strength)
	_check("wrong-strength stock can be correctly flagged",
		bool(_station.call("_case_has_clinical_trap", _station.call("get_active_case"))))
	_station.call("_on_issue_flagged", "RX-7103")
	_check("wrong-strength flag earns the clinical catch reward",
		int(_station.call("get_xp_earned")) == 650
			and int(_station.call("get_case_index")) == 3)

	_station.call("_start_case", 3)
	_station.set("_staged_medication", fresh_metformin)
	var fresh_stock_result := str(_station.call("_validate_staged_medication",
		_station.call("get_active_case")))
	_check("current metformin stock validates while expired stock does not",
		fresh_stock_result.is_empty()
			and not bool(_station.call("_case_has_clinical_trap", _station.call("get_active_case"))))
	_station.call("_on_issue_flagged", "RX-7104")
	_check("flagging a current lot does not falsely complete the expired-stock trap",
		int(_station.call("get_case_index")) == 3
			and int(_station.call("get_xp_earned")) == 600)

	_station.call("_start_case", 3)
	_station.set("_staged_medication", expired_metformin)
	var expired_reason := str(_station.call("_validate_staged_medication",
		_station.call("get_active_case")))
	_check("expired lot is rejected with its batch number",
		expired_reason == "Selected bottle is expired (LOT-2023E)!")
	_check("expired stock is recognized as a flaggable issue",
		bool(_station.call("_case_has_clinical_trap", _station.call("get_active_case"))))
	_station.call("_on_issue_flagged", "RX-7104")
	_check("expired-stock flag advances only after the correct lot is identified",
		int(_station.call("get_xp_earned")) == 800
			and int(_station.call("get_case_index")) == 4)

	_station.call("_start_case", 4)
	var interaction_case: Dictionary = _station.call("get_active_case")
	var interaction := str(_station.call("_major_interaction_problem", interaction_case))
	_check("Warfarin + Ibuprofen is surfaced as a major interaction",
		interaction.contains("Warfarin") and interaction.contains("Ibuprofen"))
	_station.call("_on_issue_flagged", "RX-7105")
	_check("major-interaction flag earns a clinical catch",
		int(_station.call("get_xp_earned")) == 1000
			and int(_station.call("get_case_index")) == 5)

	_station.call("_start_case", 5)
	var dose_case: Dictionary = _station.call("get_active_case")
	_station.set("_staged_medication", amoxicillin_875)
	var dose_reason := str(_station.call("_validate_staged_medication", dose_case))
	_check("invalid-dose case identifies and rejects the unsafe sig",
		bool(_station.call("_case_has_clinical_trap", dose_case))
			and dose_reason.begins_with("Invalid prescription dose:"))
	_station.call("_on_dispense_submitted", "RX-7106", CHECKS)
	_check("unsafe dose cannot be dispensed and remains available to flag",
		int(_station.call("get_case_index")) == 5)
	_station.call("_on_issue_flagged", "RX-7106")
	_check("invalid-dose flag advances and updates shift performance",
		int(_station.call("get_xp_earned")) == 1150
			and int(_station.call("get_case_index")) == 6
			and int(_station.get("_accuracy_percent")) == 40
			and _station.call("get_staged_medication") == null)
	_check("ShiftHUD receives XP, accuracy and completion counts",
		int(_hud.get("_xp_earned")) == 1150
			and int(_hud.get("_accuracy_percent")) == 40
			and int(_hud.get("_completed_orders")) == 7
			and int(_hud.get("_total_orders")) == 7)

	_world.queue_free()
	await process_frame
	_report_and_quit()


func _find_bottle(bottles: Array[Node], drug_id: String, strength: String,
		expired: bool) -> Node3D:
	for value in bottles:
		if not value is Node3D:
			continue
		var bottle := value as Node3D
		if str(bottle.get("drug_id")) == drug_id \
				and str(bottle.get("strength")) == strength \
				and bool(bottle.get("is_expired")) == expired:
			return bottle
	return null


func _check(name: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", name)
	else:
		_failures += 1
		push_error("FAIL " + name)


func _report_and_quit() -> void:
	print("PRESCRIPTION STATION TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
