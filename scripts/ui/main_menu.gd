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
@onready var _menu_glass: Panel = $MenuGlass
@onready var _brand_logo: TextureRect = $BrandLogo

var _transitioning := false


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	_style_menu()
	_configure_focus()
	resized.connect(_layout_menu)
	_play_button.grab_focus()
	_play_intro()
	call_deferred("_layout_menu")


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
	_style_menu_glass()
	for child in _menu_column.get_children():
		if child is Button:
			_style_reference_row(child as Button)
	_style_controls_hint()


func _style_menu_glass() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = MenuStyle.GLASS
	style.border_color = MenuStyle.BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_size = 0
	_menu_glass.add_theme_stylebox_override("panel", style)


func _layout_menu() -> void:
	# The root is a full-rect Control, while these three surfaces are top-level
	# children. Position the surfaces, never the Container's row children.
	if not is_inside_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	var compact := size.y < 600.0
	var margin := clampf(size.x * 0.025, 20.0, 48.0)
	var panel_width := minf(clampf(size.x * 0.30, 300.0, 420.0), size.x - margin * 2.0)
	var inner_margin := 14.0 if compact else 20.0
	var inner_width := maxf(120.0, panel_width - inner_margin * 2.0)
	var footer_top := size.y - 48.0
	var panel_bottom := footer_top - 16.0
	_menu_glass.position = Vector2(margin, margin)
	_menu_glass.size = Vector2(panel_width, maxf(120.0, panel_bottom - margin))

	var logo_height := 80.0
	if compact:
		logo_height = clampf(size.y * 0.14, 56.0, 80.0)
	else:
		logo_height = clampf(size.y * 0.22, 120.0, 180.0)
	_brand_logo.position = Vector2(margin + inner_margin, margin + inner_margin)
	_brand_logo.size = Vector2(inner_width, logo_height)

	var row_height := 44.0 if compact else 52.0
	var separation := 4.0 if compact else 10.0
	_menu_column.add_theme_constant_override("separation", separation)
	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		button.custom_minimum_size = Vector2(inner_width, row_height)
		var font_size := 16 if compact else 18
		if button == _play_button:
			font_size = 22 if compact else 24
		button.add_theme_font_size_override("font_size", font_size)

	var menu_top := _brand_logo.position.y + logo_height + (12.0 if compact else 24.0)
	var menu_bottom := panel_bottom - 16.0
	_menu_column.position = Vector2(margin + inner_margin, menu_top)
	_menu_column.size = Vector2(inner_width, maxf(row_height, menu_bottom - menu_top))

	# On unusually short viewports, reclaim space from the decorative logo before
	# allowing the six actions to collide with the footer.
	var required := _menu_column.get_combined_minimum_size().y
	if required > _menu_column.size.y:
		var shortage := required - _menu_column.size.y
		logo_height = maxf(48.0, logo_height - shortage)
		_brand_logo.size.y = logo_height
		menu_top = _brand_logo.position.y + logo_height + (12.0 if compact else 24.0)
		_menu_column.position.y = menu_top
		_menu_column.size.y = maxf(row_height, menu_bottom - menu_top)

	var hint := $ControlsHint as Control
	hint.offset_left = margin + inner_margin
	hint.offset_right = -(margin + inner_margin)
	hint.offset_top = -48.0
	hint.offset_bottom = -20.0


func _style_controls_hint() -> void:
	# The shared menu style gives panels a large card treatment. The footer uses
	# small key caps instead, matching the other cinematic screens without
	# turning the control hints into another menu panel.
	for child in $ControlsHint.get_children():
		if child is Label:
			(child as Label).add_theme_color_override("font_color", MenuStyle.MUTED)
			continue
		if not child is PanelContainer:
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = Color(MenuStyle.GLASS.r, MenuStyle.GLASS.g, MenuStyle.GLASS.b, 0.42)
		style.border_color = MenuStyle.BORDER
		style.set_border_width_all(1)
		style.set_corner_radius_all(2)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		(child as PanelContainer).add_theme_stylebox_override("panel", style)
		for label in (child as PanelContainer).find_children("*", "Label", true, false):
			(label as Label).add_theme_color_override("font_color", MenuStyle.PAPER)


func _style_reference_row(button: Button) -> void:
	MenuStyle.style_reference_row(button)
	button.focus_mode = Control.FOCUS_ALL


func _play_intro() -> void:
	if UiSettings.reduced_motion():
		return
	# Animate opacity only. Moving a Container's position fights its anchors and
	# can leave the menu misaligned after a window resize.
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.18) \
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
