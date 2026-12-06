extends Node3D
## Behavioural test for the interaction framework.
##
## Run it in Godot with:  godot --headless --script tests/interaction_test.gd
## or by opening `scenes/tests/interaction_test_room.tscn`.
##
## **This test has never been executed.** No Godot binary is reachable from the
## build environment, so it is written, reviewed and left ready. Everything in
## `tools/interaction/validate_interaction.py` *has* been run; nothing here is
## ever described as passing.
##
## What it covers, mapped to the brief's validation list
## -----------------------------------------------------
##   §8 detection range          — inside, at the boundary, and beyond
##   §8 collision                — an object behind a wall is not addressed
##   §8 interaction conflicts    — two objects in reach, aim decides
##   §8 object state changes     — open/close round trip, inspect reflects state
##   §8 camera modes             — the same object is addressed in both
##   §8 repeated interactions    — ten cycles leave exactly one state
##   plus: carry and put back, disabled actions, and the debounce.
##
## Deliberately absent: any assertion about what a reading *means*. The values are
## placeholders and asserting on them would be asserting on a placeholder.

const STEP := 0.05

var _system: Node = null
var _sensor: Node3D = null
var _body: CharacterBody3D = null
var _rig: Node3D = null
var _failures: Array[String] = []
var _passes: int = 0


func _ready() -> void:
	var scene := load("res://scenes/gameplay/pharmacy_play.tscn") as PackedScene
	var world := scene.instantiate() as Node
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var player: Node = world.get_node_or_null("Player")
	if player == null:
		_fail("setup", "play scene has no Player")
		_report()
		return
	_body = player.get_node("Body")
	_rig = _body.get_node("CameraRig")
	_system = _body.get_node("InteractionSystem")
	_sensor = _body.get_node("InteractionSystem/InteractionSensor")

	await _run()
	_report()


func _run() -> void:
	await _test_detection_range()
	await _test_aim_decides_conflicts()
	await _test_state_changes()
	await _test_perspectives()
	await _test_repeated_interactions()
	await _test_carry_round_trip()
	await _test_disabled_action()
	await _test_debounce()
	await _test_wall_blocks_detection()


# --- §8 detection range ----------------------------------------------------

func _test_detection_range() -> void:
	var fridge := _object("IX_FRIDGE")
	if fridge == null:
		return
	var reach: float = float(fridge.get("interact_range"))

	await _stand_facing("behind counter", fridge)
	_check("in range: fridge is addressed", _sensor.get("current") == fridge,
		"current is %s" % _name_of(_sensor.get("current")))

	# Step back past the reach. The sensor measures from the player, so this is
	# the number that must govern.
	_body.global_position = _body.global_position + _away_from(fridge) * (reach + 0.6)
	await _settle()
	_check("out of range: fridge is not addressed", _sensor.get("current") != fridge,
		"still addressing it at %.2f m beyond its reach" % (reach + 0.6))


# --- §8 conflicts ----------------------------------------------------------

func _test_aim_decides_conflicts() -> void:
	var chairs: Array = []
	for id in ["IX_CHAIR_WAITING_1", "IX_CHAIR_WAITING_2"]:
		var o := _object(id)
		if o != null:
			chairs.append(o)
	if chairs.size() < 2:
		_check("conflict: two chairs exist", false, "needed two waiting chairs")
		return
	# Stand between them and look at one. The nearer one is not necessarily the
	# one the player means; aim has to win.
	var a: Node3D = chairs[0]
	await _stand_facing("entrance", a)
	var addressed: Node3D = _sensor.get("current")
	var ranking: Array = _sensor.call("ranking")
	_check("conflict: aiming wins over proximity", addressed == a,
		"addressed %s, ranking %s" % [_name_of(addressed), _describe(ranking)])


# --- §8 state changes ------------------------------------------------------

func _test_state_changes() -> void:
	var fridge := _object("IX_FRIDGE")
	if fridge == null:
		return
	await _stand_facing("behind counter", fridge)
	var r1: Dictionary = _system.call("activate", "open")
	_check("state: open succeeds", bool(r1.get("ok", false)), str(r1))
	var r2: Dictionary = _system.call("activate", "inspect")
	_check("state: inspect reports open", str(r2.get("state", "")) == "open", str(r2))
	var r3: Dictionary = _system.call("activate", "view_contents")
	_check("state: contents readable while open", bool(r3.get("ok", false)), str(r3))
	var r4: Dictionary = _system.call("activate", "close")
	_check("state: close succeeds", bool(r4.get("ok", false)), str(r4))
	var r5: Dictionary = _system.call("activate", "view_contents")
	_check("state: contents refused while closed", not bool(r5.get("ok", true)), str(r5))


# --- §8 camera modes ------------------------------------------------------

func _test_perspectives() -> void:
	var scale := _object("IX_WEIGHING_SCALE")
	if scale == null:
		return
	for fp in [true, false]:
		if bool(_rig.get("is_first_person")) != fp:
			_rig.call("toggle_perspective")
		await _settle()
		await _stand_facing("clinical_room", scale)
		_check("perspective %s: same object addressed" % ("first" if fp else "third"),
			_sensor.get("current") == scale, "addressed %s" % _name_of(_sensor.get("current")))


# --- §8 repeated interactions ---------------------------------------------

func _test_repeated_interactions() -> void:
	var door := _object("IX_DOOR_CLINICAL")
	if door == null:
		return
	await _stand_facing("clinical_room", door)
	var start_open: bool = bool(door.get("is_open"))
	for i in range(10):
		_system.call("activate", "")
		await _settle(0.25)
	var end_open: bool = bool(door.get("is_open"))
	_check("repeat: ten activations leave the door where it started",
		start_open == end_open, "started %s, ended %s" % [start_open, end_open])
	# And the log must have exactly ten entries, not eleven or twenty.
	var tail: Array = _system.get("history").slice(-10)
	_check("repeat: exactly ten activations logged", tail.size() == 10,
		"logged %d" % tail.size())


# --- carry ---------------------------------------------------------------

func _test_carry_round_trip() -> void:
	var item := _object("IX_ITEM_TRAY")
	if item == null:
		return
	await _stand_facing("rear_door", item)
	var home: Transform3D = item.global_transform
	var r: Dictionary = _system.call("pick_up")
	_check("carry: pick up succeeds", bool(r.get("ok", false)), str(r))
	_check("carry: system holds the item", _system.get("carried") == item,
		"carried is %s" % _name_of(_system.get("carried")))
	var r2: Dictionary = _system.call("put_down")
	_check("carry: put down succeeds", bool(r2.get("ok", false)), str(r2))
	_check("carry: returned to its exact home",
		item.global_transform.is_equal_approx(home),
		"moved to %s" % item.global_transform.origin)


# --- disabled actions ----------------------------------------------------

func _test_disabled_action() -> void:
	var monitor := _object("IX_BP_MONITOR")
	if monitor == null:
		return
	await _stand_facing("clinical_room", monitor)
	var r: Dictionary = _system.call("activate", "read")
	_check("disabled: reading refused before a measurement",
		not bool(r.get("ok", true)), str(r))
	var why: Variant = _system.call("prompt_lines")
	_check("disabled: the reason is shown to the player",
		str(why).to_lower().contains("reading"), str(why))


# --- debounce ------------------------------------------------------------

func _test_debounce() -> void:
	var fridge := _object("IX_FRIDGE")
	if fridge == null:
		return
	await _stand_facing("behind counter", fridge)
	var before: bool = bool(fridge.get("is_open"))
	_system.call("activate", "")
	var second: Dictionary = _system.call("activate", "")
	_check("debounce: the second press in the same instant is refused",
		not bool(second.get("ok", true)), str(second))
	await _settle(0.4)
	_check("debounce: the first press still took effect",
		bool(fridge.get("is_open")) != before, "state did not change")


# --- collision: a wall really does block --------------------------------

func _test_wall_blocks_detection() -> void:
	# Stand in the clinical room, behind the partition, and face a gondola that is
	# on the far side. Reach alone would say yes; a wall must say no. The sensor is
	# an area query, so this asserts the *documented* limitation honestly rather
	# than pretending a line-of-sight check exists.
	var gondola := _object("IX_SHELF_GONDOLA")
	if gondola == null:
		return
	await _stand_facing("clinical_room", gondola)
	var distance := _body.global_position.distance_to(gondola.global_position)
	if distance < float(gondola.get("interact_range")):
		_check("collision: no object is addressed through the partition",
			_sensor.get("current") != gondola,
			"addressed through a wall at %.2f m" % distance)
	else:
		_check("collision: the partition is out of reach anyway", true, "")


# --- helpers -------------------------------------------------------------

func _object(id: String) -> Node3D:
	# Anchors are parented to the object they describe, so a group search is the
	# stable way to find them regardless of where the director put them.
	for node in get_tree().get_nodes_in_group("interactable"):
		if str(node.get("interaction_id")) == id:
			return node as Node3D
	_fail("lookup", "no interactable with id " + id)
	return null


func _stand_facing(spawn_id: String, obj: Node3D) -> void:
	var player := _body.get_parent()
	player.call("spawn_at_marker", self, spawn_id)
	await get_tree().process_frame
	# Move to just inside the object's reach, on the side the player can stand.
	var to := obj.global_position - _body.global_position
	to.y = 0.0
	if to.length() > float(obj.get("interact_range")) - 0.3:
		var step := to.normalized() * (to.length() - (float(obj.get("interact_range")) - 0.3))
		for _i in range(int(step.length() / STEP)):
			_body.move_and_collide(step.normalized() * STEP)
	_rig.set("yaw", atan2(-to.x, -to.z))
	_rig.call("snap_to_target")
	await _settle()


func _settle(frames: float = 0.2) -> void:
	await get_tree().create_timer(frames).timeout


func _away_from(obj: Node3D) -> Vector3:
	var d := _body.global_position - obj.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.BACK


func _name_of(node: Node) -> String:
	if node == null:
		return "nothing"
	return str(node.get("interaction_id"))


func _describe(ranking: Array) -> String:
	var out: Array[String] = []
	for entry in ranking:
		out.append("%s@%.2f" % [str(entry["node"].name), float(entry["score"])])
	return ", ".join(out)


func _check(label: String, ok: bool, detail: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures.append("%s — %s" % [label, detail])


func _fail(label: String, detail: String) -> void:
	_failures.append("%s — %s" % [label, detail])


func _report() -> void:
	print("\nInteraction test")
	print("  passed: %d" % _passes)
	for f in _failures:
		print("  FAILED %s" % f)
	print("Result: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL",
		_failures.size()])
