extends CanvasLayer
class_name PauseMenu
## Obsidian-emerald Bento pause overlay for an active pharmacy shift.
## The existing public bind/open/close/toggle/is_open hooks remain unchanged.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const VectorIconScript := preload("res://scripts/ui/career_vector_icon.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")

signal settings_requested()
signal formulary_requested()

const PAPER := Color("#F3F6F1")
const MUTED := Color("#A9B8AF")
const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const CORAL := Color("#F07867")
const NAV_ACTIONS := [
	{"name": "Resume", "number": "01", "title": "RESUME SHIFT",
		"subtitle": "RETURN TO DISPENSING COUNTER"},
	{"name": "Formulary", "number": "02", "title": "CLINICAL FORMULARY",
		"subtitle": "OPEN DRUG & INTERACTION REFERENCE  [F]"},
	{"name": "Settings", "number": "03", "title": "CAMERA & SETTINGS",
		"subtitle": "ADJUST VIEW, AUDIO & CONTROLS"},
	{"name": "Restart", "number": "04", "title": "RESTART SHIFT",
		"subtitle": "RELOAD CURRENT ROTATION FROM START"},
	{"name": "ReturnToMenu", "number": "05", "title": "RETURN TO MAIN MENU",
		"subtitle": "EXIT SHIFT TO DUTY DESK / HUB"},
	{"name": "Quit", "number": "06", "title": "QUIT TO DESKTOP",
		"subtitle": "CLOSE PPS — THE PRACTICE"},
]
const QUICK_CONTROLS := [
	["WASD", "MOVE"], ["E", "INTERACT"], ["V", "VIEW"],
	["C", "SHOULDER"], ["R", "INSPECT"], ["F", "FORMULARY"],
]

var _input: Node
var _session: Node
var _hud: Node
var _progression: Object
var _context: Object
var _restore_look_enabled := true
var _restore_move_enabled := true
var _restore_gameplay_actions_enabled := true
var _parked := false
var _refresh_clock := 0.0
var _confirmation: Control
var _facility_value: Label
var _tier_value: Label
var _patients_value: Label
var _safety_value: Label
var _xp_value: Label
var _patient_progress: ProgressBar
var _shift_clock: Label
var _navigation_column: VBoxContainer
var _telemetry_card: PanelContainer

@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim
@onready var _kit: Node = $AudioKit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	_scrim.visible = false
	_style_pause()
	get_viewport().size_changed.connect(_layout_pause)
	_layout_pause()


func _style_pause() -> void:
	var panel_style := ThemeFactory.create_pharmacy_glass_panel("emerald", 12)
	panel_style.bg_color = Color(0.04, 0.08, 0.07, 0.96)
	panel_style.border_color = Color(0.48, 0.70, 0.61, 0.42)
	panel_style.set_border_width_all(1)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	panel_style.shadow_size = 20
	panel_style.shadow_offset = Vector2(0.0, 6.0)
	_panel.add_theme_stylebox_override("panel", panel_style)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 15)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 15)
	_panel.add_child(margin)

	var bento := HBoxContainer.new()
	bento.name = "Bento"
	bento.add_theme_constant_override("separation", 16)
	margin.add_child(bento)

	_navigation_column = VBoxContainer.new()
	_navigation_column.name = "VBox"
	_navigation_column.add_theme_constant_override("separation", 5)
	_navigation_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_navigation_column.size_flags_stretch_ratio = 0.46
	bento.add_child(_navigation_column)
	_build_pause_navigation()

	_telemetry_card = PanelContainer.new()
	_telemetry_card.name = "ShiftTelemetry"
	_telemetry_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_telemetry_card.size_flags_stretch_ratio = 0.54
	var telemetry_style := ThemeFactory.create_pharmacy_glass_panel("subtle", 10)
	telemetry_style.bg_color = Color(0.012, 0.035, 0.028, 0.78)
	telemetry_style.border_color = Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.35)
	_telemetry_card.add_theme_stylebox_override("panel", telemetry_style)
	bento.add_child(_telemetry_card)
	_build_telemetry_card()


func _build_pause_navigation() -> void:
	var eyebrow := _make_label("Eyebrow", "PPS  /  ACTIVE SESSION", 9, EMERALD, true)
	eyebrow.add_theme_constant_override("font_spacing", 2)
	_navigation_column.add_child(eyebrow)
	var title := _make_label("Title", "SHIFT PAUSED", 22, PAPER, true)
	_navigation_column.add_child(title)
	var subtitle := _make_label("Subtitle", "Your pharmacy is waiting.", 10, MUTED)
	_navigation_column.add_child(subtitle)

	for action_value in NAV_ACTIONS:
		var action: Dictionary = action_value
		var button := _make_navigation_button(action)
		_navigation_column.add_child(button)
		match str(action.name):
			"Resume":
				button.pressed.connect(close)
			"Formulary":
				button.pressed.connect(_on_formulary_pressed)
			"Settings":
				button.pressed.connect(_on_settings_pressed)
			"Restart":
				button.pressed.connect(_on_restart_pressed)
			"ReturnToMenu":
				button.pressed.connect(_on_return_pressed)
			"Quit":
				button.pressed.connect(_on_quit_pressed)

	var footer := _make_label("ControlsHint", "[↑↓] NAVIGATE   [ENTER] SELECT   [ESC] RESUME", 8, MUTED)
	footer.autowrap_mode = TextServer.AUTOWRAP_OFF
	footer.clip_text = true
	_navigation_column.add_child(footer)


func _make_navigation_button(action: Dictionary) -> Button:
	var button := Button.new()
	button.name = str(action.name)
	button.text = str(action.title)
	button.tooltip_text = str(action.subtitle)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_contents = false
	button.custom_minimum_size = Vector2(0.0, 49.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 1)
	button.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.0))
	MenuStyle.style_reference_row(button)
	button.add_theme_font_size_override("font_size", 1)
	for state_name in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state_name, Color(0.0, 0.0, 0.0, 0.0))

	var content := HBoxContainer.new()
	content.name = "NavigationContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 10.0
	content.offset_right = -10.0
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	button.add_child(content)

	var index := _make_label("ActionNumber", str(action.number), 9, EMERALD, true)
	index.custom_minimum_size.x = 22.0
	index.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(index)

	var copy := VBoxContainer.new()
	copy.name = "ActionCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)
	var action_title := _make_label("ActionTitle", str(action.title), 12, PAPER, true)
	copy.add_child(action_title)
	var action_subtitle := _make_label("ActionSubtitle", str(action.subtitle), 8, MUTED)
	action_subtitle.clip_text = true
	copy.add_child(action_subtitle)

	var arrow := _make_label("ActionArrow", ">", 18, MUTED, true)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(arrow)
	return button


func _build_telemetry_card() -> void:
	var margin := MarginContainer.new()
	margin.name = "TelemetryMargin"
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	_telemetry_card.add_child(margin)
	var content := VBoxContainer.new()
	content.name = "TelemetryContent"
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)

	var header := HBoxContainer.new()
	header.name = "TelemetryHeader"
	header.add_theme_constant_override("separation", 10)
	content.add_child(header)
	var medallion := VectorIconScript.new() as Control
	medallion.name = "ShiftShield"
	medallion.set("icon_kind", "shield")
	medallion.set("accent_color", GOLD)
	header.add_child(medallion)
	var medallion_copy := VBoxContainer.new()
	medallion_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	medallion_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(medallion_copy)
	var kicker := _make_label("TelemetryEyebrow", "LIVE SHIFT", 9, EMERALD, true)
	kicker.add_theme_constant_override("font_spacing", 2)
	medallion_copy.add_child(kicker)
	medallion_copy.add_child(_make_label("TelemetryTitle", "ACTIVE SHIFT TELEMETRY", 14, PAPER, true))
	_shift_clock = _make_label("ShiftClock", "00:00", 10, GOLD, true)
	header.add_child(_shift_clock)

	content.add_child(_make_section_label("FACILITY"))
	_facility_value = _make_label("FacilityValue", "DADMUM PHARMACY", 14, PAPER, true)
	content.add_child(_facility_value)

	content.add_child(_make_section_label("DIFFICULTY TIER"))
	var tier_panel := PanelContainer.new()
	tier_panel.name = "DifficultyPill"
	tier_panel.custom_minimum_size.y = 30.0
	tier_panel.add_theme_stylebox_override("panel", ThemeFactory.create_difficulty_pill_style("emerald"))
	content.add_child(tier_panel)
	_tier_value = _make_label("TierValue", "STUDENT  ·  1.00× XP", 10, EMERALD, true)
	_tier_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_panel.add_child(_tier_value)

	var metrics := HBoxContainer.new()
	metrics.name = "Metrics"
	metrics.add_theme_constant_override("separation", 12)
	content.add_child(metrics)
	var patient_metric := _make_metric_card("PatientsMetric", "PATIENTS VERIFIED")
	metrics.add_child(patient_metric)
	_patients_value = patient_metric.find_child("Value", true, false) as Label
	_patients_value.text = "0 / 0"
	var safety_metric := _make_metric_card("SafetyMetric", "SAFETY RATING")
	metrics.add_child(safety_metric)
	_safety_value = safety_metric.find_child("Value", true, false) as Label
	_safety_value.text = "—%"
	var xp_metric := _make_metric_card("ShiftXPMetric", "SHIFT XP EARNED")
	metrics.add_child(xp_metric)
	_xp_value = xp_metric.find_child("Value", true, false) as Label
	_xp_value.text = "0 XP"

	_patient_progress = ProgressBar.new()
	_patient_progress.name = "PatientProgress"
	_patient_progress.custom_minimum_size.y = 6.0
	_patient_progress.min_value = 0.0
	_patient_progress.max_value = 100.0
	_patient_progress.show_percentage = false
	_patient_progress.add_theme_stylebox_override("background", _progress_style(false))
	_patient_progress.add_theme_stylebox_override("fill", _progress_style(true))
	content.add_child(_patient_progress)

	content.add_child(_make_section_label("QUICK CONTROLS"))
	var controls := GridContainer.new()
	controls.name = "QuickControls"
	controls.columns = 2
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 5)
	content.add_child(controls)
	for entry in QUICK_CONTROLS:
		controls.add_child(_make_key_control(str(entry[0]), str(entry[1])))


func _make_metric_card(node_name: String, title_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.create_pharmacy_glass_panel("subtle", 10))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)
	var caption := _make_label("Caption", title_text, 7, MUTED, true)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = true
	stack.add_child(caption)
	var value := _make_label("Value", "—", 16, PAPER, true)
	stack.add_child(value)
	return panel


func _make_section_label(text_value: String) -> Label:
	var label := _make_label("Section", text_value, 8, MUTED, true)
	label.add_theme_constant_override("font_spacing", 2)
	return label


func _make_key_control(key_text: String, action_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Control_" + key_text.replace("/", "_")
	row.add_theme_constant_override("separation", 6)
	var key_panel := PanelContainer.new()
	key_panel.name = "Keycap"
	key_panel.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
	row.add_child(key_panel)
	var key := _make_label("Key", key_text, 8, PAPER, true)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_panel.add_child(key)
	var action := _make_label("Action", action_text, 8, MUTED)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(action)
	return row


func _progress_style(is_fill: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.16, 0.13, 0.94) if not is_fill else EMERALD
	style.set_corner_radius_all(3)
	return style


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.60))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _layout_pause() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport := get_viewport().get_visible_rect().size
	var width := minf(820.0, maxf(620.0, viewport.x - 32.0))
	var height := minf(588.0, maxf(440.0, viewport.y - 32.0))
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.size = Vector2(width, height)
	_panel.position = (viewport - _panel.size) * 0.5
	if is_instance_valid(_navigation_column) and is_instance_valid(_telemetry_card):
		var available_width := maxf(560.0, width - 52.0)
		_navigation_column.custom_minimum_size.x = available_width * 0.46
		_telemetry_card.custom_minimum_size.x = available_width * 0.54


func _play_pause_sound(cue_id: String, legacy_cue: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id)
		return
	audio_manager = get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		var event_id := "ui_click" if cue_id == "ui_click" else legacy_cue
		audio_manager.call("play_ui", event_id)
	elif _kit != null and _kit.has_method("play"):
		_kit.call("play", legacy_cue)


## Injected by PlaySession; remains optional for standalone previews.
func bind(router: Node) -> void:
	_input = router


func bind_context(session: Node, hud: Node, progression: Object, context: Object) -> void:
	_session = session
	_hud = hud
	_progression = progression
	_context = context
	_refresh_telemetry()


func _facility_label() -> String:
	var pharmacy_id := str(_context.get("pharmacy_id")) if _context != null else "dadmum_pharmacy"
	if _progression != null and _progression.has_method("get_registered_pharmacies"):
		for pharmacy_value in _progression.call("get_registered_pharmacies"):
			var pharmacy: Dictionary = pharmacy_value
			if str(pharmacy.get("id", "")) == pharmacy_id:
				return str(pharmacy.get("display_name", pharmacy_id.replace("_", " "))).to_upper()
	match pharmacy_id:
		"jj_pharmacy":
			return "J&J COMMUNITY PHARMACY"
		"adom_pharmacy":
			return "ADOM PHARMACY"
		"kronum_pharmacy":
			return "KRONUM COMMUNITY PHARMACY"
		_:
			return "DADMUM PHARMACY"


func _refresh_telemetry() -> void:
	if not is_instance_valid(_facility_value):
		return
	_facility_value.text = _facility_label()
	var tier_id := "student"
	var tier_label := "STUDENT"
	var xp_multiplier := 1.0
	if _progression != null and _progression.has_method("get_active_difficulty"):
		tier_id = str(_progression.call("get_active_difficulty"))
	if _context != null:
		var context_tier := str(_context.get("difficulty_tier")).strip_edges()
		if not context_tier.is_empty():
			tier_id = context_tier
	if _progression != null and _progression.has_method("get_tier_definition"):
		var tier: Dictionary = _progression.call("get_tier_definition", tier_id)
		tier_label = str(tier.get("label", tier_id.replace("_", " "))).to_upper()
		xp_multiplier = float(tier.get("xp_multiplier", tier.get("xp_mult", xp_multiplier)))
	if _session != null and _session.get("xp_multiplier") != null:
		xp_multiplier = float(_session.get("xp_multiplier"))
	_tier_value.text = "%s  ·  %.2f× XP" % [tier_label, xp_multiplier]

	var completed := 0
	var total := 0
	var safety_percent := -1.0
	var station := _session.get_node_or_null("PrescriptionStation") if _session != null else null
	if station != null and station.has_method("get_shift_summary_data"):
		var summary: Dictionary = station.call("get_shift_summary_data")
		completed = maxi(0, int(summary.get("completed", 0)))
		total = maxi(0, int(summary.get("total", 0)))
		if completed > 0:
			safety_percent = clampf(float(summary.get("safety_percent", 0.0)), 0.0, 100.0)
	var hud_stats: Dictionary = {}
	if _hud != null and _hud.has_method("get_shift_telemetry"):
		hud_stats = _hud.call("get_shift_telemetry")
		completed = int(hud_stats.get("completed_orders", completed))
		total = int(hud_stats.get("total_orders", total))
	if is_instance_valid(_patients_value):
		_patients_value.text = "%d / %d" % [completed, total]
	if is_instance_valid(_xp_value):
		_xp_value.text = "%d XP" % maxi(0, int(hud_stats.get("xp_earned", 0)))
	if is_instance_valid(_patient_progress):
		_patient_progress.value = 100.0 * float(completed) / float(maxi(1, total))
	if is_instance_valid(_safety_value):
		_safety_value.text = "—%" if safety_percent < 0.0 else "%d%%" % roundi(safety_percent)
		_safety_value.add_theme_color_override("font_color",
			PAPER if safety_percent < 0.0 else (EMERALD if safety_percent >= 90.0 else GOLD))
	if is_instance_valid(_shift_clock):
		var seconds := maxi(0, int(hud_stats.get("elapsed_seconds", 0)))
		var shift_index := maxi(1, int(hud_stats.get("shift_index", 1)))
		_shift_clock.text = "SHIFT %02d  ·  %02d:%02d" % [shift_index, seconds / 60, seconds % 60]


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_refresh_clock += delta
	if _refresh_clock >= 0.5:
		_refresh_clock = 0.0
		_refresh_telemetry()


func _animate_panel(opening: bool) -> void:
	if not opening:
		return
	_panel.scale = Vector2(0.97, 0.97)
	_panel.pivot_offset = _panel.size * 0.5
	if UiSettings.reduced_motion():
		_panel.scale = Vector2.ONE
		_scrim.modulate.a = 1.0
		return
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.16)
	tween.tween_property(_scrim, "modulate:a", 1.0, 0.16)


func open() -> void:
	_panel.visible = true
	_scrim.visible = true
	_scrim.modulate.a = 0.0
	if _input != null:
		if not _parked:
			_restore_look_enabled = bool(_input.get("look_enabled"))
			_restore_move_enabled = bool(_input.get("move_enabled"))
			_restore_gameplay_actions_enabled = bool(_input.get("gameplay_actions_enabled"))
			_parked = true
		_input.set("look_enabled", false)
		_input.set("move_enabled", false)
		_input.call("set_gameplay_actions_enabled", false)
		_input.call("release_mouse")
	_refresh_clock = 0.0
	_refresh_telemetry()
	var resume := _panel.get_node_or_null("Margin/Bento/VBox/Resume") as Button
	if resume != null:
		resume.grab_focus()
	_play_pause_sound("ui_open", "ui_panel_open")
	_animate_panel(true)


func close() -> void:
	_set_closed(false)


func _close_silently() -> void:
	_set_closed(true)


func _set_closed(silent: bool) -> void:
	_panel.visible = false
	_scrim.visible = false
	if _input != null:
		_parked = false
		_input.set("look_enabled", _restore_look_enabled)
		_input.set("move_enabled", _restore_move_enabled)
		_input.call("set_gameplay_actions_enabled", _restore_gameplay_actions_enabled)
		if _restore_look_enabled:
			_input.call("capture_mouse")
		else:
			_input.call("release_mouse")
	if not silent:
		_play_pause_sound("ui_close", "ui_panel_close")


func toggle() -> void:
	if _panel.visible:
		close()
	else:
		open()


func is_open() -> bool:
	return _panel.visible


func _on_settings_pressed() -> void:
	_panel.visible = false
	_scrim.visible = false
	settings_requested.emit()


func _on_formulary_pressed() -> void:
	_play_pause_sound("ui_click", "ui_button_click")
	formulary_requested.emit()


func _show_confirmation(title: String, description: String, status: String,
		confirm_label: String, confirm_tone: String, callback: Callable) -> void:
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self, title, description, status,
			"gold", confirm_label, confirm_tone, callback)


func _on_restart_pressed() -> void:
	_show_confirmation("RESTART CURRENT SHIFT?",
		"Current shift progress will reset to Patient #01.",
		"WARNING · ACTIVE SHIFT PROGRESS WILL BE RESET", "CONFIRM RESTART", "gold",
		Callable(self, "_confirm_restart"))


func _on_return_pressed() -> void:
	_show_confirmation("RETURN TO MAIN MENU?",
		"Leave active pharmacy shift and return to the hub?",
		"UNSAVED · ACTIVE SHIFT PROGRESS MAY BE LOST", "RETURN TO MENU", "gold",
		Callable(self, "_confirm_return_to_menu"))


func _on_quit_pressed() -> void:
	_show_confirmation("QUIT TO DESKTOP?",
		"Leave PPS — The Practice and close to desktop?",
		"UNSAVED · ACTIVE SHIFT PROGRESS WILL BE LOST", "CONFIRM EXIT", "coral",
		Callable(self, "_confirm_quit"))


func _confirm_restart() -> void:
	get_tree().reload_current_scene()


func _confirm_return_to_menu() -> void:
	_close_silently()
	var result := get_tree().change_scene_to_file(MAIN_MENU)
	if result != OK and is_inside_tree():
		open()
		push_error("PauseMenu: could not return to the duty desk (%s)." % error_string(result))


func _confirm_quit() -> void:
	get_tree().quit()
