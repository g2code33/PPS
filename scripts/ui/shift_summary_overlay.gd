class_name ShiftSummaryOverlay
extends CanvasLayer
## Glassmorphic end-of-shift scorecard. The overlay renders supplied results;
## the gameplay controller owns clinical decisions and progression persistence.

signal next_shift_requested()
signal retry_shift_requested()
signal main_menu_requested()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const BentoCardScript := preload("res://scripts/ui/bento_card.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

## Accuracy grade cutoffs are intentionally centralized here for tuning.
const GRADE_S_MIN := 95.0
const GRADE_A_MIN := 90.0
const GRADE_B_MIN := 80.0
const GRADE_C_MIN := 70.0

@export var standalone_sample_preview := true
@export_range(0.2, 3.0, 0.1) var xp_animation_seconds := 1.1

var _root: Control
var _scrim: ColorRect
var _panel: PanelContainer
var _shift_tag: Label
var _grade_badge: PanelContainer
var _grade_label: Label
var _accuracy_label: Label
var _kpi_scroll: ScrollContainer
var _kpi_row: HBoxContainer
var _orders_card: Button
var _catches_card: Button
var _efficiency_card: Button
var _profile_label: Label
var _level_label: Label
var _level_transition_label: Label
var _level_up_pill: PanelContainer
var _xp_bar: ProgressBar
var _xp_progress_label: Label
var _earned_xp_label: Label
var _audit_caption: Label
var _case_scroll: ScrollContainer
var _case_list: VBoxContainer
var _hint_row: HBoxContainer
var _main_menu_button: Button
var _retry_button: Button
var _next_button: Button
var _summary_data: Dictionary = {}
var _career_progression: RefCounted
var _is_open := false
var _action_started := false
var _confirmation: Control
var _pause_before_open := false
var _mouse_mode_before_open := Input.MOUSE_MODE_VISIBLE
var _xp_tween: Tween
var _earned_tween: Tween
var _xp_per_level := 3000
var _xp_per_level_after := 3000
var _xp_before := 0
var _xp_earned := 0
var _xp_start_progress := 0
var _xp_end_progress := 0
var _xp_thresholds: Array[int] = []
var _levels_gained := 0
var _level_up_sound_played := false
var _level_before := 1
var _level_after := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_career_progression = CareerProgressionScript.new()
	_build_overlay()
	_root.visible = false
	get_viewport().size_changed.connect(_layout_overlay)
	_layout_overlay()
	if standalone_sample_preview:
		call_deferred("_show_sample_if_standalone")


func _play_ui_sound(cue_id: String, pitch_variance: float = 0.0) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id, pitch_variance)


func _play_level_up_sound_once() -> void:
	if _level_up_sound_played:
		return
	_level_up_sound_played = true
	_play_ui_sound("level_up")


static func grade_for_accuracy(accuracy: float, error_count: int = 0) -> String:
	if accuracy >= GRADE_S_MIN and error_count <= 0:
		return "S"
	if accuracy >= GRADE_A_MIN:
		return "A"
	if accuracy >= GRADE_B_MIN:
		return "B"
	if accuracy >= GRADE_C_MIN:
		return "C"
	return "D"


func show_summary(summary_data: Dictionary) -> void:
	if not is_instance_valid(_root):
		_build_overlay()
		_root.visible = false
	_summary_data = _normalize_summary(summary_data)
	_populate_summary()
	_action_started = false
	_level_up_sound_played = false
	if not _is_open:
		_play_ui_sound("ui_open")
		_pause_before_open = get_tree().paused
		_mouse_mode_before_open = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
		_is_open = true
	_root.visible = true
	_add_open_group()
	_layout_overlay()
	_animate_xp_progression()
	call_deferred("_focus_next_button")


func get_summary_data() -> Dictionary:
	return _summary_data.duplicate(true)


func get_grade() -> String:
	return _grade_label.text if is_instance_valid(_grade_label) else ""


func is_open() -> bool:
	return _is_open


func close_summary() -> void:
	if not _is_open:
		return
	_play_ui_sound("ui_close")
	_is_open = false
	_root.visible = false
	_remove_open_group()
	_restore_game_input_state()


func _show_sample_if_standalone() -> void:
	if not is_inside_tree() or not _summary_data.is_empty():
		return
	if get_tree().current_scene == self:
		show_summary(_sample_summary())


func _sample_summary() -> Dictionary:
	return {
		"shift_title": "SHIFT 01 COMPLETE • ACUTE CARE",
		"accuracy": 96.0,
		"completed": 5,
		"total": 5,
		"catches": 2,
		"total_traps": 2,
		"elapsed_seconds": 222,
		"xp_before": 2450,
		"xp_earned": 650,
		"xp_per_level": 3000,
		"current_level": 14,
		"credits_earned": 450,
		"case_log": [
			{"status": "VERIFIED", "title": "Patient #01 — Amoxicillin 500 mg", "note": "Correct product, strength and current lot verified (+150 XP).", "passed": true},
			{"status": "FLAGGED", "title": "Patient #02 — Amoxicillin 500 mg", "note": "Caught documented Penicillin allergy before supply (+200 XP).", "passed": true},
			{"status": "ERROR", "title": "Patient #03 — Lisinopril 10 mg", "note": "A 20 mg bottle was first staged; corrected and verified on retry.", "passed": false},
			{"status": "VERIFIED", "title": "Patient #04 — Metformin 500 mg", "note": "Selected the in-date lot; expired stock was left out of the fill (+150 XP).", "passed": true},
			{"status": "FLAGGED", "title": "Patient #05 — Warfarin 5 mg + Ibuprofen 400 mg", "note": "Caught the major bleeding interaction before supply (+200 XP).", "passed": true},
		],
	}


func _normalize_summary(data: Dictionary) -> Dictionary:
	var raw_log: Variant = data.get("case_log", [])
	var case_log: Array[Dictionary] = []
	if raw_log is Array:
		for entry in raw_log as Array:
			if entry is Dictionary:
				case_log.append((entry as Dictionary).duplicate(true))
	var raw_thresholds: Variant = data.get("xp_thresholds", [])
	var xp_thresholds: Array[int] = []
	if raw_thresholds is Array:
		for threshold in raw_thresholds as Array:
			xp_thresholds.append(maxi(1, int(threshold)))
	var current_level := maxi(1, int(data.get("current_level", data.get("level_before", 1))))
	var xp_per_level := maxi(1, int(data.get("xp_per_level_before",
		data.get("xp_per_level", 3000))))
	var default_rank := "Pharmacy Student"
	if _career_progression != null:
		var rank_definition: Dictionary = _career_progression.call("current_rank_definition")
		default_rank = str(rank_definition.get("label", default_rank))
	return {
		"shift_title": str(data.get("shift_title", "SHIFT COMPLETE • ACUTE CARE")),
		"accuracy": clampf(float(data.get("accuracy", 0.0)), 0.0, 100.0),
		"completed": maxi(0, int(data.get("completed", 0))),
		"total": maxi(0, int(data.get("total", 0))),
		"catches": maxi(0, int(data.get("catches", 0))),
		"total_traps": maxi(0, int(data.get("total_traps", 0))),
		"elapsed_seconds": maxi(0, int(data.get("elapsed_seconds", 0))),
		"xp_before": maxi(0, int(data.get("xp_before", 0))),
		"xp_after": int(data.get("xp_after", -1)),
		"xp_earned": int(data.get("xp_earned", 0)),
		"xp_per_level": xp_per_level,
		"xp_per_level_before": xp_per_level,
		"xp_per_level_after": maxi(1,
			int(data.get("xp_per_level_after", xp_per_level))),
		"xp_thresholds": xp_thresholds,
		"current_level": current_level,
		"level_before": maxi(1, int(data.get("level_before", current_level))),
		"level_after": maxi(1, int(data.get("level_after", current_level))),
		"pharmacist_name": ProfileIdentity.normalize_pharmacist_name(
			str(data.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME))),
		"rank_title": str(data.get("rank_title", default_rank)),
		"credits_earned": maxi(0, int(data.get("credits_earned", 0))),
		"case_log": case_log,
	}


func _build_overlay() -> void:
	if is_instance_valid(_root):
		return
	_root = Control.new()
	_root.name = "ShiftSummaryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)

	_scrim = ColorRect.new()
	_scrim.name = "BackdropScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.02, 0.04, 0.03, 0.86)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_scrim)

	_panel = PanelContainer.new()
	_panel.name = "ScorecardPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _glass_style(ThemeFactory.COL_EMERALD, 16))
	_root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.name = "ScorecardMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.name = "ScorecardColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	_build_header(column)
	column.add_child(_make_rule())
	_build_kpis(column)
	_build_xp_strip(column)
	_build_audit_log(column)
	_build_action_bar(column)


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "ClinicalGradeHeader"
	header.custom_minimum_size.y = 68.0
	header.add_theme_constant_override("separation", 12)
	parent.add_child(header)

	var title_stack := VBoxContainer.new()
	title_stack.name = "ReportTitleBlock"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.add_theme_constant_override("separation", 4)
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title_stack)
	_shift_tag = _make_label("ShiftTag", "SHIFT 01 COMPLETE • ACUTE CARE", 10,
		ThemeFactory.COL_GOLD, true)
	_shift_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_shift_tag)
	var title := _make_label("ReportTitle", "CLINICAL PERFORMANCE REPORT", 23,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(title)

	_grade_badge = PanelContainer.new()
	_grade_badge.name = "ClinicalGradeBadge"
	_grade_badge.custom_minimum_size = Vector2(146.0, 68.0)
	_grade_badge.add_theme_stylebox_override("panel", _glass_style(ThemeFactory.COL_GOLD, 10))
	header.add_child(_grade_badge)
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 8)
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_grade_badge.add_child(badge_row)
	_grade_label = _make_label("GradeValue", "S", 44, ThemeFactory.COL_GOLD, true)
	_grade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_row.add_child(_grade_label)
	var badge_text := VBoxContainer.new()
	badge_text.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_text.add_theme_constant_override("separation", 2)
	badge_row.add_child(badge_text)
	badge_text.add_child(_make_label("GradeCaption", "CLINICAL", 8,
		ThemeFactory.COL_TEXT_MUTED, true))
	_accuracy_label = _make_label("AccuracyValue", "96% ACCURACY", 10,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	badge_text.add_child(_accuracy_label)


func _build_kpis(parent: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "KPIHorizontalScroll"
	scroll.custom_minimum_size.y = 108.0
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	_kpi_scroll = scroll

	_kpi_row = HBoxContainer.new()
	_kpi_row.name = "KPIBentoRow"
	_kpi_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kpi_row.add_theme_constant_override("separation", 8)
	scroll.add_child(_kpi_row)
	_orders_card = _make_stat_card("orders", "SHIFT / ORDERS",
		"0 / 0 Orders", "No dispensing errors", ThemeFactory.COL_EMERALD)
	_catches_card = _make_stat_card("catches", "SAFETY / CATCHES",
		"0 / 0 Traps", "Clinical issues flagged", ThemeFactory.COL_GOLD)
	_efficiency_card = _make_stat_card("efficiency", "EFFICIENCY / CREDITS",
		"00:00", "+$0 CR", ThemeFactory.COL_EMERALD)
	_kpi_row.add_child(_orders_card)
	_kpi_row.add_child(_catches_card)
	_kpi_row.add_child(_efficiency_card)


func _make_stat_card(card_id: String, tag: String, metric: String,
		caption: String, accent: Color) -> Button:
	var card := BentoCardScript.new() as Button
	card.call("setup", card_id, tag, metric, caption, 230.0, false)
	card.name = "StatCard_" + card_id.to_pascal_case()
	card.custom_minimum_size.y = 108.0
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := card.find_child("Title", true, false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size", 20)
		title.add_theme_color_override("font_color", accent)
	var subtitle := card.find_child("Subtitle", true, false) as Label
	if subtitle != null:
		subtitle.add_theme_font_size_override("font_size", 9)
	return card


func _build_xp_strip(parent: VBoxContainer) -> void:
	var strip := PanelContainer.new()
	strip.name = "XPProgressionStrip"
	strip.custom_minimum_size.y = 83.0
	strip.add_theme_stylebox_override("panel", _glass_style(ThemeFactory.COL_EMERALD, 10))
	parent.add_child(strip)

	var content := VBoxContainer.new()
	content.name = "XPContent"
	content.add_theme_constant_override("separation", 5)
	strip.add_child(content)
	var heading := HBoxContainer.new()
	heading.name = "ProfileHeading"
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	_profile_label = _make_label("PlayerRank", "DR. PHARMACIST  •  PHARMACY STUDENT", 10,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	_profile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_profile_label)
	_level_label = _make_label("CurrentLevel", "CAREER LEVEL", 12,
		ThemeFactory.COL_EMERALD, true)
	heading.add_child(_level_label)
	_level_transition_label = _make_label("LevelTransition", "→ NEXT LEVEL", 10,
		ThemeFactory.COL_GOLD, true)
	_level_transition_label.visible = false
	heading.add_child(_level_transition_label)
	_level_up_pill = PanelContainer.new()
	_level_up_pill.name = "LevelUpPill"
	_level_up_pill.add_theme_stylebox_override("panel", _glass_style(ThemeFactory.COL_GOLD, 6))
	_level_up_pill.visible = false
	var level_up_text := _make_label("LevelUpText", "LEVEL UP!", 8,
		ThemeFactory.COL_GOLD, true)
	_level_up_pill.add_child(level_up_text)
	heading.add_child(_level_up_pill)

	_xp_bar = ProgressBar.new()
	_xp_bar.name = "XPProgressBar"
	_xp_bar.custom_minimum_size.y = 12.0
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 3000.0
	_xp_bar.show_percentage = false
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = Color(0.02, 0.045, 0.035, 0.96)
	bar_background.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = ThemeFactory.COL_EMERALD
	bar_fill.set_corner_radius_all(6)
	_xp_bar.add_theme_stylebox_override("background", bar_background)
	_xp_bar.add_theme_stylebox_override("fill", bar_fill)
	content.add_child(_xp_bar)

	var xp_footer := HBoxContainer.new()
	xp_footer.add_theme_constant_override("separation", 8)
	content.add_child(xp_footer)
	_xp_progress_label = _make_label("XPProgressLabel", "0 / 3000 XP", 9,
		ThemeFactory.COL_TEXT_MUTED)
	_xp_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_footer.add_child(_xp_progress_label)
	_earned_xp_label = _make_label("EarnedXPLabel", "+0 XP EARNED", 9,
		ThemeFactory.COL_GOLD, true)
	xp_footer.add_child(_earned_xp_label)


func _build_audit_log(parent: VBoxContainer) -> void:
	var heading := HBoxContainer.new()
	heading.name = "AuditHeading"
	heading.custom_minimum_size.y = 20.0
	parent.add_child(heading)
	_audit_caption = _make_label("AuditTitle", "CASE-BY-CASE CLINICAL AUDIT", 11,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	_audit_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_audit_caption)
	heading.add_child(_make_label("AuditHint", "SCROLL TO REVIEW ALL ORDERS", 8,
		ThemeFactory.COL_TEXT_MUTED, true))

	_case_scroll = ScrollContainer.new()
	_case_scroll.name = "ClinicalAuditScroll"
	_case_scroll.custom_minimum_size.y = 125.0
	_case_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_case_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_case_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	parent.add_child(_case_scroll)
	_case_list = VBoxContainer.new()
	_case_list.name = "ClinicalAuditRows"
	_case_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_list.add_theme_constant_override("separation", 6)
	_case_scroll.add_child(_case_list)


func _build_action_bar(parent: VBoxContainer) -> void:
	var footer := HBoxContainer.new()
	footer.name = "ScorecardActions"
	footer.custom_minimum_size.y = 48.0
	footer.add_theme_constant_override("separation", 8)
	parent.add_child(footer)
	_hint_row = HBoxContainer.new()
	_hint_row.name = "KeyboardHints"
	_hint_row.add_theme_constant_override("separation", 10)
	footer.add_child(_hint_row)
	_add_key_hint("ENTER", "NEXT SHIFT")
	_add_key_hint("R", "RETRY")
	_add_key_hint("ESC", "MAIN MENU")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_main_menu_button = _make_action_button("MainMenuAction", "MAIN MENU", false)
	_main_menu_button.pressed.connect(_request_main_menu)
	footer.add_child(_main_menu_button)
	_retry_button = _make_action_button("RetryShiftAction", "RETRY SHIFT", false)
	_retry_button.pressed.connect(_request_retry)
	footer.add_child(_retry_button)
	_next_button = _make_action_button("StartNextShiftAction", "START NEXT SHIFT", true)
	_next_button.pressed.connect(_request_next_shift)
	footer.add_child(_next_button)


func _add_key_hint(key_text: String, action_text: String) -> void:
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", 4)
	var keycap := PanelContainer.new()
	keycap.name = "Keycap_" + key_text.replace(" ", "")
	keycap.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
	var key_label := _make_label("KeyLabel", key_text, 8,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.add_child(key_label)
	hint.add_child(keycap)
	var action := _make_label("ActionLabel", action_text, 8,
		ThemeFactory.COL_TEXT_MUTED, true)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_child(action)
	_hint_row.add_child(hint)


func _make_action_button(node_name: String, button_text: String, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = button_text
	button.custom_minimum_size = Vector2(120.0 if not primary else 174.0, 46.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 9)
	var normal := ThemeFactory.create_nav_button_style(primary)
	if primary:
		normal.bg_color = Color(ThemeFactory.COL_EMERALD.r,
			ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.22)
		normal.border_color = ThemeFactory.COL_GOLD
		normal.border_width_left = 4
		normal.border_width_bottom = 2
	else:
		normal.set_border_width_all(1)
		normal.border_color = ThemeFactory.COL_BORDER_SUBTLE
	var hover := ThemeFactory.create_nav_button_style(true)
	hover.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.30)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_GOLD
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	return button


func _populate_summary() -> void:
	var shift_title := str(_summary_data.get("shift_title", "SHIFT COMPLETE"))
	_shift_tag.text = shift_title
	var pharmacist_name := ProfileIdentity.display_pharmacist_name(
		str(_summary_data.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	var rank_title := str(_summary_data.get("rank_title", "Pharmacy Student"))
	_profile_label.text = "%s  •  %s" % [pharmacist_name, rank_title.to_upper()]
	var log: Array = _summary_data.get("case_log", []) as Array
	var errors := _error_count(log)
	var accuracy := float(_summary_data.get("accuracy", 0.0))
	var grade := grade_for_accuracy(accuracy, errors)
	_grade_label.text = grade
	_accuracy_label.text = "%d%% ACCURACY" % roundi(accuracy)
	var accent := _grade_color(grade)
	_grade_label.add_theme_color_override("font_color", accent)
	_grade_badge.add_theme_stylebox_override("panel", _glass_style(accent, 10))

	var completed := int(_summary_data.get("completed", 0))
	var total := int(_summary_data.get("total", 0))
	_set_stat_card(_orders_card, "%d / %d Orders" % [completed, total],
		"Zero dispensing errors" if errors == 0 else "%d dispensing error(s) · corrective action recorded" % errors,
		ThemeFactory.COL_EMERALD if errors == 0 else _grade_color("D"))
	var catches := int(_summary_data.get("catches", 0))
	var total_traps := int(_summary_data.get("total_traps", 0))
	_set_stat_card(_catches_card, "%d / %d Traps Flagged" % [catches, total_traps],
		"Clinical safety issues caught", ThemeFactory.COL_GOLD)
	var credits := int(_summary_data.get("credits_earned", 0))
	_set_stat_card(_efficiency_card, _format_duration(int(_summary_data.get("elapsed_seconds", 0))),
		"+$%d CR earned" % credits, ThemeFactory.COL_GOLD)
	var efficiency_metric := _efficiency_card.get_node_or_null("Body/Title") as Label
	var credits_caption := _efficiency_card.get_node_or_null("Body/Subtitle") as Label
	if efficiency_metric != null:
		efficiency_metric.add_theme_font_size_override("font_size", 24)
		efficiency_metric.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	if credits_caption != null:
		credits_caption.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	_audit_caption.text = "CASE-BY-CASE CLINICAL AUDIT  ·  %d ORDER(S)" % log.size()
	_populate_case_log(log)
	_prepare_xp_progression()


func _set_stat_card(card: Button, metric_text: String, caption_text: String,
		metric_color: Color) -> void:
	if not is_instance_valid(card):
		return
	var metric := card.get_node_or_null("Body/Title") as Label
	var caption := card.get_node_or_null("Body/Subtitle") as Label
	if metric != null:
		metric.text = metric_text
		metric.add_theme_color_override("font_color", metric_color)
	if caption != null:
		caption.text = caption_text


func _populate_case_log(case_log: Array) -> void:
	for child in _case_list.get_children():
		_case_list.remove_child(child)
		child.queue_free()
	if case_log.is_empty():
		_case_list.add_child(_make_audit_row({
			"status": "VERIFIED",
			"title": "No completed patient orders",
			"note": "The case audit will populate as the shift is resolved.",
		}))
		return
	for entry in case_log:
		if entry is Dictionary:
			_case_list.add_child(_make_audit_row(entry as Dictionary))


func _make_audit_row(entry: Dictionary) -> PanelContainer:
	var status := str(entry.get("status", "ERROR")).strip_edges().to_upper()
	var accent := _status_color(status)
	var row := PanelContainer.new()
	row.name = "AuditRow_" + status.to_pascal_case()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", _glass_style(accent, 8))
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	row.add_child(content)
	var pill := PanelContainer.new()
	pill.name = "StatusPill"
	pill.custom_minimum_size = Vector2(96.0, 32.0)
	var pill_style := ThemeFactory.create_glass_panel(5, false)
	pill_style.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	pill_style.border_color = Color(accent.r, accent.g, accent.b, 0.64)
	pill.add_theme_stylebox_override("panel", pill_style)
	var status_label := _make_label("StatusLabel", "[%s]" % status, 8, accent, true)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(status_label)
	content.add_child(pill)
	var text_stack := VBoxContainer.new()
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.add_theme_constant_override("separation", 2)
	content.add_child(text_stack)
	var title := _make_label("CaseTitle", str(entry.get("title", "Patient order")), 11,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_stack.add_child(title)
	var note := _make_label("ClinicalNote", str(entry.get("note", "")), 9,
		ThemeFactory.COL_TEXT_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_stack.add_child(note)
	return row


func _prepare_xp_progression() -> void:
	_xp_per_level = maxi(1, int(_summary_data.get("xp_per_level_before", 3000)))
	_xp_per_level_after = maxi(1,
		int(_summary_data.get("xp_per_level_after", _xp_per_level)))
	_xp_before = maxi(0, int(_summary_data.get("xp_before", 0)))
	_xp_earned = int(_summary_data.get("xp_earned", 0))
	_level_before = maxi(1, int(_summary_data.get("level_before",
		_summary_data.get("current_level", 1))))
	_xp_thresholds.clear()

	var saved_after := int(_summary_data.get("xp_after", -1))
	if saved_after >= 0:
		_xp_start_progress = _xp_before
		_xp_end_progress = clampi(saved_after, 0, _xp_per_level_after)
		_level_after = maxi(_level_before,
			int(_summary_data.get("level_after", _level_before)))
		_levels_gained = _level_after - _level_before
		for threshold in _summary_data.get("xp_thresholds", []) as Array:
			_xp_thresholds.append(maxi(1, int(threshold)))
		while _xp_thresholds.size() < _levels_gained:
			_xp_thresholds.append(_xp_per_level + _xp_thresholds.size() * 250)
	else:
		# Legacy and F6 preview data only provide a fixed threshold and earned XP.
		# Keep that contract while production summaries use the persisted before/
		# after values and the profile's increasing threshold sequence.
		_xp_per_level_after = _xp_per_level
		var before_level_count := int(floor(float(_xp_before) / float(_xp_per_level)))
		var total_before_progress := _xp_before - before_level_count * _xp_per_level
		var after_total := maxi(0, total_before_progress + _xp_earned)
		_levels_gained = int(floor(float(after_total) / float(_xp_per_level)))
		_xp_end_progress = after_total - _levels_gained * _xp_per_level
		_xp_start_progress = total_before_progress
		_level_after = _level_before + _levels_gained
		for _level_index in _levels_gained:
			_xp_thresholds.append(_xp_per_level)

	_level_label.text = "LVL %d" % _level_before
	_level_transition_label.text = "→ LVL %d" % _level_after
	_level_transition_label.visible = _levels_gained > 0
	_level_up_pill.visible = false
	_xp_bar.max_value = float(_xp_per_level)
	_xp_bar.value = float(_xp_start_progress)
	_xp_progress_label.text = "%d / %d XP" % [_xp_start_progress, _xp_per_level]
	_earned_xp_label.text = _xp_delta_text(0)


func _animate_xp_progression() -> void:
	if _xp_tween != null and _xp_tween.is_running():
		_xp_tween.kill()
	if _earned_tween != null and _earned_tween.is_running():
		_earned_tween.kill()
	if UiSettings.reduced_motion():
		_set_earned_xp_counter(float(_xp_earned))
		_xp_per_level = _xp_per_level_after
		_xp_bar.max_value = float(_xp_per_level)
		_set_xp_progress(float(_xp_end_progress))
		if _levels_gained > 0:
			_play_level_up_sound_once()
			_level_label.text = "LVL %d" % _level_after
			_level_transition_label.visible = false
			_level_up_pill.visible = true
		return

	_earned_tween = create_tween()
	_earned_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_earned_tween.tween_method(Callable(self, "_set_earned_xp_counter"),
		0.0, float(_xp_earned), xp_animation_seconds)
	_xp_tween = create_tween()
	_xp_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _levels_gained > 0:
		var level_segment_seconds := xp_animation_seconds * 0.58 / float(_levels_gained)
		var segment_start := float(_xp_start_progress)
		for level_index in _levels_gained:
			var threshold := _xp_thresholds[level_index]
			var next_threshold := _xp_per_level_after
			if level_index + 1 < _xp_thresholds.size():
				next_threshold = _xp_thresholds[level_index + 1]
			_xp_per_level = threshold
			_xp_bar.max_value = float(threshold)
			_xp_tween.tween_method(Callable(self, "_set_xp_progress"),
				segment_start, float(threshold), level_segment_seconds)
			_xp_tween.tween_callback(Callable(self, "_on_level_threshold_reached").bind(
				_level_before + level_index + 1, next_threshold))
			segment_start = 0.0
		_xp_tween.tween_method(Callable(self, "_set_xp_progress"),
			segment_start, float(_xp_end_progress), xp_animation_seconds * 0.62)
	else:
		_xp_per_level = _xp_per_level_after
		_xp_bar.max_value = float(_xp_per_level)
		_xp_tween.tween_method(Callable(self, "_set_xp_progress"),
			float(_xp_start_progress), float(_xp_end_progress), xp_animation_seconds)


func _set_xp_progress(value: float) -> void:
	if not is_instance_valid(_xp_bar):
		return
	_xp_bar.value = value
	_xp_progress_label.text = "%d / %d XP" % [roundi(value), _xp_per_level]


func _set_earned_xp_counter(value: float) -> void:
	if is_instance_valid(_earned_xp_label):
		_earned_xp_label.text = _xp_delta_text(roundi(value))


func _on_level_threshold_reached(new_level: int, next_xp_threshold: int) -> void:
	_play_level_up_sound_once()
	_level_label.text = "LVL %d" % new_level
	_level_transition_label.visible = false
	_xp_per_level = maxi(1, next_xp_threshold)
	_xp_bar.max_value = float(_xp_per_level)
	_xp_bar.value = 0.0
	_xp_progress_label.text = "0 / %d XP" % _xp_per_level
	_level_up_pill.visible = true
	_level_up_pill.modulate.a = 0.0
	_level_up_pill.scale = Vector2(0.92, 0.92)
	var pill_tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pill_tween.set_parallel(true)
	pill_tween.tween_property(_level_up_pill, "modulate:a", 1.0, 0.24)
	pill_tween.tween_property(_level_up_pill, "scale", Vector2.ONE, 0.24)


func _xp_delta_text(value: int) -> String:
	return ("+%d XP EARNED" % value) if value >= 0 else ("%d XP NET" % value)


func _make_label(node_name: String, text_value: String, size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.28))
		label.add_theme_constant_override("outline_size", 1)
	return label


func _make_rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.name = "GoldRule"
	rule.custom_minimum_size.y = 2.0
	rule.color = ThemeFactory.COL_GOLD
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _glass_style(accent: Color, radius: int) -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(radius, true)
	style.bg_color = Color(ThemeFactory.COL_BG_GLASS.r,
		ThemeFactory.COL_BG_GLASS.g, ThemeFactory.COL_BG_GLASS.b, 0.96)
	style.border_color = accent
	style.border_width_top = 3
	style.shadow_size = 8
	return style


func _grade_color(grade: String) -> Color:
	match grade:
		"S", "A":
			return ThemeFactory.COL_GOLD
		"B":
			return ThemeFactory.COL_EMERALD
		"C":
			return Color(0.84, 0.61, 0.26, 1.0)
		_:
			return Color(0.96, 0.34, 0.29, 1.0)


func _status_color(status: String) -> Color:
	match status:
		"VERIFIED":
			return ThemeFactory.COL_EMERALD
		"FLAGGED":
			return ThemeFactory.COL_GOLD
		_:
			return Color(0.96, 0.34, 0.29, 1.0)


func _error_count(case_log: Array) -> int:
	var count := 0
	for entry in case_log:
		if entry is Dictionary and str((entry as Dictionary).get("status", "")).to_upper() == "ERROR":
			count += 1
	return count


func _format_duration(total_seconds: int) -> String:
	var seconds := maxi(0, total_seconds)
	if seconds >= 3600:
		return "%02d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60]
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _layout_overlay() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(viewport_size.x * 0.86, 1280.0)
	var height := minf(viewport_size.y * 0.86, 940.0)
	width = minf(width, maxf(1.0, viewport_size.x - 20.0))
	height = minf(height, maxf(1.0, viewport_size.y - 20.0))
	_panel.size = Vector2(width, height)
	_panel.position = (viewport_size - _panel.size) * 0.5
	if is_instance_valid(_kpi_row):
		_kpi_row.custom_minimum_size.x = maxf(0.0, _kpi_scroll.size.x)


func _focus_next_button() -> void:
	if _is_open and is_instance_valid(_next_button):
		_next_button.grab_focus()


func _request_next_shift() -> void:
	_dispatch_action("next_shift_requested")


func _request_retry() -> void:
	if not _is_open or _action_started:
		return
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RESTART THIS SHIFT?", "Restart this rotation from its first patient?",
		"WARNING · CURRENT SHIFT PROGRESS WILL BE RESET", "gold", "CONFIRM RESTART", "gold",
		Callable(self, "_confirm_retry_shift"))


func _confirm_retry_shift() -> void:
	_dispatch_action("retry_shift_requested")


func _request_main_menu() -> void:
	if not _is_open or _action_started:
		return
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RETURN TO MAIN MENU?", "Leave the completed shift and return to the duty desk?",
		"UNSAVED · SHIFT DETAILS MAY BE LOST", "gold", "RETURN TO MENU", "gold",
		Callable(self, "_confirm_return_to_main_menu"))


func _confirm_return_to_main_menu() -> void:
	_dispatch_action("main_menu_requested")


func _dispatch_action(signal_name: String) -> void:
	if not _is_open or _action_started:
		return
	_action_started = true
	var has_listener := not get_signal_connection_list(signal_name).is_empty()
	close_summary()
	if has_listener:
		emit_signal(signal_name)
		return
	match signal_name:
		"main_menu_requested":
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		_:
			get_tree().reload_current_scene()


func _restore_game_input_state() -> void:
	get_tree().paused = _pause_before_open
	Input.mouse_mode = _mouse_mode_before_open


func _add_open_group() -> void:
	if not is_in_group("shift_summary_open"):
		add_to_group("shift_summary_open")


func _remove_open_group() -> void:
	if is_in_group("shift_summary_open"):
		remove_from_group("shift_summary_open")


func _input(event: InputEvent) -> void:
	if not _is_open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if key == KEY_ENTER or key == KEY_KP_ENTER:
		_request_next_shift()
		get_viewport().set_input_as_handled()
	elif key == KEY_R:
		_request_retry()
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE or event.is_action_pressed("ui_cancel"):
		_request_main_menu()
		get_viewport().set_input_as_handled()
