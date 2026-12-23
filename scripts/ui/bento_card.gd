class_name BentoCard
extends Button
## A keyboard-, gamepad- and pointer-accessible featured menu tile.

signal card_clicked(card_id: String)

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

var card_id: String = ""
var _featured := false
var _goal_popover_open := false
var _learning_record_popover_open := false
var _goal_rest_position := Vector2.ZERO
var _learning_record_rest_position := Vector2.ZERO
var _hover_tween: Tween
var _goal_lift_tween: Tween
var _learning_record_lift_tween: Tween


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
	tooltip_text = "" if id in ["career_shift", "progress", "daily_challenge"] \
		else "%s — %s" % [tag_text, title_text]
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
	tag.add_theme_font_size_override("font_size", 11 if id == "daily_challenge" else 10)
	tag.add_theme_color_override("font_color",
		ThemeFactory.COL_EMERALD if is_featured or id == "daily_challenge" else ThemeFactory.COL_GOLD)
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
		var featured_tag := _featured or card_id in ["daily_challenge", "progress"]
		tag.add_theme_font_size_override("font_size", 11 if featured_tag else 10)
		if card_id == "progress":
			tag.add_theme_constant_override("font_spacing", 1)
		tag.add_theme_color_override("font_color",
			ThemeFactory.COL_EMERALD if featured_tag else ThemeFactory.COL_GOLD)
	var title := get_node_or_null("Body/Title") as Label
	if title != null:
		title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	var subtitle := get_node_or_null("Body/Subtitle") as Label
	if subtitle != null:
		subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	if card_id == "progress":
		var shifts_badge := get_node_or_null("Body/TagRow/LearningRecordShiftsBadge") as PanelContainer
		if shifts_badge != null:
			var badge_style := StyleBoxFlat.new()
			badge_style.bg_color = Color(ThemeFactory.COL_GOLD.r,
				ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.12)
			badge_style.border_color = ThemeFactory.COL_GOLD
			badge_style.set_border_width_all(1)
			badge_style.set_corner_radius_all(6)
			badge_style.content_margin_left = 5.0
			badge_style.content_margin_right = 5.0
			badge_style.content_margin_top = 1.0
			badge_style.content_margin_bottom = 1.0
			shifts_badge.add_theme_stylebox_override("panel", badge_style)
		var shifts_label := get_node_or_null(
			"Body/TagRow/LearningRecordShiftsBadge/LearningRecordShiftsValue") as Label
		if shifts_label != null:
			shifts_label.add_theme_font_size_override("font_size", 8)
			shifts_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	if _goal_popover_open:
		_apply_goal_open_style()
	elif _learning_record_popover_open:
		_apply_learning_record_open_style()


func set_goal_popover_open(open: bool) -> void:
	if _goal_popover_open == open:
		return
	_goal_popover_open = open
	if _goal_lift_tween != null and _goal_lift_tween.is_running():
		_goal_lift_tween.kill()
	if open:
		_goal_rest_position = position
		_apply_goal_open_style()
		_goal_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_goal_lift_tween.tween_property(self, "position:y", _goal_rest_position.y - 3.0, 0.15)
	else:
		_refresh_motion(has_focus() or _mouse_is_over())
		_goal_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_goal_lift_tween.tween_property(self, "position:y", _goal_rest_position.y, 0.15)


func _apply_goal_open_style() -> void:
	var luminous := ThemeFactory.create_pharmacy_glass_panel("gold", 10)
	luminous.bg_color = Color(0.055, 0.12, 0.085, 0.96)
	luminous.set_border_width_all(2)
	luminous.border_color = Color("#C9C653")
	luminous.shadow_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.34)
	luminous.shadow_size = 6
	luminous.shadow_offset = Vector2(0.0, -2.0)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, luminous.duplicate(true))


func set_learning_record_popover_open(open: bool) -> void:
	if _learning_record_popover_open == open:
		return
	_learning_record_popover_open = open
	if _learning_record_lift_tween != null and _learning_record_lift_tween.is_running():
		_learning_record_lift_tween.kill()
	if open:
		_learning_record_rest_position = position
		_apply_learning_record_open_style()
		_learning_record_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_learning_record_lift_tween.tween_property(self, "position:y",
			_learning_record_rest_position.y - 3.0, 0.15)
	else:
		_refresh_motion(has_focus() or _mouse_is_over())
		_learning_record_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_learning_record_lift_tween.tween_property(self, "position:y",
			_learning_record_rest_position.y, 0.15)


func _apply_learning_record_open_style() -> void:
	var luminous := ThemeFactory.create_pharmacy_glass_panel("gold", 10)
	luminous.bg_color = Color(0.045, 0.115, 0.082, 0.97)
	luminous.set_border_width_all(2)
	luminous.border_color = Color(0.74, 0.78, 0.32, 1.0)
	luminous.shadow_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.44)
	luminous.shadow_size = 7
	luminous.shadow_offset = Vector2(0.0, -2.0)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, luminous.duplicate(true))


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
	if _goal_popover_open:
		_apply_goal_open_style()
	elif _learning_record_popover_open:
		_apply_learning_record_open_style()
	else:
		add_theme_stylebox_override("normal", resting)
		for state in ["hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, focused)
	if _hover_tween != null and _hover_tween.is_running():
		_hover_tween.kill()
	if UiSettings.reduced_motion():
		scale = Vector2.ONE
		return
	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale",
		Vector2.ONE * (1.02 if active else 1.0), 0.14 if card_id == "progress" else 0.12)


func _update_pivot() -> void:
	pivot_offset = size * 0.5
