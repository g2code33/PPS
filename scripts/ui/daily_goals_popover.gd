extends Control
class_name DailyGoalsPopover
## Compact glass panel for the three persistent daily clinical objectives.

signal close_requested
signal start_shift_requested

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const POPOVER_SIZE := Vector2(370.0, 350.0)
const POINTER_HEIGHT := 8.0
const GOAL_FALLBACKS := [
	{
		"goal_id": "verify_rx",
		"target": 5,
		"reward_xp": 250,
		"icon": "rx_check",
		"title": "Verify 5 prescriptions",
		"description": "Complete valid prescription verification.",
	},
	{
		"goal_id": "catch_traps",
		"target": 2,
		"reward_xp": 300,
		"icon": "shield",
		"title": "Catch 2 allergy or interaction traps",
		"description": "Flag allergy or major interaction issues.",
	},
	{
		"goal_id": "high_safety_shift",
		"target": 1,
		"reward_xp": 200,
		"icon": "pulse",
		"title": "Complete 1 shift with ≥90% case safety",
		"description": "Finish with at least 90% case-level safety.",
	},
]

const COL_PANEL := Color(0.045, 0.075, 0.064, 0.97)
const COL_ROW := Color(0.025, 0.055, 0.042, 0.88)
const COL_GOLD := Color("#E0BA42")
const COL_EMERALD := Color("#21B873")
const COL_TEXT := Color("#F2F4ED")
const COL_MUTED := Color("#A8B8AF")

class GoalVectorIcon extends Control:
	var icon_type := "rx_check"

	func _ready() -> void:
		custom_minimum_size = Vector2(30.0, 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_icon_type(value: String) -> void:
		icon_type = value
		queue_redraw()

	func _draw() -> void:
		var offset := size * 0.5 - Vector2(15.0, 15.0)
		var gold := Color("#E0BA42")
		var emerald := Color("#21B873")
		match icon_type:
			"rx_check":
				draw_rect(Rect2(offset + Vector2(6.0, 3.0), Vector2(17.0, 23.0)),
					emerald, false, 1.6, true)
				draw_line(offset + Vector2(10.0, 9.0), offset + Vector2(19.0, 9.0),
					gold, 1.5, true)
				draw_line(offset + Vector2(10.0, 13.0), offset + Vector2(15.0, 13.0),
					emerald, 1.4, true)
				draw_line(offset + Vector2(10.0, 20.0), offset + Vector2(13.0, 23.0),
					gold, 2.0, true)
				draw_line(offset + Vector2(13.0, 23.0), offset + Vector2(20.0, 16.0),
					gold, 2.0, true)
			"shield":
				var shield := PackedVector2Array([
					offset + Vector2(15.0, 2.0), offset + Vector2(25.0, 6.0),
					offset + Vector2(24.0, 17.0), offset + Vector2(15.0, 27.0),
					offset + Vector2(6.0, 17.0), offset + Vector2(5.0, 6.0),
					offset + Vector2(15.0, 2.0),
				])
				draw_polyline(shield, emerald, 2.0, true)
				draw_line(offset + Vector2(10.0, 15.0), offset + Vector2(14.0, 19.0),
					gold, 2.0, true)
				draw_line(offset + Vector2(14.0, 19.0), offset + Vector2(21.0, 11.0),
					gold, 2.0, true)
			"pulse":
				var pulse := PackedVector2Array([
					offset + Vector2(2.0, 16.0), offset + Vector2(8.0, 16.0),
					offset + Vector2(11.0, 10.0), offset + Vector2(15.0, 22.0),
					offset + Vector2(19.0, 7.0), offset + Vector2(22.0, 16.0),
					offset + Vector2(28.0, 16.0),
				])
				draw_polyline(pulse, gold, 2.0, true)
				draw_arc(offset + Vector2(15.0, 15.0), 13.0, 0.0, TAU, 32,
					emerald, 1.2, true)


var _profile_store: Node
var _panel_box: StyleBoxFlat
var _goal_data: Array[Dictionary] = []
var _goal_rows: Dictionary = {}
var _close_button: Button
var _countdown_label: Label
var _open_position := Vector2.ZERO
var _pointer_x := POPOVER_SIZE.x * 0.5
var _animation_tween: Tween
var _countdown_timer: Timer
var _last_date := ""


func configure(profile_store: Node) -> void:
	_profile_store = profile_store


func _ready() -> void:
	custom_minimum_size = POPOVER_SIZE
	size = POPOVER_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 60
	_panel_box = _panel_style()
	resized.connect(queue_redraw)
	if _profile_store == null:
		_profile_store = get_node_or_null("/root/SaveManager")
	_refresh_goal_data()
	_build_content()
	_update_goal_rows()
	_countdown_timer = Timer.new()
	_countdown_timer.name = "DailyGoalCountdownTimer"
	_countdown_timer.one_shot = false
	_countdown_timer.wait_time = 1.0
	_countdown_timer.timeout.connect(_on_countdown_tick)
	add_child(_countdown_timer)
	_update_countdown()


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.name = "DailyGoalsMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 13)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var content := VBoxContainer.new()
	content.name = "DailyGoalsContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	content.add_child(_build_header())
	content.add_child(_make_divider())

	var rows := VBoxContainer.new()
	rows.name = "DailyGoalRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	content.add_child(rows)
	for definition in _goal_data:
		var row := _build_goal_row(definition)
		rows.add_child(row)
		_goal_rows[str(definition.get("goal_id", ""))] = row

	var start_button := Button.new()
	start_button.name = "StartShiftForGoal"
	start_button.text = "START SHIFT FOR GOAL  >"
	start_button.custom_minimum_size = Vector2(0.0, 42.0)
	start_button.focus_mode = Control.FOCUS_ALL
	start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	start_button.add_theme_font_size_override("font_size", 10)
	start_button.add_theme_color_override("font_color", COL_TEXT)
	start_button.add_theme_color_override("font_hover_color", COL_TEXT)
	start_button.add_theme_color_override("font_pressed_color", COL_TEXT)
	start_button.add_theme_color_override("font_focus_color", COL_TEXT)
	start_button.add_theme_stylebox_override("normal", _cta_style(false))
	start_button.add_theme_stylebox_override("hover", _cta_style(true))
	start_button.add_theme_stylebox_override("focus", _cta_style(true))
	start_button.add_theme_stylebox_override("pressed", _cta_style(true))
	start_button.pressed.connect(func() -> void: start_shift_requested.emit())
	content.add_child(start_button)


func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.name = "DailyGoalsHeader"
	header.custom_minimum_size.y = 34.0
	header.add_theme_constant_override("separation", 10)
	var title_block := VBoxContainer.new()
	title_block.name = "DailyGoalsTitleBlock"
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.alignment = BoxContainer.ALIGNMENT_CENTER
	title_block.add_theme_constant_override("separation", 2)
	header.add_child(title_block)
	var title := _make_label("DailyGoalsTitle", "DAILY CLINICAL OBJECTIVES", 12, COL_EMERALD)
	title_block.add_child(title)
	_countdown_label = _make_label("ResetCountdown", "RESETS IN 00:00:00", 8, COL_MUTED)
	title_block.add_child(_countdown_label)

	_close_button = Button.new()
	_close_button.name = "CloseDailyGoals"
	_close_button.text = "×"
	_close_button.custom_minimum_size = Vector2(32.0, 30.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 19)
	_close_button.add_theme_color_override("font_color", COL_MUTED)
	_close_button.add_theme_color_override("font_hover_color", COL_GOLD)
	_close_button.add_theme_stylebox_override("normal", _close_style(false))
	_close_button.add_theme_stylebox_override("hover", _close_style(true))
	_close_button.add_theme_stylebox_override("focus", _close_style(true))
	_close_button.add_theme_stylebox_override("pressed", _close_style(true))
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)
	return header


func _build_goal_row(definition: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "DailyGoal_" + str(definition.get("goal_id", "")).to_pascal_case()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 62.0
	row.add_theme_stylebox_override("panel", _row_style())
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.name = "GoalRowContent"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 7)
	margin.add_child(line)
	var icon := GoalVectorIcon.new()
	icon.name = "GoalIcon"
	icon.set_icon_type(str(definition.get("icon", "rx_check")))
	line.add_child(icon)

	var details := VBoxContainer.new()
	details.name = "GoalDetails"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 2)
	line.add_child(details)
	var title := _make_label("GoalTitle", str(definition.get("title", "DAILY GOAL")), 9, COL_TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(title)
	var progress_line := HBoxContainer.new()
	progress_line.name = "GoalProgressLine"
	progress_line.add_theme_constant_override("separation", 6)
	details.add_child(progress_line)
	var progress := ProgressBar.new()
	progress.name = "GoalProgress"
	progress.custom_minimum_size = Vector2(0.0, 5.0)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.min_value = 0.0
	progress.max_value = maxi(1, int(definition.get("target", 1)))
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background", _progress_style(false))
	progress.add_theme_stylebox_override("fill", _progress_style(true))
	progress_line.add_child(progress)
	var count := _make_label("GoalCount", "0 / %d" % int(definition.get("target", 1)), 7, COL_MUTED)
	count.custom_minimum_size.x = 34.0
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_line.add_child(count)

	var badge := PanelContainer.new()
	badge.name = "GoalBadge"
	badge.custom_minimum_size = Vector2(54.0, 23.0)
	badge.add_theme_stylebox_override("panel", _badge_style(false))
	line.add_child(badge)
	var badge_label := _make_label("BadgeLabel", "+%d XP" % int(definition.get("reward_xp", 0)), 7, COL_GOLD)
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(badge_label)

	return row


func refresh_goals() -> void:
	_refresh_goal_data()
	_update_goal_rows()
	_update_countdown()


func _refresh_goal_data() -> void:
	var raw: Variant = _profile_store.call("get_daily_goals") if _profile_store != null \
		and _profile_store.has_method("get_daily_goals") else GOAL_FALLBACKS
	_goal_data.clear()
	if raw is Array:
		for value in raw as Array:
			if value is Dictionary:
				_goal_data.append((value as Dictionary).duplicate(true))
	if _goal_data.is_empty():
		for value in GOAL_FALLBACKS:
			var fallback := (value as Dictionary).duplicate(true)
			fallback["progress"] = 0
			fallback["completed"] = false
			_goal_data.append(fallback)
	_last_date = Time.get_date_string_from_system()


func _update_goal_rows() -> void:
	for definition in _goal_data:
		var goal_id := str(definition.get("goal_id", ""))
		var row_value: Variant = _goal_rows.get(goal_id)
		if not is_instance_valid(row_value as Node):
			continue
		var row := row_value as Control
		var target := maxi(1, int(definition.get("target", 1)))
		var progress_value := clampi(int(definition.get("progress", 0)), 0, target)
		var complete := bool(definition.get("completed", false))
		var icon := row.find_child("GoalIcon", true, false) as GoalVectorIcon
		if icon != null:
			icon.set_icon_type(str(definition.get("icon", "rx_check")))
		var title := row.find_child("GoalTitle", true, false) as Label
		if title != null:
			title.text = str(definition.get("title", "DAILY GOAL"))
		var progress := row.find_child("GoalProgress", true, false) as ProgressBar
		if progress != null:
			progress.max_value = target
			progress.value = progress_value
		var count := row.find_child("GoalCount", true, false) as Label
		if count != null:
			count.text = "%d / %d" % [progress_value, target]
		var badge := row.find_child("GoalBadge", true, false) as PanelContainer
		var badge_label := row.find_child("BadgeLabel", true, false) as Label
		if badge != null:
			badge.add_theme_stylebox_override("panel", _badge_style(complete))
		if badge_label != null:
			badge_label.text = "✓ DONE" if complete else "+%d XP" % int(definition.get("reward_xp", 0))
			badge_label.add_theme_color_override("font_color", COL_EMERALD if complete else COL_GOLD)


func set_open_position(target: Vector2) -> void:
	_open_position = target
	if not visible or _animation_tween == null or not _animation_tween.is_running():
		position = target


func set_pointer_x(value: float) -> void:
	_pointer_x = clampf(value, 20.0, POPOVER_SIZE.x - 20.0)
	queue_redraw()


func open_popover() -> void:
	_kill_animation()
	refresh_goals()
	_open_position = position
	visible = true
	modulate.a = 0.0
	position = _open_position + Vector2(0.0, 8.0)
	if _countdown_timer != null:
		_countdown_timer.start()
	_animation_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_animation_tween.set_parallel(true)
	_animation_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_animation_tween.tween_property(self, "position", _open_position, 0.15)
	_close_button.call_deferred("grab_focus")


func close_popover(immediate: bool = false) -> void:
	if not visible:
		return
	_kill_animation()
	if _countdown_timer != null:
		_countdown_timer.stop()
	if immediate:
		visible = false
		modulate.a = 1.0
		position = _open_position
		return
	var destination := _open_position + Vector2(0.0, 8.0)
	_animation_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_animation_tween.set_parallel(true)
	_animation_tween.tween_property(self, "modulate:a", 0.0, 0.15)
	_animation_tween.tween_property(self, "position", destination, 0.15)
	_animation_tween.set_parallel(false)
	_animation_tween.tween_callback(func() -> void:
		visible = false
		position = _open_position
	)


func is_open() -> bool:
	return visible and (modulate.a > 0.0 or (_animation_tween != null and _animation_tween.is_running()))


func _on_countdown_tick() -> void:
	var today := Time.get_date_string_from_system()
	if today != _last_date:
		refresh_goals()
	_update_countdown()


func _update_countdown() -> void:
	if _countdown_label == null:
		return
	var now := Time.get_datetime_dict_from_system()
	var seconds_today := int(now.get("hour", 0)) * 3600 \
		+ int(now.get("minute", 0)) * 60 + int(now.get("second", 0))
	var seconds_left := maxi(0, 86400 - seconds_today)
	var hours := seconds_left / 3600
	var minutes := (seconds_left % 3600) / 60
	var seconds := seconds_left % 60
	_countdown_label.text = "RESETS IN %02d:%02d:%02d" % [hours, minutes, seconds]


func _draw() -> void:
	if _panel_box != null:
		draw_style_box(_panel_box, Rect2(Vector2.ZERO, size))
	var base := size.y - 1.0
	var points := PackedVector2Array([
		Vector2(_pointer_x - 10.0, base),
		Vector2(_pointer_x + 10.0, base),
		Vector2(_pointer_x, size.y + POINTER_HEIGHT),
	])
	draw_colored_polygon(points, COL_PANEL)
	draw_line(points[0], points[2], COL_GOLD, 1.5, true)
	draw_line(points[2], points[1], COL_EMERALD, 1.5, true)


func _panel_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_pharmacy_glass_panel("gold", 10)
	style.bg_color = COL_PANEL
	style.border_color = Color("#B8B64E")
	style.set_border_width_all(1)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


func _row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_ROW
	style.border_color = Color(0.13, 0.46, 0.31, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _progress_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_GOLD if filled else Color(0.10, 0.14, 0.12, 1.0)
	style.set_corner_radius_all(3)
	return style


func _badge_style(complete: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.16) \
		if complete else Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.11)
	style.border_color = COL_EMERALD if complete else Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _cta_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.32, 0.22, 0.92) if active else Color(0.07, 0.22, 0.15, 0.88)
	style.border_color = COL_GOLD if active else Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _close_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.14) \
		if active else Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.64) \
		if active else Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(1 if active else 0)
	style.set_corner_radius_all(6)
	return style


func _make_divider() -> ColorRect:
	var divider := ColorRect.new()
	divider.name = "DailyGoalsDivider"
	divider.custom_minimum_size.y = 1.0
	divider.color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.48)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


func _make_label(label_name: String, text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _kill_animation() -> void:
	if _animation_tween != null and _animation_tween.is_running():
		_animation_tween.kill()
