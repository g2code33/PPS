extends "res://scripts/interaction/interactable.gd"
## Candidate-only prescription department station.
## The station owns its physical interaction; the director owns sequence state.

@export var station_id: String = ""
@export var sequence_index: int = 0
@export var station_hint: String = ""

func _ready() -> void:
	super._ready()
	add_to_group("jj_prescription_station")

func actions() -> Array[Dictionary]:
	return [make_action("work", "Work", {
		"prompt": "Use %s" % display_name,
		"category": "prescription_workflow",
	})]

func perform(_player: Node, action_id: String) -> Dictionary:
	if action_id != "work":
		return {"ok": false, "reason": "Unknown station action"}
	var flow := get_tree().get_first_node_in_group("jj_prescription_flow")
	if flow == null or not flow.has_method("attempt_station"):
		return {"ok": false, "reason": "Prescription workflow is unavailable"}
	var result: Dictionary = flow.attempt_station(sequence_index, station_id, display_name, station_hint)
	if bool(result.get("ok", false)):
		state["last_used"] = Time.get_ticks_msec()
	return result

func focus_point() -> Vector3:
	return global_position + Vector3.UP * 0.55
