extends SceneTree
## Reusable rendered-screen and deterministic-input smoke test.
##
## Headless mode runs the input checks but deliberately skips PNG capture:
## Godot's dummy renderer has no framebuffer. Use a display or Xvfb/Mesa and
## pass -- --require-visual to make a missing renderer a failing result.
##
## Run headless (input only):
##   godot --headless --path . --script res://tests/visual_input_test.gd
## Run with rendering and require screenshots:
##   godot --path . --script res://tests/visual_input_test.gd -- --require-visual
## Optional output directory:
##   godot --path . --script res://tests/visual_input_test.gd -- \
##     --output=build/visual --require-visual

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const DEFAULT_OUTPUT := "res://build/visual"

var _output_dir := DEFAULT_OUTPUT
var _require_visual := false
var _visual_skipped := false
var _checks := 0
var _failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--require-visual":
			_require_visual = true
		elif arg.begins_with("--output="):
			_output_dir = arg.trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	print("VISUAL/INPUT HARNESS — output=%s, require_visual=%s"
		% [_output_dir, _require_visual])
	await _run_main_menu()
	await _run_gameplay()
	await _drain_audio()
	if _require_visual and _visual_skipped:
		_fail("requested visual capture", "a renderer is required; headless mode cannot capture")
	var visual := "not run (headless)" if _visual_skipped else "captured"
	print("VISUAL/INPUT HARNESS — %d checks, %d failed; visual %s"
		% [_checks, _failures, visual])
	quit(1 if _failures > 0 else 0)


func _run_main_menu() -> void:
	var packed := load(MAIN_MENU) as PackedScene
	if packed == null:
		_fail("main menu scene loads", MAIN_MENU)
		return
	var menu := packed.instantiate()
	if menu == null:
		_fail("main menu scene instantiates", MAIN_MENU)
		return
	root.add_child(menu)
	current_scene = menu
	await _settle(4)
	await _capture("01_main_menu")

	var focus := menu.get_viewport().gui_get_focus_owner()
	_check(focus != null and focus.name == "Play",
		"main menu initially focuses Play")
	await _press_key(KEY_DOWN)
	await _settle(2)
	focus = menu.get_viewport().gui_get_focus_owner()
	_check(focus != null and focus.name == "Tutorial",
		"Down arrow moves main-menu focus to Tutorial")
	await _capture("02_main_menu_focus")
	await _dispose(menu)


func _run_gameplay() -> void:
	var packed := load(PLAY_SCENE) as PackedScene
	if packed == null:
		_fail("play scene loads", PLAY_SCENE)
		return
	var world := packed.instantiate()
	if world == null:
		_fail("play scene instantiates", PLAY_SCENE)
		return
	root.add_child(world)
	current_scene = world
	await _settle(6)
	await _capture("03_gameplay")

	var console := world.get_node_or_null("PatientConsole") as CanvasLayer
	_check(console != null, "play scene exposes the patient console")
	if console == null:
		await _dispose(world)
		return

	var station := world.get_node_or_null("PrescriptionStation")
	var station_owns_patient_flow := station != null \
		and station.has_method("is_patient_walkup_enabled") \
		and bool(station.call("is_patient_walkup_enabled"))
	await _press_key(KEY_P)
	await _settle(2)
	if station_owns_patient_flow:
		_check(not console.visible,
			"P keeps the legacy patient console closed while the prescription station owns patient flow")
	else:
		_check(console.visible, "P opens the patient console through input dispatch")
	await _capture("04_patient_console")

	await _press_key(KEY_P)
	await _settle(2)
	if station_owns_patient_flow:
		_check(not console.visible,
			"P remains routed away from the legacy console while station walk-up is enabled")
	else:
		_check(not console.visible, "P closes the patient console through input dispatch")

	var pause := world.get_node_or_null("PauseMenu")
	_check(pause != null and pause.has_method("is_open"),
		"play scene exposes the pause menu")
	if pause != null:
		await _press_key(KEY_ESCAPE)
		await _settle(2)
		_check(bool(pause.call("is_open")), "Escape opens the pause menu")
		await _capture("05_pause_menu")
		await _press_key(KEY_ESCAPE)
		await _settle(2)
		_check(not bool(pause.call("is_open")), "Escape closes the pause menu")
	await _dispose(world)


func _press_key(keycode: int) -> void:
	var pressed := InputEventKey.new()
	pressed.keycode = keycode
	pressed.physical_keycode = keycode
	pressed.pressed = true
	Input.parse_input_event(pressed)
	await process_frame
	var released := InputEventKey.new()
	released.keycode = keycode
	released.physical_keycode = keycode
	released.pressed = false
	Input.parse_input_event(released)
	await process_frame


func _settle(frames: int) -> void:
	for _frame in range(frames):
		await process_frame


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		_visual_skipped = true
		print("VISUAL CAPTURE SKIPPED (%s): headless dummy renderer has no framebuffer" % label)
		return
	await RenderingServer.frame_post_draw
	var texture := root.get_texture()
	if texture == null:
		_fail("screenshot %s" % label, "root viewport has no texture")
		return
	var image := texture.get_image()
	if image == null or image.is_empty():
		_fail("screenshot %s" % label, "renderer returned an empty image")
		return
	DirAccess.make_dir_recursive_absolute(_absolute(_output_dir))
	var path := _output_dir.path_join(label + ".png")
	var error := image.save_png(_absolute(path))
	_check(error == OK, "screenshot %s is saved" % label)
	if error == OK:
		print("VISUAL CAPTURE %s -> %s" % [label, _absolute(path)])
	else:
		_fail("screenshot %s" % label, "save_png error %d" % error)


func _dispose(scene: Node) -> void:
	if is_instance_valid(scene):
		scene.queue_free()
	current_scene = null
	await _settle(2)


func _drain_audio() -> void:
	# SceneTree.quit() finalizes immediately. Stop the autoload explicitly and
	# give the audio server a few frames to release one-shot UI playback before
	# teardown, otherwise the dummy audio driver reports live streams as leaks.
	var music := root.get_node_or_null("Music")
	if music != null and music.has_method("_stop"):
		music.call("_stop")
	await create_timer(1.5).timeout
	await _settle(2)


func _absolute(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("TEST %s PASS" % description)
	else:
		_failures += 1
		printerr("TEST %s FAIL" % description)


func _fail(description: String, detail: String) -> void:
	_failures += 1
	printerr("TEST %s FAIL — %s" % [description, detail])
