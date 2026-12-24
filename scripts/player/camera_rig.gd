extends Node3D
## CameraRig — one rig, two perspectives.
##
## The rig owns yaw and pitch and nothing else. It does not move the player; it
## is *parented* to the player root, and the player root never rotates. Rotation
## of the visible body happens on a sibling `Visual` node. That separation is
## what lets first and third person share every line of look code — and it is
## why `yaw` here is already a world-space angle.
##
## Third-person collision is a sphere cast from the pivot towards the desired
## camera position, against layer 1 (World) only. A raycast would be cheaper
## but would slip through the gap beside a thin door leaf; a sphere of the
## camera's own radius is the honest test and costs one query per frame.
##
## No shake, head bob, roll or sprint FOV punch. A separately opted-in,
## near-imperceptible breathing offset is the only camera motion this rig adds.

signal perspective_changed(is_first_person: bool)
## True when the third-person camera has been pushed so close to the pivot that it
## is inside the character. The player hides the model then: rendering the inside of
## a head reads as "third person is broken", which is exactly how a cramped aisle
## was reported.
signal boom_collapsed(collapsed: bool)

@export_group("Common")
@export var fov_first_person: float = 65.0
@export var fov_third_person: float = 65.0
@export var near_plane: float = 0.05
@export var far_plane: float = 60.0
## Looking fully vertical is disorienting and, in third person, buries the
## camera in the character's head. These limits keep the horizon recoverable.
@export var pitch_min_deg: float = -85.0
@export var pitch_max_deg: float = 80.0
@export var smoothing: float = 16.0

@export_group("Perspectives")
@export var start_first_person: bool = false
@export var first_person_height: float = 1.62
@export var third_person_pivot_height: float = 1.50

@export_group("Third person boom")
@export var boom_distance: float = 2.80
@export var boom_distance_min: float = 0.90
@export var boom_distance_max: float = 4.20
## Keeps the body off the crosshair centre line so it does not hide its own view.
@export var shoulder_offset: float = 0.42
## The camera stops this far short of whatever it hit, so it never touches it.
@export var probe_margin: float = 0.20
@export var camera_radius: float = 0.20
## Layer 1 (World). The player capsule is on layer 2, so the boom can never be
## shoved outward by the body it is following.
@export_flags_3d_physics var collision_mask: int = 1
## Below this the camera is inside the body: the model is hidden rather than drawn
## from the inside. The camera keeps working — it just stops showing a character it
## would otherwise be standing in.
@export var body_clear_distance: float = 0.60

@export_group("Temporary presentation focus")
@export var presentation_blend_rate: float = 2.8
@export_range(0.0, 35.0, 0.5) var presentation_max_yaw_degrees: float = 18.0
@export_range(0.0, 20.0, 0.5) var presentation_max_pitch_degrees: float = 8.0

## World-space yaw of the rig. The player root stays at yaw 0.
var yaw: float = 0.0
var pitch: float = 0.0
var is_first_person: bool = true
var shoulder_side: float = 1.0
var _default_shoulder_side: float = 1.0
var camera_motion_enabled := false
var _camera_motion_phase := 0.0

var _boom_current: float = 2.60
var _shoulder_current: float = 0.35
var _target_fov: float = 65.0
var _current_fov: float = 65.0
var _is_seated: bool = false
var _boom_collapsed: bool = false
var _seated_eye_height: float = 1.20
var _default_boom_distance: float = 2.80
var _presentation_target: Node3D = null
var _presentation_strength: float = 0.0
var _presentation_strength_target: float = 0.0

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _camera: Camera3D = $PitchPivot/Camera3D


func _ready() -> void:
	is_first_person = start_first_person
	_boom_current = 0.0 if is_first_person else boom_distance
	_camera.near = near_plane
	_camera.far = far_plane
	yaw = global_rotation.y
	_default_boom_distance = boom_distance
	_apply_perspective(true)


## Called by the input router with a delta already scaled and inverted.
func apply_look(delta: Vector2) -> void:
	# Godot reports rightward mouse motion as negative x. Turning the view the
	# way the hand moved is therefore a subtraction on yaw, and the same on
	# pitch, where "mouse down" must tilt the view down.
	yaw = wrapf(yaw - delta.x, -PI, PI)
	pitch = clampf(pitch - delta.y,
		deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


## Temporarily biases the existing view toward a nearby world-space subject.
## Player yaw/pitch remain authoritative; releasing focus smoothly restores them.
func focus_presentation_on(subject: Node3D, strength: float = 0.45) -> void:
	if subject == null or not is_instance_valid(subject):
		return
	_presentation_target = subject
	_presentation_strength_target = clampf(strength, 0.0, 0.75)


func release_presentation_focus() -> void:
	_presentation_strength_target = 0.0


func apply_zoom(amount: float) -> void:
	if is_first_person:
		return    # there is no boom to lengthen; wheel is inert, not broken
	boom_distance = clampf(boom_distance + amount,
		boom_distance_min, boom_distance_max)


func toggle_perspective() -> void:
	is_first_person = not is_first_person
	_apply_perspective(false)
	perspective_changed.emit(is_first_person)


func toggle_shoulder_side() -> void:
	shoulder_side = -shoulder_side


func set_shoulder_preference(side: String) -> void:
	_default_shoulder_side = -1.0 if side.to_lower() == "left" else 1.0
	shoulder_side = _default_shoulder_side


func set_camera_motion_enabled(enabled: bool) -> void:
	camera_motion_enabled = enabled


## Restore the current player's forward direction and the rig's default view
## offsets without changing first/third-person preference or FOV settings.
func reset_view() -> void:
	yaw = get_parent().global_rotation.y if get_parent() is Node3D else 0.0
	pitch = 0.0
	shoulder_side = _default_shoulder_side
	boom_distance = _default_boom_distance
	snap_to_target()


## Apply player-facing view options from the settings overlay.
func set_player_preferences(first_person: bool, fov: float) -> void:
	fov_first_person = clampf(fov, 55.0, 80.0)
	fov_third_person = clampf(fov, 55.0, 80.0)
	if is_first_person != first_person:
		is_first_person = first_person
		_apply_perspective(false)
		perspective_changed.emit(is_first_person)
	else:
		_apply_perspective(false)


func set_seated(seated: bool, eye_height: float) -> void:
	_is_seated = seated
	if seated:
		_seated_eye_height = eye_height
	_apply_perspective(false)


func _apply_perspective(snap: bool) -> void:
	var height: float = _seated_eye_height if _is_seated else (
		first_person_height if is_first_person else third_person_pivot_height)
	_pitch_pivot.position.y = height
	_target_fov = fov_first_person if is_first_person else fov_third_person
	if is_first_person:
		_boom_current = 0.0
	if snap:
		_shoulder_current = shoulder_offset * shoulder_side if not is_first_person else 0.0
		_pitch_pivot.position.x = _shoulder_current
		_current_fov = _target_fov
		_camera.fov = _target_fov


func _process(delta: float) -> void:
	# Exponential approach rather than a constant-factor lerp: the camera settles
	# in the same wall-clock time at 30 fps and at 144 fps. A raw lerp does not,
	# which is how smoothing ends up feeling different on different machines.
	var t: float = 1.0 - exp(-smoothing * delta)
	var parent_yaw: float = get_parent().global_rotation.y if get_parent() is Node3D else 0.0
	_presentation_strength = lerpf(_presentation_strength,
		_presentation_strength_target, 1.0 - exp(-presentation_blend_rate * delta))
	var focus_yaw := 0.0
	var focus_pitch := 0.0
	if is_instance_valid(_presentation_target):
		var to_subject := _presentation_target.global_position - _camera.global_position
		if to_subject.length_squared() > 0.01:
			var flat := Vector2(to_subject.x, to_subject.z).length()
			var desired_yaw := atan2(-to_subject.x, -to_subject.z)
			var yaw_error := wrapf(desired_yaw - yaw, -PI, PI)
			focus_yaw = clampf(yaw_error,
				-deg_to_rad(presentation_max_yaw_degrees),
				deg_to_rad(presentation_max_yaw_degrees)) * _presentation_strength
			var desired_pitch := atan2(to_subject.y, maxf(flat, 0.01))
			var pitch_error := desired_pitch - pitch
			focus_pitch = clampf(pitch_error,
				-deg_to_rad(presentation_max_pitch_degrees),
				deg_to_rad(presentation_max_pitch_degrees)) * _presentation_strength
	rotation.y = lerp_angle(rotation.y, yaw + focus_yaw - parent_yaw, t)
	_pitch_pivot.rotation.x = lerpf(_pitch_pivot.rotation.x, pitch + focus_pitch, t)
	if _presentation_strength_target <= 0.0 and _presentation_strength < 0.005:
		_presentation_target = null
	var target_height: float = _seated_eye_height if _is_seated else (
		first_person_height if is_first_person else third_person_pivot_height)
	_pitch_pivot.position.y = lerpf(_pitch_pivot.position.y, target_height, t)
	var target_shoulder := shoulder_offset * shoulder_side if not is_first_person else 0.0
	_shoulder_current = lerpf(_shoulder_current, target_shoulder, t)
	_pitch_pivot.position.x = _shoulder_current

	var desired: float = 0.0 if is_first_person else _resolve_boom(boom_distance)
	# Pull in fast, extend slowly: a camera that snaps back out as soon as a
	# chair clears will pop. A camera that lingers inside a wall will not.
	var rate: float = 6.0 if desired < _boom_current else 2.5
	_boom_current = lerpf(_boom_current, desired, clampf(rate * delta, 0.0, 1.0))

	_camera_motion_phase = fposmod(_camera_motion_phase + delta * TAU * 0.18, TAU)
	var breathing_offset := sin(_camera_motion_phase) * 0.006 if camera_motion_enabled else 0.0
	_camera.position = Vector3(0.0, breathing_offset, _boom_current)
	_current_fov = lerpf(_current_fov, _target_fov, t)
	_camera.fov = _current_fov
	_update_boom_collapse()


## True when the third-person camera sits inside the character.
func is_boom_collapsed() -> bool:
	return _boom_collapsed


func _update_boom_collapse() -> void:
	var collapsed: bool = not is_first_person and _boom_current < body_clear_distance
	if collapsed == _boom_collapsed:
		return
	_boom_collapsed = collapsed
	boom_collapsed.emit(collapsed)


## Longest boom that does not put the camera inside geometry.
func _resolve_boom(desired: float) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return desired
	var from: Vector3 = _pitch_pivot.global_position
	# The camera sits at +Z in pivot space, i.e. behind the view direction, so
	# the boom extends along the pivot's +Z. (Casting along -Z here pointed the
	# probe out through the front of the player's face and found nothing.)
	var dir: Vector3 = _pitch_pivot.global_transform.basis.z.normalized()
	var motion: Vector3 = dir * desired

	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = camera_radius
	params.shape = sphere
	params.transform = Transform3D(Basis(), from)
	params.motion = motion
	params.collision_mask = collision_mask
	var hit: Array = space.cast_motion(params)
	if hit.is_empty():
		return desired
	var fraction: float = float(hit[0])
	if fraction >= 1.0:
		return desired
	var safe: float = desired * fraction - probe_margin
	# Never collapse to zero: a camera at the pivot is inside the character's
	# head, and a floor this low is worse than a slightly clipped wall.
	return clampf(safe, 0.35, desired)


## Snap rig to the player after a teleport, so the first frame is not a swoop.
func snap_to_target() -> void:
	_presentation_target = null
	_presentation_strength = 0.0
	_presentation_strength_target = 0.0
	var parent_yaw: float = get_parent().global_rotation.y if get_parent() is Node3D else 0.0
	rotation.y = yaw - parent_yaw
	_pitch_pivot.rotation.x = pitch
	_pitch_pivot.position.y = _seated_eye_height if _is_seated else (
		first_person_height if is_first_person else third_person_pivot_height)
	_shoulder_current = shoulder_offset * shoulder_side if not is_first_person else 0.0
	_pitch_pivot.position.x = _shoulder_current
	_boom_current = 0.0 if is_first_person else _resolve_boom(boom_distance)
	_camera.position = Vector3(0.0, 0.0, _boom_current)
	_camera.fov = fov_first_person if is_first_person else fov_third_person
	_current_fov = _camera.fov
	_update_boom_collapse()


func camera() -> Camera3D:
	return _camera


## Where an interaction ray should start: the eye in first person, the pivot in
## third person (which is inside the body, as the view is from behind it).
func eye_position() -> Vector3:
	return _camera.global_position if is_first_person else _pitch_pivot.global_position
