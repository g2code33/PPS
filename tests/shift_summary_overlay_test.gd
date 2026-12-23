extends SceneTree
## Standalone scorecard preview, animation, grade and action-signal regression.
## Run: godot --headless --path . --script res://tests/shift_summary_overlay_test.gd

const SUMMARY_SCENE := "res://scenes/ui/shift_summary_overlay.tscn"
const SummaryScript := preload("res://scripts/ui/shift_summary_overlay.gd")

var _checks := 0
var _failures := 0
var _next_requested := 0
var _retry_requested := 0
var _menu_requested := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("SHIFT SUMMARY OVERLAY TESTS")
	var packed := load(SUMMARY_SCENE) as PackedScene
	_check("standalone scorecard scene loads", packed != null)
	if packed == null:
		_report_and_quit()
		return
	var overlay := packed.instantiate() as CanvasLayer
	root.add_child(overlay)
	current_scene = overlay
	await process_frame
	await process_frame
	_check("F6-style standalone scene opens with realistic sample data",
		bool(overlay.call("is_open"))
			and str((overlay.call("get_summary_data") as Dictionary).get("shift_title", ""))
				== "SHIFT 01 COMPLETE • ACUTE CARE")
	_check("sample audit log contains the five example patient outcomes",
		(overlay.find_child("ClinicalAuditRows", true, false) as VBoxContainer).get_child_count() == 5)
	_check("grade thresholds map accuracy to S, A, B, C and D",
		SummaryScript.grade_for_accuracy(95.0) == "S"
			and SummaryScript.grade_for_accuracy(96.0, 1) == "A"
			and SummaryScript.grade_for_accuracy(85.0) == "B"
			and SummaryScript.grade_for_accuracy(75.0) == "C"
			and SummaryScript.grade_for_accuracy(69.9) == "D")
	_check("grade badge reflects the sample audit's corrected error",
		str(overlay.call("get_grade")) == "A")

	var sample_log := overlay.find_child("ClinicalAuditRows", true, false) as VBoxContainer
	var status_values := PackedStringArray()
	for row in sample_log.get_children():
		var status_label := row.find_child("StatusLabel", true, false) as Label
		if status_label != null:
			status_values.append(status_label.text)
	_check("case audit renders VERIFIED, FLAGGED and ERROR status pills",
		"[VERIFIED]" in status_values and "[FLAGGED]" in status_values
			and "[ERROR]" in status_values)

	await create_timer(1.45).timeout
	var xp_bar := overlay.find_child("XPProgressBar", true, false) as ProgressBar
	var earned_label := overlay.find_child("EarnedXPLabel", true, false) as Label
	var level_label := overlay.find_child("CurrentLevel", true, false) as Label
	var level_pill := overlay.find_child("LevelUpPill", true, false) as PanelContainer
	_check("XP tween counts up and animates through the level threshold",
		xp_bar != null and is_equal_approx(xp_bar.value, 100.0)
			and earned_label != null and earned_label.text == "+650 XP EARNED"
			and level_label != null and level_label.text == "LVL 15"
			and level_pill != null and level_pill.visible)

	overlay.call("show_summary", {
		"shift_title": "SHIFT 02 COMPLETE • ACUTE CARE",
		"accuracy": 100.0,
		"completed": 7,
		"total": 7,
		"catches": 5,
		"total_traps": 5,
		"elapsed_seconds": 222,
		"xp_before": 2450,
		"xp_after": 2700,
		"xp_earned": 10000,
		"xp_per_level_before": 3000,
		"xp_per_level_after": 3750,
		"xp_thresholds": [3000, 3250, 3500],
		"level_before": 14,
		"level_after": 17,
		"current_level": 14,
		"credits_earned": 850,
		"case_log": [],
	})
	await create_timer(1.45).timeout
	_check("saved XP animation crosses scaled thresholds and lands on persisted xp_after",
		xp_bar != null and is_equal_approx(xp_bar.max_value, 3750.0)
			and is_equal_approx(xp_bar.value, 2700.0)
			and level_label != null and level_label.text == "LVL 17"
			and earned_label != null and earned_label.text == "+10000 XP EARNED")

	overlay.connect("next_shift_requested", Callable(self, "_on_next_requested"))
	overlay.connect("retry_shift_requested", Callable(self, "_on_retry_requested"))
	overlay.connect("main_menu_requested", Callable(self, "_on_menu_requested"))
	var next_button := overlay.find_child("StartNextShiftAction", true, false) as Button
	var retry_button := overlay.find_child("RetryShiftAction", true, false) as Button
	var menu_button := overlay.find_child("MainMenuAction", true, false) as Button
	_check("START NEXT SHIFT is the default focused action",
		next_button != null and next_button.has_focus())
	if next_button != null:
		next_button.pressed.emit()
	_check("next-shift action emits and restores gameplay pause ownership",
		_next_requested == 1 and not paused and not bool(overlay.call("is_open")))
	overlay.call("show_summary", overlay.call("get_summary_data"))
	if retry_button != null:
		retry_button.pressed.emit()
	await process_frame
	var retry_confirm := overlay.find_child("ConfirmAction", true, false) as Button
	if retry_confirm != null:
		retry_confirm.pressed.emit()
	await create_timer(0.2).timeout
	_check("confirmed retry emits and closes the scorecard cleanly",
		_retry_requested == 1 and not paused and not bool(overlay.call("is_open")))
	overlay.call("show_summary", {
		"shift_title": "SHIFT 03 COMPLETE • ACUTE CARE",
		"accuracy": 100.0,
		"completed": 7,
		"total": 7,
		"catches": 5,
		"total_traps": 5,
		"elapsed_seconds": 222,
		"xp_before": 2450,
		"xp_earned": 650,
		"xp_per_level": 3000,
		"current_level": 14,
		"credits_earned": 850,
		"case_log": [],
	})
	if menu_button != null:
		menu_button.pressed.emit()
	await process_frame
	var menu_confirm := overlay.find_child("ConfirmAction", true, false) as Button
	if menu_confirm != null:
		menu_confirm.pressed.emit()
	await create_timer(0.2).timeout
	_check("confirmed main-menu action emits and restores gameplay pause ownership",
		_menu_requested == 1 and not paused and not bool(overlay.call("is_open")))

	overlay.queue_free()
	await process_frame
	_report_and_quit()


func _on_next_requested() -> void:
	_next_requested += 1


func _on_retry_requested() -> void:
	_retry_requested += 1


func _on_menu_requested() -> void:
	_menu_requested += 1


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("SHIFT SUMMARY OVERLAY TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
