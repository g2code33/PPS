extends "res://scripts/interaction/interactable.gd"
## Seat — a chair or bench the student can sit on and stand up from.
##
## Sitting is a **state change only** in this phase. `perform()` records that the
## seat is occupied and returns the eye height a listener would use; it does not
## move the camera and it does not suspend movement. Wiring those to the rig is a
## two-line job once the behaviour can actually be watched on screen, and this
## comment said the opposite until that was checked against the code — a class
## describing behaviour it does not have is worse than one with no comment.
##
## There is no posture animation yet and none is claimed: the character keeps its
## idle pose.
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


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"sit":
			is_occupied = true
			return {"ok": true, "seated": true, "eye_height": seat_height + 0.75}
		"stand":
			is_occupied = false
			return {"ok": true, "seated": false}
		"inspect":
			return {"ok": true, "seat_height": seat_height, "occupied": is_occupied}
	return {"ok": false, "reason": "unknown action"}
