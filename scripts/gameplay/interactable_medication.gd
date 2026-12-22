class_name InteractableMedication
extends Node3D
## Reusable metadata/highlight component for a shelf or tray medicine prop.
## Attach this script directly to an Area3D or StaticBody3D root (both inherit
## Node3D) with a CollisionShape3D and a child MeshInstance3D.

@export var drug_id: String = "amoxicillin"
@export var display_name: String = "Amoxicillin 500mg"
@export var strength: String = "500mg"
@export var dosage_form: String = "Capsules"
@export var batch_number: String = "LOT-2026A"
@export var expiry_date: String = "2028-09"
@export var is_expired: bool = false
@export var brand_name: String = ""
@export var visual_path: NodePath = NodePath("")
@export_range(1.0, 1.12, 0.005) var highlight_scale: float = 1.035
@export var highlight_emission: Color = Color(0.12, 0.82, 0.48, 1.0)

var _visual: MeshInstance3D
var _base_scale: Vector3 = Vector3.ONE
var _base_overrides: Array[Material] = []
var _highlighted := false
var _highlight_tween: Tween
var _home_parent: Node
var _home_transform := Transform3D.IDENTITY
var _home_layer := 4
var _home_mask := 1


func _ready() -> void:
	add_to_group("interactable_medication")
	_home_parent = get_parent()
	_home_transform = global_transform
	var collision_object := _collision_object()
	if collision_object != null:
		_home_layer = collision_object.collision_layer
		_home_mask = collision_object.collision_mask
	_visual = get_node_or_null(visual_path) as MeshInstance3D if not visual_path.is_empty() else null
	var visual_owner: Object = self
	if _visual == null and visual_owner is MeshInstance3D:
		_visual = visual_owner as MeshInstance3D
	if _visual == null:
		var visual_nodes := find_children("*", "MeshInstance3D", true, false)
		if not visual_nodes.is_empty():
			_visual = visual_nodes[0] as MeshInstance3D
	if _visual != null:
		_base_scale = _visual.scale
		_capture_surface_materials()
	if drug_id.strip_edges().is_empty():
		push_warning("InteractableMedication '%s' has no FormularyDatabase drug_id." % name)


func get_prompt_text() -> String:
	return "[LMB] Pick Up %s  •  [R] Inspect Label" % display_name


func play_pickup_sound() -> void:
	_play_spatial_sound("bottle_pickup", global_position)


func play_place_sound(world_position: Vector3) -> void:
	_play_spatial_sound("bottle_place", world_position)


func _play_spatial_sound(cue_id: String, world_position: Vector3) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_sfx_3d"):
		audio_manager.call("play_sfx_3d", cue_id, world_position)


func get_label_data() -> Dictionary:
	return {
		"drug_id": drug_id.strip_edges().to_lower(),
		"display_name": display_name,
		"brand_name": brand_name,
		"strength": strength,
		"dosage_form": dosage_form,
		"batch_number": batch_number,
		"expiry_date": expiry_date,
		"is_expired": is_expired,
	}


func set_highlighted(active: bool) -> void:
	if _highlighted == active:
		return
	_highlighted = active
	if _visual == null:
		return
	if _highlight_tween != null and _highlight_tween.is_running():
		_highlight_tween.kill()
	if active:
		_apply_emission_highlight()
	else:
		_restore_surface_materials()
	_highlight_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_highlight_tween.tween_property(
		_visual,
		"scale",
		_base_scale * (highlight_scale if active else 1.0),
		0.12,
	)


func set_physics_enabled(enabled: bool) -> void:
	var collision_object := _collision_object()
	if collision_object == null:
		return
	if enabled:
		collision_object.collision_layer = _home_layer
		collision_object.collision_mask = _home_mask
	else:
		collision_object.collision_layer = 0
		collision_object.collision_mask = 0


func restore_to_home() -> void:
	set_highlighted(false)
	if is_instance_valid(_home_parent) and get_parent() != _home_parent:
		reparent(_home_parent, true)
	global_transform = _home_transform
	set_physics_enabled(true)


func capture_home_transform() -> void:
	_home_parent = get_parent()
	_home_transform = global_transform
	var collision_object := _collision_object()
	if collision_object != null:
		_home_layer = collision_object.collision_layer
		_home_mask = collision_object.collision_mask


func _collision_object() -> CollisionObject3D:
	var owner: Object = self
	return owner as CollisionObject3D if owner is CollisionObject3D else null


func _capture_surface_materials() -> void:
	_base_overrides.clear()
	if _visual.mesh == null:
		return
	for surface_index in _visual.mesh.get_surface_count():
		_base_overrides.append(_visual.get_surface_override_material(surface_index))


func _apply_emission_highlight() -> void:
	if _visual.mesh == null:
		return
	for surface_index in _visual.mesh.get_surface_count():
		var source := _visual.get_active_material(surface_index)
		if source is StandardMaterial3D:
			var highlighted := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
			highlighted.emission_enabled = true
			highlighted.emission = highlight_emission
			highlighted.emission_energy_multiplier = 0.45
			_visual.set_surface_override_material(surface_index, highlighted)


func _restore_surface_materials() -> void:
	if _visual.mesh == null:
		return
	for surface_index in mini(_visual.mesh.get_surface_count(), _base_overrides.size()):
		_visual.set_surface_override_material(surface_index, _base_overrides[surface_index])
