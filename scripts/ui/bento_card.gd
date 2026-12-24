class_name BentoCard
extends Button
## A keyboard-, gamepad- and pointer-accessible featured menu tile.

signal card_clicked(card_id: String)

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

var card_id: String = ""
var _featured := false
var _hover_tween: Tween


func setup(
		id: String,
		tag_text: String,
		title_text: String,
		subtitle_text: String,
		min_width: float = 220.0,
		is_featured: bool = false
) -> void:
	card_id = id
	name = "Card_" + id.to_pascal_case()
	_featured = is_featured
	text = ""
	custom_minimum_size = Vector2(min_width, 132.0 if is_featured else 120.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "%s — %s" % [tag_text, title_text]
	alignment = HORIZONTAL_ALIGNMENT_LEFT

	var body := VBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 18.0
	body.offset_right = -18.0
	body.offset_top = 14.0
	body.offset_bottom = -14.0
	body.add_theme_constant_override("separation", 6)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)

	var tag_row := HBoxContainer.new()
	tag_row.name = "TagRow"
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(tag_row)

	var tag := Label.new()
	tag.name = "Tag"
	tag.text = tag_text.to_upper()
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color",
		ThemeFactory.COL_EMERALD if is_featured else ThemeFactory.COL_GOLD)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(tag)

	var arrow := Label.new()
	arrow.name = "Arrow"
	arrow.text = "↗"
	arrow.add_theme_font_size_override("font_size", 15)
	arrow.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(arrow)

	var title := Label.new()
	title.name = "Title"
	title.text = title_text
	title.add_theme_font_size_override("font_size", 17 if is_featured else 14)
	title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = subtitle_text
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(subtitle)


func _ready() -> void:
	pressed.connect(_on_pressed)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	resized.connect(_update_pivot)
	_update_pivot()
	apply_pps_style()


func apply_pps_style() -> void:
	var resting := ThemeFactory.create_glass_panel(9, _featured)
	resting.content_margin_left = 16.0
	resting.content_margin_right = 16.0
	resting.content_margin_top = 12.0
	resting.content_margin_bottom = 12.0
	var active := ThemeFactory.create_glass_panel(9, true)
	active.bg_color = ThemeFactory.COL_BG_HOVER
	active.content_margin_left = 16.0
	active.content_margin_right = 16.0
	active.content_margin_top = 12.0
	active.content_margin_bottom = 12.0
	add_theme_stylebox_override("normal", resting)
	add_theme_stylebox_override("hover", active)
	add_theme_stylebox_override("pressed", active)
	add_theme_stylebox_override("focus", active)
	add_theme_stylebox_override("disabled", resting)
	add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_MUTED)

	var tag := get_node_or_null("Body/TagRow/Tag") as Label
	if tag != null:
		tag.add_theme_color_override("font_color",
			ThemeFactory.COL_EMERALD if _featured else ThemeFactory.COL_GOLD)
	var title := get_node_or_null("Body/Title") as Label
	if title != null:
		title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	var subtitle := get_node_or_null("Body/Subtitle") as Label
	if subtitle != null:
		subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)


func _on_pressed() -> void:
	card_clicked.emit(card_id)


func _on_mouse_entered() -> void:
	grab_focus()
	_refresh_motion(true)


func _on_mouse_exited() -> void:
	_refresh_motion(has_focus())


func _on_focus_entered() -> void:
	_refresh_motion(true)


func _on_focus_exited() -> void:
	_refresh_motion(_mouse_is_over())


func _mouse_is_over() -> bool:
	return get_global_rect().has_point(get_global_mouse_position())


func _refresh_motion(active: bool) -> void:
	var resting := ThemeFactory.create_glass_panel(9, _featured)
	var focused := ThemeFactory.create_glass_panel(9, true)
	focused.bg_color = ThemeFactory.COL_BG_HOVER
	add_theme_stylebox_override("normal", focused if active else resting)
	if _hover_tween != null and _hover_tween.is_running():
		_hover_tween.kill()
	if UiSettings.reduced_motion():
		scale = Vector2.ONE
		return
	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale",
		Vector2.ONE * (1.025 if active else 1.0), 0.12)


func _update_pivot() -> void:
	pivot_offset = size * 0.5
