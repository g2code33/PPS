class_name CreditsOverlay
extends PanelContainer
## Compact Credits & Acknowledgements modal for the duty-desk menu.

signal close_requested

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

const PANEL_WIDTH := 520.0
const PANEL_MIN_HEIGHT := 300.0
const PANEL_VIEWPORT_MARGIN := 24.0

var _close_button: Button
var _scroll_content: VBoxContainer
var _closing := false


func _ready() -> void:
	_build_content()
	_apply_styles()
	configure_viewport(get_viewport_rect().size)


func configure_viewport(viewport_size: Vector2) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var width := minf(PANEL_WIDTH, maxf(260.0, viewport_size.x - PANEL_VIEWPORT_MARGIN * 2.0))
	var available_height := maxf(160.0, viewport_size.y - PANEL_VIEWPORT_MARGIN * 2.0)
	custom_minimum_size = Vector2(width, 0.0)
	var preferred_height := maxf(PANEL_MIN_HEIGHT, get_combined_minimum_size().y)
	var height := minf(preferred_height, available_height)
	size = Vector2(width, height)
	position = (viewport_size - size) * 0.5


func focus_close_button() -> void:
	if is_instance_valid(_close_button) and _close_button.is_inside_tree():
		_close_button.grab_focus()


func prepare_to_close() -> void:
	_closing = true
	if is_instance_valid(_close_button):
		_close_button.disabled = true


func _build_content() -> void:
	name = "CreditsOverlay"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_MIN_HEIGHT)

	var margins := MarginContainer.new()
	margins.name = "CreditsMargins"
	margins.add_theme_constant_override("margin_left", 24)
	margins.add_theme_constant_override("margin_right", 24)
	margins.add_theme_constant_override("margin_top", 20)
	margins.add_theme_constant_override("margin_bottom", 20)
	add_child(margins)

	var column := VBoxContainer.new()
	column.name = "CreditsColumn"
	column.add_theme_constant_override("separation", 14)
	margins.add_child(column)

	var header := HBoxContainer.new()
	header.name = "CreditsHeader"
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)

	var title_block := VBoxContainer.new()
	title_block.name = "TitleBlock"
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.add_theme_constant_override("separation", 3)
	header.add_child(title_block)

	var title := Label.new()
	title.name = "CreditsTitle"
	title.text = "CREDITS & ACKNOWLEDGEMENTS"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	title_block.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "CreditsSubtitle"
	subtitle.text = "PPS — THE PRACTICE"
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	title_block.add_child(subtitle)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "[ESC] CLOSE"
	_close_button.custom_minimum_size = Vector2(106.0, 38.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.tooltip_text = "Close Credits & Acknowledgements"
	_close_button.pressed.connect(_on_close_pressed)
	header.add_child(_close_button)

	var divider := ColorRect.new()
	divider.name = "CreditsDivider"
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.7)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(divider)

	var scroll := ScrollContainer.new()
	scroll.name = "CreditsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	column.add_child(scroll)

	_scroll_content = VBoxContainer.new()
	_scroll_content.name = "CreditsSections"
	_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_content.add_theme_constant_override("separation", 14)
	scroll.add_child(_scroll_content)

	_add_section(
		"PROJECT & CLINICAL DESIGN",
		"PPS — The Practice is an educational pharmacy practice simulator set in a Ghanaian community pharmacy. The project brings together pharmacy-learning scenarios, clinical workflows and interactive formulary content to support practice-based learning."
	)
	_add_section(
		"ENGINEERING & 3D ENVIRONMENT",
		"Built with Godot Engine 4.7.2 and the GL Compatibility renderer. The pharmacy environment, characters, original interface artwork and synthesised effects are assembled for interactive practice. Third-party asset sources and licences are documented in the production asset register and THIRD_PARTY_NOTICES.md."
	)
	_add_section(
		"EDUCATIONAL NOTICE",
		"PPS is an educational simulation only. It is not a diagnostic service or accredited training, and it does not replace professional judgement or current local clinical guidance."
	)


func _add_section(heading_text: String, body_text: String) -> void:
	var section := VBoxContainer.new()
	section.name = heading_text.to_pascal_case().replace(" ", "")
	section.add_theme_constant_override("separation", 5)
	_scroll_content.add_child(section)

	var heading := Label.new()
	heading.name = "Heading"
	heading.text = heading_text
	heading.add_theme_font_size_override("font_size", 11)
	heading.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	heading.add_theme_constant_override("shadow_offset_x", 1)
	heading.add_theme_constant_override("shadow_offset_y", 1)
	section.add_child(heading)

	var body := Label.new()
	body.name = "Description"
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 11)
	body.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	section.add_child(body)


func _apply_styles() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = ThemeFactory.COL_BG_GLASS
	panel_style.border_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.58)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 0.0
	panel_style.content_margin_right = 0.0
	panel_style.content_margin_top = 0.0
	panel_style.content_margin_bottom = 0.0
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	panel_style.shadow_size = 8
	panel_style.anti_aliasing = true
	add_theme_stylebox_override("panel", panel_style)

	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.08)
	resting.border_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.52)
	resting.set_border_width_all(1)
	resting.set_corner_radius_all(10)
	resting.content_margin_left = 8.0
	resting.content_margin_right = 8.0
	resting.content_margin_top = 4.0
	resting.content_margin_bottom = 4.0
	var active := resting.duplicate(true) as StyleBoxFlat
	active.bg_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.18)
	active.border_color = ThemeFactory.COL_GOLD
	for state in ["normal", "disabled"]:
		_close_button.add_theme_stylebox_override(state, resting)
	for state in ["hover", "pressed", "focus"]:
		_close_button.add_theme_stylebox_override(state, active)
	_close_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_close_button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
	_close_button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD)
	_close_button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)
	_close_button.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_MUTED)
	_close_button.add_theme_font_size_override("font_size", 9)


func _on_close_pressed() -> void:
	if not _closing:
		close_requested.emit()
