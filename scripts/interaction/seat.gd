extends "res://scripts/interaction/interactable.gd"
## Seat — a chair or bench the student can sit on and stand up from.
##
## Sitting delegates the posture, camera and movement lock to PlayerController.
##
## Deliberately absent: any notion of who may sit, resting, waiting, or comfort.

## Height of the seated eye above the seat, in metres. A chair seat is 0.45 m and
## a sitting eye is about 0.75 m above it.
@export var seat_height: float = 0.45
@export var occupant_id: String = ""

var is_occupied: bool = false


func actions() -> Array[Dictionary]:
	if is_occupied:
		return [make_action("stand", "Stand up"),
			make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name})]
	return [make_action("sit", "Sit down"),
		make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name})]


func perform(player: Node, action_id: String) -> Dictionary:
	match action_id:
		"sit":
			if not player.has_method("sit_at"):
				return {"ok": false, "reason": "player cannot sit"}
			var result: Dictionary = player.call("sit_at", self, seat_height + 0.75)
			if not bool(result.get("ok", false)):
				return result
			is_occupied = true
			return {"ok": true, "seated": true, "eye_height": seat_height + 0.75}
		"stand":
			if not player.has_method("stand_from_seat"):
				return {"ok": false, "reason": "player cannot stand"}
			var result: Dictionary = player.call("stand_from_seat")
			if not bool(result.get("ok", false)):
				return result
			is_occupied = false
			return {"ok": true, "seated": false}
		"inspect":
			return {"ok": true, "seat_height": seat_height, "occupied": is_occupied}
	return {"ok": false, "reason": "unknown action"}
