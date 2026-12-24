extends "res://scripts/interaction/openable.gd"
## J & J production-line staff access gate; authorization is a practice-scene
## boundary only and is not a real pharmacy role or security model.


func perform(player: Node, action_id: String) -> Dictionary:
	if action_id in ["open", "close"]:
		if player == null or not player.is_in_group("jj_staff_authorized"):
			return {"ok": false, "reason": "Staff authorization required"}
	return super.perform(player, action_id)
