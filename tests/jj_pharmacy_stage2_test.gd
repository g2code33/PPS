extends Node
## Isolated Stage 2 candidate harness. Invoke with -- --test after the scene path.
## Geometry and scene checks are separate from physical movement and gate policy.

var checks := 0
var failures: Array[String] = []
var player: Node3D
var body: CharacterBody3D
var rig: Node3D
var environment: Node3D


func _ready() -> void:
	if "--test" in OS.get_cmdline_user_args():
		call_deferred("run_tests")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS  ", label)
	else:
		failures.append(label)
		push_error("FAIL  " + label)


func run_tests() -> void:
	player = get_node_or_null("../Player")
	environment = get_node_or_null("../Environment")
	_check(player != null, "candidate host instantiates the existing PPS Player scene")
	_check(environment != null, "candidate environment is a separate scene instance")
	if player == null or environment == null:
		_finish()
		return
	body = player.get_node("Body") as CharacterBody3D
	rig = player.get_node("Body/CameraRig")
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Geometry / scene checks — do not interpret these as movement or accessibility evidence.
	_check(is_equal_approx(float(environment.get_meta("interior_width_m")), 18.0)
		and is_equal_approx(float(environment.get_meta("interior_depth_m")), 14.0)
		and is_equal_approx(float(environment.get_meta("clear_height_m")), 4.0),
		"candidate metadata matches the plan's 18 x 14 m, 4.0 m interior")
	_check(environment.get_node_or_null("CeilingSlab") != null, "4.0 m clear-height ceiling representation exists")
	var fixture_ids := []
	for n in range(1, 31):
		var fid := "F%02d" % n
		var members := get_tree().get_nodes_in_group("jj_fixture_" + fid)
		_check(not members.is_empty(), "fixture " + fid + " exists in the candidate")
		fixture_ids.append(fid)
	_check(get_tree().get_nodes_in_group("jj_fixture_F03").size() > 0
		and get_tree().get_nodes_in_group("jj_fixture_F04").size() > 0
		and get_tree().get_nodes_in_group("jj_fixture_F05").size() > 0
		and get_tree().get_nodes_in_group("jj_fixture_F06").size() > 0,
		"four central gondola identities exist")
	for opening in ["D01","D02","D03","D04","D05","D06"]:
		_check(not get_tree().get_nodes_in_group("jj_opening_" + opening).is_empty(),
			"opening " + opening + " has a physical candidate representation")
	var shell_colliders := environment.find_children("*", "CollisionShape3D", true, false)
	_check(shell_colliders.size() >= 45, "shell/fixtures/doors produce substantial world collision geometry")
	_check(not get_tree().get_nodes_in_group("jj_zone_Z04").is_empty(), "counselling zone floor is marked")
	_check(not get_tree().get_nodes_in_group("jj_zone_Z05").is_empty(), "stockroom zone floor is marked")
	var rx_stations := get_tree().get_nodes_in_group("jj_prescription_station")
	_check(rx_stations.size() == 5, "prescription department exposes five workflow stations")
	var rx_ids := {}
	for station in rx_stations:
		rx_ids[str(station.get("station_id"))] = int(station.get("sequence_index"))
	_check(rx_ids.get("RX_INTAKE", -1) == 0
		and rx_ids.get("RX_ASSESS", -1) == 1
		and rx_ids.get("RX_PICK", -1) == 2
		and rx_ids.get("RX_VERIFY", -1) == 3
		and rx_ids.get("RX_HANDOVER", -1) == 4,
		"prescription stations are ordered intake, assess, pick, verify, handover")

	# Physics overlap checks with world-only mask; player collision layer is excluded.
	await get_tree().physics_frame
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.70
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis(), Vector3(-5.525, 0.90, 2.325))
	var space := body.get_world_3d().direct_space_state
	var hits: Array = space.intersect_shape(query, 8)
	_check(not hits.is_empty(), "capsule query collides with the F03 gondola envelope")
	var entrance_query := PhysicsShapeQueryParameters3D.new()
	entrance_query.shape = shape
	entrance_query.collision_mask = 1
	entrance_query.transform = Transform3D(Basis(), Vector3(0.0, 0.90, 8.1))
	entrance_query.motion = Vector3(0.0, 0.0, -1.6)
	var entrance_cast: PackedFloat32Array = space.cast_motion(entrance_query)
	_check(not entrance_cast.is_empty() and float(entrance_cast[0]) >= 0.98,
		"1.8 m active D01 entry spine is clear for the player capsule")

	# Gate interaction contract / restricted access check.
	var gate := environment.get_node_or_null("D06_StaffAccessGate")
	_check(gate != null, "D06 is an existing Openable-derived controlled gate")
	if gate != null:
		var unauthorized := Node3D.new()
		unauthorized.name = "TemporaryUnauthorizedTestActor"
		add_child(unauthorized)
		var denied: Dictionary = gate.perform(unauthorized, "open")
		_check(not bool(denied.get("ok", true)), "unauthorized actor is refused at D06")
		unauthorized.queue_free()
		await get_tree().process_frame
		var opened: Dictionary = gate.perform(body, "open")
		_check(bool(opened.get("ok", false)), "authorized PPS player can open D06")
		await get_tree().create_timer(0.55).timeout
		_check(bool(gate.get("is_open")), "authorized D06 leaf animates to open state")
		var closed: Dictionary = gate.perform(body, "close")
		_check(bool(closed.get("ok", false)), "authorized PPS player can close D06")
		await get_tree().create_timer(0.55).timeout

	# Actual movement checks use the instantiated production CharacterBody3D and InputRouter.
	# Routes use hand-authored waypoints only for this deterministic test; they do not
	# prove a NavigationMesh or the existing NPC's direct-waypoint behavior.
	var public_routes := [
		{"id":"entrance-to-west-retail-aisle", "points":[Vector3(0,0,5.6), Vector3(-4.0,0,5.6), Vector3(-4.0,0,5.0), Vector3(-6.35,0,5.0), Vector3(-6.35,0,2.6), Vector3(-7.2,0,2.6)]},
		{"id":"entrance-to-central-retail-aisle", "points":[Vector3(0,0,5.6), Vector3(0,0,5.0), Vector3(0,0,2.6)]},
		{"id":"entrance-to-east-retail-aisle", "points":[Vector3(0,0,5.6), Vector3(0,0,5.0), Vector3(4.15,0,5.0), Vector3(4.15,0,2.6)]},
		{"id":"retail-to-dispensing-counter", "points":[Vector3(0,0,5.6), Vector3(0,0,4.0), Vector3(0,0,-0.9)]},
		{"id":"public-approach-to-counselling-D03", "points":[Vector3(0,0,-0.9), Vector3(-3.7,0,-0.9), Vector3(-3.7,0,-2.6), Vector3(-4.9,0,-2.6)]},
		{"id":"counselling-entry-through-D03", "points":[Vector3(-4.9,0,-2.6), Vector3(-5.2,0,-2.6)]},
	]
	for route in public_routes:
		var ok := await _walk_route(route["points"])
		_check(ok, "player movement route: " + str(route["id"]))

	# Staff route crosses D06 after opening, then tests the staff work aisle.
	if gate != null:
		gate.perform(body, "open")
		await get_tree().create_timer(0.55).timeout
		var staff_ok := await _walk_route([
			Vector3(-4.9,0,-2.6), Vector3(-3.7,0,-2.6), Vector3(-3.7,0,-0.9),
			Vector3(0.85,0,-0.9), Vector3(0.85,0,-2.6), Vector3(0.85,0,-3.0), Vector3(-2.0,0,-3.0)
		])
		_check(staff_ok, "authorized player crosses D06 and reaches the dispensing work aisle")
		gate.perform(body, "close")
		await get_tree().create_timer(0.55).timeout

	# Separate exterior/load test that intentionally reports any path blocked by fixtures.
	# D04/F23's service-side clearance is provisional in Stage 1B and is not asserted as pass.
	var stock_ok := await _walk_route([
		Vector3(-2.0,0,-3.0), Vector3(3.0,0,-3.0), Vector3(5.8,0,-2.9), Vector3(6.5,0,-2.6)
	])
	_check(stock_ok, "staff work aisle to stockroom door approach D04")
	var cold_approach_ok := await _walk_route([
		Vector3(6.5,0,-2.6), Vector3(6.7,0,-1.8), Vector3(7.4,0,-1.8)
	])
	_check(cold_approach_ok, "staff route from D04 through the west-of-refrigerator aisle to F23's south-side approach")
	push_warning("F23 door-swing/service clearance is still unverified; this route only proves a capsule can approach the placeholder")

	var cam := rig.call("camera") as Camera3D
	var was_first := bool(rig.get("is_first_person"))
	rig.call("toggle_perspective")
	_check(bool(rig.get("is_first_person")) != was_first and cam.current,
		"existing CameraRig toggles first/third-person mode in the candidate")
	rig.call("toggle_perspective")
	_check(bool(rig.get("is_first_person")) == was_first, "camera mode returns to initial state")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	body.velocity = Vector3.ZERO
	_finish()


func _walk_route(points: Array) -> bool:
	if points.size() < 2:
		return false
	body.teleport_to(Transform3D(Basis(), points[0]))
	body.velocity = Vector3.ZERO
	await get_tree().physics_frame
	for target_value in points.slice(1):
		var target: Vector3 = target_value
		var flat_target := Vector3(target.x, body.global_position.y, target.z)
		var distance := Vector2(flat_target.x-body.global_position.x, flat_target.z-body.global_position.z).length()
		if distance < 0.10:
			continue
		var direction := (flat_target-body.global_position).normalized()
		rig.set("yaw", atan2(-direction.x, -direction.z))
		Input.action_press("move_forward")
		var max_frames := int(ceil(distance / 1.45 * 60.0)) + 90
		var prior := body.global_position
		var stagnant := 0
		for frame in range(max_frames):
			await get_tree().physics_frame
			if body.global_position.distance_to(prior) < 0.0005:
				stagnant += 1
			else:
				stagnant = 0
			prior = body.global_position
			if stagnant >= 24:
				break
			if Vector2(target.x-body.global_position.x,target.z-body.global_position.z).length() < 0.32:
				break
		Input.action_release("move_forward")
		await get_tree().physics_frame
		var remaining := Vector2(target.x-body.global_position.x,target.z-body.global_position.z).length()
		if remaining > 0.65:
			print("BLOCKED route segment at ", body.global_position, " aiming for ", target, " (remaining ", remaining, ")")
			return false
	return true


func _finish() -> void:
	Input.action_release("move_forward")
	Input.action_release("move_back")
	print("STAGE 2 CANDIDATE TESTS: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("FAILED: ", failure)
	get_tree().quit(0 if failures.is_empty() else 1)
