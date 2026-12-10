extends "res://scripts/interaction/interactable.gd"
## CarryItem — a small object the student can pick up, hold and put back.
##
## The thermometer, the BP cuff, a carton, a dispensing tray. What makes an item
## carryable is that its *place* matters: it belongs somewhere, and putting it
## back must restore it exactly there. So the item remembers its home transform
## and refuses to be dropped into geometry.
##
## What this deliberately does not do: decide what the item is for, attach clinical
## meaning to it, or let it be used on a patient. A thermometer that says "20.0"
## would be a lie; this one says nothing at all.

## When true the item may not be returned to its slot (the slot is occupied).
@export var slot_blocked: bool = false

## Where the item lives when it is not being carried. Captured at ready.
var home_transform: Transform3D = Transform3D()
var is_carried: bool = false


func _ready() -> void:
	super._ready()
	home_transform = global_transform


func is_carryable() -> bool:
	return not is_carried


func set_home_transform() -> void:
	home_transform = global_transform


func actions() -> Array[Dictionary]:
	if is_carried:
		return [make_action("put_down", "Put down"),
			make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name})]
	return [make_action("pick_up", "Pick up"),
		make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name})]


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"pick_up":
			is_carried = true
			return {"ok": true, "carried": true}
		"put_down":
			if slot_blocked:
				return {"ok": false, "reason": "nowhere to put it back"}
			is_carried = false
			# Returning to the exact home transform is the whole point: a tray
			# that reappears at the world origin is worse than one that is lost.
			global_transform = home_transform
			return {"ok": true, "carried": false}
		"inspect":
			return {"ok": true, "carried": is_carried}
	return {"ok": false, "reason": "unknown action"}
