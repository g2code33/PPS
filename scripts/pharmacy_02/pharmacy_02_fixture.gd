extends "res://scripts/interaction/interactable.gd"

@export var action_id: String = "inspect"
@export var action_label: String = "Inspect"
@export_multiline var result_message: String = ""


func _ready() -> void:
	super._ready()


func actions() -> Array[Dictionary]:
	return [make_action(action_id, action_label)]


func perform(_player: Node, requested_action: String) -> Dictionary:
	if requested_action != action_id:
		return {"ok": false, "reason": "unknown action"}
	return {"ok": true, "message": result_message}
