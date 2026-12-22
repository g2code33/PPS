extends CanvasLayer
## Pause menu — opened from the HUD's Menu button (or programmatically).
##
## Design decisions
## ----------------
##   * Escape is not read here; PlaySession owns that gesture and routes it to
##     `open()` / `close()`. One key, one router — the earlier arrangement had two
##     nodes racing for Escape, which is why it could appear to do nothing.
##   * The game is not paused. There is no clock-critical simulation in the
##     pharmacy yet; pretending to pause would imply one.
##   * On open, the mouse is released through the same router interface
##     player_settings.gd uses (release_mouse / capture_mouse), so camera
##     control never fights the overlay.
##   * Settings hands the camera over instead of restoring it first: the settings
##     panel is a second layer of the same pause, not a separate screen.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

## The player asked for the settings overlay. Emitted instead of reaching for it
## directly, so this menu stays usable without the rest of the play scene.
signal settings_requested()

var _input: Node = null
var _restore_look_enabled: bool = true
var _restore_move_enabled: bool = true
var _restore_gameplay_actions_enabled: bool = true
## True while camera control is parked. Opening a second layer (settings) must
## not re-snapshot the "enabled" state, or closing would restore the disabled one
## and leave the player unable to look around.
var _parked: bool = false

@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim
@onready var _kit: Node = $AudioKit
## Second-layer overlay (the LAN Co-op test panel), instanced in the scene.
@onready var _lan: Control = $LanCoopPanel


func _ready() -> void:
	_panel.visible = false
	_scrim.visible = false
	_style_pause()


func _style_pause() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.09, 0.078, 0.98)
	panel_style.border_width_left = 1
	panel_style.border_width_top = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1
	panel_style.border_color = Color(0.949, 0.788, 0.298, 0.42)
	panel_style.set_corner_radius_all(14)
	panel_style.shadow_size = 24
	panel_style.shadow_color = Color(0, 0, 0, 0.28)
	_panel.add_theme_stylebox_override("panel", panel_style)
	for child in $Panel/Margin/VBox.get_children():
		if child is Button:
			var button := child as Button
			button.add_theme_color_override("font_color", Color(0.91, 0.95, 0.93, 1))
			button.add_theme_stylebox_override("normal", _dark_button(Color(1, 1, 1, 0.055)))
			button.add_theme_stylebox_override("hover", _dark_button(Color(1, 1, 1, 0.11), Color(0.949, 0.788, 0.298, 0.75)))
			button.add_theme_stylebox_override("pressed", _dark_button(Color(0.949, 0.788, 0.298, 1)))


func _dark_button(bg: Color, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


## Injected by the owning scene; optional so the panel can also be previewed
## standalone.
func bind(router: Node) -> void:
	_input = router


func open() -> void:
	_panel.visible = true
	_scrim.visible = true
	if _input != null:
		if not _parked:
			_restore_look_enabled = bool(_input.get("look_enabled"))
			_restore_move_enabled = bool(_input.get("move_enabled"))
			_restore_gameplay_actions_enabled = bool(
				_input.get("gameplay_actions_enabled"))
			_parked = true
		_input.set("look_enabled", false)
		_input.set("move_enabled", false)
		_input.call("set_gameplay_actions_enabled", false)
		_input.call("release_mouse")
	$Panel/Margin/VBox/Resume.grab_focus()
	if _kit != null:
		_kit.call("play", "ui_panel_open")


func close() -> void:
	# A second layer counts as open: dismissing the pause layer dismisses
	# whatever is stacked on it, or the LAN panel would outlive the input
	# parking that keeps it safe.
	if _lan != null and _lan.visible:
		_lan.call("force_close")
	_panel.visible = false
	_scrim.visible = false
	if _input != null:
		_parked = false
		_input.set("look_enabled", _restore_look_enabled)
		_input.set("move_enabled", _restore_move_enabled)
		_input.call("set_gameplay_actions_enabled",
			_restore_gameplay_actions_enabled)
		if _restore_look_enabled:
			_input.call("capture_mouse")
		else:
			_input.call("release_mouse")
	if _kit != null:
		_kit.call("play", "ui_panel_close")


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


## True while the panel — or the LAN Co-op layer stacked on it — is on
## screen. The CanvasLayer itself stays visible, so `visible` is not an
## answer to "is the menu open".
func is_open() -> bool:
	return _panel.visible or (_lan != null and _lan.visible)


func _on_settings_pressed() -> void:
	# Hide this layer without restoring camera control: the settings panel takes
	# the mouse from here, and re-capturing for a frame would fight it.
	_panel.visible = false
	_scrim.visible = false
	settings_requested.emit()


## Second-layer handoff, same rule as settings: the pause panel hides, its
## input parking stays applied, and the LAN panel takes the keyboard.
func _on_lan_coop_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_panel_open")
	_panel.visible = false
	_scrim.visible = false
	if _lan != null:
		_lan.call("open")


## The LAN panel's `closed` signal: come back to the pause menu underneath.
func _on_lan_coop_closed() -> void:
	_panel.visible = true
	_scrim.visible = true
	$Panel/Margin/VBox/Resume.grab_focus()
	if _kit != null:
		_kit.call("play", "ui_panel_close")


func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)


func _on_quit_pressed() -> void:
	get_tree().quit()
