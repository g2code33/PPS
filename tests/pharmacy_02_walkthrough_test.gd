extends SceneTree

const ENTRY_SCENE := "res://scenes/pharmacy_02/pharmacy_02_entry.tscn"

var _world: Node3D
var _body: CharacterBody3D
var _rig: Node3D
var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(ENTRY_SCENE) as PackedScene
	if packed == null:
		_fail("entry scene loads", "PackedScene could not be loaded")
		_report()
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	current_scene = _world
	await process_frame
	await physics_frame
	await physics_frame
	_body = _world.get_node("Player/Body")
	_rig = _world.get_node("Player/Body/CameraRig")

	_check("separate Pharmacy 02 scene is loaded",
		_world.name == "Pharmacy02Entry" and _world.get_node_or_null("Environment") != null)
	_check("provided high-street chemist asset is instanced",
		_world.get_node_or_null("Environment/Art") != null)
	var art_root := _world.get_node_or_null(
		"Environment/Art/Pharmacy02StaticArt")
	var art_groups: Array[String] = []
	if art_root != null:
		for child in art_root.get_children():
			art_groups.append(child.name)
	_check("asset art is batched into logical department groups",
		art_root != null and art_root.get_child_count() == 4,
		"found groups " + ", ".join(art_groups))
	var visual_model := _world.get_node(
		"Player/Body/Visual/ModelSlot/Model")
	_check("pharmacist model is upright, not laid flat",
		visual_model.rotation.x == 0.0
			and visual_model.rotation.z == 0.0
			and is_equal_approx(visual_model.rotation.y, PI))
	_check("pharmacist model faces the player's forward direction",
		visual_model.global_basis.z.normalized().dot(Vector3.FORWARD) > 0.99)
	_check("player starts outside the front entrance",
		_body.global_position.x == 1.0
			and is_equal_approx(_body.global_position.z, 9.0),
		str(_body.global_position))
	_check("player bounds cover the 20 m asset floor",
		float(_body.get("bounds_x").x) < -9.0
			and float(_body.get("bounds_x").y) > 9.0
			and float(_body.get("bounds_z").x) < -8.0
			and float(_body.get("bounds_z").y) > 9.0)
	_check("player bounds include the entrance apron",
		float(_body.get("bounds_z").y) >= 18.0)

	await _test_player_input()
	await _test_entry_and_retail_aisle()
	await _test_till_and_consultation()
	await _test_staff_gate()
	_test_fixture_interactions()
	_test_camera_modes()
	_report()


func _test_player_input() -> void:
	var starting_z := _body.global_position.z
	Input.action_press("move_forward")
	for _frame in range(60):
		await physics_frame
	Input.action_release("move_forward")
	_check("existing movement input walks through the pharmacy entrance",
		_body.global_position.z < starting_z - 0.8,
		"started at %.2f and stopped at %.2f" % [
			starting_z, _body.global_position.z,
		])


func _test_entry_and_retail_aisle() -> void:
	_body.global_position = Vector3(1.0, 0.0, 8.5)
	await physics_frame
	var entry_hit := _body.move_and_collide(Vector3(0.0, 0.0, -1.8))
	_check("front entrance is passable", entry_hit == null,
		"collision at the open shopfront")
	_check("player enters the retail floor", _body.global_position.z < 7.0,
		str(_body.global_position))

	_body.global_position = Vector3(3.0, 0.0, 6.2)
	await physics_frame
	var aisle_hit := _body.move_and_collide(Vector3(0.0, 0.0, -8.0))
	_check("right-side retail circulation reaches the service counter",
		_body.global_position.z < -1.5,
		"stopped at %s (%s)" % [
			_body.global_position,
			"collision" if aisle_hit != null else "no collision",
		])


func _test_till_and_consultation() -> void:
	_body.global_position = Vector3(4.7, 0.0, 4.9)
	await physics_frame
	var till_hit := _body.move_and_collide(Vector3(0.35, 0.0, -1.6))
	_check("customer till is approachable", _body.global_position.x > 4.5,
		"position %s; collision=%s" % [_body.global_position, till_hit != null])

	_body.global_position = Vector3(-5.0, 0.0, -1.0)
	await physics_frame
	var consult_hit := _body.move_and_collide(Vector3(-2.2, 0.0, 0.0))
	_check("consultation-room doorway is traversable",
		consult_hit == null and _body.global_position.x < -6.5,
		"position %s; collision=%s" % [_body.global_position, consult_hit != null])


func _test_staff_gate() -> void:
	var gate := _world.get_node("StaffAccessGate")
	_body.global_position = Vector3(3.0, 0.0, -2.0)
	await physics_frame
	var west_bypass := _body.move_and_collide(Vector3(0.0, 0.0, -2.0))
	_check("fixed west boundary prevents bypassing the closed staff gate",
		west_bypass != null and _body.global_position.z > -3.0,
		"position %s" % _body.global_position)

	_body.global_position = Vector3(7.0, 0.0, -2.0)
	await physics_frame
	var east_bypass := _body.move_and_collide(Vector3(0.0, 0.0, -2.0))
	_check("fixed east boundary prevents bypassing the closed staff gate",
		east_bypass != null and _body.global_position.z > -3.0,
		"position %s" % _body.global_position)

	_body.global_position = Vector3(5.0, 0.0, -2.0)
	await physics_frame
	var blocked := _body.move_and_collide(Vector3(0.0, 0.0, -2.0))
	_check("closed staff gate blocks direct entry",
		blocked != null and _body.global_position.z > -3.0,
		"position %s; collision=%s" % [_body.global_position, blocked != null])

	var opened: Dictionary = gate.call("activate", _body, "toggle_gate")
	_check("staff gate opens only through an explicit interaction",
		bool(opened.get("ok", false)) and bool(gate.get("is_open")), str(opened))
	await physics_frame
	_body.global_position = Vector3(5.0, 0.0, -2.0)
	await physics_frame
	var passed := _body.move_and_collide(Vector3(0.0, 0.0, -2.0))
	_check("open gate allows access to the operational area",
		passed == null and _body.global_position.z < -3.5,
		"position %s; collision=%s" % [_body.global_position, passed != null])
	var closed: Dictionary = gate.call("activate", _body, "toggle_gate")
	_check("staff gate can be closed again", bool(closed.get("ok", false))
		and not bool(gate.get("is_open")), str(closed))


func _test_fixture_interactions() -> void:
	var shelf := _world.get_node("RetailMedicineShelves")
	var result: Dictionary = shelf.call("activate", _body, "inspect")
	_check("retail display interaction states product-data limitation",
		bool(result.get("ok", false))
			and str(result.get("message", "")).contains("no medicine records"),
		str(result))

	var dispensing := _world.get_node("DispensingCounter")
	var counter_result: Dictionary = dispensing.call("activate", _body, "inspect")
	_check("dispensing counter fixture is interactable",
		bool(counter_result.get("ok", false)), str(counter_result))


func _test_camera_modes() -> void:
	var initial := bool(_rig.get("is_first_person"))
	var visual := _world.get_node("Player/Body/Visual")
	_rig.call("toggle_perspective")
	_check("first/third-person camera mode toggles",
		bool(_rig.get("is_first_person")) != initial)
	_check("character visibility follows first-person camera mode",
		bool(visual.get("body_visible")) == (not bool(_rig.get("is_first_person"))))
	_rig.call("toggle_perspective")
	_check("camera toggle returns to the original mode",
		bool(_rig.get("is_first_person")) == initial)
	_check("character visibility returns with third-person mode",
		bool(visual.get("body_visible")) == (not initial))


func _check(label: String, condition: bool, detail: String = "") -> void:
	_checks += 1
	if not condition:
		_failures.append("%s — %s" % [label, detail])


func _fail(label: String, detail: String) -> void:
	_failures.append("%s — %s" % [label, detail])


func _report() -> void:
	print("PHARMACY 02 WALKTHROUGH — %d checks, %d failed" % [
		_checks, _failures.size(),
	])
	for failure in _failures:
		print("FAILED ", failure)
	quit(1 if not _failures.is_empty() else 0)
