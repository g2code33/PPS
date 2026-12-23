extends PanelContainer
class_name ProfilePopover
## Reusable identity editor and live career snapshot anchored below a menu profile card.

signal competencies_requested
signal identity_preview_changed(display_name: String, character_id: String)
signal identity_saved(display_name: String, character_id: String, save_error: int)
signal close_requested

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")

var _profile_store: Node
var _career_progression: RefCounted
var _selected_character_id := ""
var _name_edit: LineEdit
var _save_button: Button
var _save_status: Label
var _avatar_row: HBoxContainer
var _rank_label: Label
var _xp_label: Label
var _xp_bar: ProgressBar
var _safety_pill: PanelContainer
var _accuracy_pill: PanelContainer
var _safety_label: Label
var _accuracy_label: Label
var _identity_save_timer: Timer
var _updating_name_edit := false
var _open_position := Vector2.ZERO
var _animation_tween: Tween


func configure(profile_store: Node, career_progression: RefCounted) -> void:
	_profile_store = profile_store
	_career_progression = career_progression


func _ready() -> void:
	custom_minimum_size = Vector2(340.0, 480.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_theme_stylebox_override("panel", _panel_style())
	if _profile_store == null:
		_profile_store = get_node_or_null("/root/SaveManager")
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	_build_content()
	_identity_save_timer = Timer.new()
	_identity_save_timer.name = "IdentitySaveDebounce"
	_identity_save_timer.one_shot = true
	_identity_save_timer.wait_time = 0.45
	_identity_save_timer.timeout.connect(_commit_identity)
	add_child(_identity_save_timer)
	refresh_profile()


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.name = "PopoverMargin"
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 13)
	margin.add_theme_constant_override("margin_bottom", 13)
	add_child(margin)

	var content := VBoxContainer.new()
	content.name = "PopoverContent"
	content.add_theme_constant_override("separation", 7)
	margin.add_child(content)

	var heading := HBoxContainer.new()
	heading.name = "PopoverHeading"
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	var title := _make_label("PopoverTitle", "PHARMACIST PROFILE", 11, ThemeFactory.COL_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var esc_hint := _make_label("EscapeHint", "ESC TO CLOSE", 8, ThemeFactory.COL_TEXT_MUTED)
	esc_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(esc_hint)

	content.add_child(_make_section_title("IDENTITY"))
	var identity_row := HBoxContainer.new()
	identity_row.name = "IdentityEditorRow"
	identity_row.add_theme_constant_override("separation", 6)
	content.add_child(identity_row)
	var prefix := PanelContainer.new()
	prefix.name = "DoctorPrefix"
	prefix.custom_minimum_size = Vector2(38, 34)
	prefix.add_theme_stylebox_override("panel", _prefix_style())
	identity_row.add_child(prefix)
	var prefix_label := _make_label("PrefixLabel", "Dr.", 11, ThemeFactory.COL_EMERALD)
	prefix_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prefix_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prefix.add_child(prefix_label)

	_name_edit = LineEdit.new()
	_name_edit.name = "PharmacistNameEdit"
	_name_edit.placeholder_text = "Enter your name..."
	_name_edit.max_length = ProfileIdentity.MAX_PHARMACIST_NAME_LENGTH
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size.y = 34
	_name_edit.clear_button_enabled = true
	_name_edit.add_theme_font_size_override("font_size", 11)
	_name_edit.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_name_edit.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_TEXT_MUTED)
	_name_edit.add_theme_stylebox_override("normal", _input_style(false))
	_name_edit.add_theme_stylebox_override("focus", _input_style(true))
	_name_edit.text_changed.connect(_on_name_text_changed)
	_name_edit.text_submitted.connect(_on_name_submitted)
	identity_row.add_child(_name_edit)

	_save_button = Button.new()
	_save_button.name = "SaveIdentity"
	_save_button.text = "✓ SAVE"
	_save_button.custom_minimum_size = Vector2(68, 44)
	_save_button.focus_mode = Control.FOCUS_ALL
	_save_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_save_button.add_theme_font_size_override("font_size", 9)
	_save_button.add_theme_stylebox_override("normal", _button_style(true, false))
	_save_button.add_theme_stylebox_override("hover", _button_style(true, true))
	_save_button.add_theme_stylebox_override("focus", _button_style(true, true))
	_save_button.add_theme_stylebox_override("pressed", _button_style(true, true))
	_save_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_save_button.pressed.connect(_commit_identity)
	identity_row.add_child(_save_button)

	_save_status = _make_label("SaveStatus", "", 8, ThemeFactory.COL_EMERALD)
	_save_status.custom_minimum_size.y = 10
	content.add_child(_save_status)
	content.add_child(_divider())

	content.add_child(_make_section_title("SELECT PHARMACIST AVATAR"))
	_avatar_row = HBoxContainer.new()
	_avatar_row.name = "AvatarChoices"
	_avatar_row.add_theme_constant_override("separation", 9)
	content.add_child(_avatar_row)
	_build_avatar_choices()
	content.add_child(_divider())

	content.add_child(_make_section_title("CAREER PROGRESSION SNAPSHOT"))
	var career := PanelContainer.new()
	career.name = "CareerSnapshot"
	career.add_theme_stylebox_override("panel", _snapshot_style())
	content.add_child(career)
	var career_content := VBoxContainer.new()
	career_content.name = "CareerSnapshotContent"
	career_content.add_theme_constant_override("separation", 5)
	career.add_child(career_content)

	_rank_label = _make_label("CurrentRank", "PHARMACY STUDENT", 11, ThemeFactory.COL_TEXT_PRIMARY)
	career_content.add_child(_rank_label)
	_xp_label = _make_label("ClinicalXPProgress", "0 / 1,000 CLINICAL XP", 9, ThemeFactory.COL_GOLD)
	career_content.add_child(_xp_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.name = "ClinicalXPBar"
	_xp_bar.custom_minimum_size.y = 6
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 1000.0
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.add_theme_stylebox_override("background", _progress_style(false))
	_xp_bar.add_theme_stylebox_override("fill", _progress_style(true))
	career_content.add_child(_xp_bar)

	var metrics := HBoxContainer.new()
	metrics.name = "CareerMetrics"
	metrics.add_theme_constant_override("separation", 6)
	career_content.add_child(metrics)
	_safety_pill = _make_metric("SafetyMetric", "SAFETY: —")
	_accuracy_pill = _make_metric("AccuracyMetric", "ACCURACY: —")
	_safety_label = _safety_pill.get_node("MetricLabel") as Label
	_accuracy_label = _accuracy_pill.get_node("MetricLabel") as Label
	metrics.add_child(_safety_pill)
	metrics.add_child(_accuracy_pill)

	var view_button := Button.new()
	view_button.name = "ViewCompetencies"
	view_button.text = "VIEW COMPETENCIES  >"
	view_button.custom_minimum_size.y = 44
	view_button.focus_mode = Control.FOCUS_ALL
	view_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view_button.add_theme_font_size_override("font_size", 10)
	view_button.add_theme_stylebox_override("normal", _button_style(false, false))
	view_button.add_theme_stylebox_override("hover", _button_style(false, true))
	view_button.add_theme_stylebox_override("focus", _button_style(false, true))
	view_button.add_theme_stylebox_override("pressed", _button_style(false, true))
	view_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	view_button.pressed.connect(_on_competencies_pressed)
	content.add_child(view_button)


func _build_avatar_choices() -> void:
	for child in _avatar_row.get_children():
		child.queue_free()
	for character in PharmacistCharacterCatalog.characters():
		var character_id := str(character.get("character_id", ""))
		var portrait := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
		if portrait == null:
			continue
		var choice := VBoxContainer.new()
		choice.name = "AvatarChoice_" + character_id
		choice.add_theme_constant_override("separation", 3)
		_avatar_row.add_child(choice)

		var button := Button.new()
		button.name = "AvatarButton_" + character_id
		button.custom_minimum_size = Vector2(64, 64)
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = str(character.get("display_name", character_id))
		button.add_theme_stylebox_override("normal", _avatar_style(
			character_id == _selected_character_id, false))
		button.add_theme_stylebox_override("hover", _avatar_style(
			character_id == _selected_character_id, true))
		button.add_theme_stylebox_override("focus", _avatar_style(true, true))
		button.add_theme_stylebox_override("pressed", _avatar_style(true, true))
		button.pressed.connect(_on_avatar_selected.bind(character_id))
		choice.add_child(button)

		var texture_rect := TextureRect.new()
		texture_rect.name = "Portrait"
		texture_rect.texture = portrait
		texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_rect.offset_left = 3.0
		texture_rect.offset_top = 3.0
		texture_rect.offset_right = -3.0
		texture_rect.offset_bottom = -3.0
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		texture_rect.clip_contents = true
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(texture_rect)

		var selected := PanelContainer.new()
		selected.name = "ActiveAvatarCheck"
		selected.anchor_left = 1.0
		selected.anchor_top = 1.0
		selected.anchor_right = 1.0
		selected.anchor_bottom = 1.0
		selected.offset_left = -22.0
		selected.offset_top = -22.0
		selected.offset_right = -2.0
		selected.offset_bottom = -2.0
		selected.mouse_filter = Control.MOUSE_FILTER_IGNORE
		selected.add_theme_stylebox_override("panel", _check_style())
		selected.visible = character_id == _selected_character_id
		button.add_child(selected)
		var check := _make_label("Checkmark", "✓", 10, ThemeFactory.COL_TEXT_PRIMARY)
		check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		selected.add_child(check)

		var character_name := _make_label("AvatarLabel",
			str(character.get("display_name", "PHARMACIST")), 7, ThemeFactory.COL_TEXT_MUTED)
		character_name.custom_minimum_size.x = 72.0
		character_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		character_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choice.add_child(character_name)


func refresh_profile() -> void:
	var profile: Dictionary = _profile_store.call("get_profile") if _profile_store != null \
		and _profile_store.has_method("get_profile") else {}
	var saved_name := ProfileIdentity.normalize_pharmacist_name(
		str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	_selected_character_id = PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	if is_instance_valid(_name_edit) and not _name_edit.has_focus():
		_updating_name_edit = true
		_name_edit.text = saved_name
		_updating_name_edit = false
	if is_instance_valid(_career_progression):
		_refresh_career_snapshot()
	_update_avatar_selection()
	identity_preview_changed.emit(ProfileIdentity.display_pharmacist_name(
		saved_name), _selected_character_id)


func set_open_position(target: Vector2) -> void:
	_open_position = target
	if not visible or _animation_tween == null or not _animation_tween.is_running():
		position = target


func open_popover() -> void:
	_kill_animation()
	refresh_profile()
	_open_position = position
	visible = true
	modulate.a = 0.0
	position = _open_position + Vector2(0.0, 8.0)
	_animation_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_animation_tween.set_parallel(true)
	_animation_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_animation_tween.tween_property(self, "position", _open_position, 0.15)
	_name_edit.call_deferred("grab_focus")
	_name_edit.call_deferred("select_all")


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


func toggle_popover() -> void:
	if visible and modulate.a > 0.0:
		close_popover()
	else:
		open_popover()


func is_open() -> bool:
	return visible and (modulate.a > 0.0 or (_animation_tween != null and _animation_tween.is_running()))


func _on_name_text_changed(value: String) -> void:
	if _updating_name_edit:
		return
	var preview := ProfileIdentity.display_pharmacist_name(value)
	identity_preview_changed.emit(preview, _selected_character_id)
	_save_status.text = "SAVING…"
	_save_status.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	if is_instance_valid(_identity_save_timer):
		_identity_save_timer.start()


func _on_name_submitted(_value: String) -> void:
	_commit_identity()


func _commit_identity() -> void:
	if is_instance_valid(_identity_save_timer):
		_identity_save_timer.stop()
	if _profile_store == null or not _profile_store.has_method("update_profile_identity"):
		_save_status.text = "PROFILE SAVE UNAVAILABLE"
		_save_status.add_theme_color_override("font_color", Color("#e68470"))
		return
	var save_error := int(_profile_store.call("update_profile_identity",
		_name_edit.text, _selected_character_id))
	var profile: Dictionary = _profile_store.call("get_profile")
	var display_name := ProfileIdentity.display_pharmacist_name(
		str(profile.get("pharmacist_name", _name_edit.text)))
	_updating_name_edit = true
	_name_edit.text = ProfileIdentity.normalize_pharmacist_name(
		str(profile.get("pharmacist_name", _name_edit.text)))
	_updating_name_edit = false
	_save_status.text = "SAVED LOCALLY" if save_error == OK else "SAVE FAILED — TRY AGAIN"
	_save_status.add_theme_color_override("font_color",
		ThemeFactory.COL_EMERALD if save_error == OK else Color("#e68470"))
	identity_preview_changed.emit(display_name, _selected_character_id)
	identity_saved.emit(display_name, _selected_character_id, save_error)
	_play_ui_sound("ui_click" if save_error == OK else "clinical_error")


func _on_avatar_selected(character_id: String) -> void:
	_selected_character_id = PharmacistCharacterCatalog.resolve_character_id(character_id)
	_update_avatar_selection()
	var name_value := _name_edit.text if is_instance_valid(_name_edit) else ProfileIdentity.DEFAULT_PHARMACIST_NAME
	var save_error := int(_profile_store.call("update_profile_identity", name_value,
		_selected_character_id)) if _profile_store != null \
		and _profile_store.has_method("update_profile_identity") else ERR_UNAVAILABLE
	var profile: Dictionary = _profile_store.call("get_profile") if _profile_store != null \
		and _profile_store.has_method("get_profile") else {}
	var display_name := ProfileIdentity.display_pharmacist_name(
		str(profile.get("pharmacist_name", name_value)))
	identity_preview_changed.emit(display_name, _selected_character_id)
	identity_saved.emit(display_name, _selected_character_id, save_error)
	_save_status.text = "AVATAR SAVED" if save_error == OK else "SAVE FAILED — TRY AGAIN"
	_save_status.add_theme_color_override("font_color",
		ThemeFactory.COL_EMERALD if save_error == OK else Color("#e68470"))
	_play_ui_sound("ui_click" if save_error == OK else "clinical_error")


func _update_avatar_selection() -> void:
	if not is_instance_valid(_avatar_row):
		return
	for character in PharmacistCharacterCatalog.characters():
		var character_id := str(character.get("character_id", ""))
		var button := _avatar_row.get_node_or_null("AvatarChoice_" + character_id \
			+ "/AvatarButton_" + character_id) as Button
		if button == null:
			continue
		var active := character_id == _selected_character_id
		button.add_theme_stylebox_override("normal", _avatar_style(active, false))
		button.add_theme_stylebox_override("hover", _avatar_style(active, true))
		var check := button.get_node_or_null("ActiveAvatarCheck") as Control
		if check != null:
			check.visible = active


func _refresh_career_snapshot() -> void:
	var snapshot: Dictionary = _career_progression.call("snapshot")
	var rank := _rank_for_id(str(snapshot.get("rank_id", "pharmacy_student")))
	var xp := maxi(0, int(snapshot.get("clinical_xp", 0)))
	var attempts := maxi(0, int(snapshot.get("safety_attempts", 0)))
	var accuracy_attempts := maxi(0, int(snapshot.get("accuracy_attempts", 0)))
	var next_rank: Dictionary = _career_progression.call("next_rank_definition")
	var threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	_rank_label.text = str(rank.get("label", "Pharmacy Student")).to_upper()
	_xp_label.text = "%s CLINICAL XP • MAX RANK" % _format_integer(xp) \
		if next_rank.is_empty() else "%s / %s CLINICAL XP" % [_format_integer(xp), _format_integer(threshold)]
	_xp_bar.max_value = maxf(1.0, float(threshold))
	_xp_bar.value = clampf(float(xp), 0.0, _xp_bar.max_value)
	_safety_label.text = "SAFETY: %s" % (
		"—" if attempts == 0 else "%d%%" % roundi(float(snapshot.get("safety_rating", 0.0))))
	var accuracy := "—"
	if accuracy_attempts > 0:
		accuracy = "%d%%" % roundi(float(snapshot.get("accuracy_total", 0.0))
			/ float(accuracy_attempts))
	_accuracy_label.text = "ACCURACY: %s" % accuracy


func _rank_for_id(rank_id: String) -> Dictionary:
	for rank in _career_progression.call("rank_definitions"):
		if str(rank.get("rank_id", "")) == rank_id:
			return rank
	return {"label": "Pharmacy Student"}


func _make_section_title(text_value: String) -> Label:
	return _make_label("Section_" + text_value.to_pascal_case(), text_value, 8,
		ThemeFactory.COL_EMERALD)


func _make_metric(node_name: String, text_value: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = node_name
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill.add_theme_stylebox_override("panel", _metric_style())
	var label := _make_label("MetricLabel", text_value, 7, ThemeFactory.COL_TEXT_PRIMARY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(label)
	return pill


func _make_label(node_name: String, text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _divider() -> ColorRect:
	var line := ColorRect.new()
	line.name = "SectionDivider"
	line.custom_minimum_size.y = 1.0
	line.color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.22)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.008, 0.026, 0.022, 0.98)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_size = 0
	return style


func _prefix_style() -> StyleBoxFlat:
	var style := _metric_style()
	style.bg_color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.16)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.72)
	return style


func _snapshot_style() -> StyleBoxFlat:
	var style := _panel_style()
	style.bg_color = Color(0.025, 0.060, 0.048, 0.90)
	style.border_color = Color(1.0, 1.0, 1.0, 0.12)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _metric_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.050, 0.042, 0.96)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.30)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _input_style(focused: bool) -> StyleBoxFlat:
	var style := _metric_style()
	style.bg_color = Color(0.012, 0.035, 0.029, 0.96)
	style.border_color = ThemeFactory.COL_GOLD if focused else Color(1.0, 1.0, 1.0, 0.20)
	style.set_corner_radius_all(5)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _button_style(primary: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.30 if primary else 0.12)
	style.border_color = ThemeFactory.COL_GOLD if hovered else ThemeFactory.COL_EMERALD
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _avatar_style(active: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.035, 0.029, 1.0)
	style.border_color = ThemeFactory.COL_GOLD if active or hovered else Color(1.0, 1.0, 1.0, 0.25)
	style.set_border_width_all(2 if active else 1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _check_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ThemeFactory.COL_EMERALD
	style.set_border_width_all(0)
	style.set_corner_radius_all(10)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _progress_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ThemeFactory.COL_GOLD if filled else Color(0.0, 0.0, 0.0, 0.38)
	style.set_border_width_all(0)
	style.set_corner_radius_all(3)
	return style


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result


func _on_competencies_pressed() -> void:
	close_requested.emit()
	competencies_requested.emit()


func _kill_animation() -> void:
	if _animation_tween != null and _animation_tween.is_running():
		_animation_tween.kill()


func _play_ui_sound(cue_id: String) -> void:
	var audio := get_node_or_null("/root/PharmacyAudio")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", cue_id)
