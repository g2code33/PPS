class_name PharmacyPatientActor
extends CharacterBody3D
## Reusable, deterministic walk-up patient. Routes are supplied by the station;
## this actor owns only movement, facing, animation selection and its dialogue anchor.

signal arrived_at_counter(patient_actor: PharmacyPatientActor)
signal exited_pharmacy(patient_actor: PharmacyPatientActor)

const ARRIVE_RADIUS := 0.12
const TURN_EPSILON := 0.035

@export var move_speed: float = 1.65
@export var turn_speed: float = 8.0
@export_range(0.2, 1.0, 0.01) var step_interval := 0.48
@export var head_offset: Vector3 = Vector3(0.0, 1.85, 0.0)
@export var visual_scene: PackedScene
@export var visual_model_path: NodePath = NodePath("VisualModel")
@export var head_anchor_path: NodePath = NodePath("HeadAnchor")
@export var visual_yaw_degrees: float = 180.0
@export var skin_color := Color(0.48, 0.29, 0.19, 1.0)
@export var clothing_color := Color(0.12, 0.34, 0.29, 1.0)
@export var trousers_color := Color(0.12, 0.15, 0.17, 1.0)

var _visual_root: Node3D
var _head_anchor: Marker3D
var _animation_player: AnimationPlayer
var _animation_names: Dictionary = {}
var _waypoints: Array[Vector3] = []
var _waypoint_index := 0
var _face_target := Vector3.ZERO
var _has_face_target := false
var _route_exits := false
var _is_at_counter := false
var _is_exiting := false
var _is_talking := false
var _motion_state := "idle"
var _procedural_time := 0.0
var _step_elapsed := 0.0
var _visual_base_position := Vector3.ZERO


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	_visual_root = get_node_or_null(visual_model_path) as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualModel"
		add_child(_visual_root)
	_head_anchor = get_node_or_null(head_anchor_path) as Marker3D
	if visual_scene != null and _visual_root.get_child_count() == 0:
		var model := visual_scene.instantiate() as Node3D
		if model != null:
			model.name = "CharacterModel"
			model.rotation.y = deg_to_rad(visual_yaw_degrees)
			_visual_root.add_child(model)
	if _visual_root.get_child_count() == 0:
		_build_procedural_humanoid()
	_visual_base_position = _visual_root.position
	_animation_player = _find_animation_player(_visual_root)
	_resolve_animations()
	_play_animation("idle")


func _physics_process(delta: float) -> void:
	_procedural_time += delta
	match _motion_state:
		"walking", "exiting":
			_step_route(delta)
		"turning":
			_turn_to_counter(delta)
		_:
			pass
	_update_procedural_motion()


## Walk the supplied world-space points in order. On a non-exit route the actor
## finishes by facing `face_target` before emitting `arrived_at_counter`.
func walk_path(waypoints: Array[Vector3], face_target: Vector3,
		is_exiting: bool = false) -> void:
	_waypoints.clear()
	for waypoint in waypoints:
		_waypoints.append(waypoint)
	_waypoint_index = 0
	_step_elapsed = 0.0
	_face_target = face_target
	_has_face_target = not is_exiting
	_route_exits = is_exiting
	_is_at_counter = false
	_is_exiting = is_exiting
	_is_talking = false
	if _waypoints.is_empty():
		_finish_route()
		return
	_motion_state = "exiting" if is_exiting else "walking"
	_play_animation("walk")


func get_dialogue_anchor_world_pos() -> Vector3:
	if is_instance_valid(_head_anchor):
		return _head_anchor.global_position
	return global_position + head_offset


func set_talking(is_talking: bool) -> void:
	_is_talking = is_talking
	if _is_at_counter:
		_motion_state = "talk" if is_talking else "idle"
		_play_animation("talk" if is_talking else "idle")


func is_at_counter() -> bool:
	return _is_at_counter


func is_exiting() -> bool:
	return _is_exiting


func is_moving() -> bool:
	return _motion_state in ["walking", "exiting", "turning"]


func current_motion_state() -> String:
	return _motion_state.to_upper()


func _play_footstep() -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_sfx_3d"):
		audio_manager.call("play_sfx_3d", "footstep", global_position, 0.10)


func _step_route(delta: float) -> void:
	if _waypoint_index >= _waypoints.size():
		_finish_route()
		return
	var target := _waypoints[_waypoint_index]
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var offset := flat_target - global_position
	var distance := Vector2(offset.x, offset.z).length()
	if distance <= ARRIVE_RADIUS:
		global_position = flat_target
		_waypoint_index += 1
		if _waypoint_index >= _waypoints.size():
			_finish_route()
		return
	var direction := Vector3(offset.x, 0.0, offset.z).normalized()
	var step := minf(move_speed * delta, distance)
	global_position += direction * step
	if step > 0.0:
		_step_elapsed += delta
		if _step_elapsed >= step_interval:
			_step_elapsed = fmod(_step_elapsed, maxf(step_interval, 0.01))
			_play_footstep()
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	if _motion_state == "walking" and _animation_names.get("walk", "") != "":
		_play_animation("walk")


func _finish_route() -> void:
	if _route_exits:
		_motion_state = "idle"
		_is_talking = false
		exited_pharmacy.emit(self)
		return
	if _has_face_target:
		_motion_state = "turning"
		_play_animation("idle")
		return
	_finish_counter_arrival()


func _turn_to_counter(delta: float) -> void:
	var direction := _face_target - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.0025:
		_finish_counter_arrival()
		return
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	if absf(angle_difference(rotation.y, desired_yaw)) <= TURN_EPSILON:
		rotation.y = desired_yaw
		_finish_counter_arrival()


func _finish_counter_arrival() -> void:
	_motion_state = "idle"
	_is_at_counter = true
	_is_exiting = false
	_play_animation("idle")
	arrived_at_counter.emit(self)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _resolve_animations() -> void:
	_animation_names.clear()
	_animation_names["idle"] = ""
	_animation_names["walk"] = ""
	_animation_names["talk"] = ""
	if _animation_player == null:
		return
	var best_scores := {"idle": 0, "walk": 0, "talk": 0}
	for clip in _animation_player.get_animation_list():
		var normalized := _normalize_clip_name(str(clip))
		var category := ""
		var score := 1
		if "walk" in normalized:
			category = "walk"
			if normalized == "walk" or normalized.ends_with("walk"):
				score = 3
		elif "talk" in normalized or "speaking" in normalized or "speak" in normalized:
			category = "talk"
			if normalized in ["talk", "talking", "speaking"]:
				score = 3
		elif "idle" in normalized or "breathing" in normalized:
			category = "idle"
			if normalized == "idle" or normalized.ends_with("idle"):
				score = 3
		if category != "" and score > int(best_scores[category]):
			_animation_names[category] = str(clip)
			best_scores[category] = score


func _normalize_clip_name(value: String) -> String:
	var result := ""
	for character in value.to_lower():
		if character.is_valid_identifier() or character.is_valid_int():
			result += character
	return result


func _play_animation(category: String) -> void:
	if _animation_player == null:
		return
	var clip := str(_animation_names.get(category, ""))
	if clip.is_empty() or not _animation_player.has_animation(clip):
		return
	if _animation_player.current_animation == clip and _animation_player.is_playing():
		return
	_animation_player.play(clip, 0.2)


func _update_procedural_motion() -> void:
	if not is_instance_valid(_visual_root):
		return
	var has_state_animation := _animation_player != null \
		and not str(_animation_names.get(_motion_state, "")).is_empty()
	if has_state_animation:
		_visual_root.position = _visual_base_position
		return
	var amplitude := 0.018 if _motion_state == "idle" or _motion_state == "talk" else 0.035
	var frequency := 2.0 if _motion_state == "idle" or _motion_state == "talk" else 7.2
	_visual_root.position = _visual_base_position \
		+ Vector3(0.0, sin(_procedural_time * frequency) * amplitude, 0.0)
	if _motion_state == "walking" or _motion_state == "exiting":
		_visual_root.rotation.z = sin(_procedural_time * frequency * 0.5) * 0.025
	else:
		_visual_root.rotation.z = 0.0


func _build_procedural_humanoid() -> void:
	var skin := _make_material(skin_color)
	var clothing := _make_material(clothing_color)
	var trousers := _make_material(trousers_color)
	_add_capsule("Torso", 0.26, 0.78, Vector3(0.0, 1.12, 0.0), clothing)
	_add_capsule("Neck", 0.09, 0.20, Vector3(0.0, 1.58, 0.0), skin)
	_add_sphere("Head", 0.18, Vector3(0.0, 1.78, 0.0), skin)
	_add_sphere("Shoulder_L", 0.13, Vector3(-0.27, 1.43, 0.0), clothing)
	_add_sphere("Shoulder_R", 0.13, Vector3(0.27, 1.43, 0.0), clothing)
	_add_capsule("Arm_L", 0.075, 0.62, Vector3(-0.34, 1.10, 0.0), clothing)
	_add_capsule("Arm_R", 0.075, 0.62, Vector3(0.34, 1.10, 0.0), clothing)
	_add_capsule("Leg_L", 0.105, 0.78, Vector3(-0.13, 0.43, 0.0), trousers)
	_add_capsule("Leg_R", 0.105, 0.78, Vector3(0.13, 0.43, 0.0), trousers)


func _add_capsule(node_name: String, radius: float, height: float,
		local_position: Vector3, material: StandardMaterial3D) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	_add_mesh(node_name, mesh, local_position, material)


func _add_sphere(node_name: String, radius: float, local_position: Vector3,
		material: StandardMaterial3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add_mesh(node_name, mesh, local_position, material)


func _add_mesh(node_name: String, mesh: PrimitiveMesh, local_position: Vector3,
		material: StandardMaterial3D) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = local_position
	instance.material_override = material
	_visual_root.add_child(instance)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	return material
