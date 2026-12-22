extends "res://scripts/interaction/interactable.gd"
## Openable — a hinged or sliding part that opens and closes.
##
## Covers the fridge door, the staff-locker doors, the cupboard doors under the
## dispensing counter, the clinical door and the staff door. One class because
## they are all the same verb; what differs is the angle, the axis and the sound
## (there is no sound yet, and none is claimed).
##
## The visual and the state are kept strictly in step: `is_open` is only flipped
## when the target node was found, because a door that reports itself open while
## the mesh has not moved is worse than a door that will not open at all.

## What kind of motion this part makes.
##   "hinge" — rotates about a vertical axis. Doors and cupboard doors.
##   "slide" — translates along `slide_offset`. Drawers, and the fridge tray.
## The two are not interchangeable: a drawer rotated about its own origin swings
## out of the counter like a gate, which looks absurd and is what happens if you
## assume every opening part is a door.
@export var motion: String = "hinge"
## Local translation for `slide` mode, in the part's own frame. Authored per row
## rather than derived from geometry: which face of a drawer is its front is an
## authoring fact, and a heuristic that guesses from the bounding box gets the
## counter's south-facing drawers wrong (their centre is displaced west, not
## south, so "slide away from the body centre" points into the cupboard).
@export var slide_offset: Vector3 = Vector3(0.0, 0.0, 0.35)
## Pivot node to rotate. Resolved by name at ready if left empty, so the common
## case — a furniture part exported as `F07_CUPBOARD_DOOR_A` — needs no setup.
@export var leaf_path: NodePath
## Degrees of travel. 90 for a domestic fridge, 100 for a walk-through door so it
## does not hit the frame on a 90° swing plus tolerance.
@export var swing_degrees: float = 90.0
## Which way it swings. +1 opens away from a right-handed observer on the leaf's
## local +Y, -1 the other way. Set per instance rather than derived: a hinge side
## is an authoring decision, and guessing it from geometry produced doors that
## opened into the wall.
@export var swing_sign: float = 1.0
## Seconds for the full sweep. A fridge door in a real shop takes about a second;
## anything faster reads as a cut.
@export var swing_seconds: float = 0.55
## When true, the object starts open. Used for the clinical room's second leaf.
@export var start_open: bool = false
## Optional: refuse to open while this is false. Carries the reason string.
@export var locked: bool = false
@export var locked_reason: String = "Locked"

var is_open: bool = false
var _linked_leaf: Node3D = null

var _leaf: Node3D = null
var _closed_basis: Basis = Basis()
var _closed_position: Vector3 = Vector3.ZERO
var _tween: Tween = null


func _ready() -> void:
	super._ready()
	if _linked_leaf != null:
		_leaf = _linked_leaf
	elif leaf_path != NodePath():
		_leaf = get_node_or_null(leaf_path) as Node3D
	if _leaf == null:
		# The exported part nodes sit as siblings of the body in the fixtures GLB
		# when instanced, so a plain child search is usually enough. Fall back to
		# the object's own children rather than the whole tree.
		_leaf = _find_leaf(self)
	if _leaf != null:
		_closed_basis = _leaf.transform.basis
		_closed_position = _leaf.transform.origin
		is_open = start_open
		if is_open:
			_leaf.transform = _open_transform()
	else:
		push_warning("Openable '%s' has no leaf node; it will report state without moving"
			% name)


func set_leaf_node(node: Node3D) -> void:
	_linked_leaf = node


func _find_leaf(node: Node) -> Node3D:
	for child in node.get_children():
		if child is Node3D:
			return child as Node3D
	return null


func _axis() -> Vector3:
	# Opening about local +Y is correct for every leaf in this room: the furniture
	# is authored with +Y up and leaves hinged on a vertical edge.
	return Vector3.UP


func actions() -> Array[Dictionary]:
	if locked:
		if is_open:
			return [toggle_action("open", "close", "Open", "Close", true),
				make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name})]
		return [make_action("inspect", "Inspect", {
			"prompt": "Inspect the " + display_name,
			"reason": locked_reason,
		}), make_action("open", "Open", {
			"enabled": false, "reason": locked_reason, "verb": "toggle"})]
	return [
		toggle_action("open", "close", "Open", "Close", is_open),
		make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name}),
	]


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"open":
			return _set_open(true)
		"close":
			return _set_open(false)
		"inspect":
			return {"ok": true, "state": "open" if is_open else "closed"}
	return {"ok": false, "reason": "unknown action"}


func _set_open(want: bool) -> Dictionary:
	if want == is_open:
		return {"ok": true, "state": "already", "open": is_open}
	if _leaf == null:
		# State without motion would make the prompt lie. Refuse, and say why.
		return {"ok": false, "reason": "it will not move"}
	is_open = want
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var target: Transform3D = _open_transform() if want \
		else Transform3D(_closed_basis, _closed_position)
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_leaf, "transform", target, swing_seconds)
	return {"ok": true, "state": "open" if want else "closed", "open": want}


## The transform this part has when fully open.
func _open_transform() -> Transform3D:
	if motion == "slide":
		return Transform3D(_closed_basis, _closed_position + slide_offset)
	var basis := _closed_basis.rotated(_axis(), deg_to_rad(swing_degrees * swing_sign))
	return Transform3D(basis, _closed_position)
