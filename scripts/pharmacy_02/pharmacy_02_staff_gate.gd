extends "res://scripts/interaction/interactable.gd"

@export var barrier_shape: CollisionShape3D
@export var barrier_mesh: MeshInstance3D
@export var is_open: bool = false


func _ready() -> void:
	super._ready()
	_set_open(is_open)


func actions() -> Array[Dictionary]:
	var label := "Close staff gate" if is_open else "Open staff gate"
	return [make_action("toggle_gate", label)]


func perform(_player: Node, action_id: String) -> Dictionary:
	if action_id != "toggle_gate":
		return {"ok": false, "reason": "unknown action"}
	_set_open(not is_open)
	return {"ok": true, "state": "open" if is_open else "closed"}


func _set_open(open: bool) -> void:
	is_open = open
	if barrier_shape != null:
		barrier_shape.set_deferred("disabled", is_open)
	if barrier_mesh != null:
		barrier_mesh.visible = not is_open
	actions_changed.emit()
