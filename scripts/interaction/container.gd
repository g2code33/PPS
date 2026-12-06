extends "res://scripts/interaction/interactable.gd"
## Container — something you open to look inside, and that knows what is in it.
##
## This is the class that makes "medicine containers", "drawers" and "the fridge"
## the same kind of thing without pretending they are the same object: a container
## has contents, a capacity and an open/closed state. It does not know what the
## contents *mean*. Names are physical labels ("carton, 200 mg") supplied by the
## scene data, never clinical advice, and nothing here evaluates them.
##
## Deliberately omitted: quantities, expiry logic, stock rules, dispensing. Those
## are the dispensing system's job (a later phase) and putting them here would be
## exactly the "one large script" this framework exists to avoid.

## Item labels as they appear physically. Empty means the container is empty,
## which is a legitimate and common state.
@export var contents: PackedStringArray = PackedStringArray()
## How many distinct item labels it can hold. Zero means unlimited.
@export var capacity: int = 0
@export var is_open: bool = false
## A fridge stays cold; a drawer does not. Recorded because the *prompt* should
## not promise cold storage for a cupboard, and because a later phase will want
## it. Nothing acts on it here.
@export var is_cold: bool = false

var _items: Array[String] = []


func _ready() -> void:
	super._ready()
	for entry in contents:
		_items.append(str(entry))


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		toggle_action("open", "close", "Open", "Close", is_open),
		make_action("inspect", "Inspect", {"prompt": "Inspect the " + display_name}),
	]
	if is_open:
		out.append(make_action("view_contents", "Look inside", {
			"prompt": "Look inside the " + display_name,
			"enabled": not _items.is_empty(),
			"reason": "empty" if _items.is_empty() else "",
		}))
	return out


func perform(_player: Node, action_id: String) -> Dictionary:
	match action_id:
		"open":
			is_open = true
			return {"ok": true, "state": "open", "count": _items.size()}
		"close":
			is_open = false
			return {"ok": true, "state": "closed"}
		"inspect":
			return {"ok": true, "state": "open" if is_open else "closed",
				"count": _items.size(), "cold": is_cold}
		"view_contents":
			if not is_open:
				return {"ok": false, "reason": "closed"}
			return {"ok": true, "items": _items.duplicate(), "count": _items.size()}
	return {"ok": false, "reason": "unknown action"}


## Take one label out. Exposed for the pick-up path and for tests; a later
## dispensing phase will call it rather than reaching into `_items`.
func take(index: int = -1) -> String:
	if _items.is_empty():
		return ""
	var i: int = index if index >= 0 and index < _items.size() else _items.size() - 1
	var item: String = _items[i]
	_items.remove_at(i)
	actions_changed.emit()
	return item


## Put one label back. Refuses past capacity, because a container that silently
## grows is a container whose contents cannot be trusted.
func put(label: String) -> bool:
	if capacity > 0 and _items.size() >= capacity:
		return false
	_items.append(label)
	actions_changed.emit()
	return true


func item_count() -> int:
	return _items.size()


func items() -> Array[String]:
	return _items.duplicate()
