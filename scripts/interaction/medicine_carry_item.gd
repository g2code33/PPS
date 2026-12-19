extends "res://scripts/interaction/carry_item.gd"
## A shelf package temporarily removed for a dispensing selection.

@export var inventory: Node
@export var batch_id: String = ""
@export var medicine_id: String = ""


func perform(player: Node, action_id: String) -> Dictionary:
	if inventory == null or batch_id == "":
		return {"ok": false, "reason": "inventory batch unavailable"}
	if action_id == "pick_up":
		var movement: Dictionary = inventory.call("deduct", batch_id, 1,
			"picked_for_dispensing", "Picked from the shelf for practice")
		if movement.is_empty():
			return {"ok": false, "reason": "no stock available"}
		return super.perform(player, action_id)
	if action_id == "put_down":
		if slot_blocked:
			return {"ok": false, "reason": "nowhere to put it back"}
		var movement: Dictionary = inventory.call("receive", batch_id, 1,
			"Returned after shelf selection")
		if movement.is_empty():
			return {"ok": false, "reason": "could not return item to stock"}
		return super.perform(player, action_id)
	return super.perform(player, action_id)
