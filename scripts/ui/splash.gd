extends Control
## Canonical PPS title menu. The pharmacy image remains full-bleed; all menu
## chrome is lightweight Control/StyleBoxFlat UI for GL Compatibility hardware.

const DUTY_DESK_SCENE := "res://scenes/ui/main_menu.tscn"
const SCENARIO_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const NEW_GAME_SCENE := "res://scenes/ui/new_game_mode.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const ENCOUNTER_CONFIG := "user://pps_encounter.cfg"
const CAREER_SLOTS_PATH := "user://pps_career_slots.json"
const SCENARIOS_DIR := "res://data/learning/scenarios"
const CAREER_RANKS_PATH := "res://data/progression/career_ranks.json"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const FormularyDatabase := preload("res://scripts/data/formulary_database.gd")
const FormularyOverlayScene := preload("res://scenes/ui/formulary_overlay.tscn")
const FormularyOverlayScript := preload("res://scripts/ui/formulary_overlay.gd")
const ProfilePopoverScene := preload("res://scenes/ui/profile_popover.tscn")
const CareerOverlayScene := preload("res://scenes/ui/career_competencies_overlay.tscn")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")

const EMERALD := Color(0.25, 0.82, 0.61, 1.0)
const GOLD := Color(0.96, 0.76, 0.30, 1.0)
const PAPER := Color(0.95, 0.97, 0.94, 1.0)
const MUTED := Color(0.72, 0.79, 0.75, 1.0)
const INK := Color(0.012, 0.030, 0.025, 1.0)
const CLEAR := Color(0.0, 0.0, 0.0, 0.0)

const NAV_ACTIONS := [
	{"node": "Continue", "number": "01", "title": "ENTER SHIFT",
		"subtitle": "PREPARE YOUR SHIFT AT THE DUTY DESK"},
	{"node": "ScenarioSelect", "number": "02", "title": "SCENARIO SELECT",
		"subtitle": "CHOOSE A CASE AND PRACTICE MODE"},
	{"node": "Formulary", "number": "03", "title": "FORMULARY",
		"subtitle": "BROWSE MEDICINES AND INTERACTIONS"},
	{"node": "Career", "number": "04", "title": "CAREER & COMPETENCIES",
		"subtitle": "TRACK XP, SAFETY AND CLINICAL SKILLS"},
	{"node": "Controls", "number": "05", "title": "CONTROLS & SETTINGS",
		"subtitle": "CUSTOMIZE DISPLAY, AUDIO AND INPUT"},
	{"node": "Quit", "number": "06", "title": "QUIT",
		"subtitle": "EXIT THE PRACTICE"},
]

@onready var _column: VBoxContainer = $Column
@onready var _logo: Control = $Column/Logo
@onready var _brand_subtitle: Label = $Column/BrandSubtitle
@onready var _menu_title: Label = $Column/MenuTitle
@onready var _rule: ColorRect = $Column/Rule
@onready var _hint: Label = $Column/Hint
@onready var _continue_button: Button = $Column/Continue
@onready var _footer: VBoxContainer = $Footer
@onready var _legal: Label = $Footer/Legal
@onready var _keycaps: HBoxContainer = $Footer/Keycaps
@onready var _audio_kit: Node = $AudioKit

var _transitioning := false
var _exit_confirmation: Control
var _navigation_buttons: Array[Button] = []
var _navigation_visuals: Dictionary = {}
var _hovered_nav_name := ""
var _nav_tweens: Dictionary = {}
var _career_progression: RefCounted
var _career_snapshot: Dictionary = {}
var _rank_labels: Dictionary = {}
var _scenario_records: Array[Dictionary] = []
var _formulary_drugs: Array[Dictionary] = []

var _career_pill: PanelContainer
var _career_card_toggle: Button
var _career_profile_portrait: TextureRect
var _career_profile_name: Label
var _career_rank_label: Label
var _career_xp_label: Label
var _career_xp_progress: ProgressBar
var _career_safety_label: Label
var _career_accuracy_label: Label
var _profile_popover: ProfilePopover
var _career_overlay: CareerCompetenciesOverlay
var _save_manager: Node
var _focus_before_profile: Control
var _feature_cards: HBoxContainer
var _feature_values: Dictionary = {}

var _scenario_layer: CanvasLayer
var _scenario_grid: GridContainer
var _scenario_status: Label
var _scenario_start_button: Button
var _scenario_buttons: Dictionary = {}
var _scenario_selected_id := ""
var _formulary_overlay: CanvasLayer
var _focus_before_overlay: Control


func _ready() -> void:
	_build_title_arcs()
	_save_manager = get_node_or_null("/root/SaveManager")
	UiSettings.apply_ui_scale(get_tree())
	FormularyOverlayScript.ensure_toggle_action()
	_load_career_data()
	_scenario_records = _load_scenarios()
	_formulary_drugs = FormularyDatabase.get_all_drugs()
	_build_navigation_rows()
	_build_career_status_pill()
	_build_feature_cards()
	_build_footer_keycaps()
	_connect_navigation()
	if _save_manager != null and _save_manager.has_signal("profile_updated"):
		_save_manager.profile_updated.connect(_on_profile_updated)
	resized.connect(_layout_menu)
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()
	_continue_button.grab_focus()
	_refresh_all_visuals()
	MenuStyle.fade_in(self)


func _build_title_arcs() -> void:
	var arcs := ThemeFactory.FFXVIArcBackdrop.new() as Control
	arcs.name = "FFXVIArcBackdrop"
	arcs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arcs.overlay_color = Color(0.0, 0.0, 0.0, 0.0)
	arcs.curve_color = Color(0.90, 0.92, 0.88, 0.06)
	arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arcs)
	var backdrop := get_node_or_null("CinematicBackdrop") as Control
	if backdrop != null:
		move_child(arcs, backdrop.get_index() + 1)


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not (event as InputEventMouseButton).pressed \
			or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	if not is_instance_valid(_profile_popover) or not _profile_popover.is_open():
		return
	var click_position := (event as InputEventMouseButton).position
	if _profile_popover.get_global_rect().has_point(click_position) \
			or _career_pill.get_global_rect().has_point(click_position):
		return
	_profile_popover.close_popover()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_profile_popover) and _profile_popover.is_open():
			_profile_popover.close_popover()
			_career_card_toggle.call_deferred("grab_focus")
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_scenario_layer):
			_close_modal("scenario")
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_career_overlay):
			_career_overlay.close_overlay()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_formulary_overlay) \
				and bool(_formulary_overlay.call("is_open")):
			_formulary_overlay.call("close_formulary")
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_formulary") \
			and not is_instance_valid(_scenario_layer) \
			and not is_instance_valid(_career_overlay):
		_on_formulary_pressed()
		get_viewport().set_input_as_handled()


func _build_navigation_rows() -> void:
	_navigation_buttons.clear()
	_navigation_visuals.clear()
	for action in NAV_ACTIONS:
		var button := get_node("Column/" + str(action.node)) as Button
		if button == null:
			continue
		_navigation_buttons.append(button)
		button.text = str(action.title)
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_contents = false
		button.add_theme_font_size_override("font_size", 1)
		for state in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, CLEAR)
		_build_navigation_row(button, action)
		MenuStyle.style_reference_row(button)
		button.focus_entered.connect(_on_nav_focus_entered.bind(button))
		button.focus_exited.connect(_on_nav_focus_exited.bind(button))
		button.mouse_entered.connect(_on_nav_mouse_entered.bind(button))
		button.mouse_exited.connect(_on_nav_mouse_exited.bind(button))
		button.resized.connect(_sync_nav_pivot.bind(button))
		call_deferred("_sync_nav_pivot", button)
		_navigation_visuals[button.name] = {
			"button": button,
			"number": button.get_node("Content/Number"),
			"title": button.get_node("Content/Copy/Title"),
			"subtitle": button.get_node("Content/Copy/Subtitle"),
			"arrow": button.find_child("Arrow", true, false),
		}


func _build_navigation_row(button: Button, action: Dictionary) -> void:
	if button.get_node_or_null("Content") != null:
		return
	var selection_frame := ThemeFactory.FFXVISelectableRow.new() as Control
	selection_frame.name = "FFXVISelectionFrame"
	button.add_child(selection_frame)
	button.move_child(selection_frame, 0)
	selection_frame.call("bind_to", button)
	var content := HBoxContainer.new()
	content.name = "Content"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 9.0
	content.offset_right = -10.0
	content.offset_top = 0.0
	content.offset_bottom = 0.0
	content.add_theme_constant_override("separation", 12)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)

	var number := Label.new()
	number.name = "Number"
	number.text = str(action.number)
	number.custom_minimum_size.x = 26.0
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 10)
	number.add_theme_color_override("font_color", EMERALD)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(number)

	var copy := VBoxContainer.new()
	copy.name = "Copy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 1)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)

	var title := Label.new()
	title.name = "Title"
	title.text = str(action.title)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", PAPER)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = str(action.subtitle)
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", MUTED)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(subtitle)

	var arrow := Label.new()
	arrow.name = "Arrow"
	arrow.text = "›"
	arrow.add_theme_font_size_override("font_size", 24)
	arrow.add_theme_color_override("font_color", GOLD)
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(arrow)


func _connect_navigation() -> void:
	for button in _navigation_buttons:
		if button == _continue_button:
			continue
		button.pressed.connect(_on_navigation_pressed.bind(button.name))


func _on_navigation_pressed(action_name: String) -> void:
	_play_ui_sound("ui_click")
	match action_name:
		"ScenarioSelect":
			_open_scenario_selector()
		"Formulary":
			_on_formulary_pressed()
		"Career":
			_open_career_panel()
		"Controls":
			_transition_to(SETTINGS_SCENE)
		"Quit":
			_request_quit_to_desktop()


func _request_quit_to_desktop() -> void:
	if is_instance_valid(_exit_confirmation) and _exit_confirmation.has_method("is_open") \
			and bool(_exit_confirmation.call("is_open")):
		return
	_exit_confirmation = ConfirmActionModalScript.present(self,
		"QUIT TO DESKTOP?", "Leave PPS — The Practice and close the application?",
		"UNSAVED · SESSION PROGRESS MAY BE LOST", "gold", "QUIT TO DESKTOP", "coral",
		Callable(self, "_confirm_quit_to_desktop"))


func _confirm_quit_to_desktop() -> void:
	get_tree().quit()


func _on_nav_focus_entered(button: Button) -> void:
	_refresh_nav_button(button)


func _on_nav_focus_exited(button: Button) -> void:
	_refresh_nav_button(button)


func _on_nav_mouse_entered(button: Button) -> void:
	_hovered_nav_name = button.name
	button.grab_focus()
	_refresh_nav_button(button)


func _on_nav_mouse_exited(button: Button) -> void:
	if _hovered_nav_name == button.name:
		_hovered_nav_name = ""
	_refresh_nav_button(button)


func _refresh_nav_button(button: Button) -> void:
	if not is_instance_valid(button) or not _navigation_visuals.has(button.name):
		return
	var focused := button.has_focus()
	var hovered := _hovered_nav_name == button.name
	var active := focused or hovered
	var visual: Dictionary = _navigation_visuals.get(button.name, {}) as Dictionary
	var number := visual.get("number") as Label
	var title := visual.get("title") as Label
	var subtitle := visual.get("subtitle") as Label
	var arrow := visual.get("arrow") as Label
	if number != null:
		number.add_theme_color_override("font_color", GOLD if active else EMERALD)
	if title != null:
		title.add_theme_color_override("font_color", GOLD if active else PAPER)
	if subtitle != null:
		subtitle.add_theme_color_override("font_color", PAPER if active else MUTED)
	if arrow != null:
		arrow.add_theme_color_override("font_color", GOLD if active else MUTED)
	MenuStyle.refresh_reference_row(button)
	var tween := _nav_tweens.get(button.get_instance_id()) as Tween
	if tween != null and tween.is_running():
		tween.kill()
	_sync_nav_pivot(button)
	var target_scale := Vector2.ONE * (1.025 if active else 1.0)
	if UiSettings.reduced_motion():
		button.scale = target_scale
	else:
		var next_tween := create_tween()
		_nav_tweens[button.get_instance_id()] = next_tween
		next_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		next_tween.tween_property(button, "scale", target_scale, 0.11)


func _sync_nav_pivot(button: Button) -> void:
	if not is_instance_valid(button):
		return
	var target_size := button.size
	if target_size.x <= 0.0:
		target_size.x = maxf(button.custom_minimum_size.x, _column.size.x)
	if target_size.y <= 0.0:
		target_size.y = button.custom_minimum_size.y
	button.pivot_offset = target_size * 0.5


func _build_career_status_pill() -> void:
	_career_pill = PanelContainer.new()
	_career_pill.name = "CareerStatusPill"
	_career_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_career_pill.add_theme_stylebox_override("panel", _surface_style(GOLD, 0.88))
	add_child(_career_pill)

	var row := HBoxContainer.new()
	row.name = "PillContent"
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_career_pill.add_child(row)

	var identity := HBoxContainer.new()
	identity.name = "ProfileIdentity"
	identity.custom_minimum_size.x = 166.0
	identity.add_theme_constant_override("separation", 8)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(identity)
	var avatar_frame := PanelContainer.new()
	avatar_frame.name = "ProfileAvatarFrame"
	avatar_frame.custom_minimum_size = Vector2(38, 38)
	avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_frame.add_theme_stylebox_override("panel", _avatar_frame_style())
	identity.add_child(avatar_frame)
	_career_profile_portrait = TextureRect.new()
	_career_profile_portrait.name = "ProfileAvatar"
	_career_profile_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_career_profile_portrait.offset_left = 2.0
	_career_profile_portrait.offset_top = 2.0
	_career_profile_portrait.offset_right = -2.0
	_career_profile_portrait.offset_bottom = -2.0
	_career_profile_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_career_profile_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_career_profile_portrait.clip_contents = true
	_career_profile_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_frame.add_child(_career_profile_portrait)

	var identity_copy := VBoxContainer.new()
	identity_copy.name = "IdentityCopy"
	identity_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	identity_copy.add_theme_constant_override("separation", 1)
	identity_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(identity_copy)
	var profile_heading := Label.new()
	profile_heading.text = "CAREER PROFILE"
	profile_heading.add_theme_font_size_override("font_size", 8)
	profile_heading.add_theme_color_override("font_color", GOLD)
	profile_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_copy.add_child(profile_heading)
	_career_profile_name = Label.new()
	_career_profile_name.name = "ProfileName"
	_career_profile_name.add_theme_font_size_override("font_size", 10)
	_career_profile_name.add_theme_color_override("font_color", PAPER)
	_career_profile_name.clip_text = true
	_career_profile_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_copy.add_child(_career_profile_name)
	_career_rank_label = Label.new()
	_career_rank_label.name = "Rank"
	_career_rank_label.add_theme_font_size_override("font_size", 8)
	_career_rank_label.add_theme_color_override("font_color", MUTED)
	_career_rank_label.clip_text = true
	_career_rank_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_copy.add_child(_career_rank_label)

	var xp_block := VBoxContainer.new()
	xp_block.name = "ClinicalXPBlock"
	xp_block.custom_minimum_size.x = 96.0
	xp_block.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_block.add_theme_constant_override("separation", 3)
	xp_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(xp_block)
	var xp_heading := Label.new()
	xp_heading.text = "CLINICAL XP"
	xp_heading.add_theme_font_size_override("font_size", 8)
	xp_heading.add_theme_color_override("font_color", MUTED)
	xp_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_block.add_child(xp_heading)
	_career_xp_label = Label.new()
	_career_xp_label.name = "ClinicalXP"
	_career_xp_label.add_theme_font_size_override("font_size", 10)
	_career_xp_label.add_theme_color_override("font_color", PAPER)
	_career_xp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_block.add_child(_career_xp_label)
	_career_xp_progress = ProgressBar.new()
	_career_xp_progress.name = "ClinicalXPProgress"
	_career_xp_progress.custom_minimum_size.y = 4.0
	_career_xp_progress.min_value = 0.0
	_career_xp_progress.max_value = 1000.0
	_career_xp_progress.show_percentage = false
	_career_xp_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_career_xp_progress.add_theme_stylebox_override("background", _progress_style(false))
	_career_xp_progress.add_theme_stylebox_override("fill", _progress_style(true))
	xp_block.add_child(_career_xp_progress)

	_career_safety_label = _add_pill_stat(row, "SAFETY")
	_career_accuracy_label = _add_pill_stat(row, "ACCURACY")
	_update_career_status_pill()

	_career_card_toggle = Button.new()
	_career_card_toggle.name = "ProfileCardToggle"
	_career_card_toggle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_career_card_toggle.text = ""
	_career_card_toggle.custom_minimum_size = Vector2(44, 44)
	_career_card_toggle.tooltip_text = ""
	_career_card_toggle.focus_mode = Control.FOCUS_ALL
	_career_card_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_career_card_toggle.add_theme_stylebox_override("normal", _transparent_button_style(false))
	_career_card_toggle.add_theme_stylebox_override("hover", _transparent_button_style(true))
	_career_card_toggle.add_theme_stylebox_override("focus", _transparent_button_style(true))
	_career_card_toggle.add_theme_stylebox_override("pressed", _transparent_button_style(true))
	_career_card_toggle.pressed.connect(_on_profile_card_pressed)
	_career_card_toggle.focus_entered.connect(_on_profile_card_focus)
	_career_pill.add_child(_career_card_toggle)

	var popover := ProfilePopoverScene.instantiate() as ProfilePopover
	_profile_popover = popover
	_profile_popover.name = "ProfilePopover"
	_profile_popover.configure(_save_manager, _career_progression)
	_profile_popover.z_index = 30
	_profile_popover.identity_preview_changed.connect(_on_profile_identity_preview)
	_profile_popover.competencies_requested.connect(_open_career_overlay)
	_profile_popover.close_requested.connect(_close_profile_popover)
	add_child(_profile_popover)


func _add_pill_stat(parent: HBoxContainer, title_text: String) -> Label:
	var block := VBoxContainer.new()
	block.alignment = BoxContainer.ALIGNMENT_CENTER
	block.add_theme_constant_override("separation", 1)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(block)
	var heading := Label.new()
	heading.text = title_text
	heading.add_theme_font_size_override("font_size", 8)
	heading.add_theme_color_override("font_color", MUTED)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(heading)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 12)
	value.add_theme_color_override("font_color", PAPER)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(value)
	return value


func _update_career_status_pill() -> void:
	if _career_progression == null:
		return
	var snapshot: Variant = _career_progression.call("snapshot")
	if snapshot is Dictionary:
		_career_snapshot = snapshot
	var rank_id := str(_career_snapshot.get("rank_id", "pharmacy_student"))
	var rank := _rank_title(rank_id).to_upper()
	var xp := maxi(0, int(_career_snapshot.get("clinical_xp", 0)))
	var next_rank: Dictionary = _career_progression.call("next_rank_definition")
	var threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	if is_instance_valid(_career_rank_label):
		_career_rank_label.text = rank
	if is_instance_valid(_career_xp_label):
		_career_xp_label.text = "%s XP · MAX" % _format_integer(xp) if next_rank.is_empty() \
			else "%s / %s" % [_format_integer(xp), _format_integer(threshold)]
	if is_instance_valid(_career_xp_progress):
		_career_xp_progress.max_value = maxf(1.0, float(threshold))
		_career_xp_progress.value = clampf(float(xp), 0.0, _career_xp_progress.max_value)
	var profile: Dictionary = _save_manager.call("get_profile") if _save_manager != null \
		and _save_manager.has_method("get_profile") else {}
	if is_instance_valid(_career_profile_name):
		_career_profile_name.text = ProfileIdentity.display_pharmacist_name(
			str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	var character_id := PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	var portrait := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
	if portrait != null and is_instance_valid(_career_profile_portrait):
		_career_profile_portrait.texture = portrait
	var safety_attempts := maxi(0, int(_career_snapshot.get("safety_attempts", 0)))
	var safety_text := "—" if safety_attempts == 0 else "%d%%" % roundi(
		float(_career_snapshot.get("safety_rating", 0.0)))
	if is_instance_valid(_career_safety_label):
		_career_safety_label.text = safety_text
	var accuracy_attempts := maxi(0, int(_career_snapshot.get("accuracy_attempts", 0)))
	var accuracy_text := "—"
	if accuracy_attempts > 0:
		var average := float(_career_snapshot.get("accuracy_total", 0.0)) / float(accuracy_attempts)
		accuracy_text = "%d%%" % roundi(average)
	if is_instance_valid(_career_accuracy_label):
		_career_accuracy_label.text = accuracy_text
	if is_instance_valid(_career_card_toggle):
		_career_card_toggle.tooltip_text = ""
	if is_instance_valid(_profile_popover):
		_profile_popover.refresh_profile()
	_update_feature_card_values()


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result


func _on_profile_updated(_profile: Dictionary) -> void:
	_update_career_status_pill()


func _on_profile_card_pressed() -> void:
	if is_instance_valid(_career_overlay) or not is_instance_valid(_profile_popover):
		return
	_play_ui_sound("ui_click")
	if _profile_popover.is_open():
		_profile_popover.close_popover()
		return
	_focus_before_profile = get_viewport().gui_get_focus_owner() as Control
	_position_profile_popover()
	_profile_popover.open_popover()


func _on_profile_card_focus() -> void:
	_play_ui_sound("ui_hover")


func _on_profile_identity_preview(display_name: String, character_id: String) -> void:
	if is_instance_valid(_career_profile_name):
		_career_profile_name.text = display_name
	var portrait := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
	if portrait != null and is_instance_valid(_career_profile_portrait):
		_career_profile_portrait.texture = portrait


func _position_profile_popover() -> void:
	if not is_instance_valid(_profile_popover) or not is_instance_valid(_career_pill):
		return
	var viewport_size := get_viewport_rect().size
	var popover_size := _profile_popover.custom_minimum_size
	var card_rect := _career_pill.get_global_rect()
	var left := clampf(card_rect.end.x - popover_size.x, 10.0,
		maxf(10.0, viewport_size.x - popover_size.x - 10.0))
	var top := card_rect.end.y + 8.0
	top = minf(top, maxf(10.0, viewport_size.y - popover_size.y - 10.0))
	_profile_popover.set_open_position(Vector2(left, top))


func _close_profile_popover() -> void:
	if is_instance_valid(_profile_popover):
		_profile_popover.close_popover()


func _open_career_overlay() -> void:
	if is_instance_valid(_career_overlay):
		return
	if is_instance_valid(_profile_popover):
		_profile_popover.close_popover()
	_focus_before_profile = get_viewport().gui_get_focus_owner() as Control
	_career_overlay = CareerOverlayScene.instantiate() as CareerCompetenciesOverlay
	_career_overlay.name = "CareerCompetenciesOverlay"
	_career_overlay.configure(_save_manager, _career_progression)
	_career_overlay.closed.connect(_on_career_overlay_closed)
	add_child(_career_overlay)
	_play_ui_sound("ui_panel_open")


func _on_career_overlay_closed() -> void:
	_career_overlay = null
	if is_instance_valid(_career_card_toggle):
		_career_card_toggle.call_deferred("grab_focus")


func _progress_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = GOLD if filled else Color(1.0, 1.0, 1.0, 0.12)
	style.set_border_width_all(0)
	style.set_corner_radius_all(2)
	return style


func _avatar_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.03, 0.02, 1.0)
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _transparent_button_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = GOLD if active else Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(1 if active else 0)
	style.set_corner_radius_all(8)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _load_career_data() -> void:
	_career_progression = CareerProgressionScript.new()
	var snapshot: Variant = _career_progression.call("snapshot")
	_career_snapshot = snapshot if snapshot is Dictionary else {}
	_rank_labels.clear()
	var file := FileAccess.open(CAREER_RANKS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return
	for rank in parsed.get("ranks", []):
		if rank is Dictionary:
			_rank_labels[str(rank.get("rank_id", ""))] = str(rank.get("label", ""))


func _rank_title(rank_id: String) -> String:
	if _rank_labels.has(rank_id):
		return str(_rank_labels[rank_id])
	return rank_id.replace("_", " ").capitalize()


func _load_scenarios() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var directory := DirAccess.open(SCENARIOS_DIR)
	if directory == null:
		push_warning("PPS title menu: cannot open scenario data at %s" % SCENARIOS_DIR)
		return records
	var filenames := directory.get_files()
	filenames.sort()
	for filename in filenames:
		if not filename.begins_with("lern_") or not filename.ends_with(".json"):
			continue
		var file := FileAccess.open(SCENARIOS_DIR + "/" + filename, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary and not str(parsed.get("scenario_id", "")).is_empty():
			records.append(parsed)
	return records


func _build_feature_cards() -> void:
	_feature_cards = HBoxContainer.new()
	_feature_cards.name = "FeatureCards"
	_feature_cards.anchor_left = 0.54
	_feature_cards.anchor_top = 0.775
	_feature_cards.anchor_right = 0.965
	_feature_cards.anchor_bottom = 0.93
	_feature_cards.add_theme_constant_override("separation", 10)
	_feature_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feature_cards)

	_add_feature_card("SCENARIO LIBRARY", "%d DATA CASES" % _scenario_records.size(),
		"GUIDED + INDEPENDENT", EMERALD, "scenarios")
	_add_feature_card("FORMULARY", "%d MEDICINES" % _formulary_drugs.size(),
		"MONOGRAPHS + INTERACTIONS", GOLD, "formulary")
	_add_feature_card("CAREER TRACKING", "0 CLINICAL XP",
		"SAFETY + ACCURACY", EMERALD, "career")


func _add_feature_card(title_text: String, value_text: String, caption_text: String,
		accent_color: Color, key: String) -> void:
	var card := PanelContainer.new()
	card.name = "Feature_" + key
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 96)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _surface_style(accent_color, 0.87))
	_feature_cards.add_child(card)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", accent_color)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 12)
	value.add_theme_color_override("font_color", PAPER)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(value)
	var caption := Label.new()
	caption.text = caption_text
	caption.add_theme_font_size_override("font_size", 8)
	caption.add_theme_color_override("font_color", MUTED)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)
	_feature_values[key] = value


func _update_feature_card_values() -> void:
	if not is_instance_valid(_feature_cards):
		return
	if _feature_values.has("scenarios"):
		(_feature_values.scenarios as Label).text = "%d DATA CASES" % _scenario_records.size()
	if _feature_values.has("formulary"):
		(_feature_values.formulary as Label).text = "%d MEDICINES" % _formulary_drugs.size()
	if _feature_values.has("career"):
		(_feature_values.career as Label).text = "%d CLINICAL XP" % maxi(0,
			int(_career_snapshot.get("clinical_xp", 0)))


func _build_footer_keycaps() -> void:
	for child in _keycaps.get_children():
		child.queue_free()
	var prompts := [
		["ARROWS / L-STICK", "NAVIGATE"],
		["ENTER / A", "SELECT"],
		["ESC / B", "BACK"],
		["F", "FORMULARY"],
	]
	for prompt in prompts:
		var group := HBoxContainer.new()
		group.add_theme_constant_override("separation", 5)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_keycaps.add_child(group)
		var keycap := PanelContainer.new()
		keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keycap.add_theme_stylebox_override("panel", _keycap_style())
		group.add_child(keycap)
		var key_label := Label.new()
		key_label.text = str(prompt[0])
		key_label.add_theme_font_size_override("font_size", 8)
		key_label.add_theme_color_override("font_color", GOLD)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keycap.add_child(key_label)
		var action_label := Label.new()
		action_label.text = str(prompt[1])
		action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action_label.add_theme_font_size_override("font_size", 8)
		action_label.add_theme_color_override("font_color", MUTED)
		action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(action_label)


func _layout_menu() -> void:
	if not is_instance_valid(_column):
		return
	var viewport_size := get_viewport_rect().size
	var width := maxf(viewport_size.x, 1.0)
	var height := maxf(viewport_size.y, 1.0)
	var compact := width < 1000.0
	var ui_scale := clampf(height / 900.0, 0.68, 1.08)
	_column.anchor_left = 0.048
	_column.anchor_top = 0.035
	_column.anchor_right = 0.54 if width < 900.0 else 0.455 if compact else 0.425
	_column.anchor_bottom = 0.885
	_column.offset_left = 0.0
	_column.offset_top = 0.0
	_column.offset_right = 0.0
	_column.offset_bottom = 0.0
	_column.add_theme_constant_override("separation", maxi(3, roundi(4.0 * ui_scale)))
	_logo.custom_minimum_size = Vector2(300.0 * ui_scale, 74.0 * ui_scale)
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_brand_subtitle.custom_minimum_size.x = 300.0 * ui_scale
	_brand_subtitle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_brand_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_brand_subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * ui_scale)))
	_menu_title.add_theme_font_size_override("font_size", maxi(9, roundi(12.0 * ui_scale)))
	_rule.custom_minimum_size = Vector2(54.0 * ui_scale, 2.0)
	_hint.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * ui_scale)))
	for button in _navigation_buttons:
		var row_height := 56.0 if button == _continue_button else 53.0
		button.custom_minimum_size.y = maxf(44.0, row_height * ui_scale)
		var row_copy := button.get_node_or_null("Content/Copy") as VBoxContainer
		if row_copy != null:
			var title := row_copy.get_node("Title") as Label
			title.add_theme_font_size_override("font_size", maxi(12, roundi(16.0 * ui_scale)))
			var subtitle := row_copy.get_node("Subtitle") as Label
			subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(9.0 * ui_scale)))
	if is_instance_valid(_career_pill):
		_career_pill.anchor_left = 0.57 if width < 900.0 else 0.56 if compact else 0.65
		_career_pill.anchor_top = 0.035
		_career_pill.anchor_right = 0.965
		_career_pill.anchor_bottom = 0.16
		_career_pill.offset_left = 0.0
		_career_pill.offset_top = 0.0
		_career_pill.offset_right = 0.0
		_career_pill.offset_bottom = 0.0
		_career_pill.visible = width >= 680.0 and height >= 600.0
		if is_instance_valid(_profile_popover):
			if _career_pill.visible:
				_position_profile_popover()
			else:
				_profile_popover.close_popover()
	if is_instance_valid(_feature_cards):
		_feature_cards.anchor_left = 0.50 if compact else 0.54
		_feature_cards.anchor_top = 0.775
		_feature_cards.anchor_right = 0.965
		_feature_cards.anchor_bottom = 0.93
		_feature_cards.visible = width >= 860.0
		_feature_cards.add_theme_constant_override("separation", maxi(6, roundi(10.0 * ui_scale)))
	if is_instance_valid(_footer):
		_footer.anchor_left = 0.048
		_footer.anchor_top = 0.905
		_footer.anchor_right = 0.53 if width >= 860.0 else 0.94
		_footer.anchor_bottom = 0.99
		_footer.add_theme_constant_override("separation", maxi(2, roundi(3.0 * ui_scale)))
		_legal.add_theme_font_size_override("font_size", maxi(8, roundi(9.0 * ui_scale)))
	if is_instance_valid(_scenario_grid):
		_scenario_grid.columns = 3 if width >= 1480.0 else 2


func _refresh_all_visuals() -> void:
	_update_career_status_pill()
	for button in _navigation_buttons:
		_refresh_nav_button(button)


func _open_scenario_selector() -> void:
	if is_instance_valid(_scenario_layer):
		return
	_focus_before_overlay = get_viewport().gui_get_focus_owner() as Control
	_scenario_selected_id = ""
	_scenario_buttons.clear()
	var shell := _create_modal_shell("scenario", "SCENARIO SELECT",
		"Choose a case from the learning data. Locked cases show the rank requirements.")
	_scenario_layer = shell.layer as CanvasLayer
	var body := shell.body as VBoxContainer
	_scenario_status = shell.status as Label
	_scenario_status.text = "LOADING DATA-BACKED CASES…"
	var scroll := ScrollContainer.new()
	scroll.name = "ScenarioScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_scenario_grid = GridContainer.new()
	_scenario_grid.name = "ScenarioGrid"
	_scenario_grid.columns = 3 if get_viewport_rect().size.x >= 1480.0 else 2
	_scenario_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_grid.add_theme_constant_override("h_separation", 10)
	_scenario_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_scenario_grid)
	for scenario in _scenario_records:
		_add_scenario_card(scenario)
	if _scenario_records.is_empty():
		var empty := Label.new()
		empty.text = "No learning scenarios are available in data/learning/scenarios."
		empty.add_theme_color_override("font_color", MUTED)
		_scenario_grid.add_child(empty)
	_scenario_start_button = shell.action as Button
	_scenario_start_button.text = "SET UP SHIFT"
	_scenario_start_button.disabled = true
	_scenario_start_button.pressed.connect(_on_scenario_confirm_pressed)
	if not _scenario_records.is_empty():
		for scenario in _scenario_records:
			var scenario_id := str(scenario.get("scenario_id", ""))
			if _scenario_accessible(scenario_id):
				_scenario_selected_id = scenario_id
				break
		if not _scenario_selected_id.is_empty():
			_scenario_status.text = "SELECTED · %s" % _scenario_title(_scenario_selected_id).to_upper()
		else:
			_scenario_status.text = "NO CASES ARE CURRENTLY AVAILABLE AT THIS RANK."
		_refresh_scenario_selection()
		call_deferred("_focus_first_available_scenario")
	else:
		var close_button := shell.close as Button
		close_button.grab_focus()
	_play_ui_sound("ui_panel_open")


func _add_scenario_card(scenario: Dictionary) -> void:
	var scenario_id := str(scenario.get("scenario_id", ""))
	var button := Button.new()
	button.name = "Scenario_" + scenario_id
	button.custom_minimum_size = Vector2(250, 172)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.text = str(scenario.get("title", scenario_id))
	button.add_theme_font_size_override("font_size", 1)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, CLEAR)
	_scenario_grid.add_child(button)

	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 12.0
	content.offset_right = -12.0
	content.offset_top = 10.0
	content.offset_bottom = -10.0
	content.add_theme_constant_override("separation", 5)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)

	var metadata := HBoxContainer.new()
	metadata.add_theme_constant_override("separation", 8)
	metadata.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(metadata)
	var level := Label.new()
	level.text = str(scenario.get("student_level", "FOUNDATION")).replace("_", " ").to_upper()
	level.add_theme_font_size_override("font_size", 9)
	level.add_theme_color_override("font_color", GOLD)
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metadata.add_child(level)
	var mode := Label.new()
	mode.text = str(scenario.get("mode", "GUIDED")).to_upper() + " PRACTICE"
	mode.add_theme_font_size_override("font_size", 9)
	mode.add_theme_color_override("font_color", EMERALD)
	mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metadata.add_child(mode)

	var title := Label.new()
	title.text = str(scenario.get("title", scenario_id))
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", PAPER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title)

	var patient: Dictionary = scenario.get("patient_profile", {})
	var summary := str(patient.get("summary", ""))
	if summary.is_empty():
		var objectives: Array = scenario.get("learning_objectives", [])
		if not objectives.is_empty():
			summary = str(objectives[0])
	var summary_label := Label.new()
	summary_label.text = _truncate_text(summary, 128)
	summary_label.add_theme_font_size_override("font_size", 10)
	summary_label.add_theme_color_override("font_color", MUTED)
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(summary_label)

	var access := Label.new()
	access.name = "Access"
	access.add_theme_font_size_override("font_size", 9)
	access.add_theme_color_override("font_color", EMERALD if _scenario_accessible(scenario_id) else GOLD)
	access.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	access.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(access)

	button.pressed.connect(_on_scenario_card_pressed.bind(scenario_id))
	button.focus_entered.connect(_on_scenario_card_focus_entered.bind(scenario_id))
	button.mouse_entered.connect(_on_scenario_card_mouse_entered.bind(button))
	button.mouse_exited.connect(_on_scenario_card_mouse_exited.bind(button))
	_scenario_buttons[scenario_id] = button
	_apply_scenario_card_style(button, false)


func _on_scenario_card_pressed(scenario_id: String) -> void:
	if not _scenario_accessible(scenario_id):
		_scenario_selected_id = ""
		_scenario_status.text = str(_career_progression.call("access_requirement", scenario_id))
		_refresh_scenario_selection()
		_play_ui_sound("ui_error")
		return
	_scenario_selected_id = scenario_id
	_scenario_status.text = "SELECTED · %s" % _scenario_title(scenario_id).to_upper()
	_refresh_scenario_selection()
	_play_ui_sound("ui_click")


func _on_scenario_card_focus_entered(scenario_id: String) -> void:
	if _scenario_accessible(scenario_id):
		_scenario_selected_id = scenario_id
		_scenario_status.text = "SELECTED · %s" % _scenario_title(scenario_id).to_upper()
	else:
		_scenario_selected_id = ""
		_scenario_status.text = str(_career_progression.call("access_requirement", scenario_id))
	_refresh_scenario_selection()


func _on_scenario_card_mouse_entered(button: Button) -> void:
	button.grab_focus()


func _on_scenario_card_mouse_exited(button: Button) -> void:
	_apply_scenario_card_style(button, not _scenario_selected_id.is_empty()
		and button.name == "Scenario_" + _scenario_selected_id)


func _apply_scenario_card_style(button: Button, selected: bool) -> void:
	var normal := _surface_style(EMERALD if selected else MUTED, 0.86 if selected else 0.78)
	if selected:
		normal.set_border_width_all(1)
		normal.border_color = GOLD
	else:
		normal.set_border_width_all(1)
		normal.border_color = Color(MUTED.r, MUTED.g, MUTED.b, 0.25)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.025, 0.08, 0.06, 0.94)
	hover.border_color = EMERALD
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(0.025, 0.08, 0.06, 0.96)
	focus.border_color = GOLD
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("pressed", focus)


func _refresh_scenario_selection() -> void:
	if not is_instance_valid(_scenario_start_button):
		return
	_scenario_start_button.disabled = _scenario_selected_id.is_empty()
	for scenario_id in _scenario_buttons:
		var button := _scenario_buttons[scenario_id] as Button
		var selected: bool = str(scenario_id) == _scenario_selected_id
		_apply_scenario_card_style(button, selected)
		var access := button.get_node_or_null("Content/Access") as Label
		if access != null:
			if _scenario_accessible(str(scenario_id)):
				access.text = "AVAILABLE · SELECT TO SET UP"
				access.add_theme_color_override("font_color", EMERALD)
			else:
				access.text = str(_career_progression.call("access_requirement", str(scenario_id)))
				access.add_theme_color_override("font_color", GOLD)


func _focus_first_available_scenario() -> void:
	for scenario_id in _scenario_buttons:
		if _scenario_accessible(str(scenario_id)):
			(_scenario_buttons[scenario_id] as Button).grab_focus()
			return
	var close_button := get_node_or_null(
		"PPS_Scenario_Modal/ModalRoot/Frame/Content/Header/Close") as Button
	if close_button != null:
		close_button.grab_focus()


func _on_scenario_confirm_pressed() -> void:
	if _scenario_selected_id.is_empty() or not _scenario_accessible(_scenario_selected_id):
		return
	var scenario := _scenario_by_id(_scenario_selected_id)
	if scenario.is_empty():
		return
	var config := ConfigFile.new()
	config.load(ENCOUNTER_CONFIG)
	config.set_value("encounter", "mode", str(scenario.get("mode", "guided")))
	config.set_value("encounter", "level", str(scenario.get("student_level", "foundation")))
	config.set_value("encounter", "scenario_id", _scenario_selected_id)
	config.set_value("encounter", "sandbox_override", false)
	if config.save(ENCOUNTER_CONFIG) != OK:
		_scenario_status.text = "COULD NOT SAVE THE CASE SELECTION. TRY AGAIN."
		_play_ui_sound("ui_error")
		return
	var target := SCENARIO_SELECT_SCENE if _has_career_slot() else NEW_GAME_SCENE
	_close_modal("scenario", false)
	_transition_to(target)


func _scenario_accessible(scenario_id: String) -> bool:
	return _career_progression != null \
		and bool(_career_progression.call("can_access", scenario_id, false))


func _scenario_by_id(scenario_id: String) -> Dictionary:
	for scenario in _scenario_records:
		if str(scenario.get("scenario_id", "")) == scenario_id:
			return scenario
	return {}


func _scenario_title(scenario_id: String) -> String:
	var scenario := _scenario_by_id(scenario_id)
	return str(scenario.get("title", scenario_id))


func _truncate_text(value: String, maximum: int) -> String:
	var cleaned := value.strip_edges().replace("\n", " ")
	if cleaned.length() <= maximum:
		return cleaned
	return cleaned.substr(0, maximum - 1).strip_edges() + "…"


func _open_career_panel() -> void:
	_open_career_overlay()


func _create_modal_shell(modal_name: String, title_text: String,
		subtitle_text: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.name = "PPS_%s_Modal" % modal_name.capitalize()
	layer.layer = 80
	add_child(layer)
	var root := Control.new()
	root.name = "ModalRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)

	var dimmer := ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.004, 0.014, 0.012, 0.78)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.gui_input.connect(_on_modal_dimmer_input.bind(modal_name))
	root.add_child(dimmer)

	var frame := PanelContainer.new()
	frame.name = "Frame"
	frame.anchor_left = 0.055
	frame.anchor_top = 0.055
	frame.anchor_right = 0.945
	frame.anchor_bottom = 0.945
	frame.add_theme_stylebox_override("panel", _modal_frame_style())
	root.add_child(frame)

	var inner := VBoxContainer.new()
	inner.name = "Content"
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	frame.add_child(inner)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 16)
	inner.add_child(header)
	var title_block := VBoxContainer.new()
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.alignment = BoxContainer.ALIGNMENT_CENTER
	title_block.add_theme_constant_override("separation", 3)
	header.add_child(title_block)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GOLD)
	title_block.add_child(title)
	var subtitle := Label.new()
	subtitle.text = subtitle_text
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_block.add_child(subtitle)
	var close := Button.new()
	close.name = "Close"
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(72, 40)
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_modal_button(close, false)
	close.pressed.connect(_close_modal.bind(modal_name))
	header.add_child(close)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 2)
	rule.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.82)
	inner.add_child(rule)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	inner.add_child(body)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 10)
	inner.add_child(footer)
	var status := Label.new()
	status.name = "Status"
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(status)
	var action := Button.new()
	action.name = "Action"
	action.text = "CONTINUE"
	action.custom_minimum_size = Vector2(164, 42)
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_modal_button(action, true)
	footer.add_child(action)
	return {"layer": layer, "root": root, "frame": frame, "body": body,
		"footer": footer, "status": status, "action": action, "close": close}


func _modal_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.008, 0.026, 0.022, 0.97)
	style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.68)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	style.shadow_size = 0
	style.shadow_color = CLEAR
	return style


func _style_modal_button(button: Button, primary: bool) -> void:
	var accent := GOLD if primary else EMERALD
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.018, 0.055, 0.043, 0.82)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.66)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.03, 0.09, 0.068, 0.98)
	hover.border_color = accent
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.02, 0.035, 0.03, 0.48)
	disabled.border_color = Color(MUTED.r, MUTED.g, MUTED.b, 0.22)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("pressed", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.25))
	button.add_theme_font_size_override("font_size", 11)
	button.focus_mode = Control.FOCUS_ALL


func _surface_style(accent: Color, alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.034, 0.028, alpha)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.34)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	style.shadow_size = 0
	style.shadow_color = CLEAR
	return style


func _keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.032, 0.027, 0.78)
	style.border_color = Color(MUTED.r, MUTED.g, MUTED.b, 0.30)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	style.shadow_size = 0
	return style


func _on_modal_dimmer_input(event: InputEvent, modal_name: String) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_close_modal(modal_name)


func _close_modal(modal_name: String, restore_focus: bool = true) -> void:
	match modal_name:
		"scenario":
			if is_instance_valid(_scenario_layer):
				_scenario_layer.queue_free()
			_scenario_layer = null
			_scenario_grid = null
			_scenario_status = null
			_scenario_start_button = null
			_scenario_buttons.clear()
	if restore_focus and is_instance_valid(_focus_before_overlay):
		_focus_before_overlay.call_deferred("grab_focus")
	elif restore_focus and is_instance_valid(_continue_button):
		_continue_button.call_deferred("grab_focus")
	_focus_before_overlay = null
	_play_ui_sound("ui_panel_close")


func _on_formulary_pressed() -> void:
	if _transitioning:
		return
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.call("open_formulary")
		return
	_focus_before_overlay = get_viewport().gui_get_focus_owner() as Control
	var overlay := FormularyOverlayScene.instantiate() as CanvasLayer
	overlay.name = "FormularyOverlay"
	overlay.layer = 100
	overlay.set("open_on_ready", false)
	overlay.set("pause_tree_on_open", false)
	overlay.set("demo_regimen_on_ready", false)
	_formulary_overlay = overlay
	add_child(overlay)
	overlay.connect("formulary_closed", Callable(self, "_on_formulary_closed"))
	overlay.call("open_formulary")


func _on_formulary_closed() -> void:
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.queue_free()
	_formulary_overlay = null
	if is_instance_valid(_focus_before_overlay):
		_focus_before_overlay.call_deferred("grab_focus")
	else:
		_continue_button.call_deferred("grab_focus")
	_focus_before_overlay = null


func _has_career_slot() -> bool:
	if not FileAccess.file_exists(CAREER_SLOTS_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAREER_SLOTS_PATH))
	if not parsed is Array:
		return false
	var slots: Array = parsed
	return not slots.is_empty() and slots.back() is Dictionary


func _transition_to(scene_path: String) -> void:
	if not _try_start_transition():
		return
	_play_ui_sound("ui_confirm")
	await MenuStyle.transition_to(get_tree(), scene_path)


func _try_start_transition() -> bool:
	if _transitioning:
		return false
	_transitioning = true
	for button in _navigation_buttons:
		button.disabled = true
	return true


func _continue() -> void:
	if not _try_start_transition():
		return
	_play_ui_sound("ui_confirm")
	await MenuStyle.transition_to(get_tree(), DUTY_DESK_SCENE)


func _on_continue_pressed() -> void:
	_continue()


func _play_ui_sound(cue_id: String) -> void:
	if is_instance_valid(_audio_kit) and _audio_kit.has_method("play"):
		_audio_kit.call("play", cue_id)
