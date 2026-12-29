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
## Opened from the pause menu (Escape opens that menu). While open, the mouse is
## released and look input is suppressed; the game is not paused because there is
## nothing time-critical in the room yet, and pausing would imply simulation that
## does not exist. Escape closes it and steps back to the pause menu.

## Emitted when the overlay is closed by any route (its Resume button or
## the Escape router). The owner uses it to return the player to the pause
## menu instead of a dark, cursor-trapped nothing.
signal closed()

const SETTINGS_PATH := "user://player_settings.cfg"
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

## Section/key layout of the saved file, versioned so a future change can migrate.
const SCHEMA_VERSION := 1

var _input: Node = null
var _rig: Node = null
var _default_first_person: bool = false
var _camera_fov: float = 65.0
var _camera_shoulder := "right"
var _camera_motion_enabled := false
var _restore_look_enabled: bool = true
var _restore_move_enabled: bool = true
var _restore_gameplay_actions_enabled: bool = true
var _restore_mouse_mode: int = Input.MOUSE_MODE_CAPTURED

@onready var _panel: Control = $Panel
@onready var _scrim: ColorRect = $Scrim
@onready var _sensitivity: HSlider = $Panel/Margin/VBox/Sensitivity/Row/Slider
@onready var _sensitivity_value: Label = $Panel/Margin/VBox/Sensitivity/Row/Value
@onready var _invert: CheckButton = $Panel/Margin/VBox/Invert
@onready var _stick: HSlider = $Panel/Margin/VBox/Stick/Row/Slider
@onready var _close: Button = $Panel/Margin/VBox/Buttons/Resume
@onready var _reset: Button = $Panel/Margin/VBox/Buttons/Reset
@onready var _status: Label = $Panel/Margin/VBox/Status
@onready var _default_view: OptionButton = $Panel/Margin/VBox/ViewRow/DefaultView
@onready var _fov: HSlider = $Panel/Margin/VBox/FovRow/FovSlider
@onready var _fov_value: Label = $Panel/Margin/VBox/FovRow/FovValue


func _ready() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_scrim(_scrim, 0.76)
	visible = false
	_panel.visible = false
	_scrim.visible = false
	_sensitivity.min_value = 0.2
	_sensitivity.max_value = 3.0
	_sensitivity.step = 0.05
	_stick.min_value = 0.5
	_stick.max_value = 6.0
	_stick.step = 0.1
	_fov.min_value = 55.0
	_fov.max_value = 80.0
	_fov.step = 1.0
	_default_view.add_item("Third-person")
	_default_view.add_item("First-person")
	_fov.set_value_no_signal(_camera_fov)
	_default_view.select(1 if _default_first_person else 0)
	_sensitivity.value_changed.connect(_on_value_changed)
	_stick.value_changed.connect(_on_value_changed)
	_fov.value_changed.connect(_on_camera_option_changed)
	_default_view.item_selected.connect(_on_camera_option_changed)
	_invert.toggled.connect(_on_invert_toggled)
	_close.pressed.connect(close)
	_reset.pressed.connect(_on_reset_pressed)
	load_settings()


## The router is injected by the player scene, so this layer has no node-path
## dependency on the rig and can be dropped into any scene that owns a router.
func bind(router: Node, camera_rig: Node = null) -> void:
	_input = router
	_rig = camera_rig
	var canonical: Dictionary = {}
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_settings"):
		canonical = save_manager.call("get_settings") as Dictionary
	if _input != null:
		var router_settings: Dictionary = _input.call("current_settings")
		_sensitivity.set_value_no_signal(float(canonical.get("mouse_sensitivity",
			router_settings.get("mouse_sensitivity", 1.0))))
		_stick.set_value_no_signal(float(canonical.get("stick_sensitivity",
			router_settings.get("stick_sensitivity", 2.4))))
		_invert.set_pressed_no_signal(bool(canonical.get("invert_y",
			router_settings.get("invert_y", false))))
	if not canonical.is_empty():
		_default_first_person = str(canonical.get("camera_perspective", "third_person")) == "first_person"
		_camera_fov = clampf(float(canonical.get("camera_fov", 65.0)), 55.0, 80.0)
		_camera_shoulder = "left" if str(canonical.get("camera_shoulder", "right")) == "left" else "right"
		_camera_motion_enabled = bool(canonical.get("camera_motion", false))
		_default_view.select(1 if _default_first_person else 0)
		_fov.set_value_no_signal(_camera_fov)
	_refresh_labels()
	_status.text = ""
	_apply_camera_preferences()


# Escape is deliberately not handled here. PlaySession owns the key for the whole
# scene: it closes this overlay *and* reopens the pause menu behind it, which is the
# step a local handler cannot take because it would have to mark the event handled
# to stop the pause menu from also acting on it.


func open() -> void:
	visible = true
	_panel.visible = true
	_scrim.visible = true
	if _input != null:
		_restore_look_enabled = bool(_input.get("look_enabled"))
		_restore_move_enabled = bool(_input.get("move_enabled"))
		_restore_gameplay_actions_enabled = bool(_input.get("gameplay_actions_enabled"))
		_restore_mouse_mode = Input.mouse_mode
		_input.set("look_enabled", false)
		_input.set("move_enabled", false)
		_input.call("set_gameplay_actions_enabled", false)
		_input.call("release_mouse")
	_close.grab_focus()


func close() -> void:
	visible = false
	_panel.visible = false
	_scrim.visible = false
	if _input != null:
		_input.set("look_enabled", _restore_look_enabled)
		_input.set("move_enabled", _restore_move_enabled)
		_input.call("set_gameplay_actions_enabled", _restore_gameplay_actions_enabled)
		if _restore_mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_input.call("capture_mouse")
		else:
			_input.call("release_mouse")
		_input.call("apply_settings", _current())
	save_settings()
	closed.emit()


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
	_default_first_person = false
	_camera_fov = 65.0
	_camera_shoulder = "right"
	_camera_motion_enabled = false
	_default_view.select(0)
	_fov.set_value_no_signal(_camera_fov)
	_status.text = "Defaults restored."
	if _input != null:
		_input.call("apply_settings", _current())
	_apply_camera_preferences()


func _refresh_labels() -> void:
	# A number, not a bar: "1.4x" is actionable, "two thirds along" is not.
	_sensitivity_value.text = "%.2fx" % _sensitivity.value
	_fov_value.text = "%d°" % int(_fov.value)


func _on_camera_option_changed(_value: Variant = null) -> void:
	if _rig == null:
		return
	_default_first_person = _default_view.selected == 1
	_camera_fov = _fov.value
	_refresh_labels()
	_apply_camera_preferences()


func _apply_camera_preferences() -> void:
	if _rig == null:
		return
	_rig.call("set_player_preferences", _default_first_person, _camera_fov)
	if _rig.has_method("set_shoulder_preference"):
		_rig.call("set_shoulder_preference", _camera_shoulder)
	if _rig.has_method("set_camera_motion_enabled"):
		_rig.call("set_camera_motion_enabled", _camera_motion_enabled)


func _current() -> Dictionary:
	return {
		"mouse_sensitivity": _sensitivity.value,
		"invert_y": _invert.button_pressed,
		"stick_sensitivity": _stick.value,
		"first_person_default": _default_view.selected == 1,
		"fov": _fov.value,
		"camera_shoulder": _camera_shoulder,
		"camera_motion": _camera_motion_enabled,
	}


# --- persistence -----------------------------------------------------------

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	var current := _current()
	for key in current:
		cfg.set_value("camera", key, current[key])
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		# Failing to save a preference must never block play.
		push_warning("PlayerSettings: could not write %s (err %d)" % [SETTINGS_PATH, err])
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("update_settings"):
		save_manager.call("update_settings", {
			"mouse_sensitivity": _sensitivity.value,
			"invert_y": _invert.button_pressed,
			"stick_sensitivity": _stick.value,
			"camera_perspective": "first_person" if _default_view.selected == 1 else "third_person",
			"camera_fov": _fov.value,
			"camera_shoulder": _camera_shoulder,
			"camera_motion": _camera_motion_enabled,
		})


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
		"first_person_default": bool(cfg.get_value("camera", "first_person_default", false)),
		"fov": float(cfg.get_value("camera", "fov", 65.0)),
		"camera_shoulder": str(cfg.get_value("camera", "camera_shoulder", "right")),
		"camera_motion": bool(cfg.get_value("camera", "camera_motion", false)),
	}
	_sensitivity.set_value_no_signal(clampf(float(settings["mouse_sensitivity"]), 0.2, 3.0))
	_stick.set_value_no_signal(clampf(float(settings["stick_sensitivity"]), 0.5, 6.0))
	_invert.set_pressed_no_signal(bool(settings["invert_y"]))
	_default_first_person = bool(settings["first_person_default"])
	_camera_fov = clampf(float(settings["fov"]), 55.0, 80.0)
	_camera_shoulder = "left" if str(settings["camera_shoulder"]) == "left" else "right"
	_camera_motion_enabled = bool(settings["camera_motion"])
	_default_view.select(1 if _default_first_person else 0)
	_fov.set_value_no_signal(_camera_fov)
	_refresh_labels()
	if _input != null:
		_input.call("apply_settings", settings)
