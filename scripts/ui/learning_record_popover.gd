extends PanelContainer
class_name LearningRecordPopover
## Lightweight, anchored summary of persisted practice and shift history.

signal close_requested
signal analytics_requested

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const ShiftSummaryScript := preload("res://scripts/ui/shift_summary_overlay.gd")
const POPOVER_SIZE := Vector2(380.0, 360.0)
const POINTER_HEIGHT := 8.0

const COL_PANEL := Color(0.04, 0.07, 0.06, 0.94)
const COL_TILE := Color(0.06, 0.11, 0.09, 0.90)
const COL_ROW := Color(0.06, 0.10, 0.09, 0.88)
const COL_EMERALD := Color("#21B873")
const COL_GOLD := Color("#E0BA42")
const COL_TEXT := Color("#F2F4ED")
const COL_MUTED := Color("#A8B8AF")
const COL_METALLIC_BORDER := Color(0.88, 0.73, 0.26, 0.45)


class ClipboardIcon extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(18.0, 18.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var offset := size * 0.5 - Vector2(9.0, 9.0)
		draw_rect(Rect2(offset + Vector2(3.0, 3.0), Vector2(12.0, 14.0)),
			COL_EMERALD, false, 1.5, true)
		draw_rect(Rect2(offset + Vector2(6.0, 1.5), Vector2(6.0, 4.0)),
			COL_GOLD, false, 1.4, true)
		draw_line(offset + Vector2(6.0, 9.0), offset + Vector2(8.0, 9.0),
			COL_GOLD, 1.5, true)
		draw_line(offset + Vector2(7.0, 8.0), offset + Vector2(7.0, 10.0),
			COL_GOLD, 1.5, true)
		draw_line(offset + Vector2(10.0, 9.0), offset + Vector2(13.0, 9.0),
			COL_EMERALD, 1.2, true)
		draw_line(offset + Vector2(6.0, 13.0), offset + Vector2(12.0, 13.0),
			COL_EMERALD, 1.2, true)


class ClipboardEmblem extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(36.0, 36.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var offset := size * 0.5 - Vector2(18.0, 18.0)
		draw_rect(Rect2(offset + Vector2(7.0, 5.0), Vector2(22.0, 27.0)),
			COL_EMERALD, false, 1.8, true)
		draw_rect(Rect2(offset + Vector2(13.0, 2.5), Vector2(10.0, 6.0)),
			COL_GOLD, false, 1.7, true)
		draw_line(offset + Vector2(12.0, 14.0), offset + Vector2(24.0, 14.0),
			COL_GOLD, 1.6, true)
		draw_line(offset + Vector2(18.0, 10.5), offset + Vector2(18.0, 17.5),
			COL_GOLD, 1.6, true)
		draw_line(offset + Vector2(12.0, 24.0), offset + Vector2(16.0, 27.0),
			COL_EMERALD, 1.8, true)
		draw_line(offset + Vector2(16.0, 27.0), offset + Vector2(25.0, 20.0),
			COL_EMERALD, 1.8, true)


var _save_manager: Node
var _panel_style: StyleBoxFlat
var _open_position := Vector2.ZERO
var _pointer_x := POPOVER_SIZE.x * 0.5
var _animation_tween: Tween
var _cases_value: Label
var _catches_value: Label
var _best_grade_value: Label
var _shift_rows: VBoxContainer
var _close_button: Button
var _analytics_button_plate: PanelContainer


func configure(save_manager: Node) -> void:
	_save_manager = save_manager


func _ready() -> void:
	custom_minimum_size = POPOVER_SIZE
	size = POPOVER_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 62
	_panel_style = _make_panel_style()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(queue_redraw)
	if _save_manager == null:
		_save_manager = get_node_or_null("/root/SaveManager")
	_build_content()
	reapply_record_styles()
	refresh_record()


func reapply_record_styles() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for tile_name in ["CasesMetricTile", "CatchesMetricTile", "BestGradeMetricTile"]:
		var tile := find_child(tile_name, true, false) as PanelContainer
		if tile != null:
			tile.add_theme_stylebox_override("panel", _tile_style())
	var recent_badge := find_child("RecentRotationsBadge", true, false) as PanelContainer
	if recent_badge != null:
		recent_badge.add_theme_stylebox_override("panel", _recent_badge_style())
	var empty_state := find_child("LearningRecordEmptyState", true, false) as PanelContainer
	if empty_state != null:
		empty_state.add_theme_stylebox_override("panel", _empty_state_style())
	for badge in find_children("ClinicalGradeBadge", "PanelContainer", true, false):
		var grade_label := (badge as Control).find_child("GradeValue", true, false) as Label
		if grade_label != null:
			(badge as PanelContainer).add_theme_stylebox_override("panel",
				_grade_badge_style(grade_label.text))
	for pill in find_children("ShiftXPPill", "PanelContainer", true, false):
		(pill as PanelContainer).add_theme_stylebox_override("panel", _xp_pill_style())
	var analytics_button := find_child("OpenFullAnalytics", true, false) as Button
	if analytics_button != null:
		analytics_button.custom_minimum_size = Vector2(0.0, 44.0)
		analytics_button.add_theme_font_size_override("font_size", 10)
		analytics_button.add_theme_color_override("font_color", COL_TEXT)
		analytics_button.add_theme_color_override("font_hover_color", COL_TEXT)
		analytics_button.add_theme_color_override("font_pressed_color", COL_TEXT)
		analytics_button.add_theme_color_override("font_focus_color", COL_TEXT)
		var clear_button_style := StyleBoxEmpty.new()
		for state in ["normal", "hover", "focus", "pressed", "disabled"]:
			analytics_button.add_theme_stylebox_override(state, clear_button_style)
		if is_instance_valid(_analytics_button_plate):
			_analytics_button_plate.add_theme_stylebox_override("panel", _button_style(false))
	if is_instance_valid(_close_button):
		_close_button.custom_minimum_size = Vector2(44.0, 44.0)
		_close_button.add_theme_font_size_override("font_size", 18)
		_close_button.add_theme_color_override("font_color", COL_MUTED)
		_close_button.add_theme_color_override("font_hover_color", COL_GOLD)
		_close_button.add_theme_stylebox_override("normal", _close_style(false))
		_close_button.add_theme_stylebox_override("hover", _close_style(true))
		_close_button.add_theme_stylebox_override("focus", _close_style(true))
		_close_button.add_theme_stylebox_override("pressed", _close_style(true))
		_close_button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	var title := find_child("LearningRecordPopoverTitle", true, false) as Label
	if title != null:
		title.add_theme_color_override("font_color", COL_TEXT)
	var recent_label := find_child("RecentRotationsLabel", true, false) as Label
	if recent_label != null:
		recent_label.add_theme_color_override("font_color", COL_MUTED)
	for value_label in find_children("MetricValue", "Label", true, false):
		var tile := value_label.get_parent().get_parent() as Control
		var value_color := COL_TEXT
		if tile != null and tile.name == "CatchesMetricTile":
			value_color = COL_EMERALD
		elif tile != null and tile.name == "BestGradeMetricTile":
			value_color = COL_GOLD
		(value_label as Label).add_theme_color_override("font_color", value_color)
	for caption in find_children("MetricCaption", "Label", true, false):
		(caption as Label).add_theme_color_override("font_color", COL_MUTED)
	for shift_title in find_children("ShiftTitle", "Label", true, false):
		(shift_title as Label).add_theme_color_override("font_color", COL_TEXT)
	for detail in find_children("ShiftSubDetail", "Label", true, false):
		(detail as Label).add_theme_color_override("font_color", COL_MUTED)
	for xp_label in find_children("ShiftXP", "Label", true, false):
		(xp_label as Label).add_theme_color_override("font_color", COL_GOLD)
	for grade_value in find_children("GradeValue", "Label", true, false):
		var grade_label := grade_value as Label
		grade_label.add_theme_color_override("font_color", _grade_color(grade_label.text))
	var empty_title := find_child("EmptyStateTitle", true, false) as Label
	if empty_title != null:
		empty_title.add_theme_color_override("font_color", COL_TEXT)
	var guidance := find_child("EmptyStateGuidance", true, false) as Label
	if guidance != null:
		guidance.add_theme_color_override("font_color", COL_MUTED)


func _set_analytics_button_active(active: bool) -> void:
	if is_instance_valid(_analytics_button_plate):
		_analytics_button_plate.add_theme_stylebox_override("panel", _button_style(active))


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.name = "LearningRecordMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_bottom = -POINTER_HEIGHT
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var content := VBoxContainer.new()
	content.name = "LearningRecordContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 7)
	margin.add_child(content)
	content.add_child(_build_header())
	content.add_child(_build_telemetry())

	_shift_rows = VBoxContainer.new()
	_shift_rows.name = "RecentShiftRows"
	_shift_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shift_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shift_rows.add_theme_constant_override("separation", 5)
	content.add_child(_shift_rows)

	var analytics_button := Button.new()
	analytics_button.name = "OpenFullAnalytics"
	analytics_button.text = "OPEN FULL ANALYTICS  >"
	analytics_button.custom_minimum_size = Vector2(0.0, 44.0)
	analytics_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	analytics_button.focus_mode = Control.FOCUS_ALL
	analytics_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	analytics_button.add_theme_font_size_override("font_size", 10)
	analytics_button.add_theme_color_override("font_color", COL_TEXT)
	analytics_button.add_theme_color_override("font_hover_color", COL_TEXT)
	analytics_button.add_theme_color_override("font_pressed_color", COL_TEXT)
	analytics_button.add_theme_color_override("font_focus_color", COL_TEXT)
	var clear_button_style := StyleBoxEmpty.new()
	for state in ["normal", "hover", "focus", "pressed", "disabled"]:
		analytics_button.add_theme_stylebox_override(state, clear_button_style)
	_analytics_button_plate = PanelContainer.new()
	_analytics_button_plate.name = "AnalyticsButtonPlate"
	_analytics_button_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_analytics_button_plate.offset_top = 3.0
	_analytics_button_plate.offset_bottom = -3.0
	_analytics_button_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_analytics_button_plate.show_behind_parent = true
	_analytics_button_plate.add_theme_stylebox_override("panel", _button_style(false))
	analytics_button.add_child(_analytics_button_plate)
	analytics_button.mouse_entered.connect(_set_analytics_button_active.bind(true))
	analytics_button.mouse_exited.connect(_set_analytics_button_active.bind(false))
	analytics_button.focus_entered.connect(_set_analytics_button_active.bind(true))
	analytics_button.focus_exited.connect(_set_analytics_button_active.bind(false))
	analytics_button.pressed.connect(func() -> void: analytics_requested.emit())
	content.add_child(analytics_button)


func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.name = "LearningRecordHeader"
	header.custom_minimum_size.y = 44.0
	header.add_theme_constant_override("separation", 7)
	var icon := ClipboardIcon.new()
	icon.name = "ClipboardHeaderIcon"
	header.add_child(icon)

	var title := _make_label("LearningRecordPopoverTitle", "PRACTICE & SHIFT LOG", 13, COL_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var recent_badge := PanelContainer.new()
	recent_badge.name = "RecentRotationsBadge"
	recent_badge.add_theme_stylebox_override("panel", _recent_badge_style())
	header.add_child(recent_badge)
	var recent_label := _make_label("RecentRotationsLabel", "RECENT ROTATIONS", 8, COL_MUTED)
	recent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recent_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	recent_badge.add_child(recent_label)

	_close_button = Button.new()
	_close_button.name = "CloseLearningRecord"
	_close_button.text = "×"
	_close_button.custom_minimum_size = Vector2(44.0, 44.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 18)
	_close_button.add_theme_color_override("font_color", COL_MUTED)
	_close_button.add_theme_color_override("font_hover_color", COL_GOLD)
	_close_button.add_theme_color_override("font_pressed_color", COL_GOLD)
	_close_button.add_theme_stylebox_override("normal", _close_style(false))
	_close_button.add_theme_stylebox_override("hover", _close_style(true))
	_close_button.add_theme_stylebox_override("focus", _close_style(true))
	_close_button.add_theme_stylebox_override("pressed", _close_style(true))
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)
	return header


func _build_telemetry() -> HBoxContainer:
	var strip := HBoxContainer.new()
	strip.name = "LearningRecordTelemetry"
	strip.custom_minimum_size.y = 58.0
	strip.add_theme_constant_override("separation", 8)
	var cases_tile := _build_metric_tile("CasesMetricTile", "CASES", COL_TEXT)
	_cases_value = cases_tile.get_node("MetricContent/MetricValue") as Label
	strip.add_child(cases_tile)
	var catches_tile := _build_metric_tile("CatchesMetricTile", "CATCHES", COL_EMERALD)
	_catches_value = catches_tile.get_node("MetricContent/MetricValue") as Label
	strip.add_child(catches_tile)
	var grade_tile := _build_metric_tile("BestGradeMetricTile", "BEST GRADE", COL_GOLD)
	_best_grade_value = grade_tile.get_node("MetricContent/MetricValue") as Label
	strip.add_child(grade_tile)
	return strip


func _build_metric_tile(tile_name: String, caption: String, value_color: Color) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = tile_name
	tile.custom_minimum_size = Vector2(0.0, 58.0)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _tile_style())
	var content := VBoxContainer.new()
	content.name = "MetricContent"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 1)
	tile.add_child(content)
	var value := _make_label("MetricValue", "0", 16, value_color)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(value)
	var label := _make_label("MetricCaption", caption, 10, COL_MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(label)
	return tile


func refresh_record() -> void:
	var profile: Dictionary = {}
	var shift_history: Array[Dictionary] = []
	if _save_manager != null and is_instance_valid(_save_manager):
		if _save_manager.has_method("get_profile"):
			var raw_profile: Variant = _save_manager.call("get_profile")
			if raw_profile is Dictionary:
				profile = raw_profile as Dictionary
		if _save_manager.has_method("get_shift_history"):
			var raw_history: Variant = _save_manager.call("get_shift_history")
			if raw_history is Array:
				for entry in raw_history as Array:
					if entry is Dictionary:
						shift_history.append((entry as Dictionary).duplicate(true))

	if is_instance_valid(_cases_value):
		_cases_value.text = "%d" % maxi(0, int(profile.get("total_prescriptions_verified", 0)))
		_catches_value.text = "%d" % maxi(0, int(profile.get("total_clinical_catches", 0)))
	if is_instance_valid(_best_grade_value):
		_best_grade_value.text = _best_grade(shift_history)
		_best_grade_value.add_theme_color_override("font_color",
			_grade_color(_best_grade_value.text))
	_populate_recent_shifts(shift_history)


func _populate_recent_shifts(history: Array[Dictionary]) -> void:
	if not is_instance_valid(_shift_rows):
		return
	for child in _shift_rows.get_children():
		_shift_rows.remove_child(child)
		child.queue_free()
	if history.is_empty():
		_shift_rows.add_child(_build_empty_state())
		return
	var first_index := maxi(0, history.size() - 3)
	for index in range(history.size() - 1, first_index - 1, -1):
		_shift_rows.add_child(_build_shift_row(history[index], index))


func _build_shift_row(entry: Dictionary, index: int) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "ShiftHistoryRow_%02d" % (index + 1)
	row.custom_minimum_size = Vector2(0.0, 50.0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", _history_row_style())
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.name = "ShiftHistoryRowContent"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 7)
	margin.add_child(line)

	var grade := _grade_for_entry(entry)
	var grade_badge := PanelContainer.new()
	grade_badge.name = "ClinicalGradeBadge"
	grade_badge.custom_minimum_size = Vector2(34.0, 34.0)
	grade_badge.add_theme_stylebox_override("panel", _grade_badge_style(grade))
	line.add_child(grade_badge)
	var grade_label := _make_label("GradeValue", grade, 13, _grade_color(grade))
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grade_badge.add_child(grade_label)

	var detail := VBoxContainer.new()
	detail.name = "ShiftDetails"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 1)
	line.add_child(detail)
	var shift_title := _make_label("ShiftTitle", _format_shift_title(entry, index), 12, COL_TEXT)
	shift_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shift_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_child(shift_title)
	var safety := "—"
	if entry.has("safety_percent"):
		safety = "%d%%" % roundi(clampf(float(entry.get("safety_percent", 0.0)), 0.0, 100.0))
	var completed := maxi(0, int(entry.get("completed", 0)))
	var total := maxi(0, int(entry.get("total", 0)))
	var sub_detail := _make_label("ShiftSubDetail",
		"%d/%d Verified • %s Safety" % [completed, total, safety], 10, COL_MUTED)
	sub_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_child(sub_detail)

	var xp_pill := PanelContainer.new()
	xp_pill.name = "ShiftXPPill"
	xp_pill.custom_minimum_size = Vector2(62.0, 24.0)
	xp_pill.add_theme_stylebox_override("panel", _xp_pill_style())
	line.add_child(xp_pill)
	var xp_label := _make_label("ShiftXP", "+%d XP" % maxi(0, int(entry.get("xp_earned", 0))), 10, COL_GOLD)
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xp_pill.add_child(xp_label)
	return row


func _build_empty_state() -> PanelContainer:
	var empty := PanelContainer.new()
	empty.name = "LearningRecordEmptyState"
	empty.custom_minimum_size = Vector2(0.0, 138.0)
	empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty.add_theme_stylebox_override("panel", _empty_state_style())
	var content := VBoxContainer.new()
	content.name = "EmptyStateContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	empty.add_child(content)
	var emblem := ClipboardEmblem.new()
	emblem.name = "EmptyStateClipboardEmblem"
	content.add_child(emblem)
	var title := _make_label("EmptyStateTitle", "No Shifts Logged Yet", 13, COL_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var guidance := _make_label("EmptyStateGuidance",
		"Complete your first pharmacy rotation to review verified prescriptions, clinical catches, and safety scores.",
		11, COL_MUTED)
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guidance.custom_minimum_size = Vector2(300.0, 0.0)
	content.add_child(guidance)
	return empty


func _best_grade(history: Array[Dictionary]) -> String:
	var best_grade := "—"
	var best_score := 0
	for entry in history:
		var grade := _grade_for_entry(entry)
		var score := _grade_score(grade)
		if score > best_score:
			best_score = score
			best_grade = grade
	return best_grade


func _grade_for_entry(entry: Dictionary) -> String:
	var accuracy := float(entry.get("accuracy", 0.0))
	if accuracy <= 1.0:
		accuracy *= 100.0
	var errors := 0
	var log: Variant = entry.get("case_log", [])
	if log is Array:
		for outcome in log as Array:
			if outcome is Dictionary and str((outcome as Dictionary).get("status", "")) == "ERROR":
				errors += 1
	return ShiftSummaryScript.grade_for_accuracy(clampf(accuracy, 0.0, 100.0), errors)


func _grade_score(grade: String) -> int:
	match grade:
		"S":
			return 5
		"A":
			return 4
		"B":
			return 3
		"C":
			return 2
		"D":
			return 1
		_:
			return 0


func _grade_color(grade: String) -> Color:
	match grade:
		"S", "A":
			return COL_GOLD
		"B":
			return COL_EMERALD
		"C":
			return COL_TEXT
		"D":
			return Color("#E66B5F")
		_:
			return COL_MUTED


func _format_shift_title(entry: Dictionary, index: int) -> String:
	var shift_day := maxi(1, int(entry.get("shift_day", index + 1)))
	var raw_title := str(entry.get("shift_title", "")).strip_edges()
	if raw_title.is_empty():
		return "Shift %02d • Community Counter" % shift_day
	raw_title = raw_title.replace(" COMPLETE", "")
	var location := "Community Counter"
	if "•" in raw_title:
		location = raw_title.get_slice("•", 1).strip_edges().capitalize()
	return "Shift %02d • %s" % [shift_day, location]


func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL
	style.border_color = COL_METALLIC_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0.0, 4.0)
	style.anti_aliasing = true
	return style


func _tile_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_TILE
	style.border_color = Color(0.18, 0.44, 0.32, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _history_row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_ROW
	style.border_color = Color(0.13, 0.36, 0.27, 0.54)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _empty_state_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.10, 0.09, 0.85)
	style.border_color = Color(0.13, 0.36, 0.27, 0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style


func _grade_badge_style(grade: String) -> StyleBoxFlat:
	var accent := _grade_color(grade)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.11)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.66)
	style.set_border_width_all(1)
	style.set_corner_radius_all(17)
	return style


func _xp_pill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.12)
	style.border_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.70)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	return style


func _recent_badge_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.15, 0.12, 0.84)
	style.border_color = Color(ThemeFactory.COL_BORDER_SUBTLE.r,
		ThemeFactory.COL_BORDER_SUBTLE.g, ThemeFactory.COL_BORDER_SUBTLE.b, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _button_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.31, 0.22, 0.96) if active else Color(0.07, 0.23, 0.16, 0.94)
	style.border_color = COL_GOLD if active else Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.76)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	return style


func _close_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.13) \
		if active else Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.62) \
		if active else Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(1 if active else 0)
	style.set_corner_radius_all(6)
	return style


func _make_label(label_name: String, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func set_open_position(target: Vector2) -> void:
	_open_position = target
	if not visible or _animation_tween == null or not _animation_tween.is_running():
		position = target


func set_pointer_x(value: float) -> void:
	_pointer_x = clampf(value, 20.0, POPOVER_SIZE.x - 20.0)
	queue_redraw()


func open_popover() -> void:
	_kill_animation()
	refresh_record()
	_open_position = position
	visible = true
	modulate.a = 0.0
	position = _open_position + Vector2(0.0, 8.0)
	_animation_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_animation_tween.set_parallel(true)
	_animation_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_animation_tween.tween_property(self, "position", _open_position, 0.15)
	if is_instance_valid(_close_button):
		_close_button.call_deferred("grab_focus")


func close_popover(immediate: bool = false) -> void:
	if not visible:
		return
	_kill_animation()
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


func _draw() -> void:
	var panel_height := maxf(0.0, size.y - POINTER_HEIGHT)
	draw_style_box(_panel_style, Rect2(Vector2.ZERO, Vector2(size.x, panel_height)))
	var pointer_points := PackedVector2Array([
		Vector2(_pointer_x - 11.0, panel_height - 1.0),
		Vector2(_pointer_x + 11.0, panel_height - 1.0),
		Vector2(_pointer_x, size.y - 1.0),
	])
	draw_colored_polygon(pointer_points, COL_PANEL)
	draw_line(pointer_points[0], pointer_points[2], COL_GOLD, 1.5, true)
	draw_line(pointer_points[2], pointer_points[1], COL_EMERALD, 1.5, true)
	var left := 10.0
	var width := maxf(1.0, size.x - 20.0)
	var segments := 36
	for index in segments:
		var start_x := left + width * float(index) / float(segments)
		var end_x := left + width * float(index + 1) / float(segments)
		var accent := COL_EMERALD.lerp(COL_GOLD, float(index) / float(segments - 1))
		draw_line(Vector2(start_x, 1.5), Vector2(end_x, 1.5), accent, 3.0, true)


func _kill_animation() -> void:
	if _animation_tween != null and _animation_tween.is_running():
		_animation_tween.kill()
