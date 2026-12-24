extends SceneTree
## End-to-end scorecard, progression, retry and menu-route test.
## Run: godot --headless --path . --script res://tests/shift_summary_integration_test.gd

const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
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
	print("SHIFT SUMMARY INTEGRATION TESTS")
	var packed := load(PLAY_SCENE) as PackedScene
	_check("production pharmacy scene loads for end-of-shift run", packed != null)
	if packed == null:
		_report_and_quit()
		return
	var world := packed.instantiate() as Node
	var station_before_ready := world.get_node_or_null("PrescriptionStation")
	if station_before_ready != null:
		station_before_ready.set("patient_walkup_enabled", false)
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	var station := world.get_node_or_null("PrescriptionStation")
	var bottles := get_nodes_in_group("interactable_medication")
	var amoxicillin := _find_bottle(bottles, "amoxicillin", "500 mg", false)
	var amoxicillin_875 := _find_bottle(bottles, "amoxicillin", "875 mg", false)
	var fresh_metformin := _find_bottle(bottles, "metformin", "500 mg", false)
	var wrong_strength := _find_bottle(bottles, "lisinopril", "20 mg", false)
	var expired_metformin := _find_bottle(bottles, "metformin", "500 mg", true)
	_check("station and clinical-trap inventory are ready", station != null
		and amoxicillin != null and amoxicillin_875 != null
		and fresh_metformin != null and wrong_strength != null and expired_metformin != null)
	if station == null:
		_report_and_quit()
		return

	station.set("_staged_medication", amoxicillin_875)
	station.call("_on_dispense_submitted", "RX-7101", CHECKS)
	_check("missed strength is penalized once without advancing the case",
		int(station.call("get_case_index")) == 0
			and int(station.call("get_xp_earned")) == -50
			and int(station.get("_accuracy_percent")) == 80)
	station.set("_staged_medication", amoxicillin)
	station.call("_on_dispense_submitted", "RX-7101", CHECKS)
	station.call("_on_issue_flagged", "RX-7102")
	station.set("_staged_medication", wrong_strength)
	station.call("_on_issue_flagged", "RX-7103")
	station.set("_staged_medication", expired_metformin)
	station.call("_on_issue_flagged", "RX-7104")
	station.call("_on_issue_flagged", "RX-7105")
	station.set("_staged_medication", amoxicillin_875)
	station.call("_on_issue_flagged", "RX-7106")
	station.set("_staged_medication", fresh_metformin)
	station.call("_on_dispense_submitted", "RX-7107", CHECKS)
	await process_frame

	var summary: Dictionary = station.call("get_shift_summary_data")
	var log: Array = summary.get("case_log", [])
	var summary_overlay := station.call("get_summary_overlay") as CanvasLayer
	_check("resolving all seven patients automatically opens the summary modal",
		summary_overlay != null and bool(summary_overlay.call("is_open")) and paused)
	_check("summary contains real shift counts, catches, timing and XP",
		int(summary.get("completed", 0)) == 7 and int(summary.get("total", 0)) == 7
			and int(summary.get("catches", 0)) == 5 and int(summary.get("total_traps", 0)) == 5
			and int(summary.get("accuracy", 0)) == 80
			and int(summary.get("xp_earned", 0)) == 1250
			and int(summary.get("xp_before", 0)) == 2450
			and int(summary.get("elapsed_seconds", -1)) >= 0)
	var persisted_manager := root.get_node("SaveManager")
	var persisted_overlay := station.call("get_summary_overlay") as CanvasLayer
	var overlay_summary: Dictionary = persisted_overlay.call("get_summary_data")
	var persisted_profile: Dictionary = persisted_manager.call("get_profile")
	var persisted_history: Array = persisted_manager.call("get_shift_history")
	_check("completion is persisted once and the scorecard receives saved before/after progression",
		int(overlay_summary.get("xp_before", -1)) == 2450
			and int(overlay_summary.get("xp_after", -1)) == 700
			and int(overlay_summary.get("xp_per_level_before", -1)) == 3000
			and int(overlay_summary.get("xp_per_level_after", -1)) == 3250
			and int(overlay_summary.get("level_before", -1)) == 14
			and int(overlay_summary.get("level_after", -1)) == 15
			and int(persisted_profile.get("shifts_completed", 0)) == 1
			and persisted_history.size() == 1)
	_check("case audit contains one missed/flagged/verified outcome per patient",
		log.size() == 7 and str(log[0].get("status", "")) == "ERROR"
			and str(log[1].get("status", "")) == "FLAGGED"
			and str(log[2].get("status", "")) == "FLAGGED"
			and str(log[3].get("status", "")) == "FLAGGED"
			and str(log[4].get("status", "")) == "FLAGGED"
			and str(log[5].get("status", "")) == "FLAGGED"
			and str(log[6].get("status", "")) == "VERIFIED")
	_check("audit title names the Warfarin + Ibuprofen case",
		str(log[4].get("title", "")).contains("Warfarin 5 mg + Ibuprofen 400 mg"))
	_check("missed dispense is documented in the final case-by-case audit",
		str(log[0].get("note", "")).contains("Rejected dispense attempt")
			and int(log[0].get("xp_delta", 0)) == 100)
	var overlay := station.call("get_summary_overlay") as CanvasLayer
	_check("corrected-error shift receives B grade with the error in its audit",
		str(overlay.call("get_grade")) == "B"
			and str(summary.get("credits_earned", 0)) == "850")

	var original_instance := current_scene.get_instance_id()
	var next_button := overlay.find_child("StartNextShiftAction", true, false) as Button
	_check("summary exposes all three working action buttons", next_button != null
		and overlay.find_child("RetryShiftAction", true, false) is Button
		and overlay.find_child("MainMenuAction", true, false) is Button)
	if next_button != null:
		next_button.pressed.emit()
	await _wait_for_scene_change(original_instance, PLAY_SCENE)
	await process_frame
	station = current_scene.get_node_or_null("PrescriptionStation") if is_instance_valid(current_scene) else null
	_check("START NEXT SHIFT persists XP and advances to shift 02 / level 15",
		station != null and int(station.call("get_shift_number")) == 2
			and int(station.get("_current_level")) == 15
			and int(station.get("_xp_before")) == 700)

	if station != null:
		station.call("_finish_case_queue")
		await process_frame
		var retry_overlay := station.call("get_summary_overlay") as CanvasLayer
		var retry_button := retry_overlay.find_child("RetryShiftAction", true, false) as Button
		var retry_instance := current_scene.get_instance_id()
		if retry_button != null:
			retry_button.pressed.emit()
		await process_frame
		var retry_confirm := retry_overlay.find_child("ConfirmAction", true, false) as Button
		_check("RETRY SHIFT requests explicit confirmation", retry_confirm != null)
		if retry_confirm != null:
			retry_confirm.pressed.emit()
		await _wait_for_scene_change(retry_instance, PLAY_SCENE)
		await process_frame
		station = current_scene.get_node_or_null("PrescriptionStation") if is_instance_valid(current_scene) else null
		_check("confirmed RETRY SHIFT reloads fresh cases without advancing progression",
			is_instance_valid(current_scene) and current_scene.get_instance_id() != retry_instance
				and station != null and int(station.call("get_shift_number")) == 2
				and int(station.get("_current_level")) == 15
				and int(station.get("_xp_before")) == 700)

	if station != null:
		station.call("_finish_case_queue")
		await process_frame
		var menu_overlay := station.call("get_summary_overlay") as CanvasLayer
		var menu_button := menu_overlay.find_child("MainMenuAction", true, false) as Button
		if menu_button != null:
			menu_button.pressed.emit()
		await process_frame
		var menu_confirm := menu_overlay.find_child("ConfirmAction", true, false) as Button
		_check("RETURN TO MENU opens its explicit confirmation action", menu_confirm != null)
		if menu_confirm != null:
			menu_confirm.pressed.emit()
		var menu_frames := 0
		while _current_scene_path() != MAIN_MENU_SCENE and menu_frames < 240:
			await process_frame
			menu_frames += 1
		_check("MAIN MENU returns to the existing production menu scene",
			_current_scene_path() == MAIN_MENU_SCENE and not paused)

	_report_and_quit()


func _find_bottle(bottles: Array[Node], drug_id: String, strength: String,
		expired: bool) -> Node3D:
	for value in bottles:
		if value is Node3D and str(value.get("drug_id")) == drug_id \
				and str(value.get("strength")) == strength \
				and bool(value.get("is_expired")) == expired:
			return value as Node3D
	return null


func _wait_for_scene_change(previous_instance: int, expected_path: String) -> void:
	var frames := 0
	while frames < 240:
		if is_instance_valid(current_scene) \
				and current_scene.get_instance_id() != previous_instance \
				and current_scene.scene_file_path == expected_path:
			return
		await process_frame
		frames += 1


func _current_scene_path() -> String:
	return current_scene.scene_file_path if is_instance_valid(current_scene) else ""


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("SHIFT SUMMARY INTEGRATION TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
