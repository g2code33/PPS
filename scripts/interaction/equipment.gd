extends "res://scripts/interaction/interactable.gd"
## Equipment — something you switch on and read.
##
## Covers the computer, the blood-pressure monitor, the weighing scale, the
## thermometer, the refrigerator's compressor and the stadiometer. All of them
## share the shape: a power state, a reading that appears while they are on, and
## a resource that runs out (a battery, a battery in the sense of "it drains" —
## not a clinical measurement resource).
##
## **This class produces no clinical values.** It returns a *display string* that
## the scene supplies, e.g. "reading: --" or "reading: 000/000". Fabricating a
## plausible blood pressure would be the single most damaging thing this codebase
## could do: a student would learn from a number that means nothing. Real
## measurement belongs to the phase that owns clinical calibration, and the
## placeholder is visibly a placeholder.
##
## The thermometer and BP monitor additionally demonstrate the two non-toggle
## verbs the brief asks for — `use` (a momentary action that starts a cycle) and
## `read` (a contextual action available only after that cycle).

## Verbs this device offers, in display order. Overrides the default set so a
## scale neither claims a "close" nor a "pick up".
@export var power_label: String = "Power"
## What the display shows while off and while on. Both are author-controlled
## strings; nothing is generated.
@export var idle_reading: String = "--"
@export var active_reading: String = "--"
## Seconds a momentary `use` cycle runs before a reading is available. Zero means
## the device has no cycle and `use` acts as a plain toggle.
@export var cycle_seconds: float = 0.0
## True for devices that must be carried to the patient rather than walked to,
## e.g. the handheld thermometer. Carrying is implemented by InteractionSystem;
## this flag is the device's consent.
@export var carryable: bool = false

var is_on: bool = false
var reading: String = ""
## True between a completed cycle and the next use, for devices with a cycle.
var has_reading: bool = false

var _cycle_remaining: float = 0.0


func _ready() -> void:
	super._ready()
	reading = idle_reading


func _process(delta: float) -> void:
	if not is_on or _cycle_remaining <= 0.0:
		return
	_cycle_remaining -= delta
	if _cycle_remaining <= 0.0:
		has_reading = true
		reading = active_reading
		actions_changed.emit()


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cycle_seconds > 0.0:
		# Power-on begins the initial cycle. Once it finishes, "Take a reading"
		# starts a fresh cycle; while one is running the action stays disabled.
		out.append(make_action("power", "Power on" if not is_on else "Power off",
			{"verb": "toggle"}))
		var measuring := _cycle_remaining > 0.0
		out.append(make_action("use", "Take a reading", {
			"enabled": is_on and not measuring,
			"reason": "power it on first" if not is_on
				else "measurement in progress" if measuring else "",
			"hold": false,
		}))
		out.append(make_action("read", "Read the display", {
			"prompt": "Read the " + display_name + " display",
			"enabled": has_reading,
			"reason": "no reading yet" if not has_reading else "",
		}))
	else:
		out.append(make_action("use", "Use", {"verb": "toggle"}))
	out.append(make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name}))
	if carryable:
		out.append(make_action("pick_up", "Pick up"))
	return out


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"power":
			return _toggle_power()
		"use":
			return _start_cycle() if cycle_seconds > 0.0 else _toggle_power()
		"read":
			return _read()
		"inspect":
			return {"ok": true, "on": is_on, "reading": reading}
		"pick_up", "put_down":
			return _handle_carry(action_id)
	return {"ok": false, "reason": "unknown action"}


func _read() -> Dictionary:
	if not has_reading:
		return {"ok": false, "reason": "no reading yet"}
	return {"ok": true, "reading": reading}


func _handle_carry(action_id: String) -> Dictionary:
	if not carryable:
		return {"ok": false, "reason": "fixed in place"}
	return {"ok": true, "carried": action_id == "pick_up"}


func is_carryable() -> bool:
	return carryable


func _toggle_power() -> Dictionary:
	is_on = not is_on
	has_reading = false
	# Invalidate any pending completion before changing state. A powered-off device
	# must never publish the stale cycle, and a later power-on starts a fresh one.
	_cycle_remaining = 0.0
	reading = idle_reading
	if is_on and cycle_seconds > 0.0:
		# Switching on starts the cycle rather than requiring a second press: a
		# student who powers on a thermometer expects it to be getting ready.
		_cycle_remaining = cycle_seconds
		has_reading = false
	elif is_on and cycle_seconds <= 0.0:
		reading = active_reading
	return {"ok": true, "on": is_on, "reading": reading}


func _start_cycle() -> Dictionary:
	if not is_on:
		return {"ok": false, "reason": "power it on first"}
	if _cycle_remaining > 0.0:
		return {"ok": false, "reason": "measurement in progress"}
	_cycle_remaining = cycle_seconds
	has_reading = false
	reading = idle_reading
	return {"ok": true, "on": is_on, "reading": reading, "measuring": true}
