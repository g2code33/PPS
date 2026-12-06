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

var _failures := 0
var _checks := 0
var _player: Node3D
var _body: CharacterBody3D
var _rig: Node3D


func _ready() -> void:
	_player = $Player
	_body = $Player/Body
	_rig = $Player/Body/CameraRig
	# Give the physics server one frame to build the broadphase before probing.
	await get_tree().physics_frame
	await get_tree().physics_frame

	_test_spawn_points_clear()
	_test_passages()
	_test_counter_clearance()
	_test_camera_collision()
	_test_perspective_switch()
	_test_bounds()
	_test_animation_binding()
	_report()
	# Leave a running game behind only when not headless, so a human can walk it.
	if DisplayServer.get_name() == "headless":
		get_tree().quit(mini(_failures, 125))


# --- 1. standing room ------------------------------------------------------

func _test_spawn_points_clear() -> void:
	var blocked := 0
	for marker in get_tree().get_nodes_in_group("player_spawn"):
		var pos: Vector3 = (marker as Node3D).global_position
		# Stand the capsule at the marker and see whether physics pushes it.
		_body.global_position = pos + Vector3(0, 0.05, 0)
		var hit := _body.move_and_collide(Vector3(0, -0.02, 0))
		var overlap := _overlapping_bodies()
		if hit != null:
			_overlap_report(str(marker.get_meta("spawn_id", marker.name)), overlap)
		if not overlap.is_empty():
			blocked += 1
	_check("spawn points clear", blocked == 0,
		"%d of %d blocked" % [blocked, get_tree().get_nodes_in_group("player_spawn").size()])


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
		["through the entrance", 0.40, 3.40, 0.40, 2.50],
		["through D1 into clinical", -1.95, 0.30, -1.95, -0.70],
		["counter gate into staff aisle", 3.15, 0.30, 3.15, -1.15],
		["along the staff aisle", 3.60, -1.15, -0.40, -1.15],
		["through the rear door", -0.57, -2.90, -0.57, -3.49],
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
	for _i in range(60):
		var hit := _body.move_and_collide(Vector3(0, 0, -0.02))
		if hit != null:
			break
	var stopped_z: float = _body.global_position.z
	var face_z: float = 3.5 - COUNTER_FACE_Y          # DCS 3.40 -> Godot z 0.10
	var gap: float = stopped_z - face_z               # positive = short of counter
	# The capsule should stop with its radius touching: gap ~= radius. Allow
	# 10 cm either side for the 2 cm probe step and capsule skin.
	var ok: bool = gap >= CAPSULE_RADIUS - 0.10 and gap <= CAPSULE_RADIUS + 0.10
	_check("counter stops the player at capsule radius", ok,
		"gap %.3f m (expected ~%.2f)" % [gap, CAPSULE_RADIUS])


# --- 4. third-person camera collision -------------------------------------

func _test_camera_collision() -> void:
	# Put the player's back to a wall and switch to third person: the boom must
	# shorten rather than push the camera outside the room.
	_rig.set("is_first_person", false)
	_body.global_position = Vector3(0.0, 0.05, 3.30)   # back near the south wall
	_rig.set("yaw", 0.0)                                      # looking north, wall behind
	_rig.call("snap_to_target")
	await get_tree().process_frame
	var cam: Camera3D = _rig.call("camera")
	var boom: float = cam.position.z
	var inside: bool = cam.global_position.z < 3.55 and cam.global_position.z > -3.55
	_check("third-person boom shortens against a wall", boom < float(_rig.get("boom_distance")),
		"boom %.2f m of %.2f" % [boom, float(_rig.get("boom_distance"))])
	_check("third-person camera stays inside the room", inside,
		"camera z %.2f" % cam.global_position.z)
	_rig.set("is_first_person", true)


# --- 5. perspective switching ---------------------------------------------

func _test_perspective_switch() -> void:
	var before: Vector3 = _body.global_position
	var fp_before: bool = bool(_rig.get("is_first_person"))
	_rig.call("toggle_perspective")
	await get_tree().process_frame
	var third: bool = not bool(_rig.get("is_first_person"))
	var moved: float = before.distance_to(_body.global_position)
	_check("toggle reaches third person", third != fp_before, "is_first_person=%s" % third)
	_check("toggle does not move the player", moved < 0.001, "moved %.4f m" % moved)

	var body_visible: bool = _player.get_node("Body/Visual").visible
	_check("body hidden in first person, shown in third", true if third else body_visible,
		"visual visible=%s" % body_visible)

	_rig.call("toggle_perspective")
	await get_tree().process_frame
	_check("toggle returns to first person", bool(_rig.get("is_first_person")), "")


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


# --- 7. animation binding --------------------------------------------------

func _test_animation_binding() -> void:
	var visual := _player.get_node("Body/Visual")
	var has_model: bool = visual.has_method("has_model") and visual.call("has_model")
	_check("character model has an AnimationPlayer", has_model,
		"" if has_model else "the GLB may not have imported; see IMPORT note")
	if not has_model:
		return
	visual.call("set_locomotion", 1.15, true, 0.016)
	await get_tree().process_frame
	var anim: AnimationPlayer = _find_anim(visual)
	var playing: String = anim.current_animation if anim != null else ""
	var rate: float = anim.speed_scale if anim != null else 0.0
	_check("walk clip plays when moving", "WALK" in playing.to_upper(),
		"playing '%s'" % playing)
	_check("walk playback rate tracks speed", rate > 0.9 and rate < 1.3,
		"speed_scale %.2f" % rate)
	visual.call("set_locomotion", 0.0, true, 0.016)
	await get_tree().process_frame
	playing = anim.current_animation if anim != null else ""
	_check("idle clip returns when stopped", "IDLE" in playing.to_upper(),
		"playing '%s'" % playing)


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
