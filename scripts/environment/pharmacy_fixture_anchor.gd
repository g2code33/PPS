extends "res://scripts/interaction/interactable.gd"
## Inspect-only environment anchor for a physical fixture without a dedicated
## workflow system. It deliberately makes no clinical or inventory claim.

@export_multiline var result_message: String = ""


func actions() -> Array[Dictionary]:
	return [make_action("inspect", "Inspect")]


func perform(_player: Node, action_id: String) -> Dictionary:
	if action_id != "inspect":
		return {"ok": false, "reason": "unknown action"}
	return {"ok": true, "message": result_message}
