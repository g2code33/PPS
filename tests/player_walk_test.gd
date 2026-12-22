extends Node3D
## Automated walk test for the player rig.
##
## This scene runs the checks that can be run without a person at the keyboard:
## every spawn point stands clear, every doorway can be crossed, the counter
## stops the player at the right distance, the third-person camera never ends up
## inside geometry, and perspective switching does not move the player.
##
## It drives the *real* CharacterBody3D through the *real* collision using
## `move_and_collide`, so it tests the scene's physics, not a model of it. What it
## cannot test is feel — that is the owner's job, in the room, on the target
## machine.
##
## Run headless:
##     godot --headless --path . res://scenes/tests/player_test_room.tscn \
##           --quit-after 600
## or from the editor: open the scene and press F6. Results print as
##   TEST <name>: PASS/FAIL (detail)
## and a final count. Exit code is the number of failures, capped at 125.

const CAPSULE_RADIUS := 0.30
const COUNTER_FACE_Y := 3.40      # DCS; the counter's public face
const MODAL_SCENES := [
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/medicine_info.tscn",
	"res://scenes/ui/inventory_panel.tscn",
	"res://scenes/ui/measurements_card.tscn",
	"res://scenes/ui/results_screen.tscn",
]

var _failures := 0
var _checks := 0
var _player: Node3D
var _body: CharacterBody3D
var _rig: Node3D
var _input_signal_count := 0


func _ready() -> void:
	_player = get_parent().get_node("Player")
	_body = _player.get_node("Body")
	_rig = _player.get_node("Body/CameraRig")
	# Give the physics server one frame to build the broadphase before probing.
	await get_tree().physics_frame
	await get_tree().physics_frame

	_test_spawn_points_clear()
	_test_passages()
	_test_counter_clearance()
	_test_camera_collision()
	await _test_perspective_switch()
	await _test_shoulder_swap()
	_test_camera_zoom()
	_test_camera_reset_and_modal_input()
	_test_bounds()
	_test_animation_binding()
	_test_character_faces_forward()
	await _test_hardware_input_events()
	await _test_controller_movement()
	await _test_modal_scrims()
	_report()
	# Leave a running game behind only when not headless, so a human can walk it.
	if DisplayServer.get_name() == "headless":
		get_tree().quit(mini(_failures, 125))


# --- 1. standing room ------------------------------------------------------

func _test_spawn_points_clear() -> void:
	var blocked := 0
	var markers := get_tree().get_nodes_in_group("player_spawn")
	if markers.is_empty():
		markers = get_parent().find_children("*", "Marker3D", true, false)
	for marker in markers:
		if not marker.has_meta("spawn_id"):
			continue
		var pos: Vector3 = (marker as Node3D).global_position
		# Stand the capsule at the marker and see whether physics pushes it.
		_body.global_position = pos + Vector3(0, 0.05, 0)
		_body.move_and_collide(Vector3(0, -0.02, 0))
		var overlap := _overlapping_bodies()
		if not overlap.is_empty():
			blocked += 1
			_overlap_report(str(marker.get_meta("spawn_id", marker.name)), overlap)
	_check("spawn points clear", blocked == 0,
		"%d of %d blocked" % [blocked, markers.size()])


func _overlapping_bodies() -> Array:
	var space := _body.get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_RADIUS
	cap.height = 1.70
	params.shape = cap
	params.transform = _body.global_transform.translated(Vector3(0, 0.85, 0))
	params.collision_mask = 1
	return space.intersect_shape(params, 8)


func _overlap_report(label: String, hits: Array) -> void:
	var names: Array[String] = []
	for h in hits:
		names.append(str(h.get("collider").name))
	print("    blocked at '%s': %s" % [label, ", ".join(names)])


# --- 2. doorways and corridors --------------------------------------------

func _test_passages() -> void:
	for entry in _passages():
		var label: String = entry[0]
		# entry = [label, x0, z0, x1, z1, ...]; each pair of points is a leg
		_body.global_position = Vector3(entry[1], 0.05, entry[2])
		var moved := 0.0
		var blocked_by := ""
		var leg := 1
		while leg + 3 < entry.size() and blocked_by == "":
			var from := Vector3(entry[leg], 0.0, entry[leg + 1])
			var to := Vector3(entry[leg + 2], 0.0, entry[leg + 3])
			leg += 2
			var dir := (to - from).normalized()
			var remaining: float = from.distance_to(to)
			# 5 cm steps: a 60 fps walk at 1.15 m/s moves ~3 cm a frame, so this
			# is finer than the game will ever need.
			while remaining > 0.0:
				var step: float = minf(0.05, remaining)
				var hit := _body.move_and_collide(dir * step)
				if hit != null:
					blocked_by = str(hit.get_collider().name)
					break
				moved += step
				remaining -= step
		_check("passage: %s" % label, blocked_by == "",
			"stopped after %.2f m by %s" % [moved, blocked_by])


func _passages() -> Array:
	# Mirrors world_spec.TEST_PASSAGES, converted to Godot space here so the test
	# reads in the same coordinates as the scene it runs in. Each entry is a
	# route: a label, then two or more Godot-space XZ waypoints (Y is the floor).
	# DCS (x, y) -> Godot (x - 5.0, 3.5 - y), i.e. world_spec.to_godot.
	# The old table was hand-converted and had drifted off its corridors.
	return [
		["through the entrance", 0.40, 3.15, 0.40, 2.50],
		["through D1 into clinical", -1.95, 0.30, -1.95, -0.70],
		["counter gate into staff aisle", 3.15, 0.30, 3.15, -1.15],
		["along the staff aisle", 3.60, -1.15, -0.40, -1.15],
		["through the rear door", -0.57, -2.90, -0.57, -3.15],
		["along the OTC aisle", 3.85, 2.90, 3.85, 0.60],
		["west of the gondola", 2.00, 2.90, 2.00, 0.45],
		["waiting area to the door", -2.14, 2.00, -2.14, 2.90, 0.40, 2.90],
	]


# --- 3. counter clearance --------------------------------------------------

func _test_counter_clearance() -> void:
	# Walk north into the counter's public face and check the capsule stops with
	# its surface at the counter, not inside it and not a body-length short.
	var start := Vector3(0.60, 0.05, 3.40 - 0.80)
	_body.global_position = start
	var blocker := ""
	for _i in range(180):
		var hit := _body.move_and_collide(Vector3(0, 0, -0.02))
		if hit != null:
			blocker = str(hit.get_collider().name)
			break
	var stopped_z: float = _body.global_position.z
	var face_z: float = 3.5 - COUNTER_FACE_Y          # DCS 3.40 -> Godot z 0.10
	var gap: float = stopped_z - face_z               # positive = short of counter
	# The capsule should stop with its radius touching: gap ~= radius. Allow
	# 10 cm either side for the 2 cm probe step and capsule skin.
	var ok: bool = gap >= CAPSULE_RADIUS - 0.10 and gap <= CAPSULE_RADIUS + 0.10
	_check("counter stops the player at capsule radius", ok,
		"gap %.3f m (expected ~%.2f; collider %s)" % [gap, CAPSULE_RADIUS, blocker])


# --- 4. third-person camera collision -------------------------------------

func _test_camera_collision() -> void:
	# Put the player's back to a wall and switch to third person: the boom must
	# shorten rather than push the camera outside the room.
	var was_first_person: bool = bool(_rig.get("is_first_person"))
	_body.velocity = Vector3.ZERO
	_body.set_physics_process(false)
	_body.global_position = Vector3(0.0, 0.05, 3.0)
	_rig.set("yaw", 0.0)                                      # looking north, wall behind
	if was_first_person:
		_rig.call("toggle_perspective")
	_rig.call("snap_to_target")
	await get_tree().process_frame
	var cam: Camera3D = _rig.call("camera")
	var boom: float = cam.position.z
	var inside: bool = cam.global_position.z < 3.55 and cam.global_position.z > -3.55
	_check("third-person boom shortens against a wall", boom < float(_rig.get("boom_distance")),
		"boom %.2f m of %.2f" % [boom, float(_rig.get("boom_distance"))])
	_check("third-person camera stays inside the room", inside,
		"camera z %.2f" % cam.global_position.z)
	if bool(_rig.get("is_first_person")) != was_first_person:
		_rig.call("toggle_perspective")
	_body.set_physics_process(true)


# --- 5. perspective switching ---------------------------------------------

func _test_perspective_switch() -> void:
	_body.velocity = Vector3.ZERO
	_body.global_position = Vector3(0.0, 0.05, 0.0)
	var input_router := _body.get_node("InputRouter")
	input_router.set("move_enabled", false)
	_body.set_physics_process(false)
	if not bool(_rig.get("is_first_person")):
		_rig.call("toggle_perspective")
	_rig.set("yaw", 0.0)
	_rig.call("snap_to_target")
	var before: Vector3 = _body.global_position
	var fp_before: bool = bool(_rig.get("is_first_person"))
	_rig.call("toggle_perspective")
	var current: bool = bool(_rig.get("is_first_person"))
	var moved: float = before.distance_to(_body.global_position)
	_check("toggle changes perspective", current != fp_before, "is_first_person=%s" % current)
	_check("toggle does not move the player", moved < 0.001, "moved %.4f m" % moved)
	for _i in 12:
		await get_tree().physics_frame

	var body_visible: bool = _player.get_node("Body/Visual/ModelSlot").visible
	_check("body hidden in first person, shown in third", body_visible == (not current),
		"visual visible=%s" % body_visible)

	_rig.call("toggle_perspective")
	_check("toggle returns to first person", bool(_rig.get("is_first_person")) == fp_before, "")
	_body.set_physics_process(true)
	input_router.set("move_enabled", true)


func _test_shoulder_swap() -> void:
	var input_router := _body.get_node("InputRouter")
	var was_move_enabled: bool = bool(input_router.get("move_enabled"))
	var was_physics_enabled: bool = _body.is_physics_processing()
	input_router.set("move_enabled", false)
	_body.velocity = Vector3.ZERO
	_body.set_physics_process(false)
	var was_first_person: bool = bool(_rig.get("is_first_person"))
	if was_first_person:
		_rig.call("toggle_perspective")
	var pivot := _rig.get_node("PitchPivot") as Node3D
	await get_tree().process_frame
	var player_pos: Vector3 = _body.global_position
	var first_side: float = pivot.position.x
	_rig.call("toggle_shoulder_side")
	for _i in 20:
		await get_tree().process_frame
	for _i in 20:
		await get_tree().process_frame
	var second_side: float = pivot.position.x
	_check("camera shoulder swaps smoothly without moving player",
		first_side * second_side < 0.0 and absf(first_side - second_side) > 0.5
			and _body.global_position.distance_to(player_pos) < 0.001,
		"shoulder %.2f -> %.2f" % [first_side, second_side])
	_rig.call("toggle_shoulder_side")
	if was_first_person:
		_rig.call("toggle_perspective")
	_body.set_physics_process(was_physics_enabled)
	input_router.set("move_enabled", was_move_enabled)


func _test_camera_zoom() -> void:
	var was_first_person: bool = bool(_rig.get("is_first_person"))
	if was_first_person:
		_rig.call("toggle_perspective")
	var original_distance: float = float(_rig.get("boom_distance"))
	var router := _body.get_node("InputRouter")
	var zoom_in := InputEventAction.new()
	zoom_in.action = "zoom_in"
	zoom_in.pressed = true
	router.call("_unhandled_input", zoom_in)
	var zoomed_in: float = float(_rig.get("boom_distance"))
	var zoom_out := InputEventAction.new()
	zoom_out.action = "zoom_out"
	zoom_out.pressed = true
	router.call("_unhandled_input", zoom_out)
	_check("mouse-wheel zoom changes camera distance in deliberate steps",
		is_equal_approx(zoomed_in, original_distance - float(router.get("zoom_step")))
			and is_equal_approx(float(_rig.get("boom_distance")), original_distance),
		"%.2f -> %.2f -> %.2f" % [
			original_distance, zoomed_in, float(_rig.get("boom_distance"))])
	if was_first_person:
		_rig.call("toggle_perspective")


func _test_camera_reset_and_modal_input() -> void:
	var router := _body.get_node("InputRouter")
	var c_bindings := 0
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode == KEY_C:
				c_bindings += 1
	_check("C is bound to one camera action only", c_bindings == 1,
		"found %d C-key mappings" % c_bindings)

	_rig.set("yaw", 0.7)
	_rig.set("pitch", 0.4)
	_rig.set("shoulder_side", -1.0)
	_rig.set("boom_distance", 3.5)
	var reset := InputEventAction.new()
	reset.action = "camera_reset"
	reset.pressed = true
	router.call("_unhandled_input", reset)
	_check("camera reset restores parent-facing yaw and neutral pitch",
		is_zero_approx(float(_rig.get("pitch")))
			and is_equal_approx(float(_rig.get("yaw")), _body.global_rotation.y),
		"yaw %.3f, parent %.3f, pitch %.3f" % [float(_rig.get("yaw")),
			_body.global_rotation.y, float(_rig.get("pitch"))])
	_check("camera reset restores default shoulder and boom without perspective change",
		float(_rig.get("shoulder_side")) == 1.0
			and is_equal_approx(float(_rig.get("boom_distance")), 2.8),
		"shoulder %.1f, boom %.2f" % [float(_rig.get("shoulder_side")),
			float(_rig.get("boom_distance"))])
	var shoulder := InputEventAction.new()
	shoulder.action = "camera_shoulder"
	shoulder.pressed = true
	router.call("_unhandled_input", shoulder)
	_check("shoulder-swap action changes side through InputRouter",
		float(_rig.get("shoulder_side")) == -1.0,
		"side %.1f" % float(_rig.get("shoulder_side")))
	_rig.call("reset_view")

	_input_signal_count = 0
	for signal_name in ["interact_pressed", "carry_pressed", "perspective_toggled",
			"shoulder_swapped", "camera_reset_requested", "zoom_requested"]:
		router.get(signal_name).connect(_count_input_signal)
	router.call("set_gameplay_actions_enabled", false)
	router.call("release_mouse")
	var locked_state := [float(_rig.get("shoulder_side")),
		bool(_rig.get("is_first_person")), float(_rig.get("boom_distance"))]
	for action_name in ["interact", "carry", "toggle_perspective", "camera_shoulder",
			"camera_reset", "zoom_in"]:
		var event := InputEventAction.new()
		event.action = action_name
		event.pressed = true
		router.call("_unhandled_input", event)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	router.call("_unhandled_input", click)
	_check("modal action lock suppresses all discrete player intents and mouse recapture",
		_input_signal_count == 0 and not bool(router.get("mouse_captured"))
			and float(_rig.get("shoulder_side")) == locked_state[0]
			and bool(_rig.get("is_first_person")) == locked_state[1]
			and is_equal_approx(float(_rig.get("boom_distance")), locked_state[2]),
		"signals %d, mouse captured %s" % [_input_signal_count,
			str(router.get("mouse_captured"))])
	router.call("set_gameplay_actions_enabled", true)
	for signal_name in ["interact_pressed", "carry_pressed", "perspective_toggled",
			"shoulder_swapped", "camera_reset_requested", "zoom_requested"]:
		router.get(signal_name).disconnect(_count_input_signal)


func _count_input_signal(_value: Variant = null) -> void:
	_input_signal_count += 1


# --- 6. bounds -------------------------------------------------------------

func _test_bounds() -> void:
	# Push hard at the front window for a second of simulated frames. The
	# building-line barrier must hold even if the room's own wall is thin.
	_body.global_position = Vector3(0.0, 0.05, 3.30)
	for _i in range(120):
		_body.move_and_collide(Vector3(0, 0, 0.05))
	var z: float = _body.global_position.z
	_check("front barrier holds the player at the shopfront", z <= 3.52,
		"z %.3f (barrier at 3.50)" % z)
	_check("player never leaves the room envelope",
		absf(z) < 3.60, "z %.3f" % z)
	var old_bounds_x: Vector2 = _body.get("bounds_x")
	var old_bounds_y_min: float = float(_body.get("bounds_y_min"))
	_body.set("bounds_x", Vector2(-1.0, 1.0))
	_body.set("bounds_y_min", -0.25)
	_body.global_position = Vector3(0.0, 0.05, 0.0)
	_body.velocity = Vector3(100000.0, -100000.0, 0.0)
	_body.move_and_slide()
	_body.call("_apply_bounds")
	var bounded: Vector3 = _body.global_position
	_check("bounds clamp after extreme physics displacement", bounded.x <= 1.0
		and bounded.y >= -0.25,
		"position %s, bounds x[-1,1], y>=-0.25" % str(bounded))
	_body.set("bounds_x", old_bounds_x)
	_body.set("bounds_y_min", old_bounds_y_min)
	_body.velocity = Vector3.ZERO


# --- 7. animation binding --------------------------------------------------

func _test_animation_binding() -> void:
	var input_router := _body.get_node("InputRouter")
	input_router.set("move_enabled", false)
	_body.velocity = Vector3.ZERO
	_body.set_physics_process(false)
	var visual := _player.get_node("Body/Visual")
	var has_model: bool = visual.has_method("has_model") and visual.call("has_model")
	_check("character model has an AnimationPlayer", has_model,
		"" if has_model else "the GLB may not have imported; see IMPORT note")
	if not has_model:
		return
	var has_run_clip := "PPS_CHAR_ANIM_RUN" in _find_anim(visual).get_animation_list()
	_check("pharmacist model includes a run cycle", has_run_clip,
		"animations %s" % _find_anim(visual).get_animation_list())
	visual.call("set_locomotion", float(visual.get("walk_reference_speed")), true, 0.016)
	await get_tree().process_frame
	var anim: AnimationPlayer = _find_anim(visual)
	var playing: String = anim.current_animation if anim != null else ""
	var rate: float = anim.speed_scale if anim != null else 0.0
	_check("walk clip plays when moving", "WALK" in playing.to_upper(),
		"playing '%s'" % playing)
	_check("walk playback rate tracks speed", rate > 0.9 and rate < 1.3,
		"speed_scale %.2f" % rate)
	_body.set_physics_process(true)
	input_router.set("move_enabled", true)


func _test_controller_movement() -> void:
	var input_router := _body.get_node("InputRouter")
	input_router.set("move_enabled", true)
	_body.global_position = Vector3(0.4, 0.05, 2.15)
	_body.velocity = Vector3.ZERO
	var start_z := _body.global_position.z
	Input.action_press("move_forward")
	for _i in 30:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var walk_speed := float(_body.get("planar_speed"))
	_check("keyboard movement advances the player", _body.global_position.z < start_z - 0.1,
		"z %.2f -> %.2f" % [start_z, _body.global_position.z])
	_check("walking stays at the configured indoor pace",
		walk_speed > 1.0 and walk_speed <= float(_body.get("walk_speed")) + 0.05,
		"planar speed %.2f m/s" % walk_speed)

	# Reset to clear space: sprinting from the previous test's end position
	# put the player against the counter and measured collision braking.
	_body.global_position = Vector3(0.4, 0.05, 2.15)
	_body.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for _i in 20:
		await get_tree().physics_frame
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var sprint_speed := float(_body.get("planar_speed"))
	_check("sprint accelerates above walking pace", sprint_speed > walk_speed,
		"walk %.2f m/s, sprint %.2f m/s" % [walk_speed, sprint_speed])
	var anim := _find_anim(_player.get_node("Body/Visual"))
	_check("sprint switches to the run cycle",
		anim != null and "RUN" in anim.current_animation.to_upper(),
		"playing '%s'" % (anim.current_animation if anim != null else "no animation player"))

	for _i in 30:
		await get_tree().physics_frame
	await get_tree().create_timer(0.3).timeout
	anim = _find_anim(_player.get_node("Body/Visual"))
	var idle_playing := anim != null and "IDLE" in anim.current_animation.to_upper()
	_check("player decelerates after releasing movement",
		float(_body.get("planar_speed")) < walk_speed,
		"speed %.2f -> %.2f m/s" % [walk_speed, float(_body.get("planar_speed"))])
	_check("character returns to idle after stopping", idle_playing,
		"playing '%s'" % (anim.current_animation if anim != null else "no animation player"))


func _test_hardware_input_events() -> void:
	var input_router := _body.get_node("InputRouter")
	input_router.set("move_enabled", true)
	if bool(_rig.get("is_first_person")):
		_rig.call("toggle_perspective")
	_rig.set("yaw", 0.0)
	for direction in [
		["W", KEY_W, Vector2(0, -1)],
		["S", KEY_S, Vector2(0, 1)],
		["A", KEY_A, Vector2(-1, 0)],
		["D", KEY_D, Vector2(1, 0)],
		["Up", KEY_UP, Vector2(0, -1)],
		["Down", KEY_DOWN, Vector2(0, 1)],
		["Left", KEY_LEFT, Vector2(-1, 0)],
		["Right", KEY_RIGHT, Vector2(1, 0)],
	]:
		await _test_physical_direction(direction[0], direction[1], direction[2])

	_body.global_position = Vector3(0.4, 0.05, 2.15)
	_body.velocity = Vector3.ZERO
	var start_yaw: float = float(_rig.get("yaw"))
	# Headless Godot has no captured OS pointer. Exercise the intent-to-camera
	# signal handoff directly; desktop pointer capture is a manual-playtest item.
	input_router.set("_look_accum", Vector2(0.10, 0.0))
	input_router.call("_process", 1.0 / 60.0)
	_check("queued look intent rotates the camera",
		absf(wrapf(float(_rig.get("yaw")) - start_yaw, -PI, PI)) > 0.05,
		"yaw %.3f -> %.3f" % [start_yaw, float(_rig.get("yaw"))])

	input_router.call("release_mouse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	input_router.call("_unhandled_input", click)
	_check("world click re-captures the mouse",
		bool(input_router.get("mouse_captured")),
		"captured %s" % input_router.get("mouse_captured"))


func _test_physical_direction(label: String, keycode: int, expected: Vector2) -> void:
	_body.global_position = Vector3(0.4, 0.05, 2.15)
	_body.velocity = Vector3.ZERO
	var start := _body.global_position
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	Input.parse_input_event(key)
	for _i in 24:
		await get_tree().physics_frame
	key.pressed = false
	Input.parse_input_event(key)
	for _i in 24:
		await get_tree().physics_frame
	var displacement := _body.global_position - start
	var model := _player.get_node("Body/Visual/ModelSlot/Model") as Node3D
	var expected_forward := Vector3(expected.x, 0.0, expected.y).normalized()
	_check("pharmacist faces the %s movement direction" % label,
		model.global_basis.z.normalized().dot(expected_forward) > 0.98,
		"forward %s, expected %s" % [
			model.global_basis.z.normalized(), expected_forward,
		])
	var moves_expected_axis := (
		(displacement.x * expected.x > 0.1 or expected.x == 0.0)
		and (displacement.z * expected.y > 0.1 or expected.y == 0.0)
	)
	var stays_on_expected_axis := (
		(expected.x != 0.0 or absf(displacement.x) < 0.1)
		and (expected.y != 0.0 or absf(displacement.z) < 0.1)
	)
	_check("physical %s key moves in the expected direction" % label,
		moves_expected_axis and stays_on_expected_axis,
		"displacement (%0.2f, %0.2f)" % [displacement.x, displacement.z])


func _test_character_faces_forward() -> void:
	var visual := _player.get_node("Body/Visual") as Node3D
	var model := _player.get_node("Body/Visual/ModelSlot/Model") as Node3D
	_rig.set("yaw", 0.0)
	visual.rotation.y = 0.0
	_check("pharmacist faces forward before moving",
		model.global_basis.z.normalized().dot(Vector3.FORWARD) > 0.99,
		"forward %s" % model.global_basis.z.normalized())


func _test_modal_scrims() -> void:
	var pause_menu: Node = null
	for path in MODAL_SCENES:
		var modal := (load(path) as PackedScene).instantiate()
		add_child(modal)
		await get_tree().process_frame
		var scrim := modal.get_node("Scrim") as Control
		_check("closed modal has no screen scrim: %s" % modal.name,
			not scrim.visible, "")
		if modal.name == "PauseMenu":
			pause_menu = modal
	if pause_menu != null:
		var router := _body.get_node("InputRouter")
		var was_move_enabled: bool = bool(router.get("move_enabled"))
		var were_actions_enabled: bool = bool(router.get("gameplay_actions_enabled"))
		pause_menu.call("bind", router)
		pause_menu.call("open")
		_check("pause scrim appears while open",
			bool(pause_menu.get_node("Scrim").visible), "")
		_check("pause menu locks movement and gameplay actions",
			not bool(router.get("move_enabled"))
				and not bool(router.get("gameplay_actions_enabled")), "")
		pause_menu.call("close")
		_check("pause scrim clears on close",
			not bool(pause_menu.get_node("Scrim").visible), "")
		_check("pause menu restores movement and gameplay actions",
			bool(router.get("move_enabled")) == was_move_enabled
				and bool(router.get("gameplay_actions_enabled")) == were_actions_enabled, "")
	for modal in get_children():
		if modal is CanvasLayer:
			modal.queue_free()


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var f := _find_anim(c)
		if f != null:
			return f
	return null


# --- reporting -------------------------------------------------------------

func _check(name: String, ok: bool, detail: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("TEST %-52s %s %s" % [name, "PASS" if ok else "FAIL",
		("(" + detail + ")") if detail != "" else ""])


func _report() -> void:
	print("")
	print("PLAYER WALK TEST — %d checks, %d failed" % [_checks, _failures])
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
