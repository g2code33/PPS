extends Node
## InputRouter — turns raw devices into movement intents.
##
## The architecture doc (§4.3) fixes this boundary: gameplay consumes *intents*,
## never key events. Keyboard, mouse and gamepad are all translated here, so a
## later touch or gyro source is a new branch in this file and nothing else.
##
## Mouse look is handled here rather than in the camera so that sensitivity and
## invert-Y have exactly one owner, and so that the camera can be driven by a
## stick, a mouse or (later) a touch drag without knowing which.
##
## This node is a child of the player, not an autoload: it holds per-player
## state (settings, zoom requests) and ADR-004 keeps autoloads for genuine
## global services only.

## Emitted once per frame with the desired look delta in radians, already
## scaled by sensitivity and invert-Y.
signal look_delta(delta: Vector2)
## Emitted when the player asks the camera boom to change length (wheel/triggers).
signal zoom_requested(delta: float)
## Emitted when the player wants to change perspective.
signal perspective_toggled
## Emitted when the player swaps the over-shoulder camera side.
signal shoulder_swapped
## Emitted when the player asks to restore the camera's default pose.
signal camera_reset_requested
## Emitted on any sprint state change, so the controller can react.
signal sprint_changed(active: bool)
## Emitted when the player asks to activate the addressed object. Carries no
## target: choosing which object that is belongs to InteractionSystem, not to the
## device layer. A touch button emits this and nothing else.
signal interact_pressed
## Emitted when the player asks to pick up or put down. Separate from
## `interact_pressed` because carrying is a different intent from using, and a
## later touch UI will want two buttons for exactly this reason.
signal carry_pressed

## Mouse sensitivity in radians per pixel. Multiplied by `sensitivity_scale`.
var mouse_sensitivity: float = 0.0022
## User setting, 0.2 – 3.0, applied on top of the base sensitivity.
var sensitivity_scale: float = 1.0
## Stick yaw rate in radians per second at full deflection.
var stick_sensitivity: float = 2.4
@export var zoom_step: float = 0.3
var invert_y: bool = false
var deadzone: float = 0.20

## When false, look input is ignored (menus, cutscenes). Movement keeps working.
var look_enabled: bool = true
## When false, movement is ignored but look keeps working (e.g. focused inspect).
var move_enabled: bool = true
## When false, discrete gameplay actions and gameplay look are suppressed.
## Modal owners use this alongside the narrower movement and look flags.
var gameplay_actions_enabled: bool = true
var mouse_captured: bool = false
var _web_ignore_next_motion: bool = false

var move_intent: Vector2 = Vector2.ZERO
var is_sprinting: bool = false

var _look_accum: Vector2 = Vector2.ZERO
var _sprint_was_down: bool = false


func _ready() -> void:
	# Mouse capture is a player-facing decision, so it lives with the input owner.
	# On Web, wait for a gameplay click: pointer lock requires the browser's user
	# activation, and requesting it while the scene is loading is rejected.
	if OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		capture_mouse()


## Keep the flag honest. A menu can release the cursor without going through
## `release_mouse()` (the pause menu and the OS both do), and a flag that still
## claims "captured" then swallows look input: the mouse moves, the camera does
## not. Reading the engine's mode every frame makes the two impossible to drift.
func _process(delta: float) -> void:
	mouse_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if gameplay_actions_enabled:
		_step_look(delta)
	else:
		_look_accum = Vector2.ZERO


## Reclaim the cursor when the window comes back. Alt-tabbing drops the OS
## capture behind our back, so a returning player would otherwise find a live
## game they cannot steer.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and look_enabled and move_enabled \
			and not OS.has_feature("web"):
		capture_mouse()


func _input(event: InputEvent) -> void:
	if _consume_web_pointer_lock_recenter(event):
		return
	# `_unhandled_input()` is too late for Web pointer lock: GUI controls can
	# consume the click, and the browser may already have ended its user
	# activation by then. Recapture during `_input()` only for a click not over
	# a GUI control, so HUD buttons still receive their clicks.
	if not OS.has_feature("web") \
			or not (event is InputEventMouseButton) or not event.pressed \
			or event.button_index != MOUSE_BUTTON_LEFT \
			or not gameplay_actions_enabled or not look_enabled or not move_enabled \
			or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if get_viewport().gui_get_hovered_control() != null:
		return
	capture_mouse()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _consume_web_pointer_lock_recenter(event):
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if not gameplay_actions_enabled:
			return
		# Ask the engine, not the flag: if anything released the cursor the first
		# click takes it back instead of firing an interaction into a game the
		# player cannot look around in.
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			capture_mouse()
		else:
			interact_pressed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not look_enabled or not gameplay_actions_enabled:
			return
		var sens := mouse_sensitivity * sensitivity_scale
		# Relative motion, in pixels. Godot's -x/y is already "look right/down".
		# Accumulate into a per-frame delta rather than emitting per event: a
		# 1000 Hz mouse would otherwise deliver several deltas per tick and the
		# camera would apply them at event rate, not frame rate.
		_look_accum += event.screen_relative * sens
		get_viewport().set_input_as_handled()
	elif not gameplay_actions_enabled:
		return
	elif event.is_action_pressed("toggle_perspective"):
		perspective_toggled.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_shoulder"):
		shoulder_swapped.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_reset"):
		camera_reset_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("zoom_in"):
		zoom_requested.emit(-zoom_step)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("zoom_out"):
		zoom_requested.emit(zoom_step)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("carry"):
		carry_pressed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		# Held, not just tapped: a 0.18 s debounce in InteractionSystem is the
		# authority on rate, so this reports the press and lets the arbiter decide.
		# Emitting here and *also* polling the action would double-fire, which is
		# why nothing else in the project reads `interact`.
		interact_pressed.emit()
		get_viewport().set_input_as_handled()


func _step_look(delta: float) -> void:
	if look_enabled:
		var stick := Vector2(
			Input.get_axis("look_left", "look_right"),
			Input.get_axis("look_up", "look_down"))
		stick = _apply_deadzone(stick)
		# Stick look is a rate, so it is scaled by delta; mouse look is a delta
		# already and is not. Mixing the two is the classic cause of "the pad
		# feels like it's on rails and the mouse is fine".
		_look_accum += stick * stick_sensitivity * delta

	if invert_y:
		_look_accum.y = -_look_accum.y

	if _look_accum != Vector2.ZERO:
		look_delta.emit(_look_accum)
		_look_accum = Vector2.ZERO

## Sample movement at the start of the physics tick that consumes it. Sampling
## in _process can leave the body using the previous frame's input at low FPS.
func sample_movement_intent() -> void:
	if not move_enabled:
		move_intent = Vector2.ZERO
	else:
		# Input.get_axis returns positive_action - negative_action: passing
		# back before forward makes W produce +Y (forward) without a later flip.
		var raw := Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_back", "move_forward"))
		move_intent = _apply_deadzone(raw)
	_update_sprint()


## Modal UI calls this to suppress discrete actions without owning the input map.
func set_gameplay_actions_enabled(value: bool) -> void:
	gameplay_actions_enabled = value
	if not value:
		_look_accum = Vector2.ZERO
	_update_sprint()


func _update_sprint() -> void:
	var down := gameplay_actions_enabled and move_enabled \
		and Input.is_action_pressed("sprint")
	if down != _sprint_was_down:
		_sprint_was_down = down
		is_sprinting = down
		sprint_changed.emit(down)


func _apply_deadzone(v: Vector2) -> Vector2:
	if v.length() < deadzone:
		return Vector2.ZERO
	# Rescale so that leaving the deadzone starts at zero speed instead of
	# jumping to 20% — the difference between a smooth start and a lurch.
	return v.normalized() * ((v.length() - deadzone) / (1.0 - deadzone))


# --- accessibility ---------------------------------------------------------

## Apply a settings dictionary (as loaded from user_settings.cfg).
func apply_settings(settings: Dictionary) -> void:
	if settings.has("mouse_sensitivity"):
		sensitivity_scale = clampf(float(settings["mouse_sensitivity"]), 0.2, 3.0)
	if settings.has("invert_y"):
		invert_y = bool(settings["invert_y"])
	if settings.has("stick_sensitivity"):
		stick_sensitivity = clampf(float(settings["stick_sensitivity"]), 0.5, 6.0)


func current_settings() -> Dictionary:
	return {
		"mouse_sensitivity": sensitivity_scale,
		"invert_y": invert_y,
		"stick_sensitivity": stick_sensitivity,
	}


func release_mouse() -> void:
	mouse_captured = false
	_web_ignore_next_motion = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func capture_mouse() -> void:
	if OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Chrome can emit a recentering motion immediately after pointer lock.
		# It is not player look input; discard the first non-zero captured motion.
		_web_ignore_next_motion = true
	mouse_captured = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _consume_web_pointer_lock_recenter(event: InputEvent) -> bool:
	if not OS.has_feature("web") or not _web_ignore_next_motion \
			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			or not (event is InputEventMouseMotion) \
			or event.screen_relative == Vector2.ZERO:
		return false
	_web_ignore_next_motion = false
	get_viewport().set_input_as_handled()
	return true
