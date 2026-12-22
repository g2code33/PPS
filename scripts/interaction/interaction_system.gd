extends Node3D
## InteractionSystem — the single arbiter between "the player pressed use" and
## "an object did something".
##
## Why one arbiter
## ---------------
## Two independent paths that both react to `interact` is the classic source of
## the "door opened twice" bug, and it is invisible until someone adds a second
## input source (a touch button, a controller prompt) and suddenly every object
## fires twice. So there is exactly one consumer of the intent, exactly one place
## that decides which object is addressed, and exactly one place that records the
## result.
##
## What it owns
## ------------
##   * the addressed object (delegated to InteractionSensor, but *held* here so
##     the prompt and the activation can never disagree);
##   * carrying: which object, if any, is in hand;
##   * the result log used by tests and by the debug overlay.
##
## What it deliberately does not own
## ---------------------------------
##   * what an action means — that is the object's `perform()`;
##   * whether the player is close enough — that is the sensor;
##   * any input device — that is InputRouter;
##   * clinical rules of any kind. There are none in this file and none belong.

## Emitted when the addressed object changes. Carries null when nothing is in
## reach, so listeners never need a separate "nothing" signal.
signal target_changed(target: Node3D)
## Emitted with the object's action list whenever it changes, for the prompt.
signal prompt_changed(target: Node3D, actions: Array)
## Emitted after activation, for the HUD, the debug overlay and tests.
signal action_completed(target: Node3D, action_id: String, result: Dictionary)
## Emitted when the carried object changes (null when hands are empty).
signal carrying_changed(object: Node3D)

## The interaction range multiplier applied to every object. Kept here rather
## than in the objects so a "reach" accessibility option can widen everything at
## once without editing 24 scenes.
@export var reach_scale: float = 1.0:
	set(value):
		reach_scale = clampf(value, 0.25, 4.0)
		_apply_reach_scale()
## When true, every addressed object's actions are prefixed with its display name
## in the prompt ("Open the refrigerator door" rather than "Open"). Clearer for
## students, wordier for a HUD; on by default because clarity is the point.
@export var qualified_prompts: bool = true
## Refuse a new activation until the previous one has finished animating. Guards
## against a held key or a double-tap firing an open/close pair instantly.
@export var debounce_seconds: float = 0.18

## Injected by the player assembly.
var sensor: Node3D = null
var player: Node3D = null
## Where a carried object is parented. A node in front of the player's chest.
var carry_anchor: Node3D = null

## The object currently addressed, or null.
var target: Variant = null
## The object in hand, or null.
var carried: Node3D = null

## Append-only log of the last N activations: {target, action, ok, reason}.
## Tests read this instead of guessing from node state.
var history: Array[Dictionary] = []

var _cooldown: float = 0.0
var _prompted: Node3D = null
var _prompted_actions: Array = []


func _ready() -> void:
	_apply_reach_scale()
	call_deferred("_validate_dependencies")


func _apply_reach_scale() -> void:
	if sensor != null:
		sensor.set("reach_scale", reach_scale)


func _validate_dependencies() -> void:
	if sensor == null:
		push_error("InteractionSystem: sensor not injected")
	else:
		_apply_reach_scale()


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	if sensor == null:
		return
	var candidate: Variant = sensor.get("current")
	if candidate != target:
		_set_target(candidate)
	elif candidate != null and candidate.actions() != _prompted_actions:
		# The object changed its own state (a drawer closed by a script). Only the
		# prompt needs to hear about it; the target is unchanged.
		_prompted_actions = candidate.actions()
		prompt_changed.emit(candidate, _prompted_actions)


func _set_target(candidate: Node3D) -> void:
	target = candidate
	_prompted = candidate
	_prompted_actions = candidate.actions() if candidate != null else []
	target_changed.emit(candidate)
	prompt_changed.emit(candidate, _prompted_actions)


# --- the intent surface -----------------------------------------------------
# InputRouter calls exactly these. A touch button later calls the same two
# methods and inherits debouncing, arbitration and logging for free.

## Activate the addressed object. `action_id` may be empty, meaning "the object's
## first enabled action" — which is what a single Use key means.
func activate(action_id: String = "") -> Dictionary:
	if _cooldown > 0.0:
		return {"ok": false, "reason": "busy", "action": action_id}
	if target == null:
		return _activate_carried_when_unaddressed(action_id)
	if not _target_is_addressable():
		_set_target(null)
		return _activate_carried_when_unaddressed(action_id)

	var entry := _resolve_entry(target, action_id)
	if entry.is_empty():
		return {"ok": false, "reason": "no available action", "action": action_id}
	var resolved: String = str(entry["id"])

	# Revalidation above uses the same scaled sensor rules as target selection.
	_cooldown = debounce_seconds
	var result: Dictionary = target.call("activate", player, resolved)
	var record := {
		"target": target.name,
		"target_id": str(target.get("interaction_id")),
		"action": resolved,
		"ok": bool(result.get("ok", false)),
		"reason": str(result.get("reason", "")),
		"carried": carried != null,
	}
	history.append(record)
	if history.size() > 64:
		history.pop_front()
	action_completed.emit(target, resolved, result)
	_prompted_actions = target.actions()
	prompt_changed.emit(target, _prompted_actions)
	return result


func _activate_carried_when_unaddressed(action_id: String) -> Dictionary:
	if carried == null or not is_instance_valid(carried) \
			or not carried.has_method("activate_when_held"):
		return {"ok": false, "reason": "nothing in reach", "action": action_id}
	if _cooldown > 0.0:
		return {"ok": false, "reason": "busy", "action": action_id}
	_cooldown = debounce_seconds
	var item := carried
	var result: Dictionary = item.call("activate_when_held", player)
	var resolved := str(result.get("action", "inspect"))
	var record := {
		"target": item.name,
		"target_id": str(item.get("interaction_id")),
		"action": resolved,
		"ok": bool(result.get("ok", false)),
		"reason": str(result.get("reason", "")),
		"carried": true,
	}
	history.append(record)
	if history.size() > 64:
		history.pop_front()
	action_completed.emit(item, resolved, result)
	return result


## Take the addressed object, if it consents. Returns the result dictionary.
func pick_up() -> Dictionary:
	if target == null:
		return {"ok": false, "reason": "nothing in reach"}
	if not _target_is_addressable():
		_set_target(null)
		return {"ok": false, "reason": "nothing in reach"}
	if carried != null:
		return {"ok": false, "reason": "hands are full"}
	if not bool(target.call("is_carryable")):
		return {"ok": false, "reason": "this cannot be picked up"}
	var result: Dictionary = target.call("activate", player, "pick_up")
	if bool(result.get("ok", false)):
		carried = target
		_attach(carried)
		carrying_changed.emit(carried)
	return result


func _target_is_addressable() -> bool:
	return sensor != null and sensor.has_method("can_address") \
		and bool(sensor.call("can_address", target as Node3D))


func pick_up_specific(obj: Node3D) -> Dictionary:
	if obj == null or not is_instance_valid(obj):
		return {"ok": false, "reason": "item no longer exists"}
	if carried != null:
		return {"ok": false, "reason": "hands are full"}
	if carry_anchor == null:
		return {"ok": false, "reason": "carry anchor unavailable"}
	if not bool(obj.call("is_carryable")):
		return {"ok": false, "reason": "this cannot be picked up"}
	var result: Dictionary = obj.call("activate", player, "pick_up")
	if bool(result.get("ok", false)):
		carried = obj
		_attach(carried)
		carrying_changed.emit(carried)
		action_completed.emit(obj, "pick_up", result)
	return result


## Put the carried object down. `where` defaults to the object's own put_down
## action, which decides whether it returns to its slot or drops at the feet.
func put_down() -> Dictionary:
	if carried == null:
		return {"ok": false, "reason": "hands are empty"}
	var obj := carried
	var result: Dictionary = obj.call("activate", player, "put_down")
	if bool(result.get("ok", false)):
		_detach(obj)
		carried = null
		carrying_changed.emit(null)
	return result


# --- queries ----------------------------------------------------------------

## The action list to show, already filtered to what is currently possible and
## already qualified with the object's name. This is the only place a prompt
## should get its text.
func prompt_lines() -> Array[String]:
	var out: Array[String] = []
	if target == null:
		return out
	for entry in target.actions():
		var prompt := str(entry.get("prompt", entry["label"]))
		# An entry that supplies its own full prompt keeps it; one that only has a
		# verb gets the object's name composed in.
		var line := prompt if prompt != str(entry["label"]) \
			else _qualified(target, str(entry["label"]))
		if not bool(entry.get("enabled", true)):
			# Disabled actions are still *listed* while the object is addressed:
			# "Locked" is information, and hiding it teaches nothing.
			var why := str(entry.get("reason", ""))
			out.append("%s — %s" % [line, why] if why != "" else line)
			continue
		out.append(line)
	return out


func prompt_for_target() -> String:
	if target == null:
		return ""
	var name := str(target.get("display_name"))
	for entry in target.actions():
		if bool(entry.get("enabled", true)):
			return "%s: %s" % [name, entry["label"]]
	return name


## Compose the line a student actually reads.
##
## The object supplies a verb phrase ("Open"), and its `display_name` supplies the
## noun ("refrigerator door"). Joining them here — rather than asking every object
## to author a full sentence for every state — is what keeps 24 objects from
## carrying 24 nearly-identical strings that will drift apart.
##
## The join is deliberately dumb: an object that needs a sentence rather than a
## verb phrase sets its own `prompt` on the action and passes it through.
func _qualified(node: Node3D, label: String) -> String:
	if not qualified_prompts:
		return label
	var subject := str(node.get("display_name")).strip_edges()
	if subject == "":
		return label
	# "Open" + "refrigerator door" -> "Open the refrigerator door"; "Inspect the
	# computer monitor" already contains its noun, so leave it alone.
	if label.to_lower().contains(subject.to_lower()):
		return label
	var first := label.split(" ", true, 1)[0].to_lower()
	var needs_the := first in ["open", "close", "use", "inspect", "read", "pick", "take"]
	return "%s the %s" % [label, subject] if needs_the else "%s %s" % [label, subject]


func _resolve_entry(node: Node3D, action_id: String) -> Dictionary:
	var entries: Array = node.actions()
	if action_id != "":
		for entry in entries:
			if str(entry["id"]) == action_id:
				return entry
		return {}
	for entry in entries:
		if bool(entry.get("enabled", true)):
			return entry
	return {}


# --- carrying ---------------------------------------------------------------

func _attach(obj: Node3D) -> void:
	# Reparenting keeps the object's world transform by default, which for a
	# carried item is wrong: it must snap to the hand. `reparent` with
	# keep_global_transform = false does that in one call and keeps the original
	# parent recorded so put_down can restore it exactly.
	if carry_anchor == null:
		return
	var original: Variant = null
	if obj.has_meta("carry_origin"):
		original = obj.get_meta("carry_origin")
	if original == null:
		obj.set_meta("carry_origin", obj.get_parent())
	obj.reparent(carry_anchor, false)
	obj.position = Vector3.ZERO
	obj.set_meta("carried", true)
	_set_carried_visual(obj, true)


func _detach(obj: Node3D) -> void:
	var original: Node = null
	if obj.has_meta("carry_origin"):
		original = obj.get_meta("carry_origin")
	if original != null and is_instance_valid(original):
		obj.reparent(original, true)
	obj.remove_meta("carried")
	_set_carried_visual(obj, false)


func _set_carried_visual(obj: Node3D, is_carried: bool) -> void:
	# A carried object must not collide with the player, and must leave the
	# Interactable layer so it cannot be re-targeted while in hand. Both are
	# achieved by moving it to the HeldObject layer (bit 6) and clearing its mask.
	if obj is CollisionObject3D:
		var body := obj as CollisionObject3D
		if is_carried:
			body.set_meta("layer_before", body.collision_layer)
			body.set_meta("mask_before", body.collision_mask)
			body.collision_layer = 32      # layer 6: HeldObject
			body.collision_mask = 0
		else:
			body.collision_layer = int(body.get_meta("layer_before", 4))
			body.collision_mask = int(body.get_meta("mask_before", 1))
	for child in obj.find_children("*", "CollisionObject3D", true, false):
		var body := child as CollisionObject3D
		if is_carried:
			body.set_meta("layer_before", body.collision_layer)
			body.set_meta("mask_before", body.collision_mask)
			body.collision_layer = 32
			body.collision_mask = 0
		else:
			body.collision_layer = int(body.get_meta("layer_before", 4))
			body.collision_mask = int(body.get_meta("mask_before", 1))
