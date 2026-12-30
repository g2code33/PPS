extends Control
## An in-world career landing view: the shipped pharmacy, two staged characters,
## a gentle camera drift, and cursor-friendly orbit/zoom controls. Gameplay input is
## intentionally absent here; the Player/InputRouter only enters with a shift.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

const CAMERA_FOCUS := Vector3(0.0, 1.18, -0.28)
const START_DISTANCE := 7.35
const MIN_DISTANCE := 5.8
const MAX_DISTANCE := 9.4
const ORBIT_SENSITIVITY := 0.004
const PITCH_SENSITIVITY := 0.0025

@onready var _viewport_container: SubViewportContainer = $SubViewportContainer
@onready var _subviewport: SubViewport = $SubViewportContainer/SubViewport
@onready var _camera: Camera3D = $SubViewportContainer/SubViewport/World/HubCameraRig/Camera3D
@onready var _camera_hint: PanelContainer = $CameraHint

var _distance := START_DISTANCE
var _yaw := 0.0
var _pitch := 0.0
var _dragging := false
var _elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_container.stretch = true
	_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_subviewport.gui_disable_input = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_style_camera_hint()
	_update_camera_pose()


func _process(delta: float) -> void:
	if UiSettings.reduced_motion():
		return
	_elapsed += delta
	if not _dragging:
		_update_camera_pose()


func configure_viewport(viewport_size: Vector2, header_bottom: float = 0.0,
		right_margin: float = 18.0) -> void:
	if not is_instance_valid(_camera_hint):
		return
	_camera_hint.visible = viewport_size.x >= 760.0 and viewport_size.y >= 480.0
	_camera_hint.anchor_left = 1.0
	_camera_hint.anchor_right = 1.0
	_camera_hint.anchor_top = 0.0
	_camera_hint.anchor_bottom = 0.0
	_camera_hint.offset_left = -300.0
	_camera_hint.offset_right = -maxf(12.0, right_margin)
	_camera_hint.offset_top = header_bottom + 9.0
	_camera_hint.offset_bottom = header_bottom + 41.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		if button_event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button_event.pressed
			get_viewport().set_input_as_handled()
		elif button_event.pressed and button_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(MIN_DISTANCE, _distance - 0.45)
			_update_camera_pose()
			get_viewport().set_input_as_handled()
		elif button_event.pressed and button_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(MAX_DISTANCE, _distance + 0.45)
			_update_camera_pose()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var motion_event := event as InputEventMouseMotion
		_yaw -= motion_event.relative.x * ORBIT_SENSITIVITY
		_pitch = clampf(_pitch - motion_event.relative.y * PITCH_SENSITIVITY, -0.12, 0.32)
		_update_camera_pose()
		get_viewport().set_input_as_handled()


func reset_view() -> void:
	_distance = START_DISTANCE
	_yaw = 0.0
	_pitch = 0.0
	_update_camera_pose()


func camera_distance() -> float:
	return _distance


func camera_yaw() -> float:
	return _yaw


func is_dragging_view() -> bool:
	return _dragging


func _update_camera_pose() -> void:
	if not is_instance_valid(_camera):
		return
	var idle_orbit := sin(_elapsed * 0.14) * 0.022 if not UiSettings.reduced_motion() else 0.0
	var angle := _yaw + idle_orbit
	var horizontal_distance := _distance * cos(_pitch)
	var vertical_offset := 2.05 + _distance * sin(_pitch)
	_camera.global_position = CAMERA_FOCUS + Vector3(
		sin(angle) * horizontal_distance,
		vertical_offset,
		cos(angle) * horizontal_distance)
	_camera.look_at(CAMERA_FOCUS, Vector3.UP)


func _style_camera_hint() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.027, 0.023, 0.72)
	style.border_color = Color(0.83, 0.72, 0.40, 0.44)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	_camera_hint.add_theme_stylebox_override("panel", style)
