extends CharacterBody3D
## PlayerController — walking, running and turning inside the pharmacy.
##
## Deliberately a CharacterBody3D and not a RigidBody3D: the player is a walking
## capsule whose motion the designer controls, and the room is the authority on
## where it may go. Physics does collision resolution; this script decides intent.
##
## The controller owns *translation*, never rotation of the camera. It reads the
## camera's yaw to decide which way "forward" is, which is the same trick every
## first-person game uses and which keeps first- and third-person consistent:
## in both views "forward" is where you are looking.
##
## Speeds and dimensions come from `tools/player/world_spec.py` via the scene's
## exported values, so the numbers in the docs, the collision and this script
## cannot disagree.

@export_group("Movement")
## Responsive indoor pace for an easy-to-control third-person character.
@export var walk_speed: float = 1.45
## Sprint speed, available while the sprint action is held.
@export var run_speed: float = 2.8
@export var acceleration: float = 8.0
@export var deceleration: float = 10.0
## How fast the body turns to face travel. High enough to feel responsive,
## low enough that the character does not snap-pivot in third person.
@export var turn_speed: float = 8.0

@export_group("Physics")
@export var gravity: float = 9.8
## Jumping is disabled by default and `_physics_process` refuses to jump while
## this is zero. See PLAYER_CONTROL.md §5 for why a pharmacy has no jump.
@export var jump_velocity: float = 0.0
@export var coyote_time: float = 0.12
## Tallest lip the capsule climbs without jumping. Godot needs this spelled out:
## without it the player stops dead on the counter plinth and the floor seam.
@export var step_height: float = 0.30

@export_group("Bounds")
## Final safety clamp, in world space. Set from the room's walkable envelope.
@export var bounds_x: Vector2 = Vector2(-4.69, 4.69)
@export var bounds_z: Vector2 = Vector2(-3.49, 3.49)
@export var bounds_y_min: float = -0.6
@export var bounds_y_max: float = 2.40

@export_group("Behaviour")
## Third person shows the body, so the body must turn to face travel. In first
## person the body yaw still follows the camera so animations stay coherent when
## the view is switched back.
@export var turn_body_to_travel: bool = true

## Injected by player.gd. Kept as plain references rather than node paths so
## this controller can be dropped into a test scene with a stub rig.
var camera_rig: Variant = null
var visual: Variant = null

## Current planar speed, exposed for the animator and for tests.
var planar_speed: float = 0.0
## True while the capsule is standing on something.
var is_grounded: bool = true
var is_sitting: bool = false

var _facing_yaw: float = 0.0
var _airborne_time: float = 0.0
var _was_grounded: bool = true
var _saved_position: Vector3
var _saved_visual_position: Vector3
var _saved_visual_yaw: float
var _saved_collision_layer: int
var _saved_collision_mask: int
var _standup_pending: bool = false

@onready var _input: Variant = $InputRouter


func _ready() -> void:
	_facing_yaw = rotation.y
	_saved_collision_layer = collision_layer
	_saved_collision_mask = collision_mask
	if visual != null and visual.has_signal("posture_transition_finished"):
		visual.connect("posture_transition_finished", _on_posture_transition_finished)
	# Invisible walls are a safety net, not a gameplay feature: the room's own
	# collision should stop the player long before these clamp.
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.25
	_apply_bounds_from_scene()


func _physics_process(delta: float) -> void:
	if is_sitting:
		velocity = Vector3.ZERO
		planar_speed = 0.0
		is_grounded = true
		if visual != null and visual.has_method("set_locomotion"):
			visual.set_locomotion(0.0, true, delta)
		return
	_input.call("sample_movement_intent")
	_apply_gravity(delta)
	_apply_jump()
	_apply_movement(delta)
	_apply_bounds()
	move_and_slide()
	_apply_step_up(delta)
	# move_and_slide and the custom step-up both modify position after the first
	# clamp. Re-apply the envelope last so unusually large deltas cannot escape it.
	_apply_bounds()
	_update_state(delta)


func sit_at(seat_anchor: Node3D, eye_height: float) -> Dictionary:
	if is_sitting or _standup_pending:
		return {"ok": false, "reason": "already seated"}
	_saved_position = global_position
	_saved_visual_position = visual.position if visual != null else Vector3.ZERO
	_saved_visual_yaw = visual.rotation.y if visual != null else 0.0
	global_position = seat_anchor.global_position
	if visual != null:
		if visual.has_signal("posture_transition_finished") \
				and not visual.is_connected("posture_transition_finished",
					_on_posture_transition_finished):
			visual.connect("posture_transition_finished", _on_posture_transition_finished)
		visual.position.y -= 0.45
		visual.rotation.y = seat_anchor.global_rotation.y - rotation.y
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	is_sitting = true
	_input.move_enabled = false
	if camera_rig != null and camera_rig.has_method("set_seated"):
		camera_rig.call("set_seated", true, eye_height)
	if visual != null and visual.has_method("set_seated"):
		visual.call("set_seated", true)
	return {"ok": true}


func stand_from_seat() -> Dictionary:
	if not is_sitting:
		return {"ok": false, "reason": "not seated"}
	global_position = _saved_position
	if visual != null:
		visual.position = _saved_visual_position
		visual.rotation.y = _saved_visual_yaw
	collision_layer = _saved_collision_layer
	collision_mask = _saved_collision_mask
	velocity = Vector3.ZERO
	is_sitting = false
	_standup_pending = true
	if camera_rig != null and camera_rig.has_method("set_seated"):
		camera_rig.call("set_seated", false, 0.0)
	if visual != null and visual.has_method("set_seated"):
		visual.call("set_seated", false)
	else:
		_on_posture_transition_finished(false)
	return {"ok": true}


func _on_posture_transition_finished(_seated: bool) -> void:
	if _standup_pending:
		_standup_pending = false
		_input.move_enabled = true


## Climb a lip no taller than `step_height` without leaving the floor.
##
## Godot's CharacterBody3D has no built-in step-up: without this the capsule
## stops dead at a 5 cm threshold, which in a shop with a plinth round the
## counter and a 4 cm floor seam reads as the player snagging on nothing.
## The move is a candidate-and-test loop: try to rise, try to slide forward, and
## if either fails put the body back exactly where it was so a failed step is
## indistinguishable from having tried nothing.
func _apply_step_up(_delta: float) -> void:
	if step_height <= 0.0 or not is_on_floor():
		return
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	if planar.length_squared() < 0.0001:
		return
	# Only bother when something is actually in the way.
	var probe := KinematicCollision3D.new()
	var motion := planar.normalized() * maxf(planar.length() * _delta, 0.02)
	if not test_move(global_transform, motion, probe):
		return
	var saved := global_transform
	var rise := Vector3(0.0, step_height, 0.0)
	if test_move(global_transform, rise):
		return                      # no headroom to step into
	global_position += rise
	if test_move(global_transform, motion):
		global_transform = saved    # still blocked up there: this was not a step
		return
	global_position += motion
	if not is_on_floor():
		global_transform = saved
		return
	# Settle back down onto the higher surface.
	move_and_collide(Vector3(0.0, -step_height, 0.0))


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		_airborne_time = 0.0
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		_airborne_time += delta
		velocity.y -= gravity * delta


func _apply_movement(delta: float) -> void:
	var intent: Vector2 = _input.move_intent
	var yaw: float = camera_rig.yaw if camera_rig != null else rotation.y

	# Intent is camera-relative: "forward" is where the player is looking. The
	# basis vectors are built from yaw alone, so looking up a wall never tilts
	# the walk direction upward.
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish := (forward * intent.y + right * intent.x)

	var target_speed: float = run_speed if _input.is_sprinting else walk_speed
	var target := wish.limit_length(1.0) * target_speed
	var planar := Vector3(velocity.x, 0.0, velocity.z)

	# Asymmetric accel/decel: speeding up is gentle, stopping is prompt. The
	# reverse (slow stop) is what makes a controller feel like it is on ice.
	var rate: float = acceleration if target.length() > planar.length() else deceleration
	planar = planar.move_toward(target, rate * delta)
	velocity.x = planar.x
	velocity.z = planar.z
	planar_speed = planar.length()

	# The root never rotates (the camera rig is its child and owns yaw). Turning
	# to face travel is therefore applied to the visual only, and only in third
	# person, where the body is actually seen side-on.
	var want_face: bool = turn_body_to_travel and not _is_first_person()
	if want_face and planar.length() > 0.05:
		_facing_yaw = atan2(-planar.x, -planar.z)
		if visual != null:
			visual.rotation.y = lerp_angle(visual.rotation.y, _facing_yaw - rotation.y,
				clampf(turn_speed * delta, 0.0, 1.0))
	elif visual != null and _is_first_person():
		# Walking forward in first person should not leave the hidden body
		# twisted at whatever angle it last had when the view is switched back.
		visual.rotation.y = lerp_angle(visual.rotation.y, 0.0, clampf(turn_speed * delta, 0.0, 1.0))


func _is_first_person() -> bool:
	return camera_rig == null or bool(camera_rig.get("is_first_person"))


## Jump is off in this scene (jump_velocity 0) but the hook is real, not dead:
## a scene that wants jumping sets the export and gets the coyote window with it.
func _apply_jump() -> void:
	if _input.gameplay_actions_enabled and Input.is_action_just_pressed("jump") \
			and _can_jump():
		velocity.y = jump_velocity


func _can_jump() -> bool:
	# Two independent guards. `jump_velocity` is the design switch; even if a
	# scene sets it, there is nowhere in this room to jump to and no clip to
	# animate the landing, so the default keeps the player's feet down.
	if jump_velocity <= 0.0:
		return false
	return is_on_floor() or _airborne_time < coyote_time


func _apply_bounds() -> void:
	# Kept as a hard clamp rather than an Area3D so it cannot be tunnelled
	# through at low frame rates.
	var p := global_position
	var clamped := p
	clamped.x = clampf(p.x, bounds_x.x, bounds_x.y)
	clamped.z = clampf(p.z, bounds_z.x, bounds_z.y)
	clamped.y = clampf(p.y, bounds_y_min, bounds_y_max)
	if clamped != p:
		global_position = clamped
		if clamped.x != p.x:
			velocity.x = 0.0
		if clamped.z != p.z:
			velocity.z = 0.0
		if clamped.y != p.y and p.y > clamped.y:
			velocity.y = 0.0


func _update_state(delta: float) -> void:
	is_grounded = is_on_floor()
	# A short grace on the grounded flag stops the walk cycle flickering to a
	# fall pose every time the capsule crosses a threshold or a tile seam.
	if is_grounded:
		_was_grounded = true
	elif _was_grounded and _airborne_time > 0.15:
		_was_grounded = false
	if visual != null and visual.has_method("set_locomotion"):
		visual.set_locomotion(planar_speed, is_grounded, delta)


## Teleport the player, used by spawn points and by scene transitions.
## Keeps the camera rig in sync so the first frame after a teleport is not a
## swoop from the old position.
func teleport_to(target: Transform3D) -> void:
	global_position = target.origin
	rotation.y = target.basis.get_euler().y
	velocity = Vector3.ZERO
	planar_speed = 0.0
	if camera_rig != null and camera_rig.has_method("snap_to_target"):
		camera_rig.snap_to_target()


func _apply_bounds_from_scene() -> void:
	# The scene stores the envelope; nothing else overrides it at runtime.
	if bounds_x == Vector2.ZERO and bounds_z == Vector2.ZERO:
		push_warning("PlayerController: bounds not configured; movement is unbounded")
