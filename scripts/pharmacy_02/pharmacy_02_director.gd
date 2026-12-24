extends Node3D
## Pharmacy 02 runtime assembly; deliberately isolated from Pharmacy 01 systems.

const FixtureScript := preload("res://scripts/pharmacy_02/pharmacy_02_fixture.gd")
const GateScript := preload("res://scripts/pharmacy_02/pharmacy_02_staff_gate.gd")
const IdentityScript := preload("res://scripts/pharmacy_02/pharmacy_02_identity.gd")
const PromptScript := preload("res://scripts/interaction/interaction_prompt.gd")

@export var pharmacy_identity: Resource
@export var capture_directory: String = "res://docs/design/evidence/pharmacy_02"

var _player: Node3D
var _body: CharacterBody3D
var _rig: Node3D
var _interaction: Node3D
var _environment: Node3D
var _overlay: CanvasLayer
var _gate: Node3D
var _perf_frames: Array[float] = []
var _perf_warmup := 120
var _perf_draw_calls_total := 0
var _perf_draw_calls_peak := 0
var _perf_render_objects_total := 0
var _perf_render_objects_peak := 0


func _ready() -> void:
	_environment = $Environment
	_player = $Player
	_body = _player.get_node("Body")
	_rig = _player.get_node("Body/CameraRig")
	_interaction = _player.get_node("Body/InteractionSystem")
	_configure_player()
	_build_collision()
	_build_exterior()
	_build_fixtures()
	_build_staff_gate()
	_build_signage()
	_build_overlay()
	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture_views")
	elif "--perf" in OS.get_cmdline_user_args():
		set_process(true)


func _configure_player() -> void:
	_body.set("bounds_x", Vector2(-17.5, 17.5))
	_body.set("bounds_z", Vector2(-14.0, 19.0))
	_body.set("bounds_y_min", -0.5)
	_body.set("bounds_y_max", 3.5)
	_player.set("start_spawn_id", "entrance")
	if not bool(_player.call("spawn_at_marker", self, "entrance")):
		push_error("Pharmacy02Director: shared entrance spawn marker is missing")
		_body.global_position = Vector3(1.0, 0.0, 9.0)
	_rig.set("yaw", 0.0)
	_rig.set("pitch", -0.04)
	_rig.call("snap_to_target")


func _build_collision() -> void:
	var group := Node3D.new()
	group.name = "Pharmacy02Collision"
	add_child(group)
	_add_box(group, "Floor", Vector3(0.0, -0.16, 2.0), Vector3(36.0, 0.24, 34.0))

	_add_box(group, "WestWall", Vector3(-10.0, 1.35, -1.0), Vector3(0.18, 2.7, 16.0))
	_add_box(group, "EastWall", Vector3(10.0, 1.35, -1.0), Vector3(0.18, 2.7, 16.0))
	_add_box(group, "RearWall", Vector3(0.0, 1.35, -9.0), Vector3(20.0, 2.7, 0.18))
	_add_box(group, "FrontGlassWest", Vector3(-5.0, 1.35, 7.0), Vector3(10.0, 2.7, 0.12))
	_add_box(group, "FrontGlassEast", Vector3(6.0, 1.35, 7.0), Vector3(8.0, 2.7, 0.12))

	for row in [
		{"id": "GondolaTall", "z": 4.2, "height": 1.9},
		{"id": "GondolaLow", "z": 1.7, "height": 1.3},
		{"id": "GondolaAqua", "z": -0.8, "height": 1.9},
	]:
		_add_box(group, str(row["id"]), Vector3(-1.25, float(row["height"]) * 0.5,
			float(row["z"])), Vector3(6.4, float(row["height"]), 0.72))

	_add_box(group, "TillOne", Vector3(6.6, 0.75, 4.4), Vector3(1.9, 1.5, 0.9))
	_add_box(group, "TillTwo", Vector3(6.6, 0.75, 2.0), Vector3(1.9, 1.5, 0.9))
	_add_box(group, "DispensaryCounterWest",
		Vector3(-1.0, 0.95, -2.96), Vector3(2.05, 1.9, 0.86))
	_add_box(group, "DispensaryCounterEast",
		Vector3(1.0, 0.95, -2.96), Vector3(2.05, 1.9, 0.86))

	# The supplied partitions enclose the counselling room. The gaps are the
	# deliberate patient entrance on the eastern wall and the glazed front.
	_add_box(group, "ConsultEastNorth", Vector3(-6.0, 1.35, 0.35),
		Vector3(0.14, 2.7, 1.3))
	_add_box(group, "ConsultEastSouth", Vector3(-6.0, 1.35, -2.35),
		Vector3(0.14, 2.7, 1.3))
	_add_box(group, "ConsultBackWall", Vector3(-8.0, 1.35, -3.0),
		Vector3(4.0, 2.7, 0.14))
	_add_box(group, "ConsultFrontWest", Vector3(-9.0, 1.35, 1.0),
		Vector3(2.0, 2.7, 0.14))

	for index in range(4):
		var z := -4.2 - float(index) * 1.2
		_add_box(group, "StockroomShelf%d" % index,
			Vector3(9.65, 1.2, z), Vector3(0.66, 2.4, 0.9))
	_add_box(group, "ColdChainFridge", Vector3(3.63, 0.95, -7.2),
		Vector3(0.82, 1.9, 0.9))
	_add_box(group, "ControlledDrugsSafe", Vector3(-9.6, 1.35, -3.6),
		Vector3(0.72, 0.9, 0.92))
	_add_box(group, "CollectionLockers", Vector3(9.65, 1.0, -1.6),
		Vector3(0.66, 2.0, 1.3))

	# Keep the rear work area behind one clearly defined staff-only opening.
	_add_box(group, "StaffBoundaryWest", Vector3(3.0, 1.05, -3.0),
		Vector3(2.0, 2.1, 0.14))
	_add_box(group, "StaffBoundaryEast", Vector3(8.0, 1.05, -3.0),
		Vector3(4.0, 2.1, 0.14))


func _build_exterior() -> void:
	var site := Node3D.new()
	site.name = "ExteriorSite"
	_environment.add_child(site)
	_add_site_surface(site, "Ground", Vector3(0.0, -0.09, 3.0),
		Vector3(42.0, 0.12, 40.0), Color(0.39, 0.43, 0.40, 1.0))
	_add_site_surface(site, "EntranceApron", Vector3(0.0, -0.035, 10.0),
		Vector3(24.0, 0.08, 5.0), Color(0.64, 0.65, 0.60, 1.0))
	_add_site_surface(site, "Road", Vector3(0.0, -0.025, 16.0),
		Vector3(36.0, 0.08, 6.0), Color(0.20, 0.23, 0.23, 1.0))
	for index in range(5):
		var x := 1.0 + (float(index) - 2.0) * 0.82
		_add_site_surface(site, "CrosswalkStripe%d" % index,
			Vector3(x, 0.025, 16.0), Vector3(0.34, 0.02, 4.2),
			Color(0.82, 0.82, 0.74, 1.0))


func _add_site_surface(parent: Node3D, id: String, at: Vector3,
	size: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.94
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var surface := MeshInstance3D.new()
	surface.name = id
	surface.mesh = mesh
	surface.position = at
	parent.add_child(surface)


func _build_fixtures() -> void:
	_add_fixture("RetailMedicineShelves", "Medicine displays", Vector3(-1.1, 1.1, 0.2),
		"Browse displays", "Pack artwork only; no medicine records or stock batches are linked.")
	_add_fixture("CustomerTill", "Customer service till", Vector3(5.1, 1.0, 3.0),
		"Inspect", "Till fixtures are visual only; no sales or payment system is connected.")
	_add_fixture("DispensingCounter", "Dispensing counter", Vector3(0.0, 1.0, -2.0),
		"Inspect", "Dispensing work surfaces are provided; no live prescription workflow is attached.")
	_add_fixture("ConsultationRoom", "Consultation room", Vector3(-5.25, 1.0, -1.0),
		"Enter consultation room", "Private furniture is placed; patient scenarios are not connected.")
	_add_fixture("ColdChain", "Cold-chain refrigerator", Vector3(3.45, 1.1, -6.4),
		"Inspect", "No temperature or medicine-stock simulation is connected.")
	_add_fixture("ControlledDrugsSafe", "Controlled-drugs safe", Vector3(-8.8, 1.2, -3.55),
		"Inspect", "Secure storage fixture supplied; no controlled-drug records are connected.")
	_add_fixture("CollectionLockers", "Collection lockers", Vector3(8.8, 1.1, -1.6),
		"Inspect", "Collection lockers are decorative; no collection workflow is connected.")


func _build_staff_gate() -> void:
	_gate = Node3D.new()
	_gate.name = "StaffAccessGate"
	_gate.set_script(GateScript)
	_gate.set("interaction_id", "PHARMACY_02_STAFF_GATE")
	_gate.set("display_name", "Staff access gate")
	_gate.set("description",
		"Open the gate explicitly before entering the dispensing and stock areas.")
	_gate.position = Vector3(5.0, 0.0, -3.0)
	add_child(_gate)

	var barrier := StaticBody3D.new()
	barrier.name = "Barrier"
	barrier.collision_layer = 1
	barrier.collision_mask = 0
	_gate.add_child(barrier)
	var barrier_shape := CollisionShape3D.new()
	barrier_shape.name = "BarrierShape"
	var barrier_box := BoxShape3D.new()
	barrier_box.size = Vector3(2.0, 2.1, 0.14)
	barrier_shape.shape = barrier_box
	barrier_shape.position = Vector3(0.0, 1.05, 0.0)
	barrier.add_child(barrier_shape)

	var material := StandardMaterial3D.new()
	material.albedo_color = pharmacy_identity.get("accent_color") if pharmacy_identity != null \
		else Color(0.055, 0.29, 0.24, 1.0)
	material.roughness = 0.72
	var gate_mesh := MeshInstance3D.new()
	gate_mesh.name = "GateVisual"
	var gate_box := BoxMesh.new()
	gate_box.size = barrier_box.size
	gate_box.material = material
	gate_mesh.mesh = gate_box
	gate_mesh.position = barrier_shape.position
	_gate.add_child(gate_mesh)

	var probe := StaticBody3D.new()
	probe.name = "InteractionProbe"
	probe.collision_layer = 4
	probe.collision_mask = 0
	_gate.add_child(probe)
	var probe_shape := CollisionShape3D.new()
	probe_shape.name = "Shape"
	var probe_box := BoxShape3D.new()
	probe_box.size = Vector3(2.3, 1.8, 1.6)
	probe_shape.shape = probe_box
	probe_shape.position = Vector3(0.0, 0.95, 0.0)
	probe.add_child(probe_shape)
	_gate.set("barrier_shape", barrier_shape)
	_gate.set("barrier_mesh", gate_mesh)


func _add_fixture(id: String, title: String, at: Vector3,
		action_label: String, message: String) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = id
	anchor.set_script(FixtureScript)
	anchor.set("interaction_id", "PHARMACY_02_" + id.to_upper())
	anchor.set("display_name", title)
	anchor.set("action_label", action_label)
	anchor.set("result_message", message)
	anchor.position = at
	add_child(anchor)
	var probe := StaticBody3D.new()
	probe.name = "InteractionProbe"
	probe.collision_layer = 4
	probe.collision_mask = 0
	anchor.add_child(probe)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.6, 1.2)
	shape.shape = box
	shape.position = Vector3(0.0, 0.55, 0.0)
	probe.add_child(shape)
	return anchor


func _add_box(parent: Node3D, id: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = id
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _build_signage() -> void:
	if pharmacy_identity == null or pharmacy_identity.get_script() != IdentityScript:
		push_error("Pharmacy02Director: pharmacy identity resource is missing or invalid")
		return
	var sign := Node3D.new()
	sign.name = "ConfigurablePharmacyIdentity"
	_environment.add_child(sign)
	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = pharmacy_identity.get("accent_color")
	panel_material.roughness = 0.78
	var panel := MeshInstance3D.new()
	panel.name = "SignPanel"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(9.4, 0.48, 0.08)
	panel_mesh.material = panel_material
	panel.mesh = panel_mesh
	panel.position = Vector3(-1.0, 2.98, 7.16)
	sign.add_child(panel)

	var name_label := Label3D.new()
	name_label.name = "PharmacyName"
	name_label.text = str(pharmacy_identity.get("pharmacy_name")).to_upper()
	name_label.font_size = 56
	name_label.pixel_size = 0.0075
	name_label.modulate = Color(0.98, 0.94, 0.78, 1.0)
	name_label.position = Vector3(-1.0, 3.04, 7.22)
	sign.add_child(name_label)
	var tagline := Label3D.new()
	tagline.name = "Tagline"
	tagline.text = str(pharmacy_identity.get("tagline")).to_upper()
	tagline.font_size = 22
	tagline.pixel_size = 0.005
	tagline.modulate = Color(0.82, 0.9, 0.84, 1.0)
	tagline.position = Vector3(-1.0, 2.81, 7.22)
	sign.add_child(tagline)


func _build_overlay() -> void:
	var prompt := CanvasLayer.new()
	prompt.name = "InteractionPrompt"
	prompt.set_script(PromptScript)
	add_child(prompt)
	prompt.call_deferred("set_system", _interaction)

	_overlay = CanvasLayer.new()
	_overlay.name = "Pharmacy02IdentityHUD"
	_overlay.layer = 4
	add_child(_overlay)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 20)
	panel.custom_minimum_size = Vector2(460, 66)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.10, 0.09, 0.86)
	style.border_color = Color(0.72, 0.79, 0.62, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	_overlay.add_child(panel)
	var labels := VBoxContainer.new()
	panel.add_child(labels)
	var name_label := Label.new()
	name_label.text = str(pharmacy_identity.get("pharmacy_name")).to_upper()
	name_label.add_theme_font_size_override("font_size", 17)
	labels.add_child(name_label)
	var controls := Label.new()
	controls.text = "WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  V VIEW"
	controls.add_theme_font_size_override("font_size", 12)
	controls.modulate = Color(0.78, 0.85, 0.80)
	labels.add_child(controls)


func _process(delta: float) -> void:
	if "--perf" not in OS.get_cmdline_user_args():
		return
	if _perf_warmup > 0:
		_perf_warmup -= 1
		return
	_perf_frames.append(delta)
	var draw_calls := int(Performance.get_monitor(
		Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var render_objects := int(Performance.get_monitor(
		Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_perf_draw_calls_total += draw_calls
	_perf_draw_calls_peak = maxi(_perf_draw_calls_peak, draw_calls)
	_perf_render_objects_total += render_objects
	_perf_render_objects_peak = maxi(_perf_render_objects_peak, render_objects)
	if _perf_frames.size() >= 600:
		_finish_performance_sample()


func _finish_performance_sample() -> void:
	var total := 0.0
	var slowest := 0.0
	for frame_time in _perf_frames:
		total += frame_time
		slowest = maxf(slowest, frame_time)
	var perf_format := (
		"PHARMACY_02_PERF frames=600 average_fps=%.2f worst_fps=%.2f "
		+ "average_draw_calls=%d peak_draw_calls=%d average_render_objects=%d "
		+ "peak_render_objects=%d nodes=%d static_memory_bytes=%d vendor=%s device=%s"
	)
	print(perf_format % [
		600.0 / total, 1.0 / maxf(slowest, 0.0001),
		int(roundf(float(_perf_draw_calls_total) / _perf_frames.size())),
		_perf_draw_calls_peak,
		int(roundf(float(_perf_render_objects_total) / _perf_frames.size())),
		_perf_render_objects_peak,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		OS.get_static_memory_usage(),
		RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_name(),
	])
	get_tree().quit(0)


func _capture_views() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Pharmacy 02 screenshot capture requires a rendering display.")
		get_tree().quit(2)
		return
	_overlay.visible = false
	_player.visible = false
	var prompt := get_node_or_null("InteractionPrompt") as CanvasLayer
	if prompt != null:
		prompt.visible = false
	var camera := Camera3D.new()
	camera.name = "Pharmacy02EvidenceCamera"
	camera.fov = 58.0
	add_child(camera)
	var views := [
		{"name": "01-exterior", "from": Vector3(0.0, 4.8, 18.0), "to": Vector3(0.0, 1.6, 5.7)},
		{"name": "02-wide-interior", "from": Vector3(7.0, 2.2, 5.6), "to": Vector3(0.0, 1.1, -0.5)},
		{"name": "03-retail-aisles", "from": Vector3(-4.4, 2.0, 5.0), "to": Vector3(-2.2, 1.1, -1.0)},
		{"name": "04-dispensary", "from": Vector3(0.0, 2.5, -1.0), "to": Vector3(0.0, 1.0, -3.2)},
		{"name": "05-consultation", "from": Vector3(-9.0, 1.8, -2.5), "to": Vector3(-8.0, 1.0, -1.2)},
		{"name": "08-staff-operations", "from": Vector3(1.0, 2.0, -6.5), "to": Vector3(-7.0, 1.0, -8.6)},
		{"name": "09-cold-chain", "from": Vector3(1.0, 2.1, -5.3), "to": Vector3(3.64, 1.0, -7.2)},
	]
	for view in views:
		camera.global_position = view["from"]
		camera.look_at(view["to"])
		camera.make_current()
		await _save_view(camera, str(view["name"]))

	_player.visible = true
	_body.global_position = Vector3(3.0, 0.0, 0.0)
	_rig.set("yaw", 0.0)
	_rig.set("pitch", 0.15)
	if bool(_rig.get("is_first_person")):
		_rig.call("toggle_perspective")
	await get_tree().process_frame
	_rig.call("snap_to_target")
	_body.get_node("Visual").call("set_body_visible", true)
	_rig.call("camera").make_current()
	Input.action_press("move_forward")
	for _frame in range(24):
		await get_tree().physics_frame
	await _save_view(_rig.call("camera"), "06-third-person")
	Input.action_release("move_forward")
	if not bool(_rig.get("is_first_person")):
		_rig.call("toggle_perspective")
	_body.global_position = Vector3(3.0, 0.0, 0.0)
	_rig.set("yaw", PI)
	await get_tree().process_frame
	_rig.call("snap_to_target")
	_body.get_node("Visual").call("set_body_visible", false)
	_rig.call("camera").make_current()
	await _save_view(_rig.call("camera"), "07-first-person")
	get_tree().quit(0)


func _save_view(camera: Camera3D, capture_name: String) -> void:
	camera.make_current()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var directory := ProjectSettings.globalize_path(capture_directory)
	DirAccess.make_dir_recursive_absolute(directory)
	var output := directory.path_join(capture_name + ".png")
	var error := image.save_png(output)
	if error != OK:
		push_error("Pharmacy02Director: could not save %s (error %d)" % [output, error])
	else:
		print("PHARMACY_02_SCREENSHOT ", output)
