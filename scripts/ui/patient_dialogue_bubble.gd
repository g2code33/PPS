class_name PatientDialogueBubble
extends Control
## A glassmorphic patient card projected from a 3D actor into the game viewport.

signal question_requested(question_id: String)
signal speech_finished()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const QUESTION_LABELS := {
	"allergies": "[1] Allergies?",
	"meds": "[2] Other Meds?",
	"symptoms": "[3] Symptoms?",
}

@export_range(10.0, 100.0, 1.0) var characters_per_second := 45.0
@export var safe_margin := 16.0
@export var preferred_card_size := Vector2(368.0, 214.0)

var _panel: PanelContainer
var _panel_style: StyleBoxFlat
var _speech_style: StyleBoxFlat
var _badge_style: StyleBoxFlat
var _patient_label: Label
var _complaint_label: Label
var _speech_label: Label
var _text_scale := 1.0
var _high_contrast_alerts := false
var _reduced_motion := false
var _question_buttons: Dictionary = {}
var _patient_actor: Node3D
var _speech_text := ""
var _visible_characters := 0.0
var _speech_finished_emitted := true
var _active := false
var _projected_visible := false
var _questions_enabled := true
var _asked_questions: Dictionary = {}
var _fade_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	_build_card()
	add_to_group("pps_accessibility_settings")
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_settings"):
		apply_accessibility_settings(save_manager.call("get_settings") as Dictionary)
	visible = false
	modulate.a = 0.0
	get_viewport().size_changed.connect(_layout_card)
	_layout_card()


func _process(delta: float) -> void:
	if not _active or get_tree().paused:
		return
	if not is_instance_valid(_patient_actor):
		hide_dialogue()
		return
	if _patient_actor.has_method("is_exiting") \
			and bool(_patient_actor.call("is_exiting")):
		hide_dialogue()
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		hide_dialogue()
		return
	var world_position := _patient_anchor_position()
	if camera.is_position_behind(world_position):
		_set_projected_visibility(false)
		return
	_set_projected_visibility(true)
	_position_card(camera.unproject_position(world_position))
	_advance_typewriter(delta)


func show_patient(patient_actor: Node3D, case_data: Dictionary) -> void:
	_patient_actor = patient_actor
	_active = is_instance_valid(patient_actor)
	_questions_enabled = true
	_asked_questions.clear()
	var patient: Dictionary = case_data.get("patient", {}) as Dictionary
	var patient_name := str(patient.get("display_name", patient.get("name", "Patient")))
	var age := maxi(0, int(patient.get("age", 0)))
	var sex := str(patient.get("sex", "")).to_lower()
	var age_marker := "M" if sex == "male" or sex == "m" else "F" \
		if sex == "female" or sex == "f" else "U"
	_patient_label.text = "%s • %d%s" % [patient_name.to_upper(), age, age_marker]
	_complaint_label.text = str(case_data.get("chief_complaint", "PRESCRIPTION DROP-OFF")).to_upper()
	for question_id in _question_buttons:
		var button := _question_buttons[question_id] as Button
		button.disabled = false
		button.text = str(QUESTION_LABELS[question_id])
	set_speech(str(case_data.get("opening_line", "Hello, I'm here to collect my prescription.")))
	_set_projected_visibility(true)


func set_speech(text_value: String, typewrite: bool = true) -> void:
	_speech_text = text_value.strip_edges()
	_speech_label.text = _speech_text
	_visible_characters = 0.0
	_speech_finished_emitted = false
	if typewrite:
		_speech_label.visible_characters = 0
	else:
		complete_typewriter()


func complete_typewriter() -> void:
	_visible_characters = float(_speech_text.length())
	_speech_label.visible_characters = _speech_text.length()
	_emit_speech_finished()


func mark_question_asked(question_id: String) -> void:
	if not QUESTION_LABELS.has(question_id):
		return
	_asked_questions[question_id] = true
	var button := _question_buttons.get(question_id) as Button
	if button != null:
		button.text = str(QUESTION_LABELS[question_id]) + "  ✓"


func set_questions_enabled(enabled: bool) -> void:
	_questions_enabled = enabled
	for button_value in _question_buttons.values():
		var button := button_value as Button
		if button != null:
			button.disabled = not enabled


func hide_dialogue() -> void:
	_active = false
	if not _projected_visible and modulate.a <= 0.01:
		visible = false
		return
	_set_projected_visibility(false)


func request_question(question_id: String) -> void:
	if not _active or not _projected_visible or not _questions_enabled \
			or not QUESTION_LABELS.has(question_id):
		return
	question_requested.emit(question_id)


func get_speech_text() -> String:
	return _speech_text


func get_patient_header() -> String:
	return _patient_label.text if is_instance_valid(_patient_label) else ""


func is_typewriter_complete() -> bool:
	return _speech_finished_emitted


func is_showing() -> bool:
	return _active and _projected_visible and visible


func _build_card() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PatientDialogueCard"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_style = ThemeFactory.create_glass_panel(10, true)
	_panel.add_theme_stylebox_override("panel", _panel_style)
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.name = "CardMargin"
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 11)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.name = "CardContent"
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.name = "PatientHeader"
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	_patient_label = _make_label("PatientNameAge", "PATIENT • 0U", 12,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	_patient_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_patient_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(_patient_label)
	var complaint_badge := PanelContainer.new()
	complaint_badge.name = "ChiefComplaintBadge"
	_badge_style = ThemeFactory.create_glass_panel(5, false)
	_badge_style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.16)
	_badge_style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.56)
	complaint_badge.add_theme_stylebox_override("panel", _badge_style)
	_complaint_label = _make_label("ChiefComplaint", "PRESCRIPTION DROP-OFF", 8,
		ThemeFactory.COL_EMERALD, true)
	_complaint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complaint_badge.add_child(_complaint_label)
	header.add_child(complaint_badge)

	var speech_panel := PanelContainer.new()
	speech_panel.name = "SpeechPanel"
	speech_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_speech_style = ThemeFactory.create_glass_panel(7, false)
	_speech_style.bg_color = Color(ThemeFactory.COL_INK.r,
		ThemeFactory.COL_INK.g, ThemeFactory.COL_INK.b, 0.58)
	_speech_style.border_color = ThemeFactory.COL_BORDER_SUBTLE
	speech_panel.add_theme_stylebox_override("panel", _speech_style)
	speech_panel.gui_input.connect(_on_speech_gui_input)
	column.add_child(speech_panel)
	var speech_margin := MarginContainer.new()
	speech_margin.add_theme_constant_override("margin_left", 10)
	speech_margin.add_theme_constant_override("margin_right", 10)
	speech_margin.add_theme_constant_override("margin_top", 7)
	speech_margin.add_theme_constant_override("margin_bottom", 7)
	speech_panel.add_child(speech_margin)
	_speech_label = _make_label("PatientSpeech", "", 12, ThemeFactory.COL_TEXT_PRIMARY)
	_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_label.custom_minimum_size.y = 54.0
	_speech_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_speech_label.gui_input.connect(_on_speech_gui_input)
	speech_margin.add_child(_speech_label)

	var questions := HBoxContainer.new()
	questions.name = "ClinicalQuestionChips"
	questions.add_theme_constant_override("separation", 6)
	column.add_child(questions)
	for question_id in ["allergies", "meds", "symptoms"]:
		var button := _make_question_button(question_id)
		_question_buttons[question_id] = button
		questions.add_child(button)


func _make_question_button(question_id: String) -> Button:
	var button := Button.new()
	button.name = "Question_" + question_id.to_pascal_case()
	button.text = str(QUESTION_LABELS[question_id])
	button.custom_minimum_size = Vector2(0.0, 34.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_stylebox_override("normal", ThemeFactory.create_nav_button_style(false))
	button.add_theme_stylebox_override("hover", ThemeFactory.create_nav_button_style(true))
	button.add_theme_stylebox_override("pressed", ThemeFactory.create_nav_button_style(true))
	button.add_theme_stylebox_override("focus", ThemeFactory.create_nav_button_style(true))
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)
	button.pressed.connect(request_question.bind(question_id))
	return button


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_constant_override("outline_size", 1)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.30))
	return label


func apply_accessibility_settings(settings: Dictionary) -> void:
	characters_per_second = clampf(float(settings.get("typewriter_speed", 45.0)), 10.0, 100.0)
	_text_scale = clampf(float(settings.get("text_scale", 1.0)), 0.80, 1.50)
	_high_contrast_alerts = bool(settings.get("high_contrast_alerts", false))
	_reduced_motion = bool(settings.get("reduced_motion", UiSettings.reduced_motion()))
	if not is_instance_valid(_speech_label):
		return
	_patient_label.add_theme_font_size_override("font_size", maxi(8, roundi(12.0 * _text_scale)))
	_complaint_label.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * _text_scale)))
	_speech_label.add_theme_font_size_override("font_size", maxi(9, roundi(12.0 * _text_scale)))
	_speech_label.custom_minimum_size.y = 54.0 * _text_scale
	for button_value in _question_buttons.values():
		var button := button_value as Button
		if button != null:
			button.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * _text_scale)))
	_apply_contrast_style()
	_layout_card()


func _apply_contrast_style() -> void:
	if not is_instance_valid(_panel_style):
		return
	if _high_contrast_alerts:
		_panel_style.bg_color = Color(0.012, 0.026, 0.021, 1.0)
		_panel_style.border_color = Color(1.0, 0.94, 0.66, 1.0)
		_panel_style.set_border_width_all(2)
		_speech_style.bg_color = Color(0.004, 0.008, 0.006, 1.0)
		_speech_style.border_color = Color(1.0, 0.94, 0.66, 1.0)
		_speech_style.set_border_width_all(2)
		_badge_style.bg_color = Color(0.02, 0.09, 0.055, 1.0)
		_badge_style.border_color = Color(0.45, 1.0, 0.68, 1.0)
		_badge_style.set_border_width_all(2)
		_patient_label.add_theme_color_override("font_color", Color.WHITE)
		_complaint_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78, 1.0))
		_speech_label.add_theme_color_override("font_color", Color.WHITE)
		for button_value in _question_buttons.values():
			var button := button_value as Button
			if button != null:
				button.add_theme_color_override("font_color", Color.WHITE)
				button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78, 1.0))
	else:
		_panel_style.bg_color = ThemeFactory.COL_BG_GLASS
		_panel_style.border_color = ThemeFactory.COL_EMERALD
		_panel_style.set_border_width_all(1)
		_speech_style.bg_color = Color(ThemeFactory.COL_INK.r,
			ThemeFactory.COL_INK.g, ThemeFactory.COL_INK.b, 0.58)
		_speech_style.border_color = ThemeFactory.COL_BORDER_SUBTLE
		_speech_style.set_border_width_all(1)
		_badge_style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
			ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.16)
		_badge_style.border_color = Color(ThemeFactory.COL_EMERALD.r,
			ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.56)
		_badge_style.set_border_width_all(1)
		_patient_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		_complaint_label.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		_speech_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		for button_value in _question_buttons.values():
			var button := button_value as Button
			if button != null:
				button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
				button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)


func _layout_card() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var protected := _prescription_screen_rect()
	var width := minf(preferred_card_size.x, viewport_size.x - safe_margin * 2.0)
	if protected.has_area():
		var left_space := protected.position.x - safe_margin * 2.0
		var right_space := viewport_size.x - safe_margin * 2.0 - protected.end.x
		var unobstructed_width := maxf(left_space, right_space)
		width = minf(width, maxf(196.0, unobstructed_width))
	var requested_height := preferred_card_size.y + maxf(0.0, _text_scale - 1.0) * 32.0
	var height := minf(requested_height, viewport_size.y - safe_margin * 2.0)
	_panel.size = Vector2(maxf(196.0, width), maxf(154.0, height))
	_panel.custom_minimum_size = _panel.size
	_panel.pivot_offset = _panel.size * 0.5
	if _active:
		var camera := get_viewport().get_camera_3d()
		if camera != null and is_instance_valid(_patient_actor) \
				and not camera.is_position_behind(_patient_anchor_position()):
			_position_card(camera.unproject_position(_patient_anchor_position()))


func _position_card(anchor_position: Vector2) -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var card_size := _panel.size
	var max_x := maxf(safe_margin, viewport_size.x - card_size.x - safe_margin)
	var max_y := maxf(safe_margin, viewport_size.y - card_size.y - safe_margin)
	var protected := _prescription_screen_rect()
	var candidates: Array[Vector2] = [
		anchor_position + Vector2(-card_size.x - 20.0, -card_size.y * 0.72),
		anchor_position + Vector2(20.0, -card_size.y * 0.72),
		anchor_position + Vector2(-card_size.x * 0.5, -card_size.y - 22.0),
		anchor_position + Vector2(-card_size.x * 0.5, 22.0),
	]
	if protected.has_area():
		candidates.append(Vector2(protected.position.x - card_size.x - safe_margin,
			anchor_position.y - card_size.y * 0.5))
		candidates.append(Vector2(protected.end.x + safe_margin,
			anchor_position.y - card_size.y * 0.5))
		candidates.append(Vector2(anchor_position.x - card_size.x * 0.5,
			protected.position.y - card_size.y - safe_margin))
		candidates.append(Vector2(anchor_position.x - card_size.x * 0.5,
			protected.end.y + safe_margin))
	var best_position := Vector2(safe_margin, safe_margin)
	var best_score := INF
	for candidate in candidates:
		var clamped := Vector2(clampf(candidate.x, safe_margin, max_x),
			clampf(candidate.y, safe_margin, max_y))
		var overlap_area := 0.0
		if protected.has_area():
			var intersection := Rect2(clamped, card_size).intersection(protected)
			if intersection.has_area():
				overlap_area = intersection.size.x * intersection.size.y
		var preferred_offset := clamped.distance_to(anchor_position + Vector2(-card_size.x * 0.5, -card_size.y * 0.6))
		var score := overlap_area * 10000.0 + preferred_offset
		if score < best_score:
			best_score = score
			best_position = clamped
	_panel.position = best_position


func _prescription_screen_rect() -> Rect2:
	var hud := get_parent()
	if hud == null:
		return Rect2()
	var card := hud.find_child("PrescriptionCard", true, false) as Control
	if card == null or not card.is_visible_in_tree():
		return Rect2()
	return card.get_global_rect()


func _patient_anchor_position() -> Vector3:
	if _patient_actor.has_method("get_dialogue_anchor_world_pos"):
		return _patient_actor.call("get_dialogue_anchor_world_pos") as Vector3
	return _patient_actor.global_position + Vector3(0.0, 1.85, 0.0)


func _set_projected_visibility(should_show: bool) -> void:
	if should_show == _projected_visible:
		return
	_projected_visible = should_show
	if _reduced_motion or UiSettings.reduced_motion():
		if _fade_tween != null and _fade_tween.is_running():
			_fade_tween.kill()
		visible = should_show
		modulate.a = 1.0 if should_show else 0.0
		_panel.scale = Vector2.ONE
		return
	if should_show:
		if visible and modulate.a >= 0.99:
			return
		if _fade_tween != null and _fade_tween.is_running():
			_fade_tween.kill()
		visible = true
		modulate.a = 0.0
		_panel.scale = Vector2(0.96, 0.96)
		_fade_tween = create_tween()
		_fade_tween.set_parallel(true)
		_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.18)
		_fade_tween.tween_property(_panel, "scale", Vector2.ONE, 0.18)
		return
	if not visible:
		return
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_fade_tween.tween_callback(_finish_hide)


func _finish_hide() -> void:
	if not _active:
		visible = false


func _play_dialogue_blip() -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", "dialogue_blip", 0.07)


func _advance_typewriter(delta: float) -> void:
	if _speech_finished_emitted or _speech_text.is_empty():
		return
	var previously_shown := floori(_visible_characters)
	_visible_characters = minf(float(_speech_text.length()),
		_visible_characters + characters_per_second * delta)
	var shown := floori(_visible_characters)
	if floori(float(shown) / 3.0) > floori(float(previously_shown) / 3.0):
		_play_dialogue_blip()
	_speech_label.visible_characters = shown
	if shown >= _speech_text.length():
		_speech_label.visible_characters = _speech_text.length()
		_emit_speech_finished()


func _emit_speech_finished() -> void:
	if _speech_finished_emitted:
		return
	_speech_finished_emitted = true
	speech_finished.emit()


func _on_speech_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			complete_typewriter()
			accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _active or not _projected_visible or not visible \
			or get_tree().paused or not event is InputEventKey \
			or _formulary_is_open():
		return
	if not get_tree().get_nodes_in_group("bottle_label_inspector_open").is_empty():
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if key == KEY_SPACE and not _speech_finished_emitted:
		complete_typewriter()
		get_viewport().set_input_as_handled()
	elif key == KEY_1:
		request_question("allergies")
		get_viewport().set_input_as_handled()
	elif key == KEY_2:
		request_question("meds")
		get_viewport().set_input_as_handled()
	elif key == KEY_3:
		request_question("symptoms")
		get_viewport().set_input_as_handled()


func _formulary_is_open() -> bool:
	var hud := get_parent()
	return hud != null and hud.has_method("is_formulary_open") \
		and bool(hud.call("is_formulary_open"))
