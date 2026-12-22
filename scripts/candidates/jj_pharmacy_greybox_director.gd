extends Node3D
## Runtime conveniences only for the isolated J & J Stage 2 candidate scene.

const EVIDENCE_DIR := "res://docs/design/evidence/jj_pharmacy_stage2"
const CAPTURES := [
	{"name":"01-exterior-entrance", "from":Vector3(0, 3.0, 13.0), "to":Vector3(0, 1.8, 7.0)},
	{"name":"02-entry-view", "from":Vector3(0, 2.3, 5.0), "to":Vector3(0, 1.3, -1.5)},
	{"name":"03-wide-retail", "from":Vector3(0, 2.6, 5.7), "to":Vector3(0, 1.2, -2.2)},
	{"name":"04-between-gondolas", "from":Vector3(-4.2, 1.7, 5.7), "to":Vector3(-4.2, 1.15, 0.0)},
	{"name":"05-dispensing-counter", "from":Vector3(0.0, 2.0, 0.45), "to":Vector3(0.0, 1.0, -1.85)},
	{"name":"06-counselling", "from":Vector3(-6.5, 8.0, -4.0), "to":Vector3(-6.5, 0.0, -4.0), "topdown":true, "size":6.2},
	{"name":"07-stockroom", "from":Vector3(7.6, 8.0, -4.0), "to":Vector3(7.6, 0.0, -4.0), "topdown":true, "size":6.2},
	{"name":"08-cold-chain", "from":Vector3(7.6, 6.0, -2.5), "to":Vector3(7.6, 0.0, -2.5), "topdown":true, "size":4.0},
	{"name":"09-staff-circulation", "from":Vector3(1.7, 1.8, -2.55), "to":Vector3(-2.1, 1.0, -3.1)},
]

@onready var _player: Node3D = get_node_or_null("../Player")
@onready var _ceiling: Node3D = get_node_or_null("../Environment/CeilingSlab")
var _status: Label
var _hud: CanvasLayer
var _perf_enabled := false
var _perf_warmup := 120
var _perf_deltas: Array[float] = []
var _perf_last_frame: Dictionary = {}

const RX_STEPS := [
	"Prescription intake",
	"Clinical and legal checks",
	"Pick and prepare",
	"Pharmacist final check",
	"Prescription handover",
]
var _rx_current := 0
var _rx_status: Label
var _rx_hint: Label


func _ready() -> void:
	add_to_group("jj_prescription_flow")
	if _player != null:
		var body := _player.get_node_or_null("Body")
		if body != null:
			# The production Player scene defaults to a 10 x 7 m room. This candidate-
			# only override leaves the reusable controller and production scene intact.
			body.set("bounds_x", Vector2(-8.55, 8.55))
			body.set("bounds_z", Vector2(-6.55, 6.55))
			body.add_to_group("jj_staff_authorized")
	_create_hud()
	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture_views")
	elif "--perf" in OS.get_cmdline_user_args():
		_perf_enabled = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		if _ceiling != null:
			_ceiling.visible = not _ceiling.visible
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _perf_enabled:
		if _perf_warmup > 0:
			_perf_warmup -= 1
		else:
			_perf_deltas.append(_delta)
			_perf_last_frame = {
				"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				"render_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			}
			if _perf_deltas.size() >= 600:
				_finish_perf_sample()
	if _status == null or _player == null:
		return
	var interaction := _player.get_node_or_null("Body/InteractionSystem")
	if interaction != null and interaction.get("target") != null:
		_status.text = str(interaction.call("prompt_for_target")) + "  [E]"
	else:
		_status.text = ""


func attempt_station(sequence_index: int, station_id: String, station_name: String, hint: String) -> Dictionary:
	if _rx_current >= RX_STEPS.size():
		return {"ok": false, "reason": "Prescription encounter already handed over"}
	if sequence_index != _rx_current:
		return {"ok": false, "reason": "Next step is %s" % RX_STEPS[_rx_current]}
	_rx_current += 1
	if _rx_status != null:
		_rx_status.text = "RX %d/5  %s" % [_rx_current, "Complete" if _rx_current == RX_STEPS.size() else "Next: " + RX_STEPS[_rx_current]]
	if _rx_hint != null:
		_rx_hint.text = hint
	return {"ok": true, "station_id": station_id, "step": station_name, "next": _rx_current}


func _finish_perf_sample() -> void:
	_perf_enabled = false
	var total := 0.0
	var slowest := 0.0
	var fastest := INF
	for dt in _perf_deltas:
		total += dt
		slowest = maxf(slowest, dt)
		fastest = minf(fastest, dt)
	print("STAGE 2 PERF (warm renderer, 600 frames): avg_fps=%.2f avg_frame_ms=%.2f min_fps=%.2f max_fps=%.2f min_frame_ms=%.2f max_frame_ms=%.2f static_memory_bytes=%d object_count=%d node_count=%d last_frame=%s" % [
		600.0 / total, total * 1000.0 / 600.0, 1.0 / slowest, 1.0 / fastest,
		fastest * 1000.0, slowest * 1000.0,
		OS.get_static_memory_usage(), Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), str(_perf_last_frame)])
	print("STAGE 2 PERF RENDERER: vendor=%s adapter=%s" % [
		RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name()])
	get_tree().quit(0)


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CandidateHUD"
	_hud = layer
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 20)
	panel.custom_minimum_size = Vector2(425, 82)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.11, 0.09, 0.88)
	style.border_color = Color(0.68, 0.76, 0.55, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var lines := VBoxContainer.new()
	panel.add_child(lines)
	var title := Label.new()
	title.text = "J & J PHARMACY  /  STAGE 2 WALKTHROUGH"
	title.add_theme_color_override("font_color", Color(0.91, 0.95, 0.88))
	title.add_theme_font_size_override("font_size", 15)
	lines.add_child(title)
	var controls := Label.new()
	controls.text = "WASD move | Mouse look | V perspective | E use | F8 ceiling"
	controls.add_theme_color_override("font_color", Color(0.77, 0.84, 0.78))
	controls.add_theme_font_size_override("font_size", 12)
	lines.add_child(controls)
	_rx_status = Label.new()
	_rx_status.text = "RX 0/5  Next: Prescription intake"
	_rx_status.add_theme_color_override("font_color", Color(0.55, 0.93, 0.74))
	_rx_status.add_theme_font_size_override("font_size", 13)
	lines.add_child(_rx_status)
	_rx_hint = Label.new()
	_rx_hint.text = "Open the staff gate, then follow the numbered stations."
	_rx_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rx_hint.add_theme_color_override("font_color", Color(0.78, 0.84, 0.78))
	_rx_hint.add_theme_font_size_override("font_size", 11)
	lines.add_child(_rx_hint)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	_status.add_theme_font_size_override("font_size", 13)
	lines.add_child(_status)


func _capture_views() -> void:
	if _player == null:
		push_error("Stage 2 capture: candidate Player node missing")
		get_tree().quit(2)
		return
	var original_visible := _player.visible
	var original_ceiling := _ceiling.visible if _ceiling != null else true
	var original_hud_visible := _hud.visible if _hud != null else true
	_player.visible = false
	if _hud != null:
		_hud.visible = false
	if _ceiling != null:
		_ceiling.visible = false
	var gate := get_node_or_null("../Environment/D06_StaffAccessGate")
	if gate != null:
		var body := _player.get_node_or_null("Body")
		if body != null:
			gate.call("perform", body, "open")
			await get_tree().create_timer(0.6).timeout
	var camera := Camera3D.new()
	camera.name = "Stage2EvidenceCamera"
	camera.fov = 58.0
	add_child(camera)
	var output_dir := ProjectSettings.globalize_path(EVIDENCE_DIR)
	DirAccess.make_dir_recursive_absolute(output_dir)
	for view in CAPTURES:
		if bool(view.get("topdown", false)):
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = float(view.get("size", 6.0))
		else:
			camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			camera.fov = 58.0
		camera.global_position = view["from"]
		var camera_up := Vector3(0, 0, -1) if bool(view.get("topdown", false)) else Vector3.UP
		camera.look_at(view["to"], camera_up)
		camera.make_current()
		await get_tree().create_timer(0.18).timeout
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var path := output_dir.path_join(str(view["name"]) + ".png")
		var err := image.save_png(path)
		if err != OK:
			push_error("Could not save Godot capture %s (error %d)" % [path, err])
			get_tree().quit(3)
			return
		print("Stage 2 screenshot: ", path)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 15.5
	camera.global_position = Vector3(0, 22, 0)
	camera.look_at(Vector3.ZERO, Vector3(0, 0, -1))
	camera.make_current()
	await get_tree().create_timer(0.18).timeout
	await RenderingServer.frame_post_draw
	var overhead := get_viewport().get_texture().get_image()
	var overhead_path := output_dir.path_join("10-overall-overhead.png")
	var overhead_err := overhead.save_png(overhead_path)
	if overhead_err != OK:
		push_error("Could not save Godot overhead capture (error %d)" % overhead_err)
	else:
		print("Stage 2 screenshot: ", overhead_path)
	_player.visible = original_visible
	if _hud != null:
		_hud.visible = original_hud_visible
	if _ceiling != null:
		_ceiling.visible = original_ceiling
	camera.queue_free()
	get_tree().quit(0)
