extends Control
## ENTER PHARMACY: a data-backed mode selector with one live, focused dossier.

const BACK := "res://scenes/ui/main_menu.tscn"
const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"
const GAMEPLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const ENC_CFG := "user://pps_encounter.cfg"
const PROGRESS_JSON := "user://progress.json"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")

const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const PAPER := Color("#F5F7F3")
const MUTED := Color("#A8B5AF")

const MODE_ROWS := [
	{"id": "continue", "node": "Continue", "number": "01", "title": "CONTINUE",
		"subtitle": "RESUME YOUR ACTIVE CAREER"},
	{"id": "new_game", "node": "NewGame", "number": "02", "title": "NEW GAME",
		"subtitle": "START A NEW SIX-TIER CAREER"},
	{"id": "multiplayer", "node": "Multiplayer", "number": "03", "title": "MULTIPLAYER",
		"subtitle": "PRACTISE TOGETHER IN SHARED SHIFTS"},
	{"id": "pps_arena", "node": "PpsArena", "number": "04", "title": "PPS ARENA",
		"subtitle": "ENTER CLINICAL CHALLENGES"},
	{"id": "online", "node": "Online", "number": "05", "title": "ONLINE",
		"subtitle": "CONNECT TO THE PRACTICE COMMUNITY"},
]

const LOCKED_MODE_COPY := {
	"multiplayer": ["TEAM PRACTICE", "CO-OP CASE REVIEW", "SHARED DISPENSING WORKFLOW"],
	"pps_arena": ["CLINICAL CHALLENGES", "TIMED DISPENSING", "CAREER LEADERBOARDS"],
	"online": ["COMMUNITY PRACTICE", "CONNECTED PLAY", "SYNCED CAREER SERVICES"],
}

@onready var _column: VBoxContainer = $Column
@onready var _continue: Button = $Column/Continue
@onready var _new_game: Button = $Column/NewGame
@onready var _dossier: PanelContainer = $ModeDossier
@onready var _dossier_content: VBoxContainer = $ModeDossier/DossierContent
@onready var _dossier_icon: Control = $ModeDossier/DossierContent/DossierHeader/ModeIcon
@onready var _dossier_kicker: Label = $ModeDossier/DossierContent/DossierHeader/DossierCopy/DossierKicker
@onready var _dossier_title: Label = $ModeDossier/DossierContent/DossierHeader/DossierCopy/DossierTitle
@onready var _dossier_description: Label = $ModeDossier/DossierContent/DossierDescription
@onready var _dossier_body: VBoxContainer = $ModeDossier/DossierContent/DossierBody
@onready var _dossier_status: Label = $ModeDossier/DossierContent/DossierStatus
@onready var _dossier_cta: Button = $ModeDossier/DossierContent/DossierCTA
@onready var _career_status: Label = $Column/CareerStatus
@onready var _brand_mark: Control = $BrandMark
@onready var _brand_subtitle: Label = $BrandSubtitle
@onready var _controls_hint: Label = $ControlsHint

var _career: RefCounted
var _active_mode := "new_game"
var _transitioning := false
var _dossier_tween: Tween


func _ready() -> void:
	var backdrop_grade := get_node_or_null("CinematicBackdrop/Grade") as CanvasItem
	if backdrop_grade != null:
		backdrop_grade.hide()
	_career = CareerProgressionScript.new()
	if _career.has_signal("state_changed"):
		_career.connect("state_changed", _on_career_state_changed)
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_build_mode_rows()
	_style_back_button($Column/Back as Button)
	_style_dossier()
	_refresh_career_status()
	_refresh_mode_availability()
	_layout_screen()
	resized.connect(_layout_screen)
	get_viewport().size_changed.connect(_layout_screen)
	var previous_focus := get_viewport().gui_get_focus_owner() as Control
	if previous_focus != null and not is_ancestor_of(previous_focus):
		previous_focus.release_focus()
	var initial_mode := "continue" if not _continue.disabled else "new_game"
	var initial_button := _button_for_mode(initial_mode)
	if initial_button != null:
		initial_button.grab_focus()
		get_tree().process_frame.connect(
			_focus_initial_mode.bind(initial_mode), CONNECT_ONE_SHOT)
	_set_active_mode(initial_mode, false)
	MenuStyle.fade_in(self)


func _focus_initial_mode(mode_id: String) -> void:
	if not is_inside_tree():
		return
	var button := _button_for_mode(mode_id)
	if button != null and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
		button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _build_mode_rows() -> void:
	for row_spec_value in MODE_ROWS:
		var row_spec: Dictionary = row_spec_value
		var button := get_node("Column/" + str(row_spec.node)) as Button
		button.text = str(row_spec.title)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_contents = false
		button.add_theme_font_size_override("font_size", 1)
		var invisible := Color(0.0, 0.0, 0.0, 0.0)
		for state_name in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state_name, invisible)
		button.add_theme_color_override("font_outline_color", invisible)
		button.add_theme_constant_override("outline_size", 0)
		_build_mode_row_content(button, row_spec)
		MenuStyle.style_reference_row(button)
		button.focus_entered.connect(_on_mode_focus_entered.bind(str(row_spec.id)))
		button.mouse_entered.connect(_on_mode_mouse_entered.bind(str(row_spec.id)))
		button.tooltip_text = str(row_spec.title) + " — " + str(row_spec.subtitle)
		button.custom_minimum_size.x = 0.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_mode_row_content(button: Button, row_spec: Dictionary) -> void:
	var content := HBoxContainer.new()
	content.name = "NavigationContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 10.0
	content.offset_right = -10.0
	content.offset_top = 0.0
	content.offset_bottom = 0.0
	content.add_theme_constant_override("separation", 13)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)

	var index := Label.new()
	index.name = "Index"
	index.text = str(row_spec.number)
	index.custom_minimum_size.x = 24.0
	index.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	index.add_theme_font_size_override("font_size", 10)
	index.add_theme_color_override("font_color", EMERALD)
	index.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(index)

	var copy := VBoxContainer.new()
	copy.name = "Copy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)

	var title := Label.new()
	title.name = "Title"
	title.text = str(row_spec.title)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", PAPER)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = str(row_spec.subtitle)
	subtitle.add_theme_font_size_override("font_size", 8)
	subtitle.add_theme_color_override("font_color", MUTED)
	subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(subtitle)

	var chevron := Label.new()
	chevron.name = "Chevron"
	chevron.text = ">"
	chevron.custom_minimum_size.x = 18.0
	chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chevron.add_theme_font_size_override("font_size", 21)
	chevron.add_theme_color_override("font_color", MUTED)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(chevron)


func _style_back_button(button: Button) -> void:
	if button == null:
		return
	var transparent := StyleBoxFlat.new()
	transparent.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	transparent.set_border_width_all(0)
	transparent.set_corner_radius_all(0)
	transparent.content_margin_left = 0.0
	transparent.content_margin_right = 0.0
	transparent.content_margin_top = 2.0
	transparent.content_margin_bottom = 2.0
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, transparent.duplicate(true))
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_font_size_override("font_size", 10)
	button.custom_minimum_size = Vector2(138.0, 40.0)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _style_dossier() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.012, 0.034, 0.028, 0.92)
	panel.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.46)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	panel.content_margin_left = 16.0
	panel.content_margin_right = 16.0
	panel.content_margin_top = 14.0
	panel.content_margin_bottom = 14.0
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	panel.shadow_size = 0
	panel.shadow_offset = Vector2.ZERO
	panel.anti_aliasing = true
	_dossier.add_theme_stylebox_override("panel", panel)
	_dossier.mouse_filter = Control.MOUSE_FILTER_PASS
	_dossier_content.add_theme_constant_override("separation", 7)
	_dossier_body.add_theme_constant_override("separation", 4)

	var button_normal := StyleBoxFlat.new()
	button_normal.bg_color = Color(0.035, 0.17, 0.105, 0.94)
	button_normal.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.65)
	button_normal.set_border_width_all(1)
	button_normal.set_corner_radius_all(8)
	button_normal.content_margin_left = 12.0
	button_normal.content_margin_right = 12.0
	button_normal.content_margin_top = 6.0
	button_normal.content_margin_bottom = 6.0
	button_normal.shadow_size = 0
	button_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	var button_hover := button_normal.duplicate(true) as StyleBoxFlat
	button_hover.bg_color = Color(0.05, 0.25, 0.15, 1.0)
	button_hover.border_color = GOLD
	var button_disabled := button_normal.duplicate(true) as StyleBoxFlat
	button_disabled.bg_color = Color(0.03, 0.06, 0.05, 0.55)
	button_disabled.border_color = Color(MUTED.r, MUTED.g, MUTED.b, 0.28)
	_dossier_cta.add_theme_stylebox_override("normal", button_normal)
	_dossier_cta.add_theme_stylebox_override("hover", button_hover)
	_dossier_cta.add_theme_stylebox_override("focus", button_hover.duplicate(true))
	_dossier_cta.add_theme_stylebox_override("pressed", button_hover.duplicate(true))
	_dossier_cta.add_theme_stylebox_override("disabled", button_disabled)
	_dossier_cta.add_theme_color_override("font_color", PAPER)
	_dossier_cta.add_theme_color_override("font_hover_color", GOLD)
	_dossier_cta.add_theme_color_override("font_focus_color", GOLD)
	_dossier_cta.add_theme_color_override("font_pressed_color", GOLD)
	_dossier_cta.add_theme_color_override("font_disabled_color", MUTED)
	_dossier_cta.focus_mode = Control.FOCUS_ALL
	_dossier_cta.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _refresh_mode_availability() -> void:
	var has_save := _has_saved_practice()
	_set_mode_availability(_continue, has_save,
		"Resume your active career and return to the pharmacy floor.",
		"No saved practice is available yet. Start a New Game to create a career.")
	for node_name in ["Multiplayer", "PpsArena", "Online"]:
		var button := $Column.get_node(node_name) as Button
		_set_mode_availability(button, false, "", "LOCKED • IN DEVELOPMENT")


func _set_mode_availability(button: Button, available: bool,
		available_tip: String, unavailable_tip: String) -> void:
	button.disabled = not available
	button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	button.tooltip_text = available_tip if available else unavailable_tip


func _has_saved_practice() -> bool:
	if _career != null:
		var snapshot: Dictionary = _career.call("snapshot")
		if bool(snapshot.get("has_started", false)) \
				or int(snapshot.get("shifts_completed", 0)) > 0 \
				or int(snapshot.get("shift_day", 1)) > 1:
			return true
		var encounters: Variant = snapshot.get("encounters", [])
		if encounters is Array and not (encounters as Array).is_empty():
			return true
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_shift_history"):
		var history: Variant = save_manager.call("get_shift_history")
		if history is Array and not (history as Array).is_empty():
			return true
	if FileAccess.file_exists(PROGRESS_JSON):
		return true
	var encounter_config := ConfigFile.new()
	return encounter_config.load(ENC_CFG) == OK \
		and str(encounter_config.get_value("encounter", "scenario_id", "")) != ""


func _refresh_career_status() -> void:
	if _career == null:
		return
	var profile: Dictionary = _career.call("snapshot")
	var active_tier := str(_career.call("get_active_difficulty")).replace("_", " ").to_upper()
	var rank := str(profile.get("rank_id", "pharmacy_student")).replace("_", " ").to_upper()
	var xp := _format_integer(int(profile.get("clinical_xp", 0)))
	var day := maxi(1, int(profile.get("shift_day", 1)))
	_career_status.text = "%s  ·  %s CAREER  ·  %s CLINICAL XP  ·  DAY %02d" % [
		rank, active_tier, xp, day]
	_career_status.add_theme_color_override("font_color", GOLD)
	_career_status.add_theme_color_override("font_shadow_color", MenuStyle.NAV_TEXT_SHADOW)
	_career_status.add_theme_constant_override("shadow_offset_x", 1)
	_career_status.add_theme_constant_override("shadow_offset_y", 1)


func _on_career_state_changed(_state: Dictionary) -> void:
	_refresh_career_status()
	_refresh_mode_availability()
	_render_dossier()


func _on_mode_focus_entered(mode_id: String) -> void:
	_set_active_mode(mode_id)


func _on_mode_mouse_entered(mode_id: String) -> void:
	_set_active_mode(mode_id)


func _set_active_mode(mode_id: String, animate: bool = true) -> void:
	if not _mode_spec(mode_id).is_empty():
		_active_mode = mode_id
	for row_spec_value in MODE_ROWS:
		var row_spec: Dictionary = row_spec_value
		var button := _button_for_mode(str(row_spec.id))
		if button != null:
			MenuStyle.refresh_reference_row(button)
	_render_dossier(animate)


func _render_dossier(animate: bool = false) -> void:
	if _career == null or not is_instance_valid(_dossier_body):
		return
	_clear_dossier_body()
	var row_spec := _mode_spec(_active_mode)
	var mode_index := MODE_ROWS.find(row_spec) + 1
	_dossier_kicker.text = "MODE DOSSIER  ·  %02d / 05" % maxi(1, mode_index)
	_dossier_title.text = str(row_spec.get("title", "NEW GAME"))
	_dossier_icon.set("accent_color", GOLD)
	_dossier_cta.disabled = false
	_dossier_cta.focus_mode = Control.FOCUS_ALL

	match _active_mode:
		"continue":
			_render_continue_dossier()
		"new_game":
			_render_new_game_dossier()
		_:
			_render_locked_dossier(_active_mode)
	if animate and not UiSettings.reduced_motion():
		if _dossier_tween != null and _dossier_tween.is_running():
			_dossier_tween.kill()
		_dossier_content.modulate.a = 0.82
		_dossier_tween = create_tween()
		_dossier_tween.tween_property(_dossier_content, "modulate:a", 1.0, 0.15) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_dossier_content.modulate.a = 1.0


func _render_continue_dossier() -> void:
	_dossier_icon.set("icon_kind", "book")
	_dossier_description.text = "RESUME THE ACTIVE CAREER AND RETURN TO THE PHARMACY FLOOR."
	var profile: Dictionary = _career.call("snapshot")
	var tier_id := str(_career.call("get_active_difficulty"))
	var rank := str(profile.get("rank_id", "pharmacy_student")).replace("_", " ").to_upper()
	var day := maxi(1, int(profile.get("shift_day", 1)))
	var xp := maxi(0, int(profile.get("clinical_xp", 0)))
	var shifts := maxi(0, int(profile.get("shifts_completed", 0)))
	var safety_attempts := maxi(0, int(profile.get("safety_attempts", 0)))
	var safety := "—" if safety_attempts <= 0 else "%.0f%%" % float(profile.get("safety_rating", 0.0))
	var pharmacy_name := _current_pharmacy_name(tier_id, int(profile.get("current_pharmacy_index", 0)))
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	_dossier_body.add_child(top_row)
	top_row.add_child(_make_metric("ACTIVE TIER", str(tier_id).replace("_", " ").to_upper()))
	top_row.add_child(_make_metric("SHIFT DAY", "%02d" % day))
	top_row.add_child(_make_metric("CLINICAL XP", _format_integer(xp)))
	var second_row := HBoxContainer.new()
	second_row.add_theme_constant_override("separation", 6)
	_dossier_body.add_child(second_row)
	second_row.add_child(_make_metric("PHARMACY", pharmacy_name.to_upper()))
	second_row.add_child(_make_metric("SHIFTS", str(shifts)))
	second_row.add_child(_make_metric("SAFETY", safety))
	var progress := _rank_progress(profile)
	var progress_label := _make_label(str(progress.caption), 8, MUTED)
	progress_label.name = "NextRankCaption"
	_dossier_body.add_child(progress_label)
	var progress_bar := _make_progress_bar()
	progress_bar.name = "CareerProgress"
	progress_bar.value = float(progress.value)
	progress_bar.custom_minimum_size.y = 7.0
	_dossier_body.add_child(progress_bar)
	if _continue.disabled:
		_dossier_status.text = "NO SAVED PRACTICE  ·  NEW CAREER AVAILABLE"
		_dossier_cta.text = "NO SAVED SHIFT AVAILABLE"
		_dossier_cta.disabled = true
		_dossier_cta.focus_mode = Control.FOCUS_NONE
	else:
		_dossier_status.text = "%s  ·  %s  ·  BEST %s" % [rank,
			"CAREER SAVED" if bool(profile.get("has_started", false)) else "PRACTICE SAVED",
			str(profile.get("best_grade", "N/A")).to_upper()]
		_dossier_cta.text = "RESUME SHIFT  →"


func _render_new_game_dossier() -> void:
	_dossier_icon.set("icon_kind", "shield")
	_dossier_description.text = "SIX INDEPENDENT CAREER FILES  ·  FOUR PHARMACY FACILITIES."
	var tiers: Array = _career.call("get_difficulty_tiers")
	for tier_index in tiers.size():
		var tier: Dictionary = tiers[tier_index]
		var tier_id := str(tier.get("id", ""))
		var profile: Dictionary = _career.call("get_tier_save_state", tier_id)
		var row := VBoxContainer.new()
		row.name = "DifficultyCareer_" + tier_id
		row.add_theme_constant_override("separation", 1)
		_dossier_body.add_child(row)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		row.add_child(line)
		var number := _make_label("%02d" % (tier_index + 1), 8, GOLD)
		number.custom_minimum_size.x = 22.0
		line.add_child(number)
		var tier_label := _make_label(str(tier.get("label", tier_id)).to_upper(), 9, PAPER)
		tier_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(tier_label)
		var started := bool(profile.get("has_started", false)) \
			or int(profile.get("shifts_completed", 0)) > 0 \
			or int(profile.get("clinical_xp", 0)) > 0
		var telemetry := "NEW CAREER"
		if started:
			telemetry = "DAY %02d  ·  %d SHIFTS  ·  %s XP" % [
				maxi(1, int(profile.get("shift_day", 1))),
				maxi(0, int(profile.get("shifts_completed", 0))),
				_format_integer(int(profile.get("clinical_xp", 0)))]
		var detail := _make_label(telemetry, 7, MUTED)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(detail)
		var progress := _rank_progress(profile)
		var progress_bar := _make_progress_bar()
		progress_bar.name = "TierProgress"
		progress_bar.custom_minimum_size.y = 3.0
		progress_bar.value = float(progress.value) if started else 0.0
		row.add_child(progress_bar)
	_dossier_status.text = "EACH DIFFICULTY RETAINS ITS OWN XP, SHIFTS AND PHARMACY PROGRESS."
	_dossier_cta.text = "CREATE NEW CAREER  →"


func _render_locked_dossier(mode_id: String) -> void:
	_dossier_icon.set("icon_kind", "lock")
	var title := str(_mode_spec(mode_id).get("title", "MODE"))
	_dossier_description.text = "%s IS A PLANNED PRACTICE MODE. ITS SYSTEMS ARE NOT AVAILABLE IN THIS BUILD." % title
	var features: Array = LOCKED_MODE_COPY.get(mode_id, [])
	for feature in features:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		_dossier_body.add_child(line)
		var marker := _make_label("—", 12, GOLD)
		line.add_child(marker)
		var copy := _make_label(str(feature), 9, PAPER)
		line.add_child(copy)
	_dossier_status.text = "LOCKED • IN DEVELOPMENT"
	_dossier_status.add_theme_color_override("font_color", GOLD)
	_dossier_cta.text = "COMING SOON"
	_dossier_cta.disabled = true
	_dossier_cta.focus_mode = Control.FOCUS_NONE


func _make_metric(label_text: String, value_text: String) -> PanelContainer:
	var metric := PanelContainer.new()
	metric.custom_minimum_size = Vector2(0.0, 43.0)
	metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metric.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.045)
	style.set_border_width_all(0)
	style.set_corner_radius_all(6)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	metric.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 1)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metric.add_child(stack)
	var heading := _make_label(label_text, 7, MUTED)
	stack.add_child(heading)
	var value := _make_label(value_text, 10, PAPER)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(value)
	return metric


func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", MenuStyle.NAV_TEXT_SHADOW)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_progress_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1.0, 1.0, 1.0, 0.11)
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _rank_progress(profile: Dictionary) -> Dictionary:
	var xp := maxi(0, int(profile.get("clinical_xp", 0)))
	var current_rank_id := str(profile.get("rank_id", "pharmacy_student"))
	var ranks: Array = _career.call("rank_definitions")
	var current_index := 0
	for index in ranks.size():
		if str(ranks[index].get("rank_id", "")) == current_rank_id:
			current_index = index
			break
	var current_rank: Dictionary = ranks[current_index] if not ranks.is_empty() else {}
	var next_index := current_index + 1
	if next_index >= ranks.size():
		return {"value": 100.0, "caption": "MAXIMUM CAREER RANK  ·  %s XP" % _format_integer(xp)}
	var next_rank: Dictionary = ranks[next_index]
	var floor_xp := int(current_rank.get("minimum_xp", 0))
	var next_xp := maxi(floor_xp + 1, int(next_rank.get("minimum_xp", floor_xp + 1)))
	var ratio := clampf(float(xp - floor_xp) / float(next_xp - floor_xp), 0.0, 1.0)
	var next_label := str(next_rank.get("label", next_rank.get("rank_id", "NEXT RANK"))).to_upper()
	return {"value": ratio * 100.0,
		"caption": "NEXT  %s  ·  %s / %s XP" % [next_label, _format_integer(xp), _format_integer(next_xp)]}


func _current_pharmacy_name(tier_id: String, pharmacy_index: int) -> String:
	var statuses: Array = _career.call("get_pharmacy_progression_status", tier_id)
	if pharmacy_index >= 0 and pharmacy_index < statuses.size():
		var name := str(statuses[pharmacy_index].get("name", ""))
		if not name.is_empty():
			return name.replace(" Pharmacy", "")
	return "DADMUM"


func _mode_spec(mode_id: String) -> Dictionary:
	for row_spec_value in MODE_ROWS:
		var row_spec: Dictionary = row_spec_value
		if str(row_spec.id) == mode_id:
			return row_spec
	return {}


func _button_for_mode(mode_id: String) -> Button:
	var spec := _mode_spec(mode_id)
	if spec.is_empty():
		return null
	return get_node_or_null("Column/" + str(spec.node)) as Button


func _clear_dossier_body() -> void:
	for child in _dossier_body.get_children():
		_dossier_body.remove_child(child)
		child.queue_free()
	_dossier_status.add_theme_color_override("font_color", MUTED)


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var output := ""
	for index in digits.length():
		if index > 0 and (digits.length() - index) % 3 == 0:
			output += ","
		output += digits.substr(index, 1)
	return output


func _layout_screen() -> void:
	if not is_instance_valid(_column):
		return
	var viewport := get_viewport_rect().size
	var width := maxf(viewport.x, 1.0)
	var height := maxf(viewport.y, 1.0)
	var scale := clampf(minf(width / 1280.0, height / 720.0), 0.70, 1.0)
	var left := width * 0.053
	var column_width := width * 0.44
	_column.offset_left = left
	_column.offset_top = maxf(112.0 * scale, height * 0.17)
	_column.offset_right = left + column_width
	_column.offset_bottom = height - 66.0 * scale
	_column.add_theme_constant_override("separation", maxi(2, roundi(3.0 * scale)))
	_brand_mark.offset_left = left
	_brand_mark.offset_top = 24.0 * scale
	_brand_mark.offset_right = left + 240.0 * scale
	_brand_mark.offset_bottom = 72.0 * scale
	_brand_mark.custom_minimum_size = Vector2(240.0 * scale, 48.0 * scale)
	_brand_subtitle.offset_left = left + 4.0 * scale
	_brand_subtitle.offset_top = 73.0 * scale
	_brand_subtitle.offset_right = left + 330.0 * scale
	_brand_subtitle.offset_bottom = 94.0 * scale
	_brand_subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(9.0 * scale)))
	$Column/Header.add_theme_font_size_override("font_size", maxi(9, roundi(11.0 * scale)))
	$Column/Title.add_theme_font_size_override("font_size", maxi(18, roundi(27.0 * scale)))
	_career_status.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * scale)))
	for row_spec_value in MODE_ROWS:
		var row_spec: Dictionary = row_spec_value
		var button := _button_for_mode(str(row_spec.id))
		if button == null:
			continue
		button.custom_minimum_size.y = maxf(42.0, (51.0 if row_spec.id in ["continue", "new_game"] else 47.0) * scale)
		var copy := button.get_node_or_null("NavigationContent/Copy") as VBoxContainer
		if copy != null:
			var title := copy.get_node("Title") as Label
			var subtitle := copy.get_node("Subtitle") as Label
			title.add_theme_font_size_override("font_size", maxi(12, roundi(15.0 * scale)))
			subtitle.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * scale)))
	_dossier.anchor_left = 1.0
	_dossier.anchor_right = 1.0
	_dossier.anchor_top = 0.0
	_dossier.anchor_bottom = 0.0
	var panel_width := minf(460.0, width * 0.44)
	var right_margin := width * 0.047
	var panel_top := maxf(0.355 * height, 130.0)
	var panel_bottom := height - 64.0 * scale
	_dossier.offset_left = -right_margin - panel_width
	_dossier.offset_right = -right_margin
	_dossier.offset_top = panel_top
	_dossier.offset_bottom = panel_bottom
	_dossier_description.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * scale)))
	_dossier_title.add_theme_font_size_override("font_size", maxi(14, roundi(18.0 * scale)))
	_dossier_body.custom_minimum_size.y = maxf(92.0, 142.0 * scale)
	_dossier_cta.custom_minimum_size.y = maxf(44.0, 44.0 * scale)
	_controls_hint.anchor_left = 0.0
	_controls_hint.anchor_right = 0.0
	_controls_hint.anchor_top = 1.0
	_controls_hint.anchor_bottom = 1.0
	_controls_hint.offset_left = left
	_controls_hint.offset_right = left + column_width
	_controls_hint.offset_top = -38.0 * scale
	_controls_hint.offset_bottom = -12.0 * scale
	_controls_hint.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * scale)))


func _on_continue_pressed() -> void:
	if _continue.disabled:
		return
	_go(GAMEPLAY_SCENE)


func _on_new_game_pressed() -> void:
	_go(NEW_GAME)


func _on_multiplayer_pressed() -> void:
	_set_active_mode("multiplayer")


func _on_arena_pressed() -> void:
	_set_active_mode("pps_arena")


func _on_online_pressed() -> void:
	_set_active_mode("online")


func _on_dossier_cta_pressed() -> void:
	match _active_mode:
		"continue":
			_on_continue_pressed()
		"new_game":
			_on_new_game_pressed()


func _on_back_pressed() -> void:
	_go(BACK)


func _go(path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	var opened: bool = await MenuStyle.transition_to(get_tree(), path)
	if not opened and is_instance_valid(self):
		_transitioning = false
