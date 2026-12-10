extends CanvasLayer
## Player settings overlay — the accessibility surface for mouse and camera.
##
## What it does: mouse sensitivity, invert-Y, and stick sensitivity, with a live
## preview so the player sets them by feel rather than by number. It also shows
## the controls, because a first-person game that hides its key bindings behind a
## wiki is not accessible.
##
## What it deliberately does not do: reduce motion. There is no motion to
## reduce — no shake, no bob, no roll, no sprint FOV punch. If those are ever
## added, they belong here as an explicit toggle, not as an unannounced default.
##
## Persistence is a small ConfigFile in `user://`, which is the documented choice
## for user preferences in TECHNICAL_ARCHITECTURE §4.6. Autoloads stay empty
## (ADR-004): this is a scene node that the player scene owns.
##
## Opened with Escape. While open, the mouse is released and look input is
## suppressed; the game is not paused because there is nothing time-critical in
## the room yet, and pausing would imply simulation that does not exist.

const SETTINGS_PATH := "user://player_settings.cfg"

## Section/key layout of the saved file, versioned so a future change can migrate.
const SCHEMA_VERSION := 1

var _input: Node = null
var _restore_look_enabled: bool = true
var _restore_move_enabled: bool = true
var _restore_mouse_mode: int = Input.MOUSE_MODE_CAPTURED

@onready var _panel: Control = $Panel
@onready var _sensitivity: HSlider = $Panel/Margin/VBox/Sensitivity/Row/Slider
@onready var _sensitivity_value: Label = $Panel/Margin/VBox/Sensitivity/Row/Value
@onready var _invert: CheckButton = $Panel/Margin/VBox/Invert
@onready var _stick: HSlider = $Panel/Margin/VBox/Stick/Row/Slider
@onready var _close: Button = $Panel/Margin/VBox/Buttons/Resume
@onready var _reset: Button = $Panel/Margin/VBox/Buttons/Reset
@onready var _status: Label = $Panel/Margin/VBox/Status


func _ready() -> void:
	visible = false
	_panel.visible = false
	_sensitivity.min_value = 0.2
	_sensitivity.max_value = 3.0
	_sensitivity.step = 0.05
	_stick.min_value = 0.5
	_stick.max_value = 6.0
	_stick.step = 0.1
	_sensitivity.value_changed.connect(_on_value_changed)
	_stick.value_changed.connect(_on_value_changed)
	_invert.toggled.connect(_on_invert_toggled)
	_close.pressed.connect(close)
	_reset.pressed.connect(_on_reset_pressed)
	load_settings()


## The router is injected by the player scene, so this layer has no node-path
## dependency on the rig and can be dropped into any scene that owns a router.
func bind(router: Node) -> void:
	_input = router
	if _input != null:
		var settings: Dictionary = _input.call("current_settings")
		_sensitivity.set_value_no_signal(float(settings.get("mouse_sensitivity", 1.0)))
		_stick.set_value_no_signal(float(settings.get("stick_sensitivity", 2.4)))
		_invert.set_pressed_no_signal(bool(settings.get("invert_y", false)))
		_refresh_labels()
		_status.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	_panel.visible = true
	if _input != null:
		_restore_look_enabled = bool(_input.get("look_enabled"))
		_restore_move_enabled = bool(_input.get("move_enabled"))
		_restore_mouse_mode = Input.mouse_mode
		_input.set("look_enabled", false)
		_input.set("move_enabled", false)
		_input.call("release_mouse")
	_close.grab_focus()


func close() -> void:
	visible = false
	_panel.visible = false
	if _input != null:
		_input.set("look_enabled", _restore_look_enabled)
		_input.set("move_enabled", _restore_move_enabled)
		if _restore_mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_input.call("capture_mouse")
		else:
			_input.call("release_mouse")
		_input.call("apply_settings", _current())
	save_settings()


func _on_value_changed(_v: float) -> void:
	_refresh_labels()
	if _input != null:
		# Applied live so the player can feel the difference while dragging.
		_input.call("apply_settings", _current())


func _on_invert_toggled(pressed: bool) -> void:
	if _input != null:
		var d: Dictionary = _current()
		d["invert_y"] = pressed
		_input.call("apply_settings", d)


func _on_reset_pressed() -> void:
	_sensitivity.set_value_no_signal(1.0)
	_stick.set_value_no_signal(2.4)
	_invert.set_pressed_no_signal(false)
	_status.text = "Defaults restored."
	if _input != null:
		_input.call("apply_settings", _current())


func _refresh_labels() -> void:
	# A number, not a bar: "1.4x" is actionable, "two thirds along" is not.
	_sensitivity_value.text = "%.2fx" % _sensitivity.value


func _current() -> Dictionary:
	return {
		"mouse_sensitivity": _sensitivity.value,
		"invert_y": _invert.button_pressed,
		"stick_sensitivity": _stick.value,
	}


# --- persistence -----------------------------------------------------------

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	for key in _current():
		cfg.set_value("camera", key, _current()[key])
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		# Failing to save a preference must never block play.
		push_warning("PlayerSettings: could not write %s (err %d)" % [SETTINGS_PATH, err])


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		_refresh_labels()
		return
	if int(cfg.get_value("meta", "schema_version", 0)) != SCHEMA_VERSION:
		_status.text = "Saved settings were from an older version; using defaults."
		_refresh_labels()
		return
	var settings := {
		"mouse_sensitivity": float(cfg.get_value("camera", "mouse_sensitivity", 1.0)),
		"invert_y": bool(cfg.get_value("camera", "invert_y", false)),
		"stick_sensitivity": float(cfg.get_value("camera", "stick_sensitivity", 2.4)),
	}
	_sensitivity.set_value_no_signal(clampf(float(settings["mouse_sensitivity"]), 0.2, 3.0))
	_stick.set_value_no_signal(clampf(float(settings["stick_sensitivity"]), 0.5, 6.0))
	_invert.set_pressed_no_signal(bool(settings["invert_y"]))
	_refresh_labels()
	if _input != null:
		_input.call("apply_settings", settings)
