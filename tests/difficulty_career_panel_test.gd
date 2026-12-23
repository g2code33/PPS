extends SceneTree
## Career selector presentation and reset contract.
## Run: godot --headless --path . --script res://tests/difficulty_career_panel_test.gd

const CareerScript := preload("res://scripts/progression/career_progression.gd")
const PanelScript := preload("res://scripts/ui/difficulty_career_panel.gd")
const MainMenuScene := preload("res://scenes/ui/main_menu.tscn")
const SAVE_PATH := "user://difficulty_career_panel_test.json"

var _checks := 0
var _failures := 0
var _launches: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("DIFFICULTY CAREER PANEL TESTS")
	var absolute := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)
	var career = CareerScript.new(SAVE_PATH)
	career.call("start_or_continue_tier", "student", 0)
	career.call("complete_shift", "dadmum_pharmacy", "student")
	career.call("set_active_difficulty", "intern")
	career.call("start_or_continue_tier", "intern", 0)
	for _i in range(3):
		career.call("complete_shift", "dadmum_pharmacy", "intern")

	root.size = Vector2i(1280, 720)
	var panel := PanelScript.new() as Control
	panel.configure(career)
	panel.launch_requested.connect(_capture_launch)
	root.add_child(panel)
	await process_frame
	panel.call("open_panel", false)
	await process_frame

	var slots := panel.find_child("DifficultySlotList", true, false) as VBoxContainer
	var gates := panel.find_child("PharmacyGateList", true, false) as VBoxContainer
	_check(slots != null and slots.get_child_count() == 6,
		"selector presents all six data-backed difficulty profiles")
	_check(gates != null and gates.get_child_count() == 4,
		"selector presents the four ordered pharmacy gates")
	var modal := panel.find_child("CareerPanelFrame", true, false) as Control
	_check(_visual_rect_fits(modal, Vector2(1280, 720)),
		"standard 1280×720 selector is centered and fully on-screen")

	var selected_tier := panel.find_child("SelectedTierTitle", true, false) as Label
	var shifts_value := (panel.find_child("Telemetry_shifts", true, false)
		.find_child("MetricValue", true, false) as Label)
	var kronum_gate := panel.find_child("PharmacyGate_02", true, false) as Button
	var adom_gate := panel.find_child("PharmacyGate_03", true, false) as Button
	_check(selected_tier != null and selected_tier.text == "INTERN"
		and shifts_value != null and shifts_value.text == "3",
		"selected profile detail reflects its own saved shift progress")
	_check(kronum_gate != null and not kronum_gate.disabled
		and adom_gate != null and adom_gate.disabled,
		"pharmacy gate order and unlock state come from CareerProgression")
	var kronum_name := kronum_gate.find_child("GateName", true, false) as Label \
		if kronum_gate != null else null
	_check(kronum_name != null and kronum_name.text == "KRONUM COMMUNITY PHARMACY",
		"the second gate identifies the registered Kronum facility")

	panel.call("_on_tier_pressed", "consultant")
	await process_frame
	var consultant_title := panel.find_child("SelectedTierTitle", true, false) as Label
	var consultant_shifts := (panel.find_child("Telemetry_shifts", true, false)
		.find_child("MetricValue", true, false) as Label)
	_check(consultant_title != null and consultant_title.text == "CONSULTANT"
		and consultant_shifts != null and consultant_shifts.text == "0"
		and str(career.call("get_active_difficulty")) == "intern",
		"previewing another tier stays isolated and does not change the active profile")

	panel.call("_on_tier_pressed", "intern")
	panel.call("_on_fresh_start_pressed")
	var confirmation := panel.find_child("FreshStartConfirmation", true, false) as Control
	var confirmation_copy := panel.find_child("FreshStartCopy", true, false) as Label
	_check(confirmation != null and confirmation.visible and confirmation_copy != null
		and "INTERN" in confirmation_copy.text and "Other difficulty" in confirmation_copy.text,
		"fresh start requires a selected-tier-only confirmation")
	var confirm_button := panel.find_child("ConfirmFreshStart", true, false) as Button
	if confirm_button != null:
		confirm_button.pressed.emit()
	await process_frame
	var reset_intern: Dictionary = career.call("get_tier_save_state", "intern")
	var preserved_student: Dictionary = career.call("get_tier_save_state", "student")
	_check(reset_intern.shifts_completed == 0 and not reset_intern.has_started,
		"fresh start clears only the selected tier before handing off the launch")
	_check(preserved_student.shifts_completed == 1 and preserved_student.has_started,
		"reset leaves every other difficulty save slot unchanged")
	_check(_launches == [{"tier_id": "intern", "pharmacy_id": "dadmum_pharmacy"}],
		"confirmed reset routes the selected tier and its open pharmacy through the launch signal")

	root.size = Vector2i(800, 600)
	panel.call("configure_viewport", Vector2(800, 600))
	await process_frame
	_check(_visual_rect_fits(modal, Vector2(800, 600)),
		"compact 800×600 selector scales into the viewport without clipping")
	panel.queue_free()
	await process_frame

	var compact_menu := MainMenuScene.instantiate() as Control
	root.add_child(compact_menu)
	await process_frame
	compact_menu.call("_on_tutorial_pressed")
	await process_frame
	var menu_panel := compact_menu.get_node_or_null("DifficultyCareerPanel") as Control
	_check(menu_panel != null and bool(menu_panel.call("is_open")),
		"compact menu exposes the career selector from its tutorial entry point")
	compact_menu.queue_free()
	await process_frame
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)
	_report_and_quit()


func _capture_launch(tier_id: String, pharmacy_id: String) -> void:
	_launches.append({"tier_id": tier_id, "pharmacy_id": pharmacy_id})


func _visual_rect_fits(control: Control, viewport_size: Vector2) -> bool:
	if control == null:
		return false
	var visual_position := control.position + control.pivot_offset * (Vector2.ONE - control.scale)
	var visual_size := control.size * control.scale
	return visual_position.x >= -0.5 and visual_position.y >= -0.5 \
		and visual_position.x + visual_size.x <= viewport_size.x + 0.5 \
		and visual_position.y + visual_size.y <= viewport_size.y + 0.5


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("DIFFICULTY CAREER PANEL TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
