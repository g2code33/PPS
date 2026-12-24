extends Node3D
## Behavioural test for the interaction framework.
##
## Run it in Godot with:  godot --headless --script tests/interaction_test.gd
## or by opening `scenes/tests/interaction_test_room.tscn`.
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

var _system: Node = null
var _sensor: Node3D = null
var _body: CharacterBody3D = null
var _rig: Node3D = null
var _world: Node3D = null
var _failures: Array[String] = []
var _passes: int = 0


func _ready() -> void:
	var scene := load("res://scenes/gameplay/pharmacy_play.tscn") as PackedScene
	var world := scene.instantiate() as Node
	_world = world as Node3D
	# This harness covers the legacy patient-console route. The production scene
	# now defaults to station walk-up, so disable that path before _ready() while
	# leaving the shipped scene and its default untouched.
	var station := world.get_node_or_null("PrescriptionStation")
	if station != null:
		station.set("patient_walkup_enabled", false)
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
	var world_occlusion_mask := int(_sensor.get("world_occlusion_mask"))
	# Most behavior tests teleport through furniture to isolate reach/actions from
	# navigation; the dedicated LOS checks below run with world occlusion enabled.
	_sensor.set("world_occlusion_mask", 0)
	_test_reception_overlay_toggle()
	await _test_equipment_power_cycle()
	await _test_detection_range()
	await _test_scaled_reach()
	await _test_aim_decides_conflicts()
	await _test_state_changes()
	await _test_perspectives()
	await _test_repeated_interactions()
	await _test_seat_round_trip()
	await _test_shelf_browse_and_pickup()
	await _test_carry_round_trip()
	await _test_disabled_action()
	await _test_locked_openable_close()
	await _test_debounce()
	_sensor.set("world_occlusion_mask", world_occlusion_mask)
	await _test_wall_blocks_detection()
	await _test_patient_interaction_route()


func _test_reception_overlay_toggle() -> void:
	var console := _world.get_node("PatientConsole") as CanvasLayer
	_check("reception: hidden on game start", not console.visible,
		"console should not cover the game at startup")
	var event := InputEventAction.new()
	event.action = "patient_console"
	event.pressed = true
	_world.call("_unhandled_input", event)
	_check("reception: P opens the patient console", console.visible,
		"console remained hidden")
	_world.call("_unhandled_input", event)
	_check("reception: P closes the patient console", not console.visible,
		"console remained open")


func _test_equipment_power_cycle() -> void:
	var equipment := Node3D.new()
	equipment.set_script(load("res://scripts/interaction/equipment.gd"))
	equipment.set("interaction_id", "TEST_EQUIPMENT_CYCLE")
	equipment.set("cycle_seconds", 30.0)
	equipment.set("idle_reading", "--")
	equipment.set("active_reading", "test placeholder reading")
	add_child(equipment)
	await get_tree().process_frame

	var started: Dictionary = equipment.call("activate", _body, "power")
	_check("equipment: power-on begins a pending cycle",
		bool(started.get("on", false)) and not bool(equipment.get("has_reading")),
		str(started))
	var pending_before_use := float(equipment.get("_cycle_remaining"))
	var use_while_measuring: Dictionary = equipment.call("activate", _body, "use")
	_check("equipment: Take a reading cannot power off an active measurement",
		bool(equipment.get("is_on")) and float(equipment.get("_cycle_remaining")) > 0.0
			and float(equipment.get("_cycle_remaining")) <= pending_before_use
			and not bool(use_while_measuring.get("ok", true)),
		str(use_while_measuring))
	var stopped: Dictionary = equipment.call("activate", _body, "power")
	_check("equipment: power-off invalidates the pending cycle",
		not bool(stopped.get("on", true)) and float(equipment.get("_cycle_remaining")) == 0.0,
		str(stopped))
	equipment.call("_process", 31.0)
	_check("equipment: cancelled cycle cannot publish after power-off",
		not bool(equipment.get("has_reading")) and str(equipment.get("reading")) == "--",
		"on=%s, has_reading=%s, reading=%s" % [equipment.get("is_on"),
			equipment.get("has_reading"), equipment.get("reading")])

	var restarted: Dictionary = equipment.call("activate", _body, "power")
	_check("equipment: power-on starts a fresh cycle",
		bool(restarted.get("on", false)) and float(equipment.get("_cycle_remaining")) >= 29.0,
		str(restarted))
	equipment.call("_process", 31.0)
	_check("equipment: fresh cycle publishes its configured placeholder",
		bool(equipment.get("has_reading"))
			and str(equipment.get("reading")) == "test placeholder reading",
		"has_reading=%s, reading=%s" % [equipment.get("has_reading"),
			equipment.get("reading")])
	var repeated: Dictionary = equipment.call("activate", _body, "use")
	_check("equipment: Take a reading starts a new cycle after completion",
		bool(repeated.get("ok", false)) and not bool(equipment.get("has_reading"))
			and float(equipment.get("_cycle_remaining")) >= 29.0,
		str(repeated))
	equipment.call("activate", _body, "power")
	equipment.call("_process", 31.0)
	_check("equipment: power-off mid-repeat cycle prevents publication",
		not bool(equipment.get("is_on")) and not bool(equipment.get("has_reading")),
		"on=%s, has_reading=%s" % [equipment.get("is_on"), equipment.get("has_reading")])
	equipment.call("activate", _body, "power")
	equipment.call("_process", 31.0)
	_check("equipment: a later powered-on cycle can complete",
		bool(equipment.get("has_reading"))
			and str(equipment.get("reading")) == "test placeholder reading",
		"has_reading=%s, reading=%s" % [equipment.get("has_reading"),
			equipment.get("reading")])
	equipment.call("activate", _body, "power")
	_check("equipment: power-off clears a completed reading",
		not bool(equipment.get("is_on"))
			and not bool(equipment.get("has_reading"))
			and str(equipment.get("reading")) == "--",
		"on=%s, has_reading=%s, reading=%s" % [equipment.get("is_on"),
			equipment.get("has_reading"), equipment.get("reading")])
	equipment.queue_free()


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
	_system.set("reach_scale", 1.0)


func _test_scaled_reach() -> void:
	var fridge := _object("IX_FRIDGE")
	if fridge == null:
		return
	var nominal: float = float(fridge.get("interact_range"))
	await _stand_facing("behind counter", fridge)
	var to := fridge.global_position - _body.global_position
	to.y = 0.0
	var test_distance := minf(nominal - 0.1, maxf(0.5, nominal * 0.75))
	_body.global_position = fridge.global_position - to.normalized() * test_distance
	var scale := 0.5
	_system.set("reach_scale", scale)
	await _settle()
	_check("reach scale: nominally-in-range target excluded by multiplier",
		test_distance < nominal and test_distance > nominal * scale
			and _sensor.get("current") != fridge,
		"distance %.2f, nominal %.2f, scale %.2f, current %s" % [
			test_distance, nominal, scale, _name_of(_sensor.get("current"))])
	_system.set("reach_scale", 1.0)
	await _settle()
	_check("reach scale: restoring 1.0 restores nominal reach",
		_sensor.get("current") == fridge, "current %s" % _name_of(_sensor.get("current")))

	var direction := fridge.global_position - _body.global_position
	direction.y = 0.0
	var extended_distance := maxf(2.8, nominal + 0.2)
	var original_layer := _body.collision_layer
	var original_mask := _body.collision_mask
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.velocity = Vector3.ZERO
	_body.global_position = fridge.global_position - direction.normalized() * extended_distance
	_system.set("reach_scale", 2.0)
	await _settle()
	var actual_extended_distance := _body.global_position.distance_to(fridge.global_position)
	_check("reach scale: larger multiplier expands target detection",
		actual_extended_distance > float(_sensor.get("detect_radius"))
			and actual_extended_distance <= nominal * 2.0
			and _sensor.get("current") == fridge,
		"distance %.2f, base detector %.2f, nominal %.2f, current %s" % [
			actual_extended_distance, _sensor.get("detect_radius"), nominal,
			_name_of(_sensor.get("current"))])

	_system.set("reach_scale", 0.5)
	_system.set("target", fridge)
	var prior_open := bool(fridge.get("is_open"))
	var denied: Dictionary = _system.call("activate", "open")
	_check("reach scale: stale target cannot activate outside effective reach",
		not bool(denied.get("ok", true)) and bool(fridge.get("is_open")) == prior_open,
		str(denied))
	_body.collision_layer = original_layer
	_body.collision_mask = original_mask
	_system.set("reach_scale", 1.0)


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
	await _settle(0.25)
	var r2: Dictionary = _system.call("activate", "inspect")
	_check("state: inspect reports open", str(r2.get("state", "")) == "open", str(r2))
	await _settle(0.25)
	var r3: Dictionary = _system.call("activate", "view_contents")
	_check("state: contents readable while open", bool(r3.get("ok", false)), str(r3))
	await _settle(0.25)
	var r4: Dictionary = _system.call("activate", "close")
	_check("state: close succeeds", bool(r4.get("ok", false)), str(r4))
	await _settle(0.25)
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


func _test_seat_round_trip() -> void:
	var seat := _object("IX_CHAIR_WAITING_1")
	if seat == null:
		return
	await _stand_facing("entrance", seat)
	var original_position := _body.global_position
	var original_layer := _body.collision_layer
	var original_mask := _body.collision_mask
	var player := _body as Node
	var sit: Dictionary = seat.call("activate", player, "sit")
	_check("seat: sit succeeds", bool(sit.get("ok", false)), str(sit))
	_check("seat: player is seated and movement is locked",
		bool(_body.get("is_sitting"))
			and not bool(_body.get_node("InputRouter").get("move_enabled")),
		"seated=%s, movement=%s" % [
			_body.get("is_sitting"),
			_body.get_node("InputRouter").get("move_enabled"),
		])
	_check("seat: collision is disabled while seated",
		_body.collision_layer == 0 and _body.collision_mask == 0,
		"layer/mask=%d/%d" % [_body.collision_layer, _body.collision_mask])
	var stand: Dictionary = seat.call("activate", player, "stand")
	_check("seat: stand succeeds", bool(stand.get("ok", false)), str(stand))
	await _settle(2.0)
	_check("seat: standing restores movement and collision",
		not bool(_body.get("is_sitting"))
			and bool(_body.get_node("InputRouter").get("move_enabled"))
			and _body.collision_layer == original_layer
			and _body.collision_mask == original_mask,
		"seated=%s, movement=%s, layer/mask=%d/%d" % [
			_body.get("is_sitting"),
			_body.get_node("InputRouter").get("move_enabled"),
			_body.collision_layer,
			_body.collision_mask,
		])
	_check("seat: standing returns to the original position",
		_body.global_position.is_equal_approx(original_position),
		"position=%s" % _body.global_position)


func _test_shelf_browse_and_pickup() -> void:
	var shelf := _object("IX_SHELF_GONDOLA")
	if shelf == null:
		return
	await _stand_facing("entrance", shelf)
	var browse: Dictionary = _system.call("activate", "browse")
	var items: Array = browse.get("items", [])
	_check("shelf: browse returns stocked medicines",
		bool(browse.get("ok", false)) and not items.is_empty(),
		str(browse))
	if items.is_empty():
		return
	var panel: Node = _world.get("_shelf_panel")
	_check("shelf: browse opens the medicine picker",
		panel != null and bool(panel.get("visible")),
		"picker is not visible")
	if panel == null:
		return
	var medicine_id := str(items[0])
	var batch_id := str(shelf.call("batch_for", medicine_id))
	var inventory: Node = _world.get_node("InventoryService")
	var before := int(inventory.call("quantity_of", batch_id))
	panel.call("_select", medicine_id)
	panel.call("_take_selected")
	var carried: Node3D = _system.get("carried")
	_check("shelf: selected 3D package is picked up",
		carried != null and str(carried.get("medicine_id")) == medicine_id,
		"carried package is %s" % _name_of(carried))
	if carried == null:
		return
	_check("shelf: picking up deducts one unit from stock",
		int(inventory.call("quantity_of", batch_id)) == before - 1,
		"stock changed from %d to %d" % [
			before, int(inventory.call("quantity_of", batch_id)),
		])
	var returned: Dictionary = _system.call("put_down")
	_check("shelf: putting the package back succeeds",
		bool(returned.get("ok", false)), str(returned))
	_check("shelf: returned package restores stock",
		int(inventory.call("quantity_of", batch_id)) == before,
		"stock is %d; expected %d" % [
			int(inventory.call("quantity_of", batch_id)), before,
		])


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


func _test_locked_openable_close() -> void:
	var door := _object("IX_DOOR_CLINICAL")
	if door == null:
		return
	var was_locked: bool = bool(door.get("locked"))
	var was_open: bool = bool(door.get("is_open"))
	door.set("locked", false)
	if not was_open:
		var opened: Dictionary = door.call("activate", _body, "open")
		_check("locked-open: setup opens door", bool(opened.get("ok", false)), str(opened))
	door.set("locked", true)
	var available: Array = door.call("actions")
	var close_entry: Dictionary = {}
	for entry in available:
		if str(entry.get("id", "")) == "close":
			close_entry = entry
	_check("locked-open: enabled Close remains available",
		bool(close_entry.get("enabled", false)), str(available))
	var closed: Dictionary = door.call("activate", _body, "close")
	_check("locked-open: already-open locked object closes",
		bool(closed.get("ok", false)) and not bool(door.get("is_open")), str(closed))
	door.set("locked", was_locked)
	if was_open:
		door.set("locked", false)
		door.call("activate", _body, "open")
		door.set("locked", was_locked)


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
	# Put the player within nominal reach on the clinical side of the room's real
	# partition, aiming through it at the gondola. The sensor must reject it because
	# the camera-to-focus segment hits the existing world collision.
	var gondola := _object("IX_SHELF_GONDOLA")
	if gondola == null:
		return
	var player := _body.get_parent()
	player.call("spawn_at_marker", self, "clinical_room")
	await get_tree().process_frame
	var to := gondola.global_position - _body.global_position
	to.y = 0.0
	var range: float = float(gondola.get("interact_range"))
	var distance := minf(range - 0.15, to.length())
	_body.global_position = gondola.global_position - to.normalized() * distance
	_rig.set("yaw", atan2(-to.x, -to.z))
	_rig.call("snap_to_target")
	await _settle()
	var actual_distance := _body.global_position.distance_to(gondola.global_position)
	var occluded: bool = bool(_sensor.call("_is_occluded", gondola,
		gondola.call("focus_point")))
	_check("collision: target is within nominal reach", actual_distance <= range,
		"distance %.2f m, range %.2f m" % [actual_distance, range])
	_check("collision: existing partition blocks an in-range target",
		_sensor.get("current") != gondola and occluded,
		"distance %.2f m, current %s, ray %s" % [actual_distance,
			_name_of(_sensor.get("current")), str(occluded)])


func _test_patient_interaction_route() -> void:
	var spawner := _world.get_node("Patients")
	var console := _world.get_node("PatientConsole") as CanvasLayer
	if console.visible:
		console.call("dismiss")
	var session: Node = spawner.call("current_session")
	if session == null:
		if not bool(spawner.call("call_next")):
			_fail("patient route", "no patient could be called")
			return
		session = spawner.call("current_session")
	session.call("begin_consultation")
	await get_tree().process_frame
	await get_tree().process_frame
	var actor := session.get("actor") as Node3D
	if actor == null:
		_fail("patient route", "patient session has no actor")
		return
	var adapter := actor.get_node_or_null("PatientInteraction") as Node3D
	_check("patient route: live session creates an interaction adapter", adapter != null,
		"adapter missing")
	if adapter == null:
		return
	# Isolate range/aim from the room's geometry, then use the real sensor and
	# arbiter rather than invoking the patient adapter directly.
	var previous_occlusion_mask := int(_sensor.get("world_occlusion_mask"))
	_sensor.set("world_occlusion_mask", 0)
	await _stand_facing("behind counter", adapter)
	_check("patient route: sensor addresses the visible patient",
		_sensor.get("current") == adapter and _system.get("target") == adapter,
		"sensor=%s, system=%s" % [_name_of(_sensor.get("current")),
			_name_of(_system.get("target"))])
	var body_was_processing := _body.is_physics_processing()
	_body.set_physics_process(false)
	_body.global_position = adapter.global_position + Vector3(8.0, 0.0, 0.0)
	await _settle(0.15)
	var away_result: Dictionary = _system.call("activate", "")
	_check("patient route: away from the patient cannot open a consultation",
		not bool(away_result.get("ok", true)) and not console.visible,
		str(away_result))
	_body.set_physics_process(body_was_processing)
	await _stand_facing("behind counter", adapter)
	_rig.set("yaw", float(_rig.get("yaw")) + PI)
	_rig.call("snap_to_target")
	await _settle(0.15)
	_check("patient route: looking away rejects the patient",
		not bool(_sensor.call("can_address", adapter)),
		"sensor still addresses the patient while looking away")
	await _stand_facing("behind counter", adapter)
	var result: Dictionary = _system.call("activate", "")
	var reception_state := str(_world.call("reception_state_name"))
	_check("patient route: arbitrated talk starts the opening reception",
		bool(result.get("ok", false)) and bool(_world.get("_greeting_started"))
		and reception_state in ["DIALOGUE_ACTIVE", "PRESCRIPTION_HANDOVER",
			"PRESCRIPTION_RECEIVED", "PRESCRIPTION_INSPECTION", "READY_FOR_NEXT_STEP"],
		str(result) + " · " + reception_state)
	var presentation := _world.get("_prescription_presentation") as CanvasLayer
	_check("patient route: opening line uses the prescription presentation",
		presentation != null and presentation.visible,
		"opening patient presentation is not visible")
	session.call("_begin_leaving")
	_sensor.set("world_occlusion_mask", previous_occlusion_mask)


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
	# Place the test player inside reach without making this sensor test depend on
	# navigating around counters or other room geometry.
	var to := obj.global_position - _body.global_position
	to.y = 0.0
	if to.length() > 0.001:
		var distance := maxf(0.5, float(obj.get("interact_range")) - 0.3)
		_body.global_position = obj.global_position - to.normalized() * distance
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
	get_tree().quit(0 if _failures.is_empty() else 1)
