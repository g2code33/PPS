extends SceneTree
## Exercise the actual root-level START SHIFT action and branded scene transition.
## Run: godot --headless --path . --script res://tests/start_shift_route_test.gd

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("START SHIFT ROUTE TESTS")
	var menu_packed := load(MENU_SCENE) as PackedScene
	_check("main menu scene loads", menu_packed != null)
	if menu_packed == null:
		_report_and_quit()
		return
	var menu := menu_packed.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame
	var shift_button := menu.get_node_or_null("ShiftSceneButton") as Button
	var menu_column := menu.get_node_or_null("MenuColumn") as VBoxContainer
	_check("START SHIFT is a separate root-level action", shift_button != null
		and menu_column != null and shift_button.get_parent() == menu
		and not menu_column.get_children().has(shift_button))
	if shift_button == null:
		_report_and_quit()
		return
	shift_button.pressed.emit()
	var waited_frames := 0
	while _current_scene_path() != PLAY_SCENE and waited_frames < 240:
		await process_frame
		waited_frames += 1
	_check("START SHIFT transitions to the production pharmacy scene",
		_current_scene_path() == PLAY_SCENE)
	if _current_scene_path() == PLAY_SCENE:
		var transition_frames := 0
		while root.get_node_or_null("PPS Scene Transition") != null and transition_frames < 60:
			await process_frame
			transition_frames += 1
		var station := current_scene.get_node_or_null("PrescriptionStation")
		_check("transitioned pharmacy scene has a live, callable station controller",
			station != null and station.has_method("get_case_count")
				and int(station.call("get_case_count")) >= 5)
	_report_and_quit()


func _current_scene_path() -> String:
	if not is_instance_valid(current_scene):
		return ""
	return current_scene.scene_file_path


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("START SHIFT ROUTE TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
