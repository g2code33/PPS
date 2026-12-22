extends SceneTree
## Cinematics smoke tests. Run with:
##   godot --headless --path . --script res://tests/cinematics_test.gd
##
## Proves the CutsceneManager contract deterministically: clean init, input
## lock with snapshot-accurate restore (including a pre-parked look flag),
## beat advancement, started/finished signals, mid-sequence skip via both
## the API and the cutscene_skip action, natural finish, and refusal of
## invalid/duplicate plays. Beat durations here are fractions of a second;
## the shipped sequences under data/cinematics/ are loaded and shape-checked
## but not played to completion in real time.

const CutsceneBeatScript := preload("res://scripts/cinematics/cutscene_beat.gd")
const CutsceneSequenceScript := preload("res://scripts/cinematics/cutscene_sequence.gd")
const CameraRigScript := preload("res://scripts/player/camera_rig.gd")
const InputRouterScript := preload("res://scripts/player/input_router.gd")

var _checks: int = 0
var _failures: int = 0
var _events: Array[String] = []
var _beats_seen: Array[int] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var manager: Node = _manager()
	_check(manager != null, "CutsceneManager initializes (autoload or standalone)")
	if manager == null:
		_report()
		return
	manager.connect("cutscene_started", func(id: String) -> void:
		_events.append("started:" + id))
	manager.connect("cutscene_finished", func(id: String, skipped: bool) -> void:
		_events.append("finished:%s:%s" % [id, skipped]))
	manager.connect("beat_started", func(index: int, _beat: Resource) -> void:
		_beats_seen.append(index))

	test_project_registration()
	test_shipped_sequences()
	test_overlay_scene()
	var fixture := _build_fixture()
	await test_play_locks_then_skip_restores(manager, fixture)
	await test_natural_finish(manager, fixture)
	await test_skip_via_action(manager, fixture)
	test_invalid_plays(manager)
	test_idle_skip_is_noop(manager)

	fixture["root"].free()
	_report()


func _report() -> void:
	print("CINEMATICS TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("TEST %s PASS" % description)
	else:
		_failures += 1
		push_error("TEST %s FAIL" % description)


func _manager() -> Node:
	var found := root.get_node_or_null("CutsceneManager")
	if found != null:
		return found
	# Script-mode fallback so the logic is still exercised in an editor
	# session that predates the autoload; registration itself is checked
	# separately against project.godot.
	var standalone: Node = load("res://scripts/autoload/cutscene_manager.gd").new()
	standalone.name = "CutsceneManager"
	root.add_child(standalone)
	return standalone


# --- registration, data, overlay -------------------------------------------------

func test_project_registration() -> void:
	var project := FileAccess.get_file_as_string("res://project.godot")
	_check('CutsceneManager="*res://scripts/autoload/cutscene_manager.gd"' in project,
		"CutsceneManager is registered as an autoload")
	_check("cutscene_skip={" in project, "cutscene_skip action is bound (Space/Esc)")
	_check(ResourceLoader.exists("res://scripts/cinematics/cutscene_beat.gd")
		and ResourceLoader.exists("res://scripts/cinematics/cutscene_sequence.gd"),
		"CutsceneBeat/CutsceneSequence scripts exist")


func test_shipped_sequences() -> void:
	var intro = load("res://data/cinematics/shift_intro.tres")
	_check(intro != null and intro.validation_error() == "", "shift_intro.tres is valid")
	if intro != null:
		_check(intro.sequence_id == "shift_intro", "shift_intro sequence_id")
		var intro_total: float = intro.total_duration()
		_check(intro_total >= 4.0 and intro_total <= 6.0,
			"shift_intro beats total 4-6s (%.2fs)" % intro_total)
	var promo = load("res://data/cinematics/milestone_promotion.tres")
	_check(promo != null and promo.validation_error() == "", "milestone_promotion.tres is valid")
	if promo != null:
		_check(promo.sequence_id == "milestone_promotion", "milestone_promotion sequence_id")
		var promo_total: float = promo.total_duration()
		_check(promo_total >= 3.0 and promo_total <= 4.0,
			"milestone_promotion beats total 3-4s (%.2fs)" % promo_total)
	var closing = load("res://data/cinematics/shift_end_summary.tres")
	_check(closing != null and closing.validation_error() == "", "shift_end_summary.tres is valid")
	if closing != null:
		_check(closing.sequence_id == "shift_end_summary", "shift_end_summary sequence_id")
		var closing_total: float = closing.total_duration()
		_check(closing_total > 0.0 and closing_total <= 5.0,
			"shift_end_summary is a brief pan (%.2fs)" % closing_total)


func test_overlay_scene() -> void:
	var packed := load("res://scenes/ui/cinematic_overlay.tscn") as PackedScene
	_check(packed != null, "cinematic_overlay.tscn loads")
	if packed == null:
		return
	var overlay := packed.instantiate() as CanvasLayer
	_check(overlay.layer == 9, "overlay sits at layer 9 (below pause/results)")
	var top_bar := overlay.get_node_or_null("Root/TopBar") as Control
	var bottom_bar := overlay.get_node_or_null("Root/BottomBar") as Control
	var skip_label := overlay.get_node_or_null("Root/SkipLabel") as Label
	_check(top_bar != null and bottom_bar != null, "overlay has letterbox bars")
	_check(top_bar != null and top_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and bottom_bar != null
		and bottom_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"letterbox bars pass mouse input")
	_check(skip_label != null and "[Space / Esc]" in skip_label.text,
		"overlay shows the Space/Esc skip hint")
	root.add_child(overlay)
	overlay.call("begin", true)
	overlay.call("set_subtitle", "Ama Serwaa", "Good afternoon. Please, I have this prescription.")
	var panel := overlay.get_node("Root/SubtitlePanel") as Control
	var speaker := overlay.get_node("Root/SubtitlePanel/Column/SpeakerLabel") as Label
	_check(panel.visible and speaker.text == "AMA SERWAA",
		"subtitle panel shows the speaker label")
	overlay.call("set_subtitle", "", "")
	_check(not panel.visible, "empty subtitle hides the panel, bars stay up")
	overlay.call("end")
	overlay.free()


# --- fixture -----------------------------------------------------------------------

## Minimal but real player stand-in: the actual CameraRig and InputRouter
## scripts on stub nodes, so lock/restore is proven against the production
## interfaces rather than lookalike doubles. `look_enabled` starts false on
## purpose: restore must reproduce the snapshot, not hard-code "enabled".
func _build_fixture() -> Dictionary:
	var fixture := Node3D.new()
	fixture.name = "CutsceneFixture"
	var marker_a := _marker("CutsceneMarkerA", Vector3(-2.0, 0.0, 2.0))
	var marker_b := _marker("CutsceneMarkerB", Vector3(2.0, 0.0, -1.0))
	var look := _marker("CutsceneLookTarget", Vector3(0.0, 1.2, 0.0))
	fixture.add_child(marker_a)
	fixture.add_child(marker_b)
	fixture.add_child(look)

	# Rig subtree is built before entering the tree so its @onready paths
	# ($PitchPivot/Camera3D) resolve in _ready, as they do in player.tscn.
	var rig := Node3D.new()
	rig.name = "CameraRig"
	rig.set_script(CameraRigScript)
	var pivot := Node3D.new()
	pivot.name = "PitchPivot"
	pivot.position.y = 1.5
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 72.0
	pivot.add_child(camera)
	rig.add_child(pivot)

	root.add_child(fixture)
	fixture.add_child(rig)
	camera.current = true
	rig.set("yaw", 0.4)
	rig.set("pitch", 0.1)

	var router: Node = InputRouterScript.new()
	router.name = "InputRouter"
	fixture.add_child(router)
	router.set("move_enabled", true)
	router.set("look_enabled", false)
	router.call("set_gameplay_actions_enabled", true)

	var body := CharacterBody3D.new()
	body.name = "Body"
	fixture.add_child(body)

	var hud := CanvasLayer.new()
	hud.name = "Hud"
	fixture.add_child(hud)

	return {"root": fixture, "rig": rig, "router": router, "camera": camera, "hud": hud}


func _marker(marker_name: String, at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = marker_name
	marker.position = at
	return marker


func _make_sequence(id: String, durations: Array, enter_from_player: bool = true) -> Resource:
	var sequence: Resource = CutsceneSequenceScript.new()
	sequence.set("sequence_id", id)
	sequence.set("display_title", "Test sequence " + id)
	sequence.set("enter_from_player_camera", enter_from_player)
	sequence.set("return_duration", 0.15)
	for index in durations.size():
		var beat: Resource = CutsceneBeatScript.new()
		beat.set("duration", float(durations[index]))
		beat.set("camera_marker_path",
			"CutsceneMarkerA" if index % 2 == 0 else "CutsceneMarkerB")
		beat.set("position_offset", Vector3(0, 1.6, 0))
		beat.set("target_look_at_path", "CutsceneLookTarget")
		beat.set("fov", 65.0)
		beat.set("ease_type", 1)
		beat.set("speaker_name", "Test Pharmacy")
		beat.set("subtitle_text", "Beat %d at DADMUM." % index)
		sequence.get("beats").append(beat)
	return sequence


func _flags_restored(fixture: Dictionary, label: String) -> void:
	var router: Node = fixture["router"]
	_check(bool(router.get("move_enabled")), label + ": move re-enabled")
	_check(not bool(router.get("look_enabled")),
		label + ": look restored to snapshot (was parked false)")
	_check(bool(router.get("gameplay_actions_enabled")), label + ": gameplay actions restored")
	_check((fixture["hud"] as CanvasLayer).visible, label + ": HUD visible again")
	_check(get_viewport().get_camera_3d() == fixture["camera"],
		label + ": player camera is current again")
	_check(not bool(fixture["rig"].get("is_first_person"))
		and is_equal_approx(float(fixture["rig"].get("yaw")), 0.4),
		label + ": perspective/yaw untouched by the cutscene")


# --- playback cases ------------------------------------------------------------------

func test_play_locks_then_skip_restores(manager: Node, fixture: Dictionary) -> void:
	_events.clear()
	_beats_seen.clear()
	var sequence := _make_sequence("test_skip", [0.3, 0.3])
	var played: bool = manager.call("play_cutscene", sequence, {"host": fixture["root"]})
	_check(played, "play_cutscene returns true")
	_check(bool(manager.get("is_playing")), "is_playing true after play")
	_check("started:test_skip" in _events, "cutscene_started emitted with id")
	var router: Node = fixture["router"]
	_check(not bool(router.get("move_enabled"))
		and not bool(router.get("look_enabled"))
		and not bool(router.get("gameplay_actions_enabled")),
		"input locked: move/look/gameplay all false")
	_check(not (fixture["hud"] as CanvasLayer).visible, "HUD hidden during cutscene")
	var cutscene_camera := manager.find_child("CutsceneCamera", false, false) as Camera3D
	_check(cutscene_camera != null and get_viewport().get_camera_3d() == cutscene_camera,
		"cutscene camera is current")
	_check(not bool(manager.call(
		"play_cutscene", _make_sequence("test_double", [0.1]))),
		"second play while playing is refused")
	var subtitle := manager.get_node_or_null(
		"CinematicOverlay/Root/SubtitlePanel/Column/SubtitleLabel") as Label
	_check(subtitle != null and subtitle.text == "Beat 0 at DADMUM.",
		"beat 0 subtitle reaches the overlay")

	await create_timer(0.5).timeout
	_check(_beats_seen.has(1), "playback advances to beat 1 (beats_seen=%s)" % str(_beats_seen))
	_check(not bool(fixture["rig"].get("is_first_person")),
		"perspective preserved mid-cutscene")

	manager.call("skip_cutscene")
	_check(not bool(manager.get("is_playing")), "skip ends playback immediately")
	_check("finished:test_skip:true" in _events, "cutscene_finished was_skipped=true")
	var cam_pos: Vector3 = cutscene_camera.global_position
	_check(cam_pos.distance_to(Vector3(-2, 1.6, 2)) < 0.05
		or cam_pos.distance_to(Vector3(2, 1.6, -1)) < 0.05,
		"skip snaps camera to the current beat's final pose")
	_flags_restored(fixture, "after skip")

	await create_timer(0.5).timeout
	var finish_count := 0
	for event in _events:
		if event.begins_with("finished:test_skip"):
			finish_count += 1
	_check(finish_count == 1 and not bool(manager.get("is_playing")),
		"stale playback coroutine does not finish twice")
	_check(not cutscene_camera.current, "cutscene camera released after skip")


func test_natural_finish(manager: Node, fixture: Dictionary) -> void:
	_events.clear()
	var sequence := _make_sequence("test_natural", [0.15, 0.15])
	_check(bool(manager.call("play_cutscene", sequence, {"host": fixture["root"]})),
		"natural-finish sequence plays")
	await create_timer(1.0).timeout
	_check(not bool(manager.get("is_playing")), "natural finish ends playback")
	_check("finished:test_natural:false" in _events,
		"cutscene_finished was_skipped=false on natural completion")
	_flags_restored(fixture, "after natural finish")


func test_skip_via_action(manager: Node, fixture: Dictionary) -> void:
	_events.clear()
	var sequence := _make_sequence("test_action", [2.0], false)
	_check(bool(manager.call("play_cutscene", sequence, {"host": fixture["root"]})),
		"action-skip sequence plays (hard-cut entry)")
	var pressed := InputEventAction.new()
	pressed.action = "cutscene_skip"
	pressed.pressed = true
	Input.parse_input_event(pressed)
	await process_frame
	await process_frame
	_check("finished:test_action:true" in _events,
		"cutscene_skip action press skips playback")
	_flags_restored(fixture, "after action skip")
	var released := InputEventAction.new()
	released.action = "cutscene_skip"
	released.pressed = false
	Input.parse_input_event(released)
	await process_frame


func test_invalid_plays(manager: Node) -> void:
	var empty: Resource = CutsceneSequenceScript.new()
	empty.set("sequence_id", "test_empty")
	_check(not bool(manager.call("play_cutscene", empty)),
		"sequence with no beats is refused")
	_check(not bool(manager.call("play_cutscene", null)), "null sequence is refused")
	_check(not bool(manager.get("is_playing")), "refused plays leave manager idle")


func test_idle_skip_is_noop(manager: Node) -> void:
	_events.clear()
	manager.call("skip_cutscene")
	_check(not bool(manager.get("is_playing")) and _events.is_empty(),
		"skip_cutscene while idle is a harmless no-op")
