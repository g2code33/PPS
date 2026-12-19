extends "res://scripts/interaction/openable.gd"
## Stage 2 candidate-only gate policy. Keeps the existing Openable interaction API;
## this is not a production pharmacy policy or final security design.

func perform(player: Node, action_id: String) -> Dictionary:
	if action_id in ["open", "close"]:
		if player == null or not player.is_in_group("jj_staff_authorized"):
			return {"ok": false, "reason": "Staff authorization required"}
	return super.perform(player, action_id)
