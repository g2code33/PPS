extends "res://scripts/interaction/interactable.gd"
## Physical prescription prop for the opening reception encounter.
##
## The paper is a real world object and uses the normal InteractionSystem contract.
## This milestone deliberately supplies no medicine, dose, diagnosis, or label data;
## the prop remains ready for the next clinical assessment step.

signal accept_requested(document: Node3D)
signal inspect_requested(document: Node3D)
signal close_inspection_requested(document: Node3D)

var _handover_requested := false
var _handover_in_progress := false
var _handover_ready := false
var _is_carried := false
var _inspection_open := false
var _pad_visual: Node3D


func _ready() -> void:
	interaction_id = "PRESCRIPTION_OPENING_COPY"
	display_name = "Prescription"
	description = "A paper prescription presented for assessment."
	interact_range = 2.25
	aim_cone_deg = 42.0
	priority = 3
	super._ready()
	_pad_visual = get_node_or_null("Pad") as Node3D
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.96, 0.95, 0.89, 1.0)
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _pad_visual != null:
		for mesh in _pad_visual.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = paper
	set_presented_orientation()


func actions() -> Array[Dictionary]:
	if _inspection_open:
		return [make_action("close_inspection", "Close inspection",
			{"prompt": "Close prescription inspection"})]
	if _is_carried:
		return [make_action("inspect", "Inspect prescription")]
	if _handover_ready:
		return [make_action("pick_up", "Receive prescription")]
	if _handover_in_progress:
		return []
	return [make_action("accept", "Accept prescription")]


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"accept":
			if _handover_requested or _handover_in_progress or _handover_ready or _is_carried:
				return {"ok": false, "reason": "prescription already accepted"}
			_handover_requested = true
			accept_requested.emit(self)
			return {"ok": true, "state": "handover started"}
		"pick_up":
			if not _handover_requested or not _handover_ready or _is_carried:
				return {"ok": false, "reason": "prescription is not ready to receive"}
			_is_carried = true
			_handover_in_progress = false
			_handover_ready = false
			return {"ok": true, "state": "prescription received"}
		"inspect":
			if not _is_carried:
				return {"ok": false, "reason": "receive the prescription first"}
			inspect_requested.emit(self)
			return {"ok": true, "state": "inspection opened"}
		"close_inspection":
			if not _inspection_open:
				return {"ok": false, "reason": "inspection is not open"}
			close_inspection_requested.emit(self)
			return {"ok": true, "state": "inspection closed"}
		"put_down":
			return {"ok": false, "reason": "keep the prescription for assessment"}
	return {"ok": false, "reason": "unknown action"}


func is_carryable() -> bool:
	return _handover_requested and _handover_ready and not _is_carried


## The carried-item action is invoked by InteractionSystem only when no world target
## is addressed, keeping E/Interact on the existing single input path.
func activate_when_held(player: Node) -> Dictionary:
	if not _is_carried:
		return {"ok": false, "reason": "prescription is not in hand"}
	return activate(player, "close_inspection" if _inspection_open else "inspect")


func set_handover_in_progress(value: bool) -> void:
	_handover_in_progress = value
	if value:
		_handover_requested = true
		_handover_ready = false
	actions_changed.emit()


func set_handover_ready(value: bool) -> void:
	_handover_ready = value
	if value:
		_handover_requested = true
		_handover_in_progress = false
	actions_changed.emit()


func set_inspection_open(value: bool) -> void:
	_inspection_open = value
	if _pad_visual != null:
		# The imported page lies flat (local XZ). Rotate it to face the existing view
		# during focused inspection, then restore its presented orientation.
		_pad_visual.rotation_degrees.x = 90.0 if value else -90.0
	actions_changed.emit()


func inspection_open() -> bool:
	return _inspection_open


func is_received() -> bool:
	return _is_carried


func handover_ready() -> bool:
	return _handover_ready


func set_presented_orientation() -> void:
	if _pad_visual != null:
		_pad_visual.rotation_degrees.x = -90.0


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.08, 0.0)
