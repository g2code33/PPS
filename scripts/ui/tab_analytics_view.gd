class_name TabAnalyticsView
extends Control
## Full-page clinical telemetry workspace. State is passed from MainMenu; this
## view deliberately does not introduce a second global career service.

signal launch_shift_requested
signal exit_requested

const ShiftSummaryScript := preload("res://scripts/ui/shift_summary_overlay.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

const COLOR_GOLD := Color(0.878431, 0.729412, 0.258824, 1.0)
const COLOR_EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0)
const COLOR_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const COLOR_MUTED := Color(0.66, 0.72, 0.70, 1.0)
const COLOR_SURFACE := Color(0.04, 0.08, 0.07, 0.92)
const COLOR_DARK := Color(0.02, 0.04, 0.03, 0.88)
const COLOR_BORDER := Color(0.83, 0.78, 0.53, 0.48)
const RANK_LABELS := [
	"PHARMACY STUDENT",
	"PRE-REGISTRATION INTERN",
	"REGISTERED PHARMACIST",
	"SENIOR COMMUNITY PHARMACIST",
]
const RANK_THRESHOLDS := [0, 1000, 3000, 6000]
const COMPETENCIES := [
	{
		"tag": "prescription_audit",
		"title": "PRESCRIPTION VERIFICATION & LEGAL VALIDITY",
		"glyph": "rx",
		"advice": "Check the patient, prescriber, dose, route and legal fields before supply.",
	},
	{
		"tag": "interactions",
		"title": "DRUG-DRUG & ALLERGY SAFETY SCREENING",
		"glyph": "shield",
		"advice": "Reconcile allergies and interactions; pause and escalate unsafe combinations.",
	},
	{
		"tag": "formulary_alignment",
		"title": "GHANA STG & NHIS FORMULARY ALIGNMENT",
		"glyph": "book",
		"advice": "Check the Ghana STG and NHIS formulary guidance before selecting an alternative.",
	},
	{
		"tag": "communication",
		"title": "PATIENT COUNSELING & ADHERENCE",
		"glyph": "pulse",
		"advice": "Use plain language, teach-back and a clear adherence plan for every patient.",
	},
]


class RadialGauge extends Control:
	var progress := 0.0
	var accent := Color.WHITE

	func set_progress(value: float, color: Color) -> void:
		progress = clampf(value, 0.0, 1.0)
		accent = color
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var line_width := 4.0
		var radius := maxf(2.0, minf(size.x, size.y) * 0.5 - line_width)
		draw_arc(center, radius, 0.0, TAU, 48, Color(0.88, 0.93, 0.90, 0.13), line_width, true)
		if progress > 0.001:
			var end_angle := -PI * 0.5 + TAU * progress
			draw_arc(center, radius, -PI * 0.5, end_angle,
				maxi(4, roundi(48.0 * progress)), accent, line_width, true)
		draw_circle(center, 1.5, Color(accent.r, accent.g, accent.b, 0.76))


class SparklineControl extends Control:
	var samples: Array[float] = []
	var accent := Color.WHITE

	func configure(values: Array[float], line_color: Color) -> void:
		samples = values.duplicate()
		accent = line_color
		queue_redraw()

	func _draw() -> void:
		if size.x <= 2.0 or size.y <= 2.0:
			return
		var points := PackedVector2Array()
		if samples.size() < 2:
			var baseline := Vector2(1.0, size.y * 0.72)
			var end_point := Vector2(size.x - 1.0, size.y * 0.72)
			draw_line(baseline, end_point, Color(accent.r, accent.g, accent.b, 0.35), 1.3, true)
			return
		for index in samples.size():
			var x := 1.0 + (size.x - 2.0) * float(index) / float(samples.size() - 1)
			var y := size.y - 2.0 - clampf(samples[index], 0.0, 1.0) * (size.y - 4.0)
			points.append(Vector2(x, y))
		draw_polyline(points, Color(accent.r, accent.g, accent.b, 0.27), 4.0, true)
		draw_polyline(points, accent, 1.7, true)
		draw_circle(points[points.size() - 1], 2.1, accent)


class RankTrack extends Control:
	var progress := 0.0
	var current_rank := 0

	func configure(value: float, rank_index: int) -> void:
		progress = clampf(value, 0.0, 1.0)
		current_rank = clampi(rank_index, 0, 3)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 8.0:
			return
		var left := 5.0
		var right := size.x - 5.0
		var center_y := size.y * 0.5
		draw_line(Vector2(left, center_y), Vector2(right, center_y),
			Color(0.72, 0.80, 0.75, 0.22), 3.0, true)
		var segment_count := 36
		for index in segment_count:
			var from_ratio := float(index) / float(segment_count)
			if from_ratio >= progress:
				break
			var to_ratio := minf(progress, float(index + 1) / float(segment_count))
			var from_point := Vector2(lerpf(left, right, from_ratio), center_y)
			var to_point := Vector2(lerpf(left, right, to_ratio), center_y)
			var blend := float(index) / float(segment_count - 1)
			draw_line(from_point, to_point, COLOR_GOLD.lerp(COLOR_EMERALD, blend), 3.0, true)
		for index in 4:
			var ratio := float(index) / 3.0
			var point := Vector2(lerpf(left, right, ratio), center_y)
			var node_color := COLOR_EMERALD if index <= current_rank else Color(0.46, 0.58, 0.52, 0.72)
			if index == current_rank:
				node_color = COLOR_GOLD
			draw_circle(point, 4.2, Color(0.02, 0.04, 0.03, 1.0))
			draw_circle(point, 3.0, node_color)


class SegmentedMasteryBar extends Control:
	var progress := 0.0

	func set_progress(value: float) -> void:
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var gap := 3.0
		var segment_width := maxf(2.0, (size.x - gap * 3.0) / 4.0)
		var filled_segments := progress * 4.0
		for index in 4:
			var x := float(index) * (segment_width + gap)
			var segment := Rect2(x, 1.0, segment_width, maxf(2.0, size.y - 2.0))
			draw_rect(segment, Color(0.88, 0.94, 0.90, 0.12), true)
			var fill := clampf(filled_segments - float(index), 0.0, 1.0)
			if fill > 0.0:
				var fill_rect := Rect2(segment.position,
					Vector2(segment.size.x * fill, segment.size.y))
				draw_rect(fill_rect, COLOR_GOLD.lerp(COLOR_EMERALD, float(index) / 3.0), true)


class TrendGraph extends Control:
	var safety_values: Array[float] = []
	var accuracy_values: Array[float] = []
	var has_history := false

	func configure(safety: Array[float], accuracy: Array[float]) -> void:
		safety_values = safety.duplicate()
		accuracy_values = accuracy.duplicate()
		has_history = not safety_values.is_empty() or not accuracy_values.is_empty()
		queue_redraw()

	func _draw() -> void:
		if size.x <= 30.0 or size.y <= 10.0:
			return
		var chart_left := 30.0
		var chart_right := size.x - 4.0
		var chart_top := 5.0
		var chart_bottom := size.y - 5.0
		var font := get_theme_default_font()
		for level in [100.0, 75.0, 50.0]:
			var y := _value_y(level, chart_top, chart_bottom)
			draw_line(Vector2(chart_left, y), Vector2(chart_right, y),
				Color(0.87, 0.93, 0.89, 0.12), 1.0, true)
			if font != null:
				draw_string(font, Vector2(1.0, y + 3.0), "%d%%" % int(level),
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Color(0.66, 0.72, 0.70, 0.82))
		if not has_history:
			var target_y := _value_y(90.0, chart_top, chart_bottom)
			var x := chart_left
			while x < chart_right:
				var next_x := minf(x + 7.0, chart_right)
				draw_line(Vector2(x, target_y), Vector2(next_x, target_y),
					Color(0.878431, 0.729412, 0.258824, 0.9), 1.6, true)
				x += 12.0
			return
		_draw_series(safety_values, COLOR_EMERALD, chart_left, chart_right, chart_top, chart_bottom)
		_draw_series(accuracy_values, COLOR_GOLD, chart_left, chart_right, chart_top, chart_bottom)

	func _draw_series(values: Array[float], color: Color, left: float, right: float,
			top: float, bottom: float) -> void:
		if values.is_empty():
			return
		var points := PackedVector2Array()
		for index in values.size():
			var ratio := 0.5 if values.size() == 1 else float(index) / float(values.size() - 1)
			var x := lerpf(left, right, ratio)
			points.append(Vector2(x, _value_y(values[index], top, bottom)))
		if points.size() == 1:
			draw_circle(points[0], 3.0, color)
		else:
			draw_polyline(points, color, 2.0, true)
		for point in points:
			draw_circle(point, 2.5, color)

	func _value_y(value: float, top: float, bottom: float) -> float:
		var normalized := clampf((value - 50.0) / 50.0, 0.0, 1.0)
		return bottom - normalized * (bottom - top)


class MedicalGlyph extends Control:
	var glyph := "rx"

	func configure(glyph_name: String) -> void:
		glyph = glyph_name
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var base := Color(0.12, 0.25, 0.19, 0.96)
		draw_rect(Rect2(Vector2.ZERO, size), base, true)
		var inset := Rect2(4.0, 4.0, maxf(1.0, size.x - 8.0), maxf(1.0, size.y - 8.0))
		draw_rect(inset, Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.52), false, 1.0, true)
		match glyph:
			"rx":
				_draw_prescription(center)
			"shield":
				_draw_shield(center)
			"book":
				_draw_book(center)
			"pulse":
				_draw_pulse(center)

	func _draw_prescription(center: Vector2) -> void:
		var paper := Rect2(center.x - 10.0, center.y - 13.0, 20.0, 26.0)
		draw_rect(paper, Color(0.95, 0.96, 0.91, 0.08), false, 1.7, true)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, Vector2(center.x - 7.5, center.y + 4.0), "Rx",
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, COLOR_GOLD)
		draw_line(Vector2(center.x - 5.0, center.y + 8.0),
			Vector2(center.x + 5.0, center.y + 8.0), COLOR_EMERALD, 1.4, true)

	func _draw_shield(center: Vector2) -> void:
		var points := PackedVector2Array([
			Vector2(center.x, center.y - 14.0), Vector2(center.x + 12.0, center.y - 9.0),
			Vector2(center.x + 10.0, center.y + 4.0), Vector2(center.x, center.y + 14.0),
			Vector2(center.x - 10.0, center.y + 4.0), Vector2(center.x - 12.0, center.y - 9.0),
			Vector2(center.x, center.y - 14.0),
		])
		draw_polyline(points, COLOR_EMERALD, 2.0, true)
		draw_circle(Vector2(center.x - 3.5, center.y - 1.0), 2.2, COLOR_GOLD)
		draw_circle(Vector2(center.x + 4.0, center.y - 1.0), 2.2, COLOR_GOLD)
		draw_line(Vector2(center.x - 1.0, center.y - 1.0),
			Vector2(center.x + 1.5, center.y - 1.0), COLOR_GOLD, 1.5, true)
		draw_line(Vector2(center.x, center.y + 1.0),
			Vector2(center.x, center.y + 8.0), COLOR_EMERALD, 1.5, true)

	func _draw_book(center: Vector2) -> void:
		draw_rect(Rect2(center.x - 14.0, center.y - 10.0, 13.0, 21.0),
			Color(0.95, 0.96, 0.91, 0.07), false, 1.5, true)
		draw_rect(Rect2(center.x + 1.0, center.y - 10.0, 13.0, 21.0),
			Color(0.95, 0.96, 0.91, 0.07), false, 1.5, true)
		draw_line(Vector2(center.x, center.y - 9.0),
			Vector2(center.x, center.y + 11.0), COLOR_GOLD, 1.4, true)
		_draw_star(Vector2(center.x, center.y - 1.0), 5.0, COLOR_GOLD)

	func _draw_pulse(center: Vector2) -> void:
		draw_arc(center, 13.0, 0.0, TAU, 40, Color(COLOR_EMERALD.r,
			COLOR_EMERALD.g, COLOR_EMERALD.b, 0.9), 1.7, true)
		var points := PackedVector2Array([
			Vector2(center.x - 10.0, center.y), Vector2(center.x - 5.0, center.y),
			Vector2(center.x - 2.0, center.y - 6.0), Vector2(center.x + 2.0, center.y + 7.0),
			Vector2(center.x + 5.0, center.y - 2.0), Vector2(center.x + 10.0, center.y - 2.0),
		])
		draw_polyline(points, COLOR_GOLD, 1.8, true)

	func _draw_star(center: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		for index in 10:
			var angle := -PI * 0.5 + float(index) * PI / 5.0
			var point_radius := radius if index % 2 == 0 else radius * 0.45
			points.append(center + Vector2(cos(angle), sin(angle)) * point_radius)
		draw_colored_polygon(points, color)


class ClipboardEmblem extends Control:
	func _draw() -> void:
		var center := size * 0.5
		var paper := Rect2(center.x - 15.0, center.y - 18.0, 30.0, 36.0)
		draw_rect(paper, Color(0.10, 0.19, 0.15, 0.9), true)
		draw_rect(paper, Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.85), false, 1.6, true)
		draw_rect(Rect2(center.x - 7.0, center.y - 22.0, 14.0, 7.0),
			Color(0.10, 0.19, 0.15, 1.0), true)
		draw_rect(Rect2(center.x - 7.0, center.y - 22.0, 14.0, 7.0), COLOR_GOLD, false, 1.5, true)
		for line_index in 3:
			var y := center.y - 8.0 + float(line_index) * 7.0
			draw_line(Vector2(center.x - 8.0, y), Vector2(center.x + 8.0, y),
				Color(0.84, 0.90, 0.87, 0.62), 1.2, true)


var _save_manager: Node
var _career_progression: RefCounted
var _profile: Dictionary = {}
var _career_snapshot: Dictionary = {}
var _rank_definitions: Array[Dictionary] = []
var _shift_history: Array[Dictionary] = []
var _active_filter := "all"
var _selected_competency := 0
var _data_connections_ready := false

var _scrim: ColorRect
var _analytics_quit_button: Button
var _rank_ribbon: Panel
var _rank_tier_panels: Array[Panel] = []
var _rank_tier_title_labels: Array[Label] = []
var _rank_tier_xp_labels: Array[Label] = []
var _rank_progress_track: RankTrack
var _rank_progress_label: Label
var _kpi_row: HBoxContainer
var _kpi_cards: Dictionary = {}
var _lower_zone: HBoxContainer
var _left_column_scroll: ScrollContainer
var _left_column: VBoxContainer
var _competencies_panel: PanelContainer
var _competency_grid: GridContainer
var _competency_buttons: Array[Button] = []
var _competency_level_labels: Array[Label] = []
var _competency_bars: Array[SegmentedMasteryBar] = []
var _coaching_label: Label
var _trend_panel: PanelContainer
var _trend_graph: TrendGraph
var _trend_guidance: Label
var _audit_panel: PanelContainer
var _audit_count_label: Label
var _history_scroll: ScrollContainer
var _history_rows: VBoxContainer
var _history_empty_state: VBoxContainer
var _history_empty_title: Label
var _history_empty_guidance: Label
var _launch_shift_button: Button
var _filter_buttons: Dictionary = {}
var _filter_group: ButtonGroup


func configure_data(save_manager: Node, career_progression: RefCounted) -> void:
	_disconnect_data_sources()
	_save_manager = save_manager
	_career_progression = career_progression
	if is_inside_tree():
		_connect_data_sources()
		refresh()


func configure_layout(screen_size: Vector2, workspace_top: float,
		workspace_bottom: float, horizontal_margin: float) -> void:
	if screen_size.x <= 0.0 or screen_size.y <= 0.0 \
			or not is_instance_valid(_rank_ribbon):
		return
	var top := clampf(workspace_top, 72.0, screen_size.y)
	var bottom := clampf(workspace_bottom, top, screen_size.y)
	var workspace_height := maxf(0.0, bottom - top)
	var margin := clampf(horizontal_margin, 18.0, 42.0)
	var content_width := maxf(0.0, screen_size.x - margin * 2.0)
	_scrim.position = Vector2.ZERO
	_scrim.size = screen_size

	var quit_width := minf(286.0, maxf(190.0, screen_size.x * 0.28))
	_analytics_quit_button.position = Vector2(margin, 18.0)
	_analytics_quit_button.size = Vector2(quit_width, 48.0)

	var zone_gap := 12.0 if workspace_height >= 460.0 else 8.0
	var rank_height := 54.0
	var kpi_height := clampf(workspace_height * 0.235, 88.0, 126.0)
	var lower_height := maxf(0.0, workspace_height - rank_height - kpi_height - zone_gap * 2.0)
	var y := top
	_rank_ribbon.position = Vector2(margin, y)
	_rank_ribbon.size = Vector2(content_width, rank_height)
	y += rank_height + zone_gap
	_kpi_row.position = Vector2(margin, y)
	_kpi_row.size = Vector2(content_width, kpi_height)
	_kpi_row.custom_minimum_size.y = kpi_height
	y += kpi_height + zone_gap
	_lower_zone.position = Vector2(margin, y)
	_lower_zone.size = Vector2(content_width, lower_height)
	_left_column_scroll.custom_minimum_size.y = lower_height
	_audit_panel.custom_minimum_size.y = lower_height


func refresh() -> void:
	if not is_instance_valid(_rank_ribbon):
		return
	_profile = {}
	if _save_manager != null and _save_manager.has_method("get_profile"):
		var profile_value: Variant = _save_manager.call("get_profile")
		if profile_value is Dictionary:
			_profile = (profile_value as Dictionary).duplicate(true)
	_shift_history.clear()
	if _save_manager != null and _save_manager.has_method("get_shift_history"):
		var history_value: Variant = _save_manager.call("get_shift_history")
		if history_value is Array:
			for entry_value in history_value as Array:
				if entry_value is Dictionary:
					_shift_history.append((entry_value as Dictionary).duplicate(true))
	_career_snapshot = {}
	if _career_progression != null and _career_progression.has_method("snapshot"):
		var snapshot_value: Variant = _career_progression.call("snapshot")
		if snapshot_value is Dictionary:
			_career_snapshot = (snapshot_value as Dictionary).duplicate(true)
	_rank_definitions.clear()
	if _career_progression != null and _career_progression.has_method("rank_definitions"):
		var ranks_value: Variant = _career_progression.call("rank_definitions")
		if ranks_value is Array:
			for rank_value in ranks_value as Array:
				if rank_value is Dictionary:
					_rank_definitions.append((rank_value as Dictionary).duplicate(true))
	_update_rank_ribbon()
	_update_kpi_cards()
	_update_competencies()
	_update_trend_graph()
	_refresh_audit_log()


func _ready() -> void:
	name = "TabAnalyticsView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_workspace()
	_connect_data_sources()
	refresh()


func _exit_tree() -> void:
	_disconnect_data_sources()


func _build_workspace() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "AnalyticsScrim"
	_scrim.color = COLOR_DARK
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.focus_mode = Control.FOCUS_NONE
	add_child(_scrim)

	_build_analytics_quit_action()
	_rank_ribbon = _build_rank_ribbon()
	add_child(_rank_ribbon)
	_kpi_row = _build_kpi_row()
	add_child(_kpi_row)
	_build_lower_zone()
	add_child(_lower_zone)


func _build_analytics_quit_action() -> void:
	_analytics_quit_button = Button.new()
	_analytics_quit_button.name = "AnalyticsQuitAction"
	_analytics_quit_button.text = ""
	_analytics_quit_button.focus_mode = Control.FOCUS_ALL
	_analytics_quit_button.custom_minimum_size = Vector2(190.0, 44.0)
	_analytics_quit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_analytics_quit_button.pressed.connect(func() -> void: exit_requested.emit())
	var resting := _navigation_style(false)
	var active := _navigation_style(true)
	_analytics_quit_button.add_theme_stylebox_override("normal", resting)
	_analytics_quit_button.add_theme_stylebox_override("disabled", resting)
	for state in ["hover", "focus", "pressed"]:
		_analytics_quit_button.add_theme_stylebox_override(state, active)
	_analytics_quit_button.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	_analytics_quit_button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	_analytics_quit_button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	_analytics_quit_button.add_theme_font_size_override("font_size", 1)
	add_child(_analytics_quit_button)

	var content := HBoxContainer.new()
	content.name = "QuitActionContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8.0
	content.offset_right = -8.0
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	_analytics_quit_button.add_child(content)
	var number := _make_label("ActionNumber", "06", 10, COLOR_EMERALD)
	content.add_child(number)
	var copy := VBoxContainer.new()
	copy.name = "ActionCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)
	var title := _make_label("ActionTitle", "QUIT", 15, COLOR_PRIMARY)
	copy.add_child(title)
	var subtitle := _make_label("ActionSubtitle", "LEAVE THE PRACTICE", 8, COLOR_MUTED)
	copy.add_child(subtitle)
	var arrow := _make_label("ActionArrow", ">", 20, COLOR_MUTED)
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(arrow)
	_analytics_quit_button.focus_entered.connect(_refresh_quit_action_state.bind(true))
	_analytics_quit_button.focus_exited.connect(_refresh_quit_action_state.bind(false))
	_analytics_quit_button.mouse_entered.connect(_refresh_quit_action_state.bind(true))
	_analytics_quit_button.mouse_exited.connect(_refresh_quit_action_state.bind(false))


func _refresh_quit_action_state(_active: bool) -> void:
	var focused := _analytics_quit_button.has_focus() or _analytics_quit_button.get_global_rect().has_point(
		get_global_mouse_position())
	var number := _analytics_quit_button.get_node("QuitActionContent/ActionNumber") as Label
	var title := _analytics_quit_button.get_node("QuitActionContent/ActionCopy/ActionTitle") as Label
	var subtitle := _analytics_quit_button.get_node("QuitActionContent/ActionCopy/ActionSubtitle") as Label
	var arrow := _analytics_quit_button.get_node("QuitActionContent/ActionArrow") as Label
	number.add_theme_color_override("font_color", COLOR_GOLD if focused else COLOR_EMERALD)
	title.add_theme_color_override("font_color", COLOR_GOLD if focused else COLOR_PRIMARY)
	subtitle.add_theme_color_override("font_color", COLOR_GOLD if focused else COLOR_MUTED)
	arrow.add_theme_color_override("font_color", COLOR_GOLD if focused else COLOR_MUTED)


func _build_rank_ribbon() -> Panel:
	var panel := Panel.new()
	panel.name = "RankRibbon"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.07, 0.055, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.58),
		10, 1, 10.0, 5.0))
	ThemeFactory.add_luminous_sheen(panel, COLOR_GOLD, 18.0)
	var column := VBoxContainer.new()
	column.name = "RankRibbonContent"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 10.0
	column.offset_right = -10.0
	column.offset_top = 4.0
	column.offset_bottom = -4.0
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var tiers := HBoxContainer.new()
	tiers.name = "CareerRankTiers"
	tiers.add_theme_constant_override("separation", 7)
	column.add_child(tiers)
	for index in 4:
		var tier := Panel.new()
		tier.name = "RankTier%02d" % (index + 1)
		tier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tier.custom_minimum_size.y = 24.0
		tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tier_row := HBoxContainer.new()
		tier_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tier_row.offset_left = 7.0
		tier_row.offset_right = -7.0
		tier_row.add_theme_constant_override("separation", 4)
		tier_row.alignment = BoxContainer.ALIGNMENT_CENTER
		tier_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tier.add_child(tier_row)
		var title := _make_label("RankTitle", "%02d %s" % [index + 1, RANK_LABELS[index]],
			9, COLOR_PRIMARY)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		tier_row.add_child(title)
		var threshold := _make_label("RankThreshold", "%s XP" % _format_integer(RANK_THRESHOLDS[index]),
			8, COLOR_MUTED)
		threshold.custom_minimum_size.x = 42.0
		threshold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		threshold.clip_text = true
		tier_row.add_child(threshold)
		tiers.add_child(tier)
		_rank_tier_panels.append(tier)
		_rank_tier_title_labels.append(title)
		_rank_tier_xp_labels.append(threshold)
	var progress_row := HBoxContainer.new()
	progress_row.name = "PromotionProgressRow"
	progress_row.add_theme_constant_override("separation", 10)
	progress_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(progress_row)
	_rank_progress_track = RankTrack.new()
	_rank_progress_track.name = "PromotionTrack"
	_rank_progress_track.custom_minimum_size = Vector2(0.0, 5.0)
	_rank_progress_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rank_progress_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_row.add_child(_rank_progress_track)
	_rank_progress_label = _make_label("PromotionProgressLabel",
		"0 / 1,000 CLINICAL XP TO PROMOTION", 8, COLOR_GOLD)
	_rank_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_row.add_child(_rank_progress_label)
	return panel


func _build_kpi_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "KpiRow"
	row.add_theme_constant_override("separation", 14)
	for spec in [
		["xp", "CLINICAL XP", COLOR_GOLD],
		["safety", "PATIENT SAFETY", COLOR_EMERALD],
		["accuracy", "DISPENSING ACCURACY", COLOR_GOLD],
		["catches", "CLINICAL CATCHES", COLOR_EMERALD],
	]:
		var accent: Color = spec[2]
		var card := _build_kpi_card(str(spec[0]), str(spec[1]), accent)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
	return row


func _build_kpi_card(id: String, title_text: String, accent: Color) -> Panel:
	var card := Panel.new()
	card.name = "KpiCard_" + id.capitalize()
	card.custom_minimum_size = Vector2(175.0, 88.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _panel_style(
		COLOR_SURFACE, COLOR_BORDER, 10, 1, 10.0, 8.0))
	ThemeFactory.add_luminous_sheen(card, accent, 16.0)
	var body := HBoxContainer.new()
	body.name = "KpiBody"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 10.0
	body.offset_right = -10.0
	body.offset_top = 8.0
	body.offset_bottom = -8.0
	body.add_theme_constant_override("separation", 9)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(body)
	var gauge := RadialGauge.new()
	gauge.name = "KpiRadialGauge"
	gauge.custom_minimum_size = Vector2(48.0, 48.0)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(gauge)
	var copy := VBoxContainer.new()
	copy.name = "KpiCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(copy)
	var heading_row := HBoxContainer.new()
	heading_row.name = "KpiHeadingRow"
	heading_row.add_theme_constant_override("separation", 5)
	copy.add_child(heading_row)
	var heading := _make_label("KpiTitle", title_text, 8, COLOR_EMERALD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	heading_row.add_child(heading)
	var badge := _make_label("KpiBadge", "", 7, COLOR_GOLD)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.visible = id == "xp"
	badge.custom_minimum_size.x = 45.0 if id == "xp" else 0.0
	heading_row.add_child(badge)
	var value := _make_label("KpiValue", "—", 13, COLOR_PRIMARY)
	value.clip_text = true
	copy.add_child(value)
	var detail := _make_label("KpiDetail", "", 8, COLOR_MUTED)
	detail.clip_text = true
	copy.add_child(detail)
	var sparkline := SparklineControl.new()
	sparkline.name = "KpiSparkline"
	sparkline.custom_minimum_size = Vector2(0.0, 13.0)
	sparkline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sparkline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(sparkline)
	_kpi_cards[id] = {
		"gauge": gauge,
		"badge": badge,
		"value": value,
		"detail": detail,
		"sparkline": sparkline,
		"accent": accent,
	}
	return card


func _build_lower_zone() -> void:
	_lower_zone = HBoxContainer.new()
	_lower_zone.name = "LowerZone"
	_lower_zone.add_theme_constant_override("separation", 14)
	_left_column_scroll = ScrollContainer.new()
	_left_column_scroll.name = "LeftColumnScroll"
	_left_column_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_column_scroll.size_flags_stretch_ratio = 62.0
	_left_column_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_column_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_left_column = VBoxContainer.new()
	_left_column.name = "AnalyticsLeftColumn"
	_left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_column.add_theme_constant_override("separation", 14)
	_left_column_scroll.add_child(_left_column)
	_lower_zone.add_child(_left_column_scroll)
	_build_competencies_panel()
	_build_trend_panel()
	_audit_panel = _build_audit_panel()
	_audit_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audit_panel.size_flags_stretch_ratio = 38.0
	_audit_panel.custom_minimum_size.x = 300.0
	_lower_zone.add_child(_audit_panel)


func _build_competencies_panel() -> void:
	_competencies_panel = PanelContainer.new()
	_competencies_panel.name = "CompetenciesPanel"
	_competencies_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_competencies_panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.04, 0.075, 0.064, 0.96), COLOR_BORDER, 10, 1, 12.0, 10.0))
	ThemeFactory.add_luminous_sheen(_competencies_panel, COLOR_EMERALD, 18.0)
	_left_column.add_child(_competencies_panel)
	var column := VBoxContainer.new()
	column.name = "CompetenciesContent"
	column.add_theme_constant_override("separation", 8)
	_competencies_panel.add_child(column)
	var title := _make_label("CompetenciesTitle", "CORE CLINICAL COMPETENCIES", 11, COLOR_GOLD)
	column.add_child(title)
	_competency_grid = GridContainer.new()
	_competency_grid.name = "CompetencyGrid"
	_competency_grid.columns = 2
	_competency_grid.add_theme_constant_override("h_separation", 8)
	_competency_grid.add_theme_constant_override("v_separation", 8)
	column.add_child(_competency_grid)
	for index in COMPETENCIES.size():
		var competency: Dictionary = COMPETENCIES[index]
		var button := _build_competency_button(index, competency)
		_competency_grid.add_child(button)
		_competency_buttons.append(button)
	var strip := PanelContainer.new()
	strip.name = "ClinicalCoachingStrip"
	strip.custom_minimum_size.y = 42.0
	strip.add_theme_stylebox_override("panel", _panel_style(
		Color(0.05, 0.10, 0.08, 0.92), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.34),
		10, 1, 9.0, 5.0))
	ThemeFactory.add_luminous_sheen(strip, COLOR_GOLD, 12.0)
	column.add_child(strip)
	var coaching_row := HBoxContainer.new()
	coaching_row.name = "CoachingRow"
	coaching_row.add_theme_constant_override("separation", 9)
	coaching_row.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(coaching_row)
	var coaching_heading := _make_label("CoachingHeading", "COACHING", 8, COLOR_GOLD)
	coaching_heading.custom_minimum_size.x = 62.0
	coaching_row.add_child(coaching_heading)
	_coaching_label = _make_label("CoachingAdvice", "", 9, COLOR_PRIMARY)
	_coaching_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coaching_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coaching_row.add_child(_coaching_label)


func _build_competency_button(index: int, competency: Dictionary) -> Button:
	var button := Button.new()
	button.name = "CompetencyCard_%02d" % (index + 1)
	button.text = ""
	button.custom_minimum_size = Vector2(0.0, 72.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = str(competency.get("title", ""))
	button.pressed.connect(_on_competency_pressed.bind(index))
	button.focus_entered.connect(_on_competency_focused.bind(index))
	button.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_font_size_override("font_size", 1)
	var content := HBoxContainer.new()
	content.name = "CompetencyContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 7.0
	content.offset_right = -7.0
	content.offset_top = 6.0
	content.offset_bottom = -6.0
	content.add_theme_constant_override("separation", 8)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	var icon := MedicalGlyph.new()
	icon.name = "CompetencyGlyph"
	icon.glyph = str(competency.get("glyph", "rx"))
	icon.custom_minimum_size = Vector2(38.0, 38.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var copy := VBoxContainer.new()
	copy.name = "CompetencyCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 4)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)
	var heading_row := HBoxContainer.new()
	heading_row.name = "CompetencyHeadingRow"
	heading_row.add_theme_constant_override("separation", 4)
	copy.add_child(heading_row)
	var title := _make_label("CompetencyTitle", str(competency.get("title", "")), 9, COLOR_PRIMARY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = false
	heading_row.add_child(title)
	var level := _make_label("CompetencyLevel", "LEVEL 1", 7, COLOR_GOLD)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.custom_minimum_size.x = 45.0
	heading_row.add_child(level)
	var mastery_bar := SegmentedMasteryBar.new()
	mastery_bar.name = "MasteryBar"
	mastery_bar.custom_minimum_size = Vector2(0.0, 7.0)
	mastery_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mastery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(mastery_bar)
	_competency_level_labels.append(level)
	_competency_bars.append(mastery_bar)
	return button


func _build_trend_panel() -> void:
	_trend_panel = PanelContainer.new()
	_trend_panel.name = "TrendPanel"
	_trend_panel.custom_minimum_size = Vector2(0.0, 126.0)
	_trend_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trend_panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.07, 0.06, 0.95), COLOR_BORDER, 10, 1, 12.0, 8.0))
	ThemeFactory.add_luminous_sheen(_trend_panel, COLOR_EMERALD, 16.0)
	_left_column.add_child(_trend_panel)
	var column := VBoxContainer.new()
	column.name = "TrendPanelContent"
	column.add_theme_constant_override("separation", 3)
	_trend_panel.add_child(column)
	var heading := _make_label("TrendTitle", "SAFETY VS. ACCURACY · RECENT SHIFTS", 9, COLOR_PRIMARY)
	column.add_child(heading)
	_trend_graph = TrendGraph.new()
	_trend_graph.name = "TrendGraph"
	_trend_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_trend_graph.custom_minimum_size = Vector2(0.0, 64.0)
	_trend_graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_trend_graph)
	var caption_row := HBoxContainer.new()
	caption_row.name = "TrendCaptionRow"
	caption_row.add_theme_constant_override("separation", 6)
	column.add_child(caption_row)
	var benchmark := _make_label("CouncilBenchmark", "COUNCIL BENCHMARK: ≥90% SAFETY", 7, COLOR_GOLD)
	benchmark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caption_row.add_child(benchmark)
	_trend_guidance = _make_label("TrendGuidance",
		"Complete shifts to plot live safety & accuracy curves", 7, COLOR_MUTED)
	_trend_guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trend_guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption_row.add_child(_trend_guidance)


func _build_audit_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "ShiftAuditLog"
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.07, 0.06, 0.96), COLOR_BORDER, 10, 1, 12.0, 10.0))
	ThemeFactory.add_luminous_sheen(panel, COLOR_GOLD, 18.0)
	var margin := MarginContainer.new()
	margin.name = "AuditMargins"
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "AuditContent"
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.name = "AuditHeader"
	header.add_theme_constant_override("separation", 7)
	column.add_child(header)
	var title := _make_label("AuditTitle", "SHIFT AUDIT LOG", 12, COLOR_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_audit_count_label = _make_label("AuditCount", "0 SHIFTS", 8, COLOR_MUTED)
	_audit_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_audit_count_label)
	var filters := HBoxContainer.new()
	filters.name = "AuditFilters"
	filters.add_theme_constant_override("separation", 6)
	column.add_child(filters)
	_filter_group = ButtonGroup.new()
	_filter_group.allow_unpress = false
	for filter_spec in [
		["all", "ALL", 54.0],
		["sa", "S/A GRADES", 100.0],
		["review", "REVIEW", 72.0],
	]:
		var filter_button := Button.new()
		filter_button.name = "Filter_" + str(filter_spec[0]).to_pascal_case()
		filter_button.text = str(filter_spec[1])
		filter_button.button_group = _filter_group
		filter_button.toggle_mode = true
		filter_button.button_pressed = str(filter_spec[0]) == _active_filter
		filter_button.custom_minimum_size = Vector2(float(filter_spec[2]), 44.0)
		filter_button.focus_mode = Control.FOCUS_ALL
		filter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		filter_button.add_theme_font_size_override("font_size", 8)
		filter_button.add_theme_stylebox_override("normal", _filter_style(false))
		filter_button.add_theme_stylebox_override("disabled", _filter_style(false))
		filter_button.add_theme_stylebox_override("hover", _filter_style(true))
		filter_button.add_theme_stylebox_override("pressed", _filter_style(true))
		filter_button.add_theme_stylebox_override("focus", _filter_style(true))
		filter_button.add_theme_color_override("font_color", COLOR_MUTED)
		filter_button.add_theme_color_override("font_hover_color", COLOR_GOLD)
		filter_button.add_theme_color_override("font_pressed_color", COLOR_GOLD)
		filter_button.add_theme_color_override("font_focus_color", COLOR_GOLD)
		filter_button.pressed.connect(_on_filter_pressed.bind(str(filter_spec[0])))
		filters.add_child(filter_button)
		_filter_buttons[str(filter_spec[0])] = filter_button
	var history_scroll := ScrollContainer.new()
	history_scroll.name = "HistoryScroll"
	history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	history_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	column.add_child(history_scroll)
	var content := VBoxContainer.new()
	content.name = "HistoryContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	history_scroll.add_child(content)
	_history_empty_state = VBoxContainer.new()
	_history_empty_state.name = "HistoryEmptyState"
	_history_empty_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_empty_state.custom_minimum_size = Vector2(0.0, 188.0)
	_history_empty_state.alignment = BoxContainer.ALIGNMENT_CENTER
	_history_empty_state.add_theme_constant_override("separation", 6)
	content.add_child(_history_empty_state)
	var emblem := ClipboardEmblem.new()
	emblem.name = "EmptyStateClipboardEmblem"
	emblem.custom_minimum_size = Vector2(52.0, 48.0)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_empty_state.add_child(emblem)
	_history_empty_title = _make_label("EmptyStateTitle", "No Practice Shifts Recorded", 11, COLOR_PRIMARY)
	_history_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_history_empty_state.add_child(_history_empty_title)
	_history_empty_guidance = _make_label("EmptyStateGuidance",
		"Complete a pharmacy shift to build your safety, accuracy and clinical-catch record here.",
		8, COLOR_MUTED)
	_history_empty_guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_history_empty_guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_history_empty_guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_empty_state.add_child(_history_empty_guidance)
	_launch_shift_button = Button.new()
	_launch_shift_button.name = "LaunchFirstShift"
	_launch_shift_button.text = "LAUNCH FIRST SHIFT  >"
	_launch_shift_button.custom_minimum_size = Vector2(0.0, 44.0)
	_launch_shift_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch_shift_button.focus_mode = Control.FOCUS_ALL
	_launch_shift_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_launch_shift_button.add_theme_font_size_override("font_size", 9)
	var resting := _filter_style(false)
	var active := _filter_style(true)
	_launch_shift_button.add_theme_stylebox_override("normal", resting)
	_launch_shift_button.add_theme_stylebox_override("disabled", resting)
	_launch_shift_button.add_theme_stylebox_override("hover", active)
	_launch_shift_button.add_theme_stylebox_override("focus", active)
	_launch_shift_button.add_theme_stylebox_override("pressed", active)
	_launch_shift_button.add_theme_color_override("font_color", COLOR_GOLD)
	_launch_shift_button.add_theme_color_override("font_hover_color", COLOR_PRIMARY)
	_launch_shift_button.add_theme_color_override("font_focus_color", COLOR_PRIMARY)
	_launch_shift_button.add_theme_color_override("font_pressed_color", COLOR_PRIMARY)
	_launch_shift_button.pressed.connect(_on_launch_shift_pressed)
	_history_empty_state.add_child(_launch_shift_button)
	_history_scroll = history_scroll
	_history_rows = VBoxContainer.new()
	_history_rows.name = "HistoryRows"
	_history_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_rows.add_theme_constant_override("separation", 8)
	content.add_child(_history_rows)
	return panel


func _connect_data_sources() -> void:
	if _data_connections_ready:
		return
	if _save_manager != null and _save_manager.has_signal("profile_updated"):
		var profile_callback := Callable(self, "_on_profile_updated")
		if not _save_manager.is_connected("profile_updated", profile_callback):
			_save_manager.connect("profile_updated", profile_callback)
	if _career_progression != null and _career_progression.has_signal("state_changed"):
		var career_callback := Callable(self, "_on_career_state_changed")
		if not _career_progression.is_connected("state_changed", career_callback):
			_career_progression.connect("state_changed", career_callback)
	_data_connections_ready = true


func _disconnect_data_sources() -> void:
	if _save_manager != null and is_instance_valid(_save_manager) \
			and _save_manager.has_signal("profile_updated"):
		var profile_callback := Callable(self, "_on_profile_updated")
		if _save_manager.is_connected("profile_updated", profile_callback):
			_save_manager.disconnect("profile_updated", profile_callback)
	if _career_progression != null and is_instance_valid(_career_progression) \
			and _career_progression.has_signal("state_changed"):
		var career_callback := Callable(self, "_on_career_state_changed")
		if _career_progression.is_connected("state_changed", career_callback):
			_career_progression.disconnect("state_changed", career_callback)
	_data_connections_ready = false


func _on_profile_updated(_updated_profile: Dictionary) -> void:
	refresh()


func _on_career_state_changed(_state: Dictionary) -> void:
	refresh()


func _update_rank_ribbon() -> void:
	var current_rank_index := _current_rank_index()
	for index in 4:
		var title: String = str(_rank_definitions[index].get("label", RANK_LABELS[index])) \
			if index < _rank_definitions.size() else str(RANK_LABELS[index])
		title = title.to_upper()
		var threshold := _rank_threshold(index)
		_rank_tier_title_labels[index].text = "%02d %s" % [index + 1, title]
		_rank_tier_xp_labels[index].text = "%s XP" % _format_integer(threshold)
		var active := index == current_rank_index
		var complete := index < current_rank_index
		var fill := Color(0.10, 0.22, 0.16, 0.78) if active else Color(0.02, 0.04, 0.03, 0.10)
		var edge := COLOR_GOLD if active else Color(COLOR_EMERALD.r, COLOR_EMERALD.g,
			COLOR_EMERALD.b, 0.40 if complete else 0.20)
		_rank_tier_panels[index].add_theme_stylebox_override("panel",
			_panel_style(fill, edge, 10, 1, 7.0, 2.0))
		_rank_tier_title_labels[index].add_theme_color_override(
			"font_color", COLOR_GOLD if active else (COLOR_EMERALD if complete else COLOR_MUTED))
		_rank_tier_xp_labels[index].add_theme_color_override(
			"font_color", COLOR_PRIMARY if active else COLOR_MUTED)
	var current_xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var next_threshold := _rank_threshold(current_rank_index + 1)
	var current_threshold := _rank_threshold(current_rank_index)
	var tier_size := maxi(1, next_threshold - current_threshold)
	var tier_progress := clampi(current_xp - current_threshold, 0, tier_size)
	var rank_progress := 1.0 if current_rank_index >= 3 else \
		(float(current_rank_index) + float(tier_progress) / float(tier_size)) / 3.0
	_rank_progress_track.configure(rank_progress, current_rank_index)
	if current_rank_index >= 3:
		_rank_progress_label.text = "MAX RANK · %s+ CLINICAL XP" % _format_integer(current_xp)
	else:
		var remaining_xp := maxi(0, tier_size - tier_progress)
		_rank_progress_label.text = "%s / %s XP · %s XP REMAINING" % [
			_format_integer(tier_progress), _format_integer(tier_size), _format_integer(remaining_xp)]
	var current_level := current_rank_index + 1
	var xp_view: Dictionary = _kpi_cards.get("xp", {})
	if not xp_view.is_empty():
		var value_label := xp_view.get("value") as Label
		var badge_label := xp_view.get("badge") as Label
		badge_label.text = "LEVEL %d" % current_level
		if current_rank_index >= 3:
			value_label.text = "%s XP TOTAL" % _format_integer(current_xp)
		else:
			value_label.text = "%s / %s XP" % [
				_format_integer(tier_progress), _format_integer(tier_size)]
		var gauge := xp_view.get("gauge") as RadialGauge
		gauge.set_progress(1.0 if current_rank_index >= 3 else float(tier_progress) / float(tier_size), COLOR_GOLD)


func _update_kpi_cards() -> void:
	var history_count := _shift_history.size()
	var completed_shifts := maxi(0, int(_profile.get("shifts_completed", history_count)))
	var safety_attempts := maxi(0, int(_career_snapshot.get("safety_attempts", 0)))
	var safety_percent := clampf(float(_career_snapshot.get("safety_rating", 0.0)), 0.0, 100.0)
	var critical_errors := maxi(0, int(_career_snapshot.get("critical_errors", 0)))
	var accuracy_attempts := maxi(0, int(_career_snapshot.get("accuracy_attempts", 0)))
	var accuracy_percent := 0.0
	if accuracy_attempts > 0:
		accuracy_percent = clampf(float(_career_snapshot.get("accuracy_total", 0.0))
			/ float(accuracy_attempts), 0.0, 100.0)
	var verified := maxi(0, int(_profile.get("total_prescriptions_verified", 0)))
	var catches := maxi(0, int(_profile.get("total_clinical_catches", 0)))
	var red_flag_cases := maxi(0, int(_career_snapshot.get("red_flag_cases", 0)))
	var red_flags_caught := maxi(0, int(_career_snapshot.get("red_flags_caught", 0)))
	var catch_progress := 0.0
	if red_flag_cases > 0:
		catch_progress = clampf(float(red_flags_caught) / float(red_flag_cases), 0.0, 1.0)
	var history := _shift_history
	var xp_view: Dictionary = _kpi_cards.get("xp", {})
	if not xp_view.is_empty():
		var next_rank_index := _current_rank_index() + 1
		var xp_gauge := xp_view.get("gauge") as RadialGauge
		var next_rank_threshold := _rank_threshold(next_rank_index)
		var current_rank_threshold := _rank_threshold(_current_rank_index())
		var xp_total := maxi(1, next_rank_threshold - current_rank_threshold)
		var xp_progress := clampi(int(_career_snapshot.get("clinical_xp", 0))
			- current_rank_threshold, 0, xp_total)
		if _current_rank_index() >= 3:
			xp_total = 1
			xp_progress = 1
		xp_gauge.set_progress(float(xp_progress) / float(xp_total), COLOR_GOLD)
		(xp_view.get("sparkline") as SparklineControl).configure(
			_sparkline_samples(history, "xp_earned", 500.0), COLOR_GOLD)
	var safety_view: Dictionary = _kpi_cards.get("safety", {})
	if not safety_view.is_empty():
		(safety_view.get("value") as Label).text = "—" if safety_attempts == 0 \
			else "%d%% SAFETY" % roundi(safety_percent)
		(safety_view.get("detail") as Label).text = "AWAITING FIRST SHIFT" if safety_attempts == 0 \
			else "%d CRITICAL ERRORS" % critical_errors
		(safety_view.get("gauge") as RadialGauge).set_progress(
			safety_percent / 100.0 if safety_attempts > 0 else 0.0, COLOR_EMERALD)
		(safety_view.get("sparkline") as SparklineControl).configure(
			_sparkline_samples(history, "safety_percent", 100.0), COLOR_EMERALD)
	var accuracy_view: Dictionary = _kpi_cards.get("accuracy", {})
	if not accuracy_view.is_empty():
		var accuracy_has_data := accuracy_attempts > 0 and completed_shifts > 0
		(accuracy_view.get("value") as Label).text = "—" if not accuracy_has_data \
			else "%d%% ACCURACY" % roundi(accuracy_percent)
		(accuracy_view.get("detail") as Label).text = "PENDING SHIFT" if not accuracy_has_data \
			else "%d VERIFIED" % verified
		(accuracy_view.get("gauge") as RadialGauge).set_progress(
			accuracy_percent / 100.0 if accuracy_has_data else 0.0, COLOR_GOLD)
		(accuracy_view.get("sparkline") as SparklineControl).configure(
			_sparkline_samples(history, "accuracy", 100.0), COLOR_GOLD)
	var catches_view: Dictionary = _kpi_cards.get("catches", {})
	if not catches_view.is_empty():
		(catches_view.get("value") as Label).text = "%d TRAPS CAUGHT" % catches
		(catches_view.get("detail") as Label).text = "ALLERGY & INTERACTION SCREENING"
		(catches_view.get("gauge") as RadialGauge).set_progress(catch_progress, COLOR_EMERALD)
		(catches_view.get("sparkline") as SparklineControl).configure(
			_sparkline_samples(history, "catches", 4.0), COLOR_GOLD)


func _update_competencies() -> void:
	var mastery_values: Dictionary = _career_snapshot.get("competencies", {}) \
		if _career_snapshot.get("competencies", {}) is Dictionary else {}
	for index in COMPETENCIES.size():
		var competency: Dictionary = COMPETENCIES[index]
		var tag := str(competency.get("tag", ""))
		var mastery := clampi(int(mastery_values.get(tag, 0)), 0, 4)
		_competency_level_labels[index].text = "LEVEL %d" % mastery
		_competency_bars[index].set_progress(float(mastery) / 4.0)
		var selected := index == _selected_competency
		_competency_buttons[index].add_theme_stylebox_override("normal", _competency_style(selected, false))
		_competency_buttons[index].add_theme_stylebox_override("disabled", _competency_style(selected, false))
		_competency_buttons[index].add_theme_stylebox_override("hover", _competency_style(selected, true))
		_competency_buttons[index].add_theme_stylebox_override("focus", _competency_style(selected, true))
		_competency_buttons[index].add_theme_stylebox_override("pressed", _competency_style(selected, true))
	if not COMPETENCIES.is_empty():
		_coaching_label.text = str(COMPETENCIES[_selected_competency].get("advice", ""))


func _update_trend_graph() -> void:
	var safety: Array[float] = []
	var accuracy: Array[float] = []
	for entry in _shift_history:
		var safety_value := _normalize_percent(float(entry.get("safety_percent",
			entry.get("safety_rating", 0.0))))
		var accuracy_value := _normalize_percent(float(entry.get("accuracy", 0.0)))
		safety.append(safety_value)
		accuracy.append(accuracy_value)
	_trend_graph.configure(safety, accuracy)
	_trend_guidance.text = "Complete shifts to plot live safety & accuracy curves" \
		if _shift_history.is_empty() else "%d ROTATIONS PLOTTED" % _shift_history.size()


func _refresh_audit_log() -> void:
	var shift_count := _shift_history.size()
	_audit_count_label.text = "%d SHIFTS" % shift_count
	for child in _history_rows.get_children():
		_history_rows.remove_child(child)
		child.queue_free()
	var visible_entries: Array[Dictionary] = []
	for index in range(_shift_history.size() - 1, -1, -1):
		var entry: Dictionary = _shift_history[index]
		var grade := _grade_for_entry(entry)
		if _active_filter == "sa" and grade not in ["S", "A"]:
			continue
		if _active_filter == "review" and grade in ["S", "A"]:
			continue
		visible_entries.append(entry)
	for index in visible_entries.size():
		_history_rows.add_child(_build_audit_row(visible_entries[index], index))
	var has_entries := not visible_entries.is_empty()
	_history_rows.visible = has_entries
	_history_empty_state.visible = not has_entries
	if shift_count == 0:
		_history_empty_title.text = "No Practice Shifts Recorded"
		_history_empty_guidance.text = "Complete a pharmacy shift to build your safety, accuracy and clinical-catch record here."
		_launch_shift_button.visible = true
	else:
		_history_empty_title.text = "No Shifts Match This Filter"
		_history_empty_guidance.text = "Choose ALL or adjust the grade filter to review another rotation."
		_launch_shift_button.visible = false


func _build_audit_row(entry: Dictionary, display_index: int) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "ShiftAuditEntry_%02d" % (display_index + 1)
	row.custom_minimum_size = Vector2(0.0, 56.0)
	row.add_theme_stylebox_override("panel", _panel_style(
		Color(0.05, 0.09, 0.075, 0.92), Color(0.68, 0.78, 0.72, 0.24), 10, 1, 7.0, 5.0))
	var content := HBoxContainer.new()
	content.name = "AuditRowContent"
	content.add_theme_constant_override("separation", 8)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(content)
	var grade := _grade_for_entry(entry)
	var badge := PanelContainer.new()
	badge.name = "ClinicalGradeBadge"
	badge.custom_minimum_size = Vector2(38.0, 38.0)
	var grade_color := _grade_color(grade)
	badge.add_theme_stylebox_override("panel", _panel_style(
		Color(grade_color.r, grade_color.g, grade_color.b, 0.12),
		Color(grade_color.r, grade_color.g, grade_color.b, 0.75), 10, 1, 2.0, 2.0))
	content.add_child(badge)
	var grade_label := _make_label("GradeValue", grade, 17, grade_color)
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(grade_label)
	var copy := VBoxContainer.new()
	copy.name = "AuditRowCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	content.add_child(copy)
	var shift_title := _make_label("ShiftTitle", _format_shift_title(entry, display_index), 9, COLOR_PRIMARY)
	shift_title.clip_text = true
	copy.add_child(shift_title)
	var details := _make_label("ShiftDetails", "%d%% SAFETY • %d%% ACCURACY • %d CATCHES" % [
		roundi(_normalize_percent(float(entry.get("safety_percent", 0.0)))),
		roundi(_normalize_percent(float(entry.get("accuracy", 0.0)))),
		maxi(0, int(entry.get("catches", 0)))], 7, COLOR_MUTED)
	details.clip_text = true
	copy.add_child(details)
	var xp_pill := PanelContainer.new()
	xp_pill.name = "XpPill"
	xp_pill.add_theme_stylebox_override("panel", _panel_style(
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.12),
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.55), 10, 1, 6.0, 3.0))
	content.add_child(xp_pill)
	var xp_label := _make_label("ShiftXP", "+%s XP" % _format_integer(
		maxi(0, int(entry.get("xp_earned", 0)))), 8, COLOR_GOLD)
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_pill.add_child(xp_label)
	return row


func _on_competency_pressed(index: int) -> void:
	_set_selected_competency(index)


func _on_competency_focused(index: int) -> void:
	_set_selected_competency(index)


func _set_selected_competency(index: int) -> void:
	_selected_competency = clampi(index, 0, COMPETENCIES.size() - 1)
	_update_competencies()


func _on_filter_pressed(filter_id: String) -> void:
	_active_filter = filter_id
	_refresh_audit_log()


func _on_launch_shift_pressed() -> void:
	launch_shift_requested.emit()


func _grade_for_entry(entry: Dictionary) -> String:
	var errors := 0
	var case_log: Variant = entry.get("case_log", [])
	if case_log is Array:
		for case_value in case_log as Array:
			if case_value is Dictionary and str((case_value as Dictionary).get("status", "")) == "ERROR":
				errors += 1
	return ShiftSummaryScript.grade_for_accuracy(
		_normalize_percent(float(entry.get("accuracy", 0.0))), errors)


func _grade_color(grade: String) -> Color:
	if grade in ["S", "A"]:
		return COLOR_GOLD
	if grade == "B":
		return COLOR_EMERALD
	if grade == "C":
		return Color(1.0, 0.70, 0.35, 1.0)
	return Color(0.91, 0.42, 0.36, 1.0)


func _format_shift_title(entry: Dictionary, fallback_index: int) -> String:
	var day := maxi(1, int(entry.get("shift_day", fallback_index + 1)))
	var title := str(entry.get("shift_title", "SHIFT COMPLETE")).strip_edges()
	var bullet_index := title.find("•")
	if bullet_index >= 0:
		title = title.substr(bullet_index + 1).strip_edges()
	if title.is_empty():
		title = "PHARMACY ROTATION"
	return "SHIFT %02d · %s" % [day, title.to_upper()]


func _sparkline_samples(history: Array[Dictionary], field: String, divisor: float) -> Array[float]:
	var values: Array[float] = []
	var first_index := maxi(0, history.size() - 8)
	for index in range(first_index, history.size()):
		var sample := float(history[index].get(field, 0.0))
		if field in ["safety_percent", "accuracy"]:
			sample = _normalize_percent(sample)
			values.append(clampf(sample / 100.0, 0.0, 1.0))
		else:
			values.append(clampf(sample / maxf(1.0, divisor), 0.0, 1.0))
	return values


func _normalize_percent(value: float) -> float:
	var normalized := value * 100.0 if value >= 0.0 and value <= 1.0 else value
	return clampf(normalized, 0.0, 100.0)


func _current_rank_index() -> int:
	var rank_id := str(_career_snapshot.get("rank_id", "pharmacy_student"))
	for index in _rank_definitions.size():
		if str(_rank_definitions[index].get("rank_id", "")) == rank_id:
			return clampi(index, 0, 3)
	return 0


func _rank_threshold(index: int) -> int:
	if index < 0:
		return 0
	if index < _rank_definitions.size():
		return maxi(0, int(_rank_definitions[index].get("minimum_xp", RANK_THRESHOLDS[index])))
	return RANK_THRESHOLDS[mini(index, RANK_THRESHOLDS.size() - 1)]


func _competency_style(selected: bool, active: bool) -> StyleBoxFlat:
	var background := Color(0.08, 0.16, 0.12, 0.92) if active or selected \
		else Color(0.04, 0.08, 0.07, 0.82)
	var edge := Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.94) \
		if selected else Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b,
			0.66 if active else 0.34)
	return _panel_style(background, edge, 10, 2 if selected else (2 if active else 1), 8.0, 6.0)


func _filter_style(active: bool) -> StyleBoxFlat:
	var fill := Color(0.10, 0.22, 0.16, 0.92) if active else Color(0.02, 0.04, 0.03, 0.32)
	var edge := Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.82) \
		if active else Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.36)
	return _panel_style(fill, edge, 10, 1, 4.0, 3.0)


func _navigation_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.set_corner_radius_all(10)
	style.set_border_width_all(0)
	style.border_width_bottom = 1 if active else 0
	style.border_color = COLOR_GOLD if active else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 10.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _panel_style(fill: Color, edge: Color, radius: int, border_width: int,
		margin_x: float, margin_y: float) -> StyleBoxFlat:
	var style := ThemeFactory.create_luminous_inner_panel("subtle", radius)
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style


func _make_label(label_name: String, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result
