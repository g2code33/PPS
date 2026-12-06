extends Node3D
## Interactable — the base class every interactive object in PPS descends from.
##
## Design rule this base exists to enforce
## ---------------------------------------
## An object declares **what it can do**; it does not decide *when* it is asked,
## *how* it is asked, or *who* is asking. Detection lives in `InteractionSensor`,
## arbitration in `InteractionSystem`, presentation in `InteractionPrompt`, and
## input in `InputRouter`. A new interactive object is therefore a subclass with a
## list of actions, not a new branch in a central script. If adding a fridge ever
## requires editing four files, this design has failed and the person adding it
## should say so rather than do it.
##
## The action list
## ---------------
## `actions()` returns an ordered list of dictionaries. Each entry is a complete
## description of one verb:
##
##     {
##       "id": "open",                  # unique within this object
##       "label": "Open",               # imperative, shown on the prompt
##       "prompt": "Open the fridge",   # optional longer line; defaults to label
##       "enabled": true,               # false = visible but refused (see why())
##       "reason": "",                  # shown when disabled
##       "verb": "toggle",              # optional: "toggle" flips enabled state
##       "hold": false,                 # optional: requires a held press
##       "category": "container",       # optional: grouping for future filtering
##     }
##
## Objects that can be taken and put back override `is_carryable()` and declare
## `pick_up` / `put_down`. The system supplies the carrying itself; the object
## only has to say whether it consents, because the freezer is not a carry-on.
##
## Everything is observable
## ------------------------
## `interacted` fires on every successful activation with the action id and what
## changed. That is the seam a later assessment engine hooks into; nothing here
## knows that such a thing might exist.

## Emitted after an action runs successfully.
## `result` is a small dictionary: action, state, and whatever the object wants
## a listener to know. Carries no clinical meaning by design.
signal interacted(id: String, result: Dictionary)
## Emitted when the highlighted/available state changes, so a prompt can refresh
## without polling every frame.
signal actions_changed

@export_group("Identity")
## Stable id for tests, save files and telemetry. Never change it once shipped.
@export var interaction_id: String = ""
## Shown above the action list, e.g. "Refrigerator". Students read this, so it is
## a plain noun, not an asset name.
@export var display_name: String = "Object"
## One short line of context. Kept to a single sentence on purpose: a paragraph
## in world space is unreadable at 1.6 m and unreadable again at 2.6 m.
@export_multiline var description: String = ""

@export_group("Reach")
## Distance from the *player* (not the camera) at which this can be used.
## Overridden per object because a fridge door and a shelf bay are not the same
## kind of reach.
@export var interact_range: float = 1.60
## Half-angle of the cone, in degrees, that counts as "looking at it". A cone
## rather than a ray: a ray demands pixel accuracy, and at 1.6 m an object 40 cm
## wide subtends about 14° — a 30° half-angle is forgiving without being psychic.
@export var aim_cone_deg: float = 35.0
## Priority when two objects are both in range and in view. Higher wins. Used to
## break ties like "the fridge door and the fridge body", never to hide objects.
@export var priority: int = 0

@export_group("Behaviour")
## When false, the object is scenery: it can still be detected and inspected but
## never activated. Useful for a shelf that is populated later.
@export var enabled: bool = true

## Free-form state. Deliberately a dictionary rather than a class: interaction
## state is presentation-level ("is the door open"), and promoting it to a typed
## resource invites gameplay logic to move in here.
var state: Dictionary = {}

var _last_result: Dictionary = {}


func _ready() -> void:
	add_to_group("interactable")
	if interaction_id == "":
		push_warning("Interactable at %s has no interaction_id" % get_path())


# --- contract ---------------------------------------------------------------

## The verbs this object offers right now, in display order. Subclasses override.
## The base offers nothing: an interactable with no actions is a bug, not scenery.
func actions() -> Array[Dictionary]:
	return []


## True when this object may be carried. Carrying is a system concern; consent is
## an object concern.
func is_carryable() -> bool:
	return false


## Called by InteractionSystem once the action has been chosen. The default
## implementation runs `perform()`, records the result and emits. Subclasses
## override `perform()` rather than this, so the signal cannot be forgotten.
func activate(player: Node, action_id: String) -> Dictionary:
	var entry := _action_entry(action_id)
	if entry.is_empty():
		return _fail(action_id, "unknown action")
	if not bool(entry.get("enabled", true)):
		return _fail(action_id, str(entry.get("reason", "not available")))

	var result := perform(player, action_id)
	result["action"] = action_id
	if not result.has("ok"):
		result["ok"] = true
	_last_result = result
	_after_action(action_id, result)
	actions_changed.emit()
	interacted.emit(action_id, result)
	return result


## Subclasses do the work here. Return a dictionary; `ok` defaults to true.
func perform(_player: Node, _action_id: String) -> Dictionary:
	return {"ok": false, "reason": "nothing to do"}


# --- helpers for subclasses -------------------------------------------------

## A ready-made action entry. Subclasses build their lists from this so the
## dictionary shape lives in exactly one place.
func make_action(id: String, label: String, extra: Dictionary = {}) -> Dictionary:
	var entry := {
		"id": id,
		"label": label,
		"prompt": extra.get("prompt", label),
		"enabled": bool(extra.get("enabled", true)),
		"reason": str(extra.get("reason", "")),
		"verb": str(extra.get("verb", "")),
		"hold": bool(extra.get("hold", false)),
		"category": str(extra.get("category", "")),
	}
	return entry


## The action a toggle currently offers, already resolved to the right verb.
## `open`/`close` pairs are the most common shape in this room, so it is built in.
func toggle_action(open_id: String, close_id: String,
		open_label: String, close_label: String, is_open: bool) -> Dictionary:
	var id: String = close_id if is_open else open_id
	var label: String = close_label if is_open else open_label
	return make_action(id, label, {"verb": "toggle"})


## World-space point a prompt should sit above and a sensor should measure to.
## Default is the node origin; objects with an offset visual override it.
func focus_point() -> Vector3:
	return global_position


## Human-readable explanation of why an action is unavailable. Empty when it is.
func why_unavailable(action_id: String) -> String:
	for entry in actions():
		if entry["id"] == action_id:
			return str(entry.get("reason", ""))
	return "not available"


func _action_entry(action_id: String) -> Dictionary:
	for entry in actions():
		if entry["id"] == action_id:
			return entry
	return {}


## Hook for subclasses that need to react to any action (e.g. close a lid when a
## compartment inside it is emptied). Empty by default rather than abstract,
## because most objects do not need it and an abstract method in six subclasses
## is six pieces of dead code.
func _after_action(_action_id: String, _result: Dictionary) -> void:
	pass


func _fail(action_id: String, reason: String) -> Dictionary:
	var result := {"ok": false, "reason": reason, "action": action_id}
	interacted.emit(action_id, result)
	return result
