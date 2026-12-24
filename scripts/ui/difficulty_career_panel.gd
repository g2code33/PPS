extends Control
## Three-zone, presentation-only career selector for the menu. Progression,
## profile isolation and pharmacy gates are read from CareerProgression; this
## script only presents those records and routes confirmed user choices.

signal close_requested
signal launch_requested(tier_id: String, pharmacy_id: String)
signal case_setup_requested(tier_id: String, pharmacy_id: String)

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const DESIGN_SIZE := Vector2(890.0, 620.0)
const TIER_PALETTE: Array[Color] = [
	Color("#78A78B"), Color("#54C891"), Color("#4FB7A5"),
	Color("#70A8D8"), Color("#A287D3"), Color("#E0BA42"),
]
const GAUGE_LABELS := ["GUIDANCE", "TEMPO", "STRICTNESS", "COMPLEXITY"]


class TierCrest extends Control:
	var tier_number := 1
	var accent := Color("#21B873")
	var active := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var center_x := size.x * 0.5
		var crest := PackedVector2Array([
			Vector2(center_x, 3.0),
			Vector2(size.x - 5.0, 12.0),
			Vector2(size.x - 8.0, size.y * 0.64),
			Vector2(center_x, size.y - 4.0),
			Vector2(8.0, size.y * 0.64),
			Vector2(5.0, 12.0),
		])
		var fill := Color(accent.r, accent.g, accent.b, 0.24 if active else 0.13)
		draw_colored_polygon(crest, fill)
		var outline := PackedVector2Array(crest)
		outline.append(crest[0])
		draw_polyline(outline, accent if active else Color(accent.r, accent.g, accent.b, 0.72), 1.6, true)
		draw_line(Vector2(12.0, 17.0), Vector2(size.x - 12.0, 17.0),
			Color(accent.r, accent.g, accent.b, 0.48), 1.0, true)
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(0.0, size.y * 0.59), "%02d" % tier_number,
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(0.96, 0.98, 0.94, 1.0))
		# Small pharmacy cross: built from two crisp GL-friendly vector strokes.
		var cross_center := Vector2(center_x, size.y * 0.77)
		draw_rect(Rect2(cross_center - Vector2(2.0, 6.0), Vector2(4.0, 12.0)), accent)
		draw_rect(Rect2(cross_center - Vector2(6.0, 2.0), Vector2(12.0, 4.0)), accent)


var _career_progression: RefCounted
var _tier_definitions: Array[Dictionary] = []
var _pharmacy_statuses: Array[Dictionary] = []
var _profiles: Dictionary = {}
var _active_tier_id := ""
var _selected_tier_id := ""
var _selected_pharmacy_index := -1
var _tier_buttons: Dictionary = {}
var _pharmacy_buttons: Array[Button] = []
var _metric_values: Dictionary = {}
var _gauge_bars: Dictionary = {}
var _modal: PanelContainer
var _scrim: ColorRect
var _header_title: Label
var _header_subtitle: Label
var _active_pill: Label
var _crest: TierCrest
var _tier_title: Label
var _tier_meta: Label
var _rule_summary: Label
var _save_status: Label
var _continue_button: Button
var _fresh_start_button: Button
var _feedback_label: Label
var _confirmation_layer: Control
var _confirmation_copy: Label
var _confirm_reset_button: Button
var _viewport_size := DESIGN_SIZE
var _modal_target_scale := Vector2.ONE
var _selection_tween: Tween
var _open_tween: Tween


func _ready() -> void:
	name = "DifficultyCareerPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_interface()
	_refresh_data()
	if _tier_buttons.is_empty() and not _tier_definitions.is_empty():
		_rebuild_dynamic_lists()
		_refresh_selected_profile()
	configure_viewport(get_viewport_rect().size)
	if _career_progression != null and _career_progression.has_signal("state_changed"):
		var callback := Callable(self, "_on_progression_state_changed")
		if not _career_progression.is_connected("state_changed", callback):
			_career_progression.connect("state_changed", callback)


func configure(career_progression: RefCounted) -> void:
	_career_progression = career_progression
	if is_node_ready():
		_refresh_data()
		_connect_progression_signal()


func configure_viewport(viewport_size: Vector2) -> void:
	_viewport_size = viewport_size
	if _modal == null:
		return
	# Keep the layout's full minimum size and scale it around its center instead
	# of assigning a smaller rect the children cannot actually fit into. This
	# avoids a clipped/offscreen modal on short or narrow viewports.
	_modal.custom_minimum_size = Vector2.ZERO
	var panel_size := _modal.get_combined_minimum_size()
	panel_size.x = maxf(panel_size.x, DESIGN_SIZE.x)
	panel_size.y = maxf(panel_size.y, DESIGN_SIZE.y)
	_modal.size = panel_size
	_modal.pivot_offset = panel_size * 0.5
	var available := Vector2(maxf(1.0, viewport_size.x - 28.0),
		maxf(1.0, viewport_size.y - 28.0))
	var fit_scale := minf(1.0, minf(available.x / panel_size.x, available.y / panel_size.y))
	_modal_target_scale = Vector2.ONE * fit_scale
	_modal.position = (viewport_size - panel_size) * 0.5
	_modal.scale = _modal_target_scale

	var dialog := find_child("FreshStartDialog", true, false) as PanelContainer
	if dialog != null:
		var dialog_size := dialog.get_combined_minimum_size()
		dialog_size.x = maxf(dialog_size.x, 390.0)
		dialog_size.y = maxf(dialog_size.y, 186.0)
		dialog.custom_minimum_size = dialog_size
		dialog.size = dialog_size
		dialog.pivot_offset = dialog_size * 0.5
		var dialog_available := Vector2(maxf(1.0, viewport_size.x - 28.0),
			maxf(1.0, viewport_size.y - 28.0))
		var dialog_scale := minf(1.0, minf(dialog_available.x / dialog_size.x,
			dialog_available.y / dialog_size.y))
		dialog.scale = Vector2.ONE * dialog_scale
		dialog.position = (viewport_size - dialog_size) * 0.5
	_modal.queue_sort()


func open_panel(take_focus: bool = true) -> void:
	_refresh_data()
	configure_viewport(get_viewport_rect().size)
	visible = true
	_confirmation_layer.visible = false
	_feedback_label.text = ""
	if UiSettings.reduced_motion():
		modulate.a = 1.0
		_modal.scale = _modal_target_scale
	else:
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		modulate.a = 0.0
		_modal.scale = _modal_target_scale * 0.985
		_open_tween = create_tween().set_parallel(true)
		_open_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.17)
		_open_tween.tween_property(_modal, "scale", _modal_target_scale, 0.17)
	if take_focus:
		var selected := _tier_buttons.get(_selected_tier_id) as Button
		if selected != null:
			selected.call_deferred("grab_focus")
		elif is_instance_valid(_continue_button):
			_continue_button.call_deferred("grab_focus")


func close_panel() -> void:
	if not visible:
		return
	if _confirmation_layer.visible:
		_confirmation_layer.visible = false
	visible = false
	close_requested.emit()


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if _confirmation_layer.visible:
			_cancel_fresh_start()
		else:
			close_panel()
		get_viewport().set_input_as_handled()
		return
	if _confirmation_layer.visible:
		if event.is_action_pressed("ui_accept"):
			var confirmation_focus := get_viewport().gui_get_focus_owner()
			if confirmation_focus == null or not is_ancestor_of(confirmation_focus):
				_confirm_fresh_start()
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_up"):
		_move_tier_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_move_tier_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_move_pharmacy_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_move_pharmacy_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner == null or not is_ancestor_of(focus_owner):
			_launch_selected_tier()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_focus_next"):
		_focus_next_control()
		get_viewport().set_input_as_handled()


func _build_interface() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "CareerPanelScrim"
	_scrim.color = Color(0.006, 0.014, 0.012, 0.82)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.gui_input.connect(_on_scrim_input)
	add_child(_scrim)

	_modal = PanelContainer.new()
	_modal.name = "CareerPanelFrame"
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_modal_style())
	add_child(_modal)

	var page := VBoxContainer.new()
	page.name = "CareerPanelPage"
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal.add_child(page)

	_build_header(page)
	_build_three_zones(page)
	_build_footer(page)
	_build_reset_confirmation()


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "CareerPanelHeader"
	header.custom_minimum_size.y = 47.0
	header.add_theme_constant_override("separation", 12)
	parent.add_child(header)

	var copy := VBoxContainer.new()
	copy.name = "CareerPanelHeading"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 1)
	header.add_child(copy)

	var eyebrow := _label("CAREER SELECT · PRACTICE TIERS", 9, ThemeFactory.COL_EMERALD)
	eyebrow.name = "CareerPanelEyebrow"
	copy.add_child(eyebrow)
	_header_title = _label("LEARNING MODES", 20, ThemeFactory.COL_TEXT_PRIMARY)
	_header_title.name = "CareerPanelTitle"
	_header_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header_title.custom_minimum_size.x = 160.0
	copy.add_child(_header_title)
	_header_subtitle = _label("Select a tier to view its independent save slot.", 9,
		ThemeFactory.COL_TEXT_MUTED)
	_header_subtitle.name = "CareerPanelSubtitle"
	_header_subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(_header_subtitle)

	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(right)
	var active_box := PanelContainer.new()
	active_box.name = "ActiveTierPill"
	active_box.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_pill_style("gold"))
	right.add_child(active_box)
	_active_pill = _label("ACTIVE · STUDENT", 8, ThemeFactory.COL_GOLD)
	_active_pill.name = "ActiveTierLabel"
	_active_pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	_active_pill.custom_minimum_size.x = 112.0
	_active_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	active_box.add_child(_active_pill)

	var close_button := _make_button("×", "CloseDifficultyCareerPanel", 44.0)
	close_button.custom_minimum_size = Vector2(44.0, 44.0)
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.pressed.connect(close_panel)
	right.add_child(close_button)


func _build_three_zones(parent: VBoxContainer) -> void:
	var zones := HBoxContainer.new()
	zones.name = "CareerPanelZones"
	zones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zones.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zones.add_theme_constant_override("separation", 8)
	parent.add_child(zones)

	_build_tier_zone(zones)
	zones.add_child(_make_divider("TierDivider"))
	_build_detail_zone(zones)
	zones.add_child(_make_divider("PharmacyDivider"))
	_build_pharmacy_zone(zones)


func _build_tier_zone(parent: HBoxContainer) -> void:
	var zone := _zone("DifficultySlots", 206.0)
	parent.add_child(zone)
	var column := _zone_column(zone, 8)
	var heading := _label("DIFFICULTY SLOTS", 10, ThemeFactory.COL_TEXT_PRIMARY)
	heading.name = "DifficultySlotsTitle"
	column.add_child(heading)
	var subheading := _label("6 SEPARATE CAREER PROFILES", 8, ThemeFactory.COL_TEXT_MUTED)
	subheading.name = "DifficultySlotsSubtitle"
	column.add_child(subheading)

	var list := VBoxContainer.new()
	list.name = "DifficultySlotList"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	column.add_child(list)
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for index in range(_tier_definitions.size()):
		var tier: Dictionary = _tier_definitions[index]
		var tier_id := str(tier.get("id", ""))
		if tier_id.is_empty():
			continue
		var button := _build_tier_button(tier, index, group)
		list.add_child(button)
		_tier_buttons[tier_id] = button


func _build_tier_button(tier: Dictionary, index: int, group: ButtonGroup) -> Button:
	var tier_id := str(tier.get("id", ""))
	var button := Button.new()
	button.name = "DifficultySlot_" + tier_id
	button.text = ""
	button.custom_minimum_size = Vector2(0.0, 54.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.toggle_mode = true
	button.button_group = group
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = ""

	var row := HBoxContainer.new()
	row.name = "SlotContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 5.0
	row.offset_right = -5.0
	row.offset_top = 1.0
	row.offset_bottom = -1.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	button.add_child(row)

	var crest := TierCrest.new()
	crest.name = "SlotCrest"
	crest.custom_minimum_size = Vector2(27.0, 39.0)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.tier_number = index + 1
	crest.accent = _tier_color(index)
	row.add_child(crest)

	var copy := VBoxContainer.new()
	copy.name = "SlotCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.custom_minimum_size.x = 88.0
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(copy)

	var title := _label(str(tier.get("label", tier_id)).to_upper(), 10,
		ThemeFactory.COL_TEXT_PRIMARY)
	title.name = "SlotTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.custom_minimum_size.x = 88.0
	copy.add_child(title)
	var telemetry := _label("", 8, ThemeFactory.COL_TEXT_MUTED)
	telemetry.name = "SlotTelemetry"
	telemetry.autowrap_mode = TextServer.AUTOWRAP_OFF
	telemetry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	telemetry.custom_minimum_size.x = 88.0
	copy.add_child(telemetry)
	var active_mark := _label("", 7, ThemeFactory.COL_GOLD)
	active_mark.name = "SlotActiveMark"
	active_mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	active_mark.custom_minimum_size.x = 38.0
	active_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	active_mark.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(active_mark)

	button.pressed.connect(_on_tier_pressed.bind(tier_id))
	return button


func _build_detail_zone(parent: HBoxContainer) -> void:
	var zone := _zone("TierDetail", 350.0)
	zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(zone)
	var column := _zone_column(zone, 9)
	var crest_row := HBoxContainer.new()
	crest_row.name = "TierDetailHeading"
	crest_row.custom_minimum_size.y = 87.0
	crest_row.add_theme_constant_override("separation", 12)
	column.add_child(crest_row)
	_crest = TierCrest.new()
	_crest.name = "TierMainCrest"
	_crest.custom_minimum_size = Vector2(68.0, 82.0)
	crest_row.add_child(_crest)
	var heading_copy := VBoxContainer.new()
	heading_copy.name = "TierHeadingCopy"
	heading_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_copy.custom_minimum_size.x = 188.0
	heading_copy.add_theme_constant_override("separation", 3)
	crest_row.add_child(heading_copy)
	var slot_label := _label("CAREER PROFILE", 8, ThemeFactory.COL_EMERALD)
	slot_label.name = "SelectedProfileEyebrow"
	heading_copy.add_child(slot_label)
	_tier_title = _label("STUDENT", 20, ThemeFactory.COL_TEXT_PRIMARY)
	_tier_title.name = "SelectedTierTitle"
	_tier_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tier_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tier_title.custom_minimum_size.x = 178.0
	heading_copy.add_child(_tier_title)
	_tier_meta = _label("1.00× XP · LIGHT PROMPTS", 9, ThemeFactory.COL_GOLD)
	_tier_meta.name = "SelectedTierMeta"
	_tier_meta.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tier_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tier_meta.custom_minimum_size.x = 178.0
	heading_copy.add_child(_tier_meta)

	var telemetry_title := _label("SAVED CAREER TELEMETRY", 9, ThemeFactory.COL_TEXT_PRIMARY)
	telemetry_title.name = "SavedTelemetryTitle"
	column.add_child(telemetry_title)
	var metrics := GridContainer.new()
	metrics.name = "SavedTelemetryGrid"
	metrics.columns = 2
	metrics.add_theme_constant_override("h_separation", 6)
	metrics.add_theme_constant_override("v_separation", 5)
	column.add_child(metrics)
	for key in ["shifts", "xp", "safety", "accuracy"]:
		var tile := _build_metric_tile(key)
		metrics.add_child(tile)

	var gauge_heading := _label("TIER GAUGES", 9, ThemeFactory.COL_TEXT_PRIMARY)
	gauge_heading.name = "TierGaugesHeading"
	column.add_child(gauge_heading)
	var gauges := VBoxContainer.new()
	gauges.name = "TierGaugeList"
	gauges.add_theme_constant_override("separation", 3)
	column.add_child(gauges)
	for key in ["guidance_level", "tempo_level", "strictness_level", "complexity_level"]:
		var row := _build_gauge_row(key)
		gauges.add_child(row)

	_rule_summary = _label("", 9, ThemeFactory.COL_TEXT_MUTED)
	_rule_summary.name = "TierRuleSummary"
	_rule_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule_summary.custom_minimum_size = Vector2(300.0, 42.0)
	_rule_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_rule_summary)

	_save_status = _label("SAVE SLOT READY", 8, ThemeFactory.COL_EMERALD)
	_save_status.name = "SelectedSaveStatus"
	_save_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_save_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_save_status)

	var actions := HBoxContainer.new()
	actions.name = "TierActionRow"
	actions.add_theme_constant_override("separation", 7)
	column.add_child(actions)
	_continue_button = _make_button("START PRACTICE", "ContinueTier", 44.0)
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_button.pressed.connect(_on_continue_pressed)
	actions.add_child(_continue_button)
	_fresh_start_button = _make_button("FRESH START", "FreshStartTier", 44.0)
	_fresh_start_button.custom_minimum_size.x = 112.0
	_fresh_start_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_fresh_start_button.pressed.connect(_on_fresh_start_pressed)
	actions.add_child(_fresh_start_button)

	_feedback_label = _label("", 8, ThemeFactory.COL_GOLD)
	_feedback_label.name = "CareerPanelFeedback"
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size.y = 16.0
	column.add_child(_feedback_label)


func _build_metric_tile(key: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = "Telemetry_" + key
	tile.custom_minimum_size = Vector2(0.0, 43.0)
	tile.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_card_style(false))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	tile.add_child(stack)
	var title_map := {
		"shifts": "SHIFTS COMPLETED",
		"xp": "CLINICAL XP",
		"safety": "PATIENT SAFETY",
		"accuracy": "DISPENSING ACCURACY",
	}
	var label := _label(str(title_map.get(key, key.to_upper())), 7, ThemeFactory.COL_TEXT_MUTED)
	label.name = "MetricTitle"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(label)
	var value := _label("—", 13, ThemeFactory.COL_TEXT_PRIMARY)
	value.name = "MetricValue"
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.custom_minimum_size.x = 92.0
	stack.add_child(value)
	_metric_values[key] = value
	return tile


func _build_gauge_row(key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Gauge_" + key
	row.custom_minimum_size.y = 18.0
	row.add_theme_constant_override("separation", 6)
	var label := _label(_gauge_label(key), 7, ThemeFactory.COL_TEXT_MUTED)
	label.name = "GaugeLabel"
	label.custom_minimum_size.x = 76.0
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.name = "GaugeBar"
	bar.min_value = 0.0
	bar.max_value = 5.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(130.0, 8.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.02, 0.055, 0.041, 1.0)
	background.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ThemeFactory.COL_EMERALD
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var value := _label("0/5", 8, ThemeFactory.COL_TEXT_PRIMARY)
	value.name = "GaugeValue"
	value.custom_minimum_size.x = 27.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(value)
	_gauge_bars[key] = {"bar": bar, "value": value}
	return row


func _build_pharmacy_zone(parent: HBoxContainer) -> void:
	var zone := _zone("PharmacyProgression", 248.0)
	parent.add_child(zone)
	var column := _zone_column(zone, 8)
	var title := _label("PHARMACY GATES", 10, ThemeFactory.COL_TEXT_PRIMARY)
	title.name = "PharmacyGatesTitle"
	column.add_child(title)
	var subtitle := _label("ORDERED CAREER PROGRESSION", 8, ThemeFactory.COL_TEXT_MUTED)
	subtitle.name = "PharmacyGatesSubtitle"
	column.add_child(subtitle)
	var list := VBoxContainer.new()
	list.name = "PharmacyGateList"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	column.add_child(list)
	_pharmacy_buttons.clear()
	for index in range(4):
		var button := _build_pharmacy_button(index)
		_pharmacy_buttons.append(button)
		list.add_child(button)


func _build_pharmacy_button(index: int) -> Button:
	var button := Button.new()
	button.name = "PharmacyGate_%02d" % (index + 1)
	button.text = ""
	button.custom_minimum_size = Vector2(0.0, 70.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = ""
	var row := HBoxContainer.new()
	row.name = "GateContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8.0
	row.offset_right = -7.0
	row.offset_top = 3.0
	row.offset_bottom = -3.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	button.add_child(row)
	var number := _label("%02d" % (index + 1), 9, ThemeFactory.COL_EMERALD)
	number.name = "GateNumber"
	number.custom_minimum_size.x = 22.0
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(number)
	var copy := VBoxContainer.new()
	copy.name = "GateCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.custom_minimum_size.x = 130.0
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(copy)
	var name_label := _label("", 9, ThemeFactory.COL_TEXT_PRIMARY)
	name_label.name = "GateName"
	name_label.custom_minimum_size.x = 130.0
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(name_label)
	var status_label := _label("", 7, ThemeFactory.COL_TEXT_MUTED)
	status_label.name = "GateStatus"
	status_label.custom_minimum_size.x = 130.0
	status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(status_label)
	var state := _label("", 8, ThemeFactory.COL_EMERALD)
	state.name = "GateState"
	state.custom_minimum_size.x = 39.0
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(state)
	button.pressed.connect(_on_pharmacy_pressed.bind(index))
	return button


func _build_footer(parent: VBoxContainer) -> void:
	var footer := HBoxContainer.new()
	footer.name = "CareerPanelFooter"
	footer.custom_minimum_size.y = 44.0
	footer.add_theme_constant_override("separation", 8)
	parent.add_child(footer)
	var case_setup := _make_button("CASE SETUP", "OpenCaseSetup", 44.0)
	case_setup.custom_minimum_size = Vector2(120.0, 44.0)
	case_setup.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	case_setup.pressed.connect(func() -> void:
		var pharmacy_id := ""
		if _selected_pharmacy_index >= 0 and _selected_pharmacy_index < _pharmacy_statuses.size():
			pharmacy_id = str(_pharmacy_statuses[_selected_pharmacy_index].get("id", ""))
		case_setup_requested.emit(_selected_tier_id, pharmacy_id))
	footer.add_child(case_setup)
	var privacy := _label("Each difficulty keeps its own saved shifts, telemetry and facility progress.",
		8, ThemeFactory.COL_TEXT_MUTED)
	privacy.name = "ProfileIsolationNote"
	privacy.autowrap_mode = TextServer.AUTOWRAP_OFF
	privacy.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	privacy.custom_minimum_size.x = 250.0
	privacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(privacy)
	var close_hint := _label("ESC  ·  CLOSE", 8, ThemeFactory.COL_TEXT_MUTED)
	close_hint.name = "CareerPanelCloseHint"
	close_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	close_hint.custom_minimum_size.x = 82.0
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(close_hint)


func _build_reset_confirmation() -> void:
	_confirmation_layer = Control.new()
	_confirmation_layer.name = "FreshStartConfirmation"
	_confirmation_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirmation_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmation_layer.visible = false
	_confirmation_layer.z_index = 80
	add_child(_confirmation_layer)
	var shade := ColorRect.new()
	shade.name = "ConfirmationShade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.004, 0.009, 0.008, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmation_layer.add_child(shade)
	var dialog := PanelContainer.new()
	dialog.name = "FreshStartDialog"
	dialog.custom_minimum_size = Vector2(390.0, 186.0)
	dialog.size = dialog.custom_minimum_size
	dialog.position = (DESIGN_SIZE - dialog.size) * 0.5
	dialog.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_modal_style())
	_confirmation_layer.add_child(dialog)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	dialog.add_child(stack)
	var title := _label("RESET THIS TIER?", 15, ThemeFactory.COL_GOLD)
	title.name = "FreshStartTitle"
	stack.add_child(title)
	_confirmation_copy = _label("Only the selected difficulty profile will be cleared.", 10,
		ThemeFactory.COL_TEXT_PRIMARY)
	_confirmation_copy.name = "FreshStartCopy"
	_confirmation_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirmation_copy.custom_minimum_size = Vector2(320.0, 44.0)
	_confirmation_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(_confirmation_copy)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	stack.add_child(buttons)
	var cancel := _make_button("KEEP PROFILE", "CancelFreshStart", 44.0)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_cancel_fresh_start)
	buttons.add_child(cancel)
	_confirm_reset_button = _make_button("RESET & START", "ConfirmFreshStart", 44.0)
	_confirm_reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_reset_button.pressed.connect(_confirm_fresh_start)
	buttons.add_child(_confirm_reset_button)


func _zone(node_name: String, min_width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.custom_minimum_size = Vector2(min_width, 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_card_style(false))
	return panel


func _zone_column(zone: PanelContainer, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = zone.name + "Content"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", separation)
	zone.add_child(column)
	return column


func _make_divider(node_name: String) -> ColorRect:
	var divider := ColorRect.new()
	divider.name = node_name
	divider.color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.25)
	divider.custom_minimum_size = Vector2(1.0, 0.0)
	divider.size_flags_vertical = Control.SIZE_EXPAND_FILL
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


func _make_button(label_text: String, node_name: String, min_height: float) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label_text
	button.custom_minimum_size = Vector2(0.0, min_height)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = ""
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_stylebox_override("normal", ThemeFactory.create_difficulty_cta_style())
	button.add_theme_stylebox_override("hover", ThemeFactory.create_difficulty_cta_style(true))
	button.add_theme_stylebox_override("pressed", ThemeFactory.create_difficulty_cta_style(true))
	button.add_theme_stylebox_override("focus", ThemeFactory.create_difficulty_cta_style(true))
	button.add_theme_stylebox_override("disabled", ThemeFactory.create_difficulty_card_style(false))
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_MUTED)
	return button


func _label(text_value: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


func _focus_next_control() -> void:
	var controls: Array[Control] = []
	for tier in _tier_definitions:
		var button := _tier_buttons.get(str(tier.get("id", ""))) as Button
		if button != null and button.is_visible_in_tree() and not button.disabled:
			controls.append(button)
	for button in _pharmacy_buttons:
		if button.is_visible_in_tree() and not button.disabled:
			controls.append(button)
	for control in [_continue_button, _fresh_start_button,
			find_child("OpenCaseSetup", true, false) as Control,
			find_child("CloseDifficultyCareerPanel", true, false) as Control]:
		if control != null and control.is_visible_in_tree() and not control.is_queued_for_deletion():
			controls.append(control)
	if controls.is_empty():
		return
	var focus_owner := get_viewport().gui_get_focus_owner() as Control
	var current_index := controls.find(focus_owner)
	var next_index := (current_index + 1) % controls.size()
	controls[next_index].grab_focus()


func _move_tier_selection(direction: int) -> void:
	if _tier_definitions.is_empty():
		return
	var current_index := _tier_index(_selected_tier_id)
	var next_index := wrapi(current_index + direction, 0, _tier_definitions.size())
	var tier_id := str(_tier_definitions[next_index].get("id", ""))
	_selected_tier_id = tier_id
	_selected_pharmacy_index = _saved_pharmacy_index(tier_id)
	_refresh_data()
	var button := _tier_buttons.get(tier_id) as Button
	if button != null:
		button.grab_focus()


func _move_pharmacy_selection(direction: int) -> void:
	if _pharmacy_statuses.is_empty():
		return
	var start_index := _selected_pharmacy_index
	for step in range(1, _pharmacy_statuses.size() + 1):
		var index := wrapi(start_index + direction * step, 0, _pharmacy_statuses.size())
		if bool(_pharmacy_statuses[index].get("unlocked", false)):
			_on_pharmacy_pressed(index)
			var button := _pharmacy_buttons[index]
			button.grab_focus()
			return


func _on_tier_pressed(tier_id: String) -> void:
	_selected_tier_id = tier_id
	_selected_pharmacy_index = _saved_pharmacy_index(tier_id)
	_refresh_data()
	_animate_selection()


func _on_pharmacy_pressed(index: int) -> void:
	if index < 0 or index >= _pharmacy_statuses.size():
		return
	var status: Dictionary = _pharmacy_statuses[index]
	if not bool(status.get("unlocked", false)):
		return
	if _career_progression == null or not bool(_career_progression.call(
			"can_enter_pharmacy", str(status.get("id", "")), _selected_tier_id)):
		return
	_selected_pharmacy_index = index
	_feedback_label.text = ""
	_refresh_data()
	_animate_selection()


func _on_continue_pressed() -> void:
	_launch_selected_tier()


func _on_fresh_start_pressed() -> void:
	if _selected_tier_id.is_empty():
		return
	var tier_label := _tier_label(_selected_tier_id)
	_confirmation_copy.text = "Reset %s only? Other difficulty save slots and their pharmacy progress will stay untouched." % tier_label
	_confirmation_layer.visible = true
	_confirm_reset_button.call_deferred("grab_focus")


func _cancel_fresh_start() -> void:
	_confirmation_layer.visible = false
	_fresh_start_button.call_deferred("grab_focus")


func _confirm_fresh_start() -> void:
	if _career_progression == null:
		_show_feedback("Career data is unavailable. No profile was changed.")
		_confirmation_layer.visible = false
		return
	var reset_result: Dictionary = _career_progression.call(
		"reset_difficulty_profile", _selected_tier_id)
	if not bool(reset_result.get("ok", false)):
		_show_feedback("This tier could not be reset; no other save slot was changed.")
		_confirmation_layer.visible = false
		return
	_confirmation_layer.visible = false
	_selected_pharmacy_index = _first_unlocked_pharmacy_index(_selected_tier_id)
	_refresh_data()
	_launch_selected_tier()


func _launch_selected_tier() -> void:
	if _career_progression == null or _selected_tier_id.is_empty():
		_show_feedback("Career data is unavailable. No changes were made.")
		return
	if _selected_pharmacy_index < 0 or _selected_pharmacy_index >= _pharmacy_statuses.size():
		_show_feedback("Choose an available pharmacy before continuing.")
		return
	var pharmacy_id := str(_pharmacy_statuses[_selected_pharmacy_index].get("id", ""))
	if not bool(_pharmacy_statuses[_selected_pharmacy_index].get("scene_available", false)):
		_show_feedback("This pharmacy scene is not available in the current build.")
		return
	if not bool(_career_progression.call("can_enter_pharmacy", pharmacy_id, _selected_tier_id)):
		_show_feedback("That pharmacy is locked for this tier. Choose an open gate.")
		return
	# The menu owns persistence and session handoff so the encounter context is
	# safely saved before the progression profile is marked as started.
	launch_requested.emit(_selected_tier_id, pharmacy_id)


func _on_scrim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		close_panel()


func _on_progression_state_changed(_state: Dictionary) -> void:
	_refresh_data()


func _connect_progression_signal() -> void:
	if _career_progression == null or not _career_progression.has_signal("state_changed"):
		return
	var callback := Callable(self, "_on_progression_state_changed")
	if not _career_progression.is_connected("state_changed", callback):
		_career_progression.connect("state_changed", callback)


func _refresh_data() -> void:
	if _career_progression == null:
		return
	var tiers_value: Variant = _career_progression.call("get_difficulty_tiers")
	if tiers_value is Array and (tiers_value as Array).size() != _tier_definitions.size():
		_tier_definitions.clear()
		for value in tiers_value as Array:
			if value is Dictionary:
				_tier_definitions.append((value as Dictionary).duplicate(true))
	var profiles_value: Variant = _career_progression.call("get_difficulty_profiles")
	_profiles = profiles_value.duplicate(true) if profiles_value is Dictionary else {}
	_active_tier_id = str(_career_progression.call("get_active_difficulty"))
	if _selected_tier_id.is_empty() or not _contains_tier(_selected_tier_id):
		_selected_tier_id = _active_tier_id if _contains_tier(_active_tier_id) \
			else (str(_tier_definitions[0].get("id", "")) if not _tier_definitions.is_empty() else "")
	if _tier_buttons.is_empty() and not _tier_definitions.is_empty() and is_node_ready():
		_rebuild_dynamic_lists()
	_refresh_selected_profile()


func _rebuild_dynamic_lists() -> void:
	var slots := find_child("DifficultySlotList", true, false) as VBoxContainer
	if slots != null:
		for child in slots.get_children():
			child.queue_free()
	_tier_buttons.clear()
	var group := ButtonGroup.new()
	group.allow_unpress = false
	if slots != null:
		for index in range(_tier_definitions.size()):
			var tier: Dictionary = _tier_definitions[index]
			var button := _build_tier_button(tier, index, group)
			slots.add_child(button)
			_tier_buttons[str(tier.get("id", ""))] = button
	var gate_list := find_child("PharmacyGateList", true, false) as VBoxContainer
	if gate_list != null and gate_list.get_child_count() == 0:
		for index in range(4):
			var button := _build_pharmacy_button(index)
			_pharmacy_buttons.append(button)
			gate_list.add_child(button)


func _refresh_selected_profile() -> void:
	if _selected_tier_id.is_empty():
		return
	var profile_value: Variant = _career_progression.call("get_tier_save_state", _selected_tier_id)
	var profile: Dictionary = profile_value if profile_value is Dictionary else {}
	_pharmacy_statuses.clear()
	var statuses_value: Variant = _career_progression.call(
		"get_pharmacy_progression_status", _selected_tier_id)
	if statuses_value is Array:
		for value in statuses_value as Array:
			if value is Dictionary:
				_pharmacy_statuses.append((value as Dictionary).duplicate(true))
	if _selected_pharmacy_index < 0 or _selected_pharmacy_index >= _pharmacy_statuses.size() \
			or not bool(_pharmacy_statuses[_selected_pharmacy_index].get("unlocked", false)):
		_selected_pharmacy_index = _saved_pharmacy_index(_selected_tier_id)
	if _selected_pharmacy_index < 0 or _selected_pharmacy_index >= _pharmacy_statuses.size() \
			or not bool(_pharmacy_statuses[_selected_pharmacy_index].get("unlocked", false)):
		_selected_pharmacy_index = _first_unlocked_pharmacy_index(_selected_tier_id)
	var selected_tier := _tier_definition(_selected_tier_id)
	_update_header_and_tier_cards()
	_update_detail(selected_tier, profile)
	_update_pharmacy_cards()


func _update_header_and_tier_cards() -> void:
	if _header_title == null:
		return
	_header_subtitle.text = "Select a tier to view its independent save slot."
	_active_pill.text = "ACTIVE · %s" % _tier_label(_active_tier_id)
	for tier in _tier_definitions:
		var tier_id := str(tier.get("id", ""))
		var button := _tier_buttons.get(tier_id) as Button
		if button == null:
			continue
		var selected := tier_id == _selected_tier_id
		button.button_pressed = selected
		var index := _tier_index(tier_id)
		var crest := button.find_child("SlotCrest", true, false) as TierCrest
		if crest != null:
			crest.tier_number = index + 1
			crest.accent = _tier_color(index)
			crest.active = tier_id == _active_tier_id
			crest.queue_redraw()
		var profile_value: Variant = _profiles.get(tier_id, {})
		var profile: Dictionary = profile_value if profile_value is Dictionary else {}
		var shifts := int(profile.get("shifts_completed", 0))
		var xp := int(profile.get("clinical_xp", 0))
		var telemetry := button.find_child("SlotTelemetry", true, false) as Label
		if telemetry != null:
			telemetry.text = "%d SHIFTS · %s XP" % [shifts, _format_integer(xp)]
		var active_mark := button.find_child("SlotActiveMark", true, false) as Label
		if active_mark != null:
			active_mark.text = "ACTIVE" if tier_id == _active_tier_id else ""
		_style_tier_button(button, selected)


func _update_detail(tier: Dictionary, profile: Dictionary) -> void:
	if tier.is_empty():
		return
	var tier_index := _tier_index(_selected_tier_id)
	_crest.tier_number = tier_index + 1
	_crest.accent = _tier_color(tier_index)
	_crest.active = _selected_tier_id == _active_tier_id
	_crest.queue_redraw()
	var tier_label := str(tier.get("label", _selected_tier_id)).to_upper()
	_tier_title.text = tier_label
	var xp_multiplier := float(tier.get("xp_multiplier", 1.0))
	var hint_mode := str(tier.get("hint_mode", "off")).replace("_", " ").to_upper()
	_tier_meta.text = "%.2f× XP  ·  %s" % [xp_multiplier, hint_mode]

	var safety_attempts := maxi(0, int(profile.get("safety_attempts", 0)))
	var accuracy_attempts := maxi(0, int(profile.get("accuracy_attempts", 0)))
	_metric_values["shifts"].text = _format_integer(int(profile.get("shifts_completed", 0)))
	_metric_values["xp"].text = _format_integer(int(profile.get("clinical_xp", 0)))
	_metric_values["safety"].text = "—" if safety_attempts == 0 \
		else "%d%%" % roundi(float(profile.get("safety_rating", 0.0)))
	_metric_values["accuracy"].text = "—" if accuracy_attempts == 0 \
		else "%d%%" % roundi(float(profile.get("accuracy_total", 0.0)) / float(accuracy_attempts))

	for key in _gauge_bars.keys():
		var gauge: Dictionary = _gauge_bars[key]
		var bar := gauge.get("bar") as ProgressBar
		var value_label := gauge.get("value") as Label
		var score := clampf(float(tier.get(key, 0)), 0.0, 5.0)
		bar.value = score
		value_label.text = "%d/5" % roundi(score)
		var fill := StyleBoxFlat.new()
		fill.bg_color = _tier_color(tier_index)
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)

	_rule_summary.text = str(tier.get("rule_summary", "No additional tier rules are registered."))
	var has_started := bool(profile.get("has_started", false))
	var saved_shifts := maxi(0, int(profile.get("shifts_completed", 0)))
	var shift_day := maxi(1, int(profile.get("shift_day", 1)))
	var status_text := "SLOT %02d OF %02d  ·  DAY %02d  ·  %d SHIFTS" % [
		tier_index + 1, _tier_definitions.size(), shift_day, saved_shifts]
	if _selected_tier_id == _active_tier_id:
		status_text += "  ·  ACTIVE"
	_save_status.text = status_text if has_started or saved_shifts > 0 else status_text + "  ·  NEW PROFILE"
	_continue_button.text = "CONTINUE PRACTICE" if has_started or saved_shifts > 0 \
		else "START PRACTICE"
	var pharmacy_can_launch := _selected_pharmacy_index >= 0 \
		and _selected_pharmacy_index < _pharmacy_statuses.size()
	if pharmacy_can_launch:
		var status: Dictionary = _pharmacy_statuses[_selected_pharmacy_index]
		pharmacy_can_launch = bool(status.get("unlocked", false)) \
			and bool(status.get("scene_available", false)) \
			and bool(_career_progression.call("can_enter_pharmacy",
				str(status.get("id", "")), _selected_tier_id))
	_continue_button.disabled = not pharmacy_can_launch
	_fresh_start_button.disabled = not pharmacy_can_launch


func _update_pharmacy_cards() -> void:
	for index in range(_pharmacy_buttons.size()):
		var button := _pharmacy_buttons[index]
		var status: Dictionary = _pharmacy_statuses[index] \
			if index < _pharmacy_statuses.size() else {}
		var unlocked := bool(status.get("unlocked", false))
		var selected := index == _selected_pharmacy_index
		var name_label := button.find_child("GateName", true, false) as Label
		var description := button.find_child("GateStatus", true, false) as Label
		var state := button.find_child("GateState", true, false) as Label
		if name_label != null:
			name_label.text = str(status.get("name", "FACILITY %02d" % (index + 1))).to_upper()
			name_label.add_theme_color_override("font_color",
				ThemeFactory.COL_TEXT_PRIMARY if unlocked else ThemeFactory.COL_TEXT_MUTED)
		if description != null:
			description.text = str(status.get("subtitle", "LOCKED"))
			description.add_theme_color_override("font_color",
				ThemeFactory.COL_EMERALD if unlocked else ThemeFactory.COL_TEXT_MUTED)
		if state != null:
			state.text = "OPEN" if unlocked else "LOCKED"
			state.add_theme_color_override("font_color",
				ThemeFactory.COL_GOLD if selected else (ThemeFactory.COL_EMERALD if unlocked else ThemeFactory.COL_TEXT_MUTED))
		button.disabled = not unlocked
		button.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
		button.add_theme_stylebox_override("normal",
			ThemeFactory.create_difficulty_card_style(selected, false))
		button.add_theme_stylebox_override("hover",
			ThemeFactory.create_difficulty_card_style(selected, true))
		button.add_theme_stylebox_override("pressed",
			ThemeFactory.create_difficulty_card_style(true, true))
		button.add_theme_stylebox_override("focus",
			ThemeFactory.create_difficulty_card_style(selected, true))
		button.add_theme_stylebox_override("disabled",
			ThemeFactory.create_difficulty_card_style(false, false))


func _style_tier_button(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal",
		ThemeFactory.create_difficulty_card_style(selected, false))
	button.add_theme_stylebox_override("hover",
		ThemeFactory.create_difficulty_card_style(selected, true))
	button.add_theme_stylebox_override("pressed",
		ThemeFactory.create_difficulty_card_style(true, true))
	button.add_theme_stylebox_override("focus",
		ThemeFactory.create_difficulty_card_style(selected, true))
	button.add_theme_stylebox_override("disabled",
		ThemeFactory.create_difficulty_card_style(false, false))


func _animate_selection() -> void:
	if UiSettings.reduced_motion():
		return
	if _selection_tween != null and _selection_tween.is_running():
		_selection_tween.kill()
	_modal.modulate.a = 0.88
	_selection_tween = create_tween()
	_selection_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_selection_tween.tween_property(_modal, "modulate:a", 1.0, 0.12)


func _show_feedback(message: String) -> void:
	_feedback_label.text = message
	_feedback_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)


func _saved_pharmacy_index(tier_id: String) -> int:
	if _career_progression == null:
		return -1
	var profile_value: Variant = _career_progression.call("get_tier_save_state", tier_id)
	if not profile_value is Dictionary:
		return -1
	return int((profile_value as Dictionary).get("current_pharmacy_index", 0))


func _first_unlocked_pharmacy_index(tier_id: String) -> int:
	if _career_progression == null:
		return -1
	var raw: Variant = _career_progression.call("get_pharmacy_progression_status", tier_id)
	if raw is Array:
		for index in range((raw as Array).size()):
			var item: Variant = (raw as Array)[index]
			if item is Dictionary and bool((item as Dictionary).get("unlocked", false)):
				return index
	return -1


func _tier_definition(tier_id: String) -> Dictionary:
	for tier in _tier_definitions:
		if str(tier.get("id", "")) == tier_id:
			return tier
	return {}


func _tier_index(tier_id: String) -> int:
	for index in range(_tier_definitions.size()):
		if str(_tier_definitions[index].get("id", "")) == tier_id:
			return index
	return 0


func _tier_label(tier_id: String) -> String:
	var tier := _tier_definition(tier_id)
	return str(tier.get("label", tier_id)).to_upper() if not tier.is_empty() else tier_id.to_upper()


func _tier_color(index: int) -> Color:
	return TIER_PALETTE[posmod(index, TIER_PALETTE.size())]


func _contains_tier(tier_id: String) -> bool:
	return not _tier_definition(tier_id).is_empty()


func _gauge_label(key: String) -> String:
	var index := ["guidance_level", "tempo_level", "strictness_level", "complexity_level"].find(key)
	return GAUGE_LABELS[index] if index >= 0 else key.to_upper()


func _format_integer(value: int) -> String:
	var text := str(maxi(0, value))
	var result := ""
	while text.length() > 3:
		result = "," + text.substr(text.length() - 3, 3) + result
		text = text.substr(0, text.length() - 3)
	return text + result
