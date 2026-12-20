extends Control
## PPS first interactive screen: a cinematic, keyboard/controller-friendly main menu.
## The menu stays intentionally sparse; deeper flows belong behind PLAY and the
## dedicated feature screens.

const PLAY := "res://scenes/ui/play_menu.tscn"
const TUTORIAL := "res://scenes/ui/help.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _play_button: Button = $MenuColumn/Play
@onready var _menu_column: VBoxContainer = $MenuColumn

var _transitioning := false


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	_style_menu()
	_configure_focus()
	_play_button.grab_focus()
	_play_intro()


func _configure_focus() -> void:
	# VBoxContainer supplies the visual order; explicit neighbours make the same
	# order reliable for gamepads and for screens with a different aspect ratio.
	var rows: Array[Button] = []
	for child in _menu_column.get_children():
		if child is Button:
			rows.append(child as Button)
	if rows.is_empty():
		return
	for i in rows.size():
		var previous := rows[(i - 1 + rows.size()) % rows.size()]
		var next := rows[(i + 1) % rows.size()]
		rows[i].focus_neighbor_top = rows[i].get_path_to(previous)
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(next)


func _style_menu() -> void:
	# Start with the shared interaction wiring, then use the approved first-screen
	# treatment: transparent text rows, with gold reserved for the active row.
	MenuStyle.apply(self)
	for child in _menu_column.get_children():
		if child is Button:
			_style_reference_row(child as Button)
	_style_controls_hint()


func _style_controls_hint() -> void:
	# The shared menu style gives panels a large card treatment. The footer uses
	# small key caps instead, matching the other cinematic screens without
	# turning the control hints into another menu panel.
	for child in $ControlsHint.get_children():
		if not child is PanelContainer:
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.01, 0.025, 0.022, 0.42)
		style.border_color = Color(0.78, 0.84, 0.80, 0.72)
		style.set_border_width_all(1)
		style.set_corner_radius_all(2)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		(child as PanelContainer).add_theme_stylebox_override("panel", style)


func _style_reference_row(button: Button) -> void:
	var transparent := StyleBoxFlat.new()
	transparent.bg_color = Color(0, 0, 0, 0)
	transparent.set_border_width_all(0)
	transparent.content_margin_left = 10
	transparent.content_margin_right = 10
	transparent.content_margin_top = 8
	transparent.content_margin_bottom = 8
	var hover := transparent.duplicate()
	hover.border_color = Color(0.94, 0.76, 0.30, 0.70)
	hover.border_width_bottom = 1
	var focus := transparent.duplicate()
	focus.border_color = Color(0.94, 0.76, 0.30, 1.0)
	focus.border_width_bottom = 2
	button.add_theme_stylebox_override("normal", transparent)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", focus)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", transparent)
	button.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.94, 0.76, 0.30, 1.0))
	button.add_theme_color_override("font_focus_color", Color(0.94, 0.76, 0.30, 1.0))
	button.add_theme_color_override("font_outline_color", Color(0.01, 0.025, 0.022, 0.85))
	button.add_theme_constant_override("outline_size", 1)
	button.focus_mode = Control.FOCUS_ALL


func _play_intro() -> void:
	if UiSettings.reduced_motion():
		return
	# Animate opacity only. Moving a Container's position fights its anchors and
	# can leave the menu misaligned after a window resize.
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.65) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _go(path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	var opened: bool = await MenuStyle.transition_to(get_tree(), path)
	if not opened and is_instance_valid(self):
		_transitioning = false


func _on_play_pressed() -> void:
	_go(PLAY)


func _on_tutorial_pressed() -> void:
	_go(TUTORIAL)


func _on_progress_pressed() -> void:
	_go(PROGRESS)


func _on_settings_pressed() -> void:
	_go(SETTINGS)


func _on_credits_pressed() -> void:
	# Credits screen is the next front-end slice; keep this action explicit until
	# that dedicated scene is added rather than silently routing to another page.
	push_warning("PPS: Credits screen is not implemented yet.")


func _on_exit_game_pressed() -> void:
	get_tree().quit()
