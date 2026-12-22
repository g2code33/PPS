extends Control
## Main PPS menu: shared cinematic pharmacy backdrop, accessible navigation,
## responsive dashboard cards, and safe links into the existing game flows.

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const BentoCardScript := preload("res://scripts/ui/bento_card.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const FormularyOverlayScene := preload("res://scenes/ui/formulary_overlay.tscn")
const FormularyOverlayScript := preload("res://scripts/ui/formulary_overlay.gd")

const PLAY := "res://scenes/ui/play_menu.tscn"
const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"
const TUTORIAL := "res://scenes/ui/help.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"
const CREDITS := "res://scenes/ui/credits_screen.tscn"
## Direct F6-capable 3D shift with the interactive prescription station.
const SHIFT_SCENE_PATH := "res://scenes/gameplay/pharmacy_play.tscn"
const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const ENCOUNTER_CONFIG := "user://pps_encounter.cfg"
const CAREER_SLOTS_PATH := "user://pps_career_slots.json"

const TAB_NAMES := ["HOME", "SHIFTS", "INVENTORY", "ANALYTICS"]
const TAB_HINTS := [
	"HOME",
	"Open PLAY to continue a saved practice or set up a new shift.",
	"Inventory is available inside an active pharmacy shift.",
	"Open PROGRESS to review available practice results.",
]
const NAV_ICONS := {
	"Play": "res://assets/ui/icons/icon_continue.svg",
	"Tutorial": "res://assets/ui/icons/icon_help.svg",
	"Progress": "res://assets/ui/icons/icon_progress.svg",
	"Settings": "res://assets/ui/icons/icon_settings.svg",
	"Credits": "res://assets/ui/icons/icon_info.svg",
	"ExitGame": "res://assets/ui/icons/icon_quit.svg",
}

@onready var _play_button: Button = $MenuColumn/Play
@onready var _menu_column: VBoxContainer = $MenuColumn
@onready var _menu_glass: Panel = $MenuGlass
@onready var _brand_logo: TextureRect = $BrandLogo
@onready var _brand_subtitle: Label = $BrandSubtitle
@onready var _learning_panel: Control = $LearningPanel
@onready var _controls_hint: HBoxContainer = $ControlsHint
@onready var _audio_kit: Node = $AudioKit
@onready var _formulary_button: Button = $FormularyButton
@onready var _shift_scene_button: Button = $ShiftSceneButton

var _top_bar: PanelContainer
var _tabs_row: HBoxContainer
var _tabs: Array[Button] = []
var _tab_group: ButtonGroup
var _selected_tab := 0
var _profile_button: Button
var _profile_avatar: PanelContainer
var _profile_title: Label
var _profile_subtitle: Label
var _profile_xp: ProgressBar
var _career_day_label: Label
var _action_visuals: Dictionary = {}
var _daily_challenge_title: Label
var _daily_challenge_subtitle: Label
var _daily_challenge_progress: ProgressBar
var _save_manager: Node
var _audio_manager: Node
var _bento_row: HBoxContainer
var _feature_cards: Dictionary = {}
var _disclaimer: Label
var _credits_link: Button
var _key_prompts: HBoxContainer
var _notice_panel: PanelContainer
var _notice_label: Label
var _notice_tween: Tween
var _focus_tweens: Dictionary = {}
var _formulary_overlay: CanvasLayer
var _focus_before_formulary: Control
var _transitioning := false


func _ready() -> void:
	_audio_manager = get_node_or_null("/root/PharmacyAudio")
	_save_manager = get_node_or_null("/root/SaveManager")
	UiSettings.apply_ui_scale(get_tree())
	_ensure_tab_actions()
	FormularyOverlayScript.ensure_toggle_action()
	_build_dashboard()
	_style_menu()
	_connect_menu_actions()
	if _save_manager != null:
		var profile_callback := Callable(self, "_on_profile_updated")
		if _save_manager.has_signal("profile_updated") \
				and not _save_manager.is_connected("profile_updated", profile_callback):
			_save_manager.connect("profile_updated", profile_callback)
		_refresh_career_profile(_save_manager.call("get_profile"))
	resized.connect(_layout_menu)
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()
	_play_button.grab_focus()
	_refresh_action_visuals()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("tab_next"):
		_cycle_tab(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tab_prev"):
		_cycle_tab(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if bool(_learning_panel.call("is_open")):
			_learning_panel.call("close_panel")
			_play_ui_sound("ui_back")
			($MenuColumn/Tutorial as Button).call_deferred("grab_focus")
		else:
			_on_exit_game_pressed()


func _build_dashboard() -> void:
	_build_action_visuals()
	_build_top_tabs()
	_build_profile()
	_build_bento_cards()
	_build_footer()
	_build_notice()


func _build_action_visuals() -> void:
	# The Button text keeps its established API/node contract for callers and UI
	# tests. These child labels provide the revised on-screen copy without
	# replacing the original controls or their input wiring.
	var actions := [
		["Play", "01", "ENTER PHARMACY", "CONTINUE A SAVED SHIFT OR SET UP A NEW ONE"],
		["Tutorial", "02", "LEARNING MODES", "CHOOSE A CASE AND CHALLENGE INLINE"],
		["Progress", "03", "FORMULARY & CLINICAL DATA", "MEDICINES · MONOGRAPHS · INTERACTIONS"],
		["Settings", "04", "CAMERA & SETTINGS", "DISPLAY · CONTROLS · ACCESSIBILITY"],
		["ExitGame", "05", "QUIT", "LEAVE THE PRACTICE"],
	]
	for action in actions:
		var button := get_node("MenuColumn/" + str(action[0])) as Button
		if button == null:
			continue
		var content := HBoxContainer.new()
		content.name = "ActionContent"
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 8.0
		content.offset_right = -8.0
		content.offset_top = 0.0
		content.offset_bottom = 0.0
		content.add_theme_constant_override("separation", 12)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)

		var number := Label.new()
		number.name = "ActionNumber"
		number.text = str(action[1])
		number.custom_minimum_size.x = 24.0
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_font_size_override("font_size", 10)
		number.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(number)

		var copy := VBoxContainer.new()
		copy.name = "ActionCopy"
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_theme_constant_override("separation", 1)
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(copy)

		var title := Label.new()
		title.name = "ActionTitle"
		title.text = str(action[2])
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(title)

		var subtitle := Label.new()
		subtitle.name = "ActionSubtitle"
		subtitle.text = str(action[3])
		subtitle.add_theme_font_size_override("font_size", 8)
		subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(subtitle)

		var arrow := Label.new()
		arrow.name = "ActionArrow"
		arrow.text = "›"
		arrow.add_theme_font_size_override("font_size", 24)
		arrow.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(arrow)

		# Preserve the legacy text value while letting the custom composition own
		# the rendered row. The tooltip provides the new descriptive action name.
		var invisible_text := Color(0, 0, 0, 0)
		for state in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, invisible_text)
		button.icon = null
		button.tooltip_text = "%s — %s" % [str(action[2]), str(action[3])]
		button.custom_minimum_size.y = 56.0
		_action_visuals[button.name] = {"title": title, "subtitle": subtitle, "number": number}

	var credits := $MenuColumn/Credits as Button
	credits.visible = false
	credits.tooltip_text = "View contributors from the footer Credits link."


func _build_top_tabs() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_top_bar)

	_tabs_row = HBoxContainer.new()
	_tabs_row.name = "Tabs"
	_tabs_row.add_theme_constant_override("separation", 3)
	_top_bar.add_child(_tabs_row)

	_tab_group = ButtonGroup.new()
	_tab_group.allow_unpress = false
	for index in TAB_NAMES.size():
		var tab := Button.new()
		tab.name = "Tab" + TAB_NAMES[index].capitalize()
		tab.text = TAB_NAMES[index]
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.button_pressed = index == 0
		tab.custom_minimum_size = Vector2(70.0, 44.0)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_ALL
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.add_theme_font_size_override("font_size", 10)
		tab.tooltip_text = "Select the %s dashboard section." % TAB_NAMES[index].capitalize()
		tab.pressed.connect(_on_tab_pressed.bind(index))
		tab.focus_entered.connect(_on_menu_control_focus_entered.bind(tab))
		tab.focus_exited.connect(_animate_control.bind(tab, false))
		tab.mouse_entered.connect(_on_control_mouse_entered.bind(tab))
		_tabs_row.add_child(tab)
		_tabs.append(tab)


func _build_profile() -> void:
	_profile_button = Button.new()
	_profile_button.name = "ProfileButton"
	_profile_button.text = ""
	_profile_button.custom_minimum_size = Vector2(250.0, 64.0)
	_profile_button.focus_mode = Control.FOCUS_ALL
	_profile_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_profile_button.tooltip_text = "Review your saved pharmacist profile and practice progress."
	add_child(_profile_button)

	var row := HBoxContainer.new()
	row.name = "ProfileContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12.0
	row.offset_right = -12.0
	row.offset_top = 8.0
	row.offset_bottom = -8.0
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_button.add_child(row)

	_profile_avatar = PanelContainer.new()
	_profile_avatar.name = "Avatar"
	_profile_avatar.custom_minimum_size = Vector2(42.0, 42.0)
	_profile_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avatar_text := Label.new()
	avatar_text.text = "Rx"
	avatar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar_text.add_theme_font_size_override("font_size", 13)
	avatar_text.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	avatar_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_avatar.add_child(avatar_text)
	row.add_child(_profile_avatar)

	var identity := VBoxContainer.new()
	identity.name = "Identity"
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 2)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(identity)

	_profile_title = Label.new()
	_profile_title.name = "ProfileTitle"
	_profile_title.text = "DR. MENSAH"
	_profile_title.add_theme_font_size_override("font_size", 12)
	_profile_title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_title)

	_profile_subtitle = Label.new()
	_profile_subtitle.name = "ProfileSubtitle"
	_profile_subtitle.text = "LVL 14 · SENIOR PHARMACIST"
	_profile_subtitle.add_theme_font_size_override("font_size", 9)
	_profile_subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_profile_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_profile_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_subtitle)

	_profile_xp = ProgressBar.new()
	_profile_xp.name = "ProfileXP"
	_profile_xp.custom_minimum_size = Vector2(0.0, 4.0)
	_profile_xp.min_value = 0.0
	_profile_xp.max_value = 100.0
	_profile_xp.show_percentage = false
	_profile_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_xp.value_changed.connect(_on_profile_xp_progress_changed)
	identity.add_child(_profile_xp)

	var chevron := Label.new()
	chevron.name = "Chevron"
	chevron.text = "›"
	chevron.add_theme_font_size_override("font_size", 22)
	chevron.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chevron)

	_profile_button.focus_entered.connect(_on_menu_control_focus_entered.bind(_profile_button))
	_profile_button.focus_exited.connect(_animate_control.bind(_profile_button, false))
	_profile_button.mouse_entered.connect(_on_control_mouse_entered.bind(_profile_button))


func _build_bento_cards() -> void:
	_bento_row = HBoxContainer.new()
	_bento_row.name = "BentoRow"
	_bento_row.add_theme_constant_override("separation", 8)
	_bento_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_bento_row)

	_add_bento_card(
		"career_shift", "CAREER SHIFT", "Continue or start a practice",
		"Open the existing PLAY flow for your next shift.", true)
	_add_bento_card(
		"new_practice", "NEW PRACTICE", "Set up a new scenario",
		"Choose a career path, case and challenge level.", false)
	_add_bento_card(
		"progress", "LEARNING RECORD", "Review your practice",
		"Educational simulation only — not a diagnostic service or accredited training.", false)
	_add_bento_card(
		"daily_challenge", "TODAY'S GOAL", "Complete 15 prescriptions",
		"0 / 15 verified today.", false)


func _add_bento_card(
		id: String,
		tag: String,
		title: String,
		subtitle: String,
		featured: bool
) -> void:
	var card := BentoCardScript.new() as Button
	if card == null:
		push_error("MainMenu: could not instantiate the Bento card script.")
		return
	card.call("setup", id, tag, title, subtitle, 220.0, featured)
	var card_body := card.get_node("Body") as VBoxContainer
	if id == "career_shift":
		_career_day_label = Label.new()
		_career_day_label.name = "CareerDayLabel"
		_career_day_label.text = "CAREER DAY 01 · 0 SHIFTS COMPLETED"
		_career_day_label.add_theme_font_size_override("font_size", 9)
		_career_day_label.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		_career_day_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_body.add_child(_career_day_label)
	elif id == "daily_challenge":
		_daily_challenge_title = card.get_node("Body/Title") as Label
		_daily_challenge_subtitle = card.get_node("Body/Subtitle") as Label
		_daily_challenge_progress = ProgressBar.new()
		_daily_challenge_progress.name = "DailyChallengeProgress"
		_daily_challenge_progress.custom_minimum_size = Vector2(0.0, 7.0)
		_daily_challenge_progress.min_value = 0.0
		_daily_challenge_progress.max_value = 15.0
		_daily_challenge_progress.value = 0.0
		_daily_challenge_progress.show_percentage = false
		_daily_challenge_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var progress_background := StyleBoxFlat.new()
		progress_background.bg_color = Color(0.02, 0.045, 0.035, 0.96)
		progress_background.set_corner_radius_all(4)
		var progress_fill := StyleBoxFlat.new()
		progress_fill.bg_color = ThemeFactory.COL_EMERALD
		progress_fill.set_corner_radius_all(4)
		_daily_challenge_progress.add_theme_stylebox_override("background", progress_background)
		_daily_challenge_progress.add_theme_stylebox_override("fill", progress_fill)
		_daily_challenge_progress.value_changed.connect(_on_daily_challenge_progress_value_changed)
		card_body.add_child(_daily_challenge_progress)
	card.connect("card_clicked", Callable(self, "_on_bento_card_clicked"))
	card.focus_entered.connect(_on_menu_control_focus_entered.bind(card))
	_bento_row.add_child(card)
	_feature_cards[id] = card


func _on_profile_updated(profile: Dictionary) -> void:
	_refresh_career_profile(profile)


func _on_daily_challenge_progress_value_changed(_value: float) -> void:
	# The progress bar is presentation-only; only completed shifts can update it.
	pass


func _on_profile_xp_progress_changed(_value: float) -> void:
	# XP is driven by the saved profile, never by direct user input.
	pass


func _refresh_career_profile(profile: Dictionary) -> void:
	var pharmacist_name := str(profile.get("pharmacist_name", "DR. MENSAH")).strip_edges()
	if pharmacist_name.is_empty():
		pharmacist_name = "DR. MENSAH"
	var level := maxi(1, int(profile.get("level", 1)))
	var rank := str(_save_manager.call("get_rank_title", level)) \
		if _save_manager != null else "SENIOR PHARMACIST"
	var credits := maxi(0, int(profile.get("credits", 0)))
	if is_instance_valid(_profile_title):
		_profile_title.text = pharmacist_name.to_upper()
	var xp := maxi(0, int(profile.get("current_xp", 0)))
	var xp_goal := maxi(1, int(profile.get("xp_per_level", 1)))
	if is_instance_valid(_profile_subtitle):
		_profile_subtitle.text = "LVL %02d · %s" % [level, rank]
	if is_instance_valid(_profile_xp):
		_profile_xp.max_value = xp_goal
		_profile_xp.value = clampi(xp, 0, xp_goal)
		_profile_xp.tooltip_text = "LEVEL XP %d / %d · %d CREDITS · %d SHIFTS" % [
			xp, xp_goal, credits, maxi(0, int(profile.get("shifts_completed", 0)))]
	if is_instance_valid(_career_day_label):
		_career_day_label.text = "CAREER DAY %02d · %d SHIFTS COMPLETED" % [
			maxi(1, int(profile.get("shift_day", 1))),
			maxi(0, int(profile.get("shifts_completed", 0)))
		]
	var challenge_goal := maxi(1, int(profile.get("daily_challenge_goal", 15)))
	var challenge_progress := clampi(
		int(profile.get("daily_challenge_progress", 0)), 0, challenge_goal)
	if is_instance_valid(_daily_challenge_title):
		_daily_challenge_title.text = "Verify %d prescriptions" % challenge_goal
	if is_instance_valid(_daily_challenge_subtitle):
		_daily_challenge_subtitle.text = "%d / %d verified today" % [
			challenge_progress, challenge_goal]
	if is_instance_valid(_daily_challenge_progress):
		_daily_challenge_progress.max_value = challenge_goal
		_daily_challenge_progress.value = challenge_progress


func _build_footer() -> void:
	_controls_hint.add_theme_constant_override("separation", 10)
	_controls_hint.mouse_filter = Control.MOUSE_FILTER_PASS

	_disclaimer = Label.new()
	_disclaimer.name = "Disclaimer"
	_disclaimer.text = "Educational simulation only — not a diagnostic service or accredited training."
	_disclaimer.add_theme_font_size_override("font_size", 9)
	_disclaimer.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_disclaimer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_hint.add_child(_disclaimer)

	_credits_link = Button.new()
	_credits_link.name = "CreditsLink"
	_credits_link.text = "CREDITS"
	_credits_link.custom_minimum_size = Vector2(72.0, 44.0)
	_credits_link.focus_mode = Control.FOCUS_ALL
	_credits_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_credits_link.add_theme_font_size_override("font_size", 9)
	_credits_link.tooltip_text = "View contributors and acknowledgements."
	_credits_link.pressed.connect(_on_credits_pressed)
	_credits_link.focus_entered.connect(_on_menu_control_focus_entered.bind(_credits_link))
	_credits_link.focus_exited.connect(_animate_control.bind(_credits_link, false))
	_credits_link.mouse_entered.connect(_on_control_mouse_entered.bind(_credits_link))
	_controls_hint.add_child(_credits_link)

	var spacer := Control.new()
	spacer.name = "FooterSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_hint.add_child(spacer)

	_key_prompts = HBoxContainer.new()
	_key_prompts.name = "KeyPrompts"
	_key_prompts.add_theme_constant_override("separation", 10)
	_key_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_hint.add_child(_key_prompts)
	for prompt in [
		["ENTER", "SELECT"],
		["Q / E", "SWITCH TABS · LB / RB"],
		["↑  ↓", "NAVIGATE"],
		["ESC", "EXIT"],
	]:
		_key_prompts.add_child(_make_key_prompt(str(prompt[0]), str(prompt[1])))


func _make_key_prompt(key_text: String, action_text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.add_theme_constant_override("separation", 5)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var keycap := PanelContainer.new()
	keycap.name = "Keycap"
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_label := Label.new()
	key_label.name = "KeyLabel"
	key_label.text = key_text
	key_label.add_theme_font_size_override("font_size", 8)
	key_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_child(key_label)
	prompt.add_child(keycap)

	var label := Label.new()
	label.name = "ActionLabel"
	label.text = action_text
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_child(label)
	return prompt


func _build_notice() -> void:
	_notice_panel = PanelContainer.new()
	_notice_panel.name = "SectionNotice"
	_notice_panel.visible = false
	_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_label = Label.new()
	_notice_label.name = "Message"
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.add_theme_font_size_override("font_size", 11)
	_notice_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_panel.add_child(_notice_label)
	add_child(_notice_panel)


func _style_menu() -> void:
	MenuStyle.apply(self)

	# Keep the compatibility node path but remove the old modal slab entirely.
	# The backdrop's left-edge gradient now supplies contrast without hiding the
	# shelves, counter, or pharmacist.
	var clear_glass := StyleBoxFlat.new()
	clear_glass.bg_color = Color(0, 0, 0, 0)
	clear_glass.set_border_width_all(0)
	clear_glass.shadow_size = 0
	clear_glass.shadow_color = Color(0, 0, 0, 0)
	_menu_glass.add_theme_stylebox_override("panel", clear_glass)
	_brand_subtitle.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)

	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		MenuStyle.style_reference_row(button)
		button.focus_mode = Control.FOCUS_ALL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = null
		button.add_theme_font_size_override("font_size", 18)
		var invisible_text := Color(0, 0, 0, 0)
		for state in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, invisible_text)
		button.add_theme_color_override("font_outline_color", invisible_text)
		button.add_theme_constant_override("outline_size", 0)

	if _learning_panel.has_method("apply_pharmacy_style"):
		_learning_panel.call("apply_pharmacy_style")
	_refresh_action_visuals()

	MenuStyle.style_reference_row(_formulary_button)
	_formulary_button.focus_mode = Control.FOCUS_ALL
	_formulary_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_formulary_button.add_theme_font_size_override("font_size", 11)
	_formulary_button.tooltip_text = "Open the clinical formulary and drug interaction checker."
	MenuStyle.style_reference_row(_shift_scene_button)
	_shift_scene_button.focus_mode = Control.FOCUS_ALL
	_shift_scene_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shift_scene_button.add_theme_font_size_override("font_size", 11)
	_shift_scene_button.tooltip_text = "Enter the 3D pharmacy shift with the interactive prescription station."
	_style_top_bar()
	_style_profile()
	_style_footer()
	_style_notice()
	for card in _feature_cards.values():
		if is_instance_valid(card):
			card.call("apply_pps_style")


func _refresh_action_visuals() -> void:
	for action_name in _action_visuals.keys():
		var button := get_node_or_null("MenuColumn/" + str(action_name)) as Button
		var visual: Dictionary = _action_visuals[action_name]
		if button == null:
			continue
		var active := button.has_focus()
		var title := visual.get("title") as Label
		var subtitle := visual.get("subtitle") as Label
		var number := visual.get("number") as Label
		var arrow := button.get_node_or_null("ActionContent/ActionArrow") as Label
		if title != null:
			title.add_theme_color_override("font_color",
				ThemeFactory.COL_GOLD if active else ThemeFactory.COL_TEXT_PRIMARY)
		if subtitle != null:
			subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		if number != null:
			number.add_theme_color_override("font_color",
				ThemeFactory.COL_GOLD if active else ThemeFactory.COL_EMERALD)
		if arrow != null:
			arrow.add_theme_color_override("font_color",
				ThemeFactory.COL_GOLD if active else ThemeFactory.COL_TEXT_MUTED)


func _style_top_bar() -> void:
	var panel := ThemeFactory.create_glass_panel(9)
	panel.content_margin_left = 5.0
	panel.content_margin_right = 5.0
	panel.content_margin_top = 3.0
	panel.content_margin_bottom = 3.0
	_top_bar.add_theme_stylebox_override("panel", panel)

	var resting := ThemeFactory.create_tab_style(false)
	var active := ThemeFactory.create_tab_style(true)
	for tab in _tabs:
		tab.add_theme_stylebox_override("normal", resting)
		tab.add_theme_stylebox_override("hover", active)
		tab.add_theme_stylebox_override("pressed", active)
		tab.add_theme_stylebox_override("focus", active)
		tab.add_theme_stylebox_override("disabled", resting)
		tab.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		tab.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
		tab.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
		tab.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_profile() -> void:
	var resting := ThemeFactory.create_glass_panel(9)
	resting.content_margin_left = 10.0
	resting.content_margin_right = 10.0
	resting.content_margin_top = 6.0
	resting.content_margin_bottom = 6.0
	var active := ThemeFactory.create_glass_panel(9, true)
	active.bg_color = ThemeFactory.COL_BG_HOVER
	active.border_color = ThemeFactory.COL_GOLD
	active.set_border_width_all(1)
	active.content_margin_left = 10.0
	active.content_margin_right = 10.0
	active.content_margin_top = 6.0
	active.content_margin_bottom = 6.0
	_profile_button.add_theme_stylebox_override("normal", resting)
	_profile_button.add_theme_stylebox_override("hover", active)
	_profile_button.add_theme_stylebox_override("pressed", active)
	_profile_button.add_theme_stylebox_override("focus", active)
	_profile_button.add_theme_stylebox_override("disabled", resting)
	_profile_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)

	var avatar_style := StyleBoxFlat.new()
	avatar_style.bg_color = Color(0.10, 0.20, 0.15, 0.96)
	avatar_style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.72)
	avatar_style.set_border_width_all(1)
	avatar_style.set_corner_radius_all(24)
	_profile_avatar.add_theme_stylebox_override("panel", avatar_style)

	var xp_background := StyleBoxFlat.new()
	xp_background.bg_color = Color(0.0, 0.0, 0.0, 0.42)
	xp_background.set_corner_radius_all(3)
	xp_background.set_border_width_all(0)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = ThemeFactory.COL_GOLD
	xp_fill.set_corner_radius_all(3)
	xp_fill.set_border_width_all(0)
	_profile_xp.add_theme_stylebox_override("background", xp_background)
	_profile_xp.add_theme_stylebox_override("fill", xp_fill)


func _style_footer() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	normal.set_border_width_all(0)
	normal.set_corner_radius_all(5)
	var active := StyleBoxFlat.new()
	active.bg_color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.18)
	active.border_color = ThemeFactory.COL_BORDER_SUBTLE
	active.set_border_width_all(1)
	active.set_corner_radius_all(5)
	_credits_link.add_theme_stylebox_override("normal", normal)
	_credits_link.add_theme_stylebox_override("hover", active)
	_credits_link.add_theme_stylebox_override("focus", active)
	_credits_link.add_theme_stylebox_override("pressed", active)
	_credits_link.add_theme_stylebox_override("disabled", normal)
	_credits_link.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_credits_link.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	_credits_link.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)
	_credits_link.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD)
	_disclaimer.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)

	for prompt in _key_prompts.get_children():
		var keycap := prompt.get_node("Keycap") as PanelContainer
		keycap.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
		(keycap.get_node("KeyLabel") as Label).add_theme_color_override(
			"font_color", ThemeFactory.COL_TEXT_PRIMARY)
		(prompt.get_node("ActionLabel") as Label).add_theme_color_override(
			"font_color", ThemeFactory.COL_TEXT_MUTED)


func _style_notice() -> void:
	var style := ThemeFactory.create_glass_panel(8, true)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_notice_panel.add_theme_stylebox_override("panel", style)


func _connect_menu_actions() -> void:
	_play_button.pressed.connect(_on_play_pressed)
	($MenuColumn/Tutorial as Button).pressed.connect(_on_tutorial_pressed)
	# The visible third action is the clinical formulary. Progress remains
	# available from the profile pill and the learning-record bento card.
	($MenuColumn/Progress as Button).pressed.connect(_on_formulary_pressed)
	_formulary_button.pressed.connect(_on_formulary_pressed)
	if _learning_panel.has_signal("learning_started"):
		_learning_panel.connect("learning_started", Callable(self, "_on_learning_started"))
	if _learning_panel.has_signal("close_requested"):
		_learning_panel.connect("close_requested", Callable(self, "_on_learning_panel_closed"))
	if _learning_panel.has_signal("guide_requested"):
		_learning_panel.connect("guide_requested", Callable(self, "_on_learning_guide_requested"))
	_shift_scene_button.pressed.connect(_on_shift_scene_pressed)
	($MenuColumn/Settings as Button).pressed.connect(_on_settings_pressed)
	($MenuColumn/Credits as Button).pressed.connect(_on_credits_pressed)
	($MenuColumn/ExitGame as Button).pressed.connect(_on_exit_game_pressed)
	_profile_button.pressed.connect(_on_progress_pressed)

	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		button.focus_entered.connect(_on_menu_control_focus_entered.bind(button))
		button.focus_exited.connect(_animate_control.bind(button, false))
		button.mouse_entered.connect(_on_control_mouse_entered.bind(button))
	_formulary_button.focus_entered.connect(_on_menu_control_focus_entered.bind(_formulary_button))
	_formulary_button.focus_exited.connect(_animate_control.bind(_formulary_button, false))
	_formulary_button.mouse_entered.connect(_on_control_mouse_entered.bind(_formulary_button))
	_shift_scene_button.focus_entered.connect(_on_menu_control_focus_entered.bind(_shift_scene_button))
	_shift_scene_button.focus_exited.connect(_animate_control.bind(_shift_scene_button, false))
	_shift_scene_button.mouse_entered.connect(_on_control_mouse_entered.bind(_shift_scene_button))


func _configure_focus() -> void:
	var rows: Array[Button] = []
	for child in _menu_column.get_children():
		if child is Button and (child as Button).visible:
			rows.append(child as Button)
	if rows.is_empty():
		return
	for index in rows.size():
		var previous := rows[(index - 1 + rows.size()) % rows.size()]
		var following := rows[(index + 1) % rows.size()]
		rows[index].focus_neighbor_top = rows[index].get_path_to(previous)
		rows[index].focus_neighbor_bottom = rows[index].get_path_to(following)
		rows[index].focus_neighbor_left = NodePath()
		rows[index].focus_neighbor_right = NodePath()
	for tab in _tabs:
		tab.focus_neighbor_left = NodePath()
		tab.focus_neighbor_right = NodePath()
	_profile_button.focus_neighbor_left = NodePath()
	_profile_button.focus_neighbor_bottom = NodePath()
	var visible_cards: Array[Button] = []
	for card_id in ["career_shift", "new_practice", "progress", "daily_challenge"]:
		var card := _feature_cards.get(card_id) as Button
		if card == null:
			continue
		card.focus_neighbor_left = NodePath()
		card.focus_neighbor_right = NodePath()
		card.focus_neighbor_top = NodePath()
		card.focus_neighbor_bottom = NodePath()
		if card.visible and _bento_row.visible:
			visible_cards.append(card)
	_credits_link.focus_neighbor_top = NodePath()

	if _top_bar.visible and not _tabs.is_empty():
		for index in _tabs.size():
			if index > 0:
				_tabs[index].focus_neighbor_left = _tabs[index].get_path_to(_tabs[index - 1])
			else:
				_tabs[index].focus_neighbor_left = _tabs[index].get_path_to(_play_button)
			if index + 1 < _tabs.size():
				_tabs[index].focus_neighbor_right = _tabs[index].get_path_to(_tabs[index + 1])
			elif _profile_button.visible:
				_tabs[index].focus_neighbor_right = _tabs[index].get_path_to(_profile_button)
		_tabs[0].focus_neighbor_bottom = _tabs[0].get_path_to(_play_button)
		rows[0].focus_neighbor_top = rows[0].get_path_to(_tabs[0])
		for row in rows:
			row.focus_neighbor_right = row.get_path_to(_tabs[0])
		if _profile_button.visible:
			_profile_button.focus_neighbor_left = _profile_button.get_path_to(_tabs[_tabs.size() - 1])

	var first_card := _feature_cards.get("career_shift") as Button
	for index in visible_cards.size():
		var card := visible_cards[index]
		card.focus_neighbor_left = card.get_path_to(
			visible_cards[index - 1] if index > 0 else _play_button)
		if index + 1 < visible_cards.size():
			card.focus_neighbor_right = card.get_path_to(visible_cards[index + 1])
		elif _profile_button.visible:
			card.focus_neighbor_right = card.get_path_to(_profile_button)
		if index == 0:
			card.focus_neighbor_top = card.get_path_to(
				_tabs[0] if _top_bar.visible and not _tabs.is_empty() else _play_button)
	if not visible_cards.is_empty():
		rows[rows.size() - 1].focus_neighbor_bottom = rows[rows.size() - 1].get_path_to(
			visible_cards[0])
		if first_card != null and first_card.visible and _profile_button.visible:
			_profile_button.focus_neighbor_bottom = _profile_button.get_path_to(first_card)
		if _credits_link.visible:
			var bottom_card: Button = visible_cards.back()
			bottom_card.focus_neighbor_bottom = bottom_card.get_path_to(_credits_link)
			_credits_link.focus_neighbor_top = _credits_link.get_path_to(bottom_card)
	var shift_left: Control = _tabs.back() if _top_bar.visible and not _tabs.is_empty() else _play_button
	var shift_top: Control = _profile_button if _profile_button.visible else shift_left
	var shift_right: Control = _profile_button if _profile_button.visible else _formulary_button
	_shift_scene_button.focus_neighbor_left = _shift_scene_button.get_path_to(shift_left)
	_shift_scene_button.focus_neighbor_right = _shift_scene_button.get_path_to(shift_right)
	_shift_scene_button.focus_neighbor_top = _shift_scene_button.get_path_to(shift_top)
	_shift_scene_button.focus_neighbor_bottom = _shift_scene_button.get_path_to(_formulary_button)
	_formulary_button.focus_neighbor_left = _formulary_button.get_path_to(_shift_scene_button)
	_formulary_button.focus_neighbor_right = _formulary_button.get_path_to(
		_profile_button if _profile_button.visible else _shift_scene_button)
	_formulary_button.focus_neighbor_top = _formulary_button.get_path_to(_shift_scene_button)
	_formulary_button.focus_neighbor_bottom = _formulary_button.get_path_to(
		_credits_link if _credits_link.visible else _play_button)
	if _profile_button.visible:
		_profile_button.focus_neighbor_bottom = _profile_button.get_path_to(_shift_scene_button)


func _layout_menu() -> void:
	if not is_inside_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	var screen := size
	var learning_open := bool(_learning_panel.call("is_open"))
	if _learning_panel.has_method("configure_viewport"):
		_learning_panel.call("configure_viewport", screen)
	var compact_learning_overlay := learning_open and (screen.x < 720.0 or screen.y < 480.0)
	_learning_panel.z_index = 10 if compact_learning_overlay else 0
	var margin := clampf(minf(screen.x * 0.035, screen.y * 0.055), 18.0, 46.0)
	var left_width := minf(354.0, maxf(244.0, screen.x * 0.285))
	left_width = minf(left_width, maxf(220.0, screen.x - margin * 2.0))
	var compact := screen.y < 620.0 or screen.x < 1080.0
	var very_compact := screen.y < 480.0
	var row_height := 54.0
	var row_gap := 4.0
	if compact:
		row_height = 48.0 if screen.y >= 500.0 else 44.0
		row_gap = 2.0

	# MenuGlass remains as a compatibility node, but its StyleBox is transparent;
	# the image and the backdrop's left vignette now do the composition work.
	_menu_glass.visible = not compact_learning_overlay
	_menu_glass.position = Vector2(margin, margin)
	_menu_glass.size = Vector2(left_width, maxf(120.0, screen.y - margin * 2.0))

	var logo_height := clampf(screen.y * 0.19, 88.0, 138.0)
	if very_compact:
		logo_height = 54.0
	_brand_logo.visible = screen.y >= 360.0 and not compact_learning_overlay
	_brand_logo.position = Vector2(margin + 5.0, maxf(8.0, margin * 0.28))
	_brand_logo.size = Vector2(minf(292.0, left_width - 12.0), logo_height)
	_brand_subtitle.visible = screen.y >= 420.0 and screen.x >= 600.0 \
		and not compact_learning_overlay
	_brand_subtitle.position = Vector2(margin + 14.0,
		_brand_logo.position.y + logo_height - 3.0)
	_brand_subtitle.size = Vector2(maxf(180.0, left_width - 18.0), 22.0)
	_brand_subtitle.add_theme_font_size_override("font_size", 10 if compact else 11)

	var inner_width := maxf(180.0, left_width - 24.0)
	var menu_top := _brand_logo.position.y + logo_height + 34.0
	if _brand_subtitle.visible:
		menu_top = _brand_subtitle.position.y + 26.0
	if not _brand_logo.visible:
		menu_top = margin + 42.0
	if very_compact:
		menu_top = margin + (logo_height + 4.0 if _brand_logo.visible else 12.0)
	var visible_action_count := 0
	for child in _menu_column.get_children():
		if child is Button and child.name != "Credits":
			visible_action_count += 1
	var actions_min_height := row_height * visible_action_count \
		+ row_gap * maxi(0, visible_action_count - 1)
	_menu_column.visible = not compact_learning_overlay
	_menu_column.position = Vector2(margin + 12.0, menu_top)
	_menu_column.size = Vector2(inner_width, maxf(actions_min_height,
		screen.y - menu_top - margin - 54.0))
	_menu_column.add_theme_constant_override("separation", row_gap)
	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		button.visible = button.name != "Credits"
		button.custom_minimum_size = Vector2(inner_width, row_height)
		button.size_flags_horizontal = Control.SIZE_FILL
		button.pivot_offset = Vector2(0.0, row_height * 0.5)
		button.add_theme_font_size_override("font_size", 16 if compact else 18)

	var right_edge := screen.x - margin
	var content_left := margin + left_width + 18.0
	var content_width := maxf(0.0, right_edge - content_left)
	var profile_width := minf(286.0, maxf(218.0, screen.x * 0.22))
	var profile_visible := screen.x >= 900.0 and screen.y >= 480.0 \
		and not compact_learning_overlay
	var tabs_right := right_edge
	if profile_visible:
		_profile_button.visible = true
		_profile_button.position = Vector2(right_edge - profile_width, 18.0)
		_profile_button.size = Vector2(profile_width, 68.0)
		_profile_button.custom_minimum_size = Vector2(profile_width, 64.0)
		tabs_right = _profile_button.position.x - 14.0
	else:
		_profile_button.visible = false

	var tabs_width := maxf(0.0, tabs_right - content_left)
	_top_bar.visible = screen.x >= 700.0 and screen.y >= 440.0 \
		and tabs_width >= 220.0 and not compact_learning_overlay
	if _top_bar.visible:
		tabs_width = minf(490.0, tabs_width)
		_top_bar.position = Vector2(tabs_right - tabs_width, 26.0)
		_top_bar.size = Vector2(tabs_width, 48.0)
		_tabs_row.add_theme_constant_override("separation", 2 if compact else 3)
		var tab_width := maxf(44.0, (tabs_width - 12.0) / maxf(1.0, float(_tabs.size())))
		for tab in _tabs:
			tab.custom_minimum_size = Vector2(tab_width, 44.0)
			tab.add_theme_font_size_override("font_size", 9 if compact else 10)

	# Keep the old root-level quick actions connected for scene/API compatibility;
	# the left rail and inline learning panel are the visible routes now.
	_shift_scene_button.visible = false
	_formulary_button.visible = false
	_shift_scene_button.custom_minimum_size = Vector2(180.0, 44.0)
	_formulary_button.custom_minimum_size = Vector2(180.0, 44.0)

	var wide_cards := screen.x >= 1120.0 and screen.y >= 620.0 and content_width >= 760.0
	var single_card := not wide_cards and screen.x >= 900.0 and screen.y >= 540.0 \
		and content_width >= 260.0
	if wide_cards:
		_set_card_visible("career_shift", true)
		_set_card_visible("new_practice", false)
		_set_card_visible("progress", true)
		_set_card_visible("daily_challenge", true)
		var usable_width := maxf(0.0, content_width - 16.0)
		_set_card_width("career_shift", usable_width * 0.28)
		_set_card_width("progress", usable_width * 0.28)
		_set_card_width("daily_challenge", usable_width * 0.44)
		var card_width := minf(content_width, 830.0)
		_bento_row.visible = not bool(_learning_panel.call("is_open"))
		_bento_row.position = Vector2(right_edge - card_width, screen.y - 190.0)
		_bento_row.size = Vector2(card_width, 132.0)
		_bento_row.add_theme_constant_override("separation", 8)
	elif single_card:
		_set_card_visible("career_shift", true)
		_set_card_visible("new_practice", false)
		_set_card_visible("progress", false)
		_set_card_visible("daily_challenge", false)
		_set_card_width("career_shift", content_width - 24.0)
		_bento_row.visible = not bool(_learning_panel.call("is_open"))
		_bento_row.position = Vector2(content_left, screen.y - 188.0)
		_bento_row.size = Vector2(content_width, 132.0)
		_bento_row.add_theme_constant_override("separation", 0)
	else:
		_bento_row.visible = false

	var learning_width := minf(390.0, content_width)
	if screen.x < 900.0:
		learning_width = minf(content_width, 430.0)
	var preferred_height := minf(418.0, maxf(300.0, screen.y - 170.0))
	if screen.y < 580.0:
		preferred_height = minf(360.0, maxf(260.0, screen.y - 152.0))
	var available_learning_height := maxf(0.0, screen.y - margin * 2.0)
	var minimum_learning_height := _learning_panel.get_combined_minimum_size().y
	var learning_height := minf(maxf(preferred_height, minimum_learning_height),
		available_learning_height)
	var learning_top := maxf(88.0,
		minf(screen.y * 0.14, screen.y - learning_height - 90.0))
	if learning_open and screen.y < 580.0:
		learning_top = margin
	if compact_learning_overlay:
		learning_width = maxf(0.0, screen.x - margin * 2.0)
		learning_height = available_learning_height
		learning_top = margin
	_learning_panel.position = Vector2(
		margin if compact_learning_overlay else content_left, learning_top)
	_learning_panel.size = Vector2(learning_width, learning_height)

	_controls_hint.position = Vector2(margin, screen.y - 48.0)
	_controls_hint.size = Vector2(maxf(0.0, screen.x - margin * 2.0), 44.0)
	_controls_hint.visible = not compact_learning_overlay \
		and not (learning_open and screen.y < 600.0)
	_disclaimer.visible = screen.x >= 1060.0 and screen.y >= 620.0
	_credits_link.visible = screen.x >= 720.0
	_key_prompts.visible = screen.x >= 820.0

	var notice_width := minf(440.0, content_width)
	var notice_top := maxf(154.0, menu_top + 220.0)
	_notice_panel.position = Vector2(content_left + maxf(0.0,
		(content_width - notice_width) * 0.5), notice_top)
	_notice_panel.size = Vector2(notice_width, 46.0)
	_configure_focus()


func _set_card_visible(card_id: String, visible: bool) -> void:
	var card := _feature_cards.get(card_id) as Control
	if card != null:
		card.visible = visible


func _set_card_width(card_id: String, width: float) -> void:
	var card := _feature_cards.get(card_id) as Control
	if card != null:
		card.custom_minimum_size.x = maxf(180.0, width)


func _play_ui_sound(cue_id: String, pitch_variance: float = 0.0) -> void:
	if _audio_manager == null:
		_audio_manager = get_node_or_null("/root/PharmacyAudio")
	if _audio_manager != null and _audio_manager.has_method("play_ui"):
		_audio_manager.call("play_ui", cue_id, pitch_variance)


func _on_menu_control_focus_entered(control: Control) -> void:
	_play_ui_sound("ui_hover")
	_animate_control(control, true)


func _on_control_mouse_entered(control: Control) -> void:
	if control.focus_mode != Control.FOCUS_NONE:
		control.grab_focus()


func _animate_control(control: Control, active: bool) -> void:
	if control == null or not is_instance_valid(control):
		return
	if _action_visuals.has(control.name):
		_refresh_action_visuals()
	if UiSettings.reduced_motion():
		control.scale = Vector2.ONE
		return
	var key := control.get_instance_id()
	var previous := _focus_tweens.get(key) as Tween
	if previous != null and previous.is_running():
		previous.kill()
	control.pivot_offset = control.size * 0.5
	var tween := create_tween()
	_focus_tweens[key] = tween
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE * (1.025 if active else 1.0), 0.12)


func _on_play_pressed() -> void:
	_go(PLAY)


func _on_tutorial_pressed() -> void:
	_play_ui_sound("ui_click")
	if bool(_learning_panel.call("is_open")):
		_learning_panel.call("close_panel")
	else:
		_clear_notice()
		_learning_panel.call("open_panel")
	_layout_menu()


func _on_learning_panel_closed() -> void:
	_layout_menu()
	($MenuColumn/Tutorial as Button).call_deferred("grab_focus")


func _on_learning_started(mode: String, level: String, scenario_id: String) -> void:
	if scenario_id.strip_edges().is_empty():
		_show_notice("Choose one of the available learning scenarios first.")
		return
	var config := ConfigFile.new()
	config.load(ENCOUNTER_CONFIG)
	config.set_value("encounter", "mode", mode)
	config.set_value("encounter", "level", level)
	config.set_value("encounter", "scenario_id", scenario_id)
	if config.save(ENCOUNTER_CONFIG) != OK:
		_show_notice("The selected practice could not be saved. Your current progress is unchanged.")
		return
	# Reuse the existing career slot and character selection. A first-time player
	# goes through the established Career Mode + save-slot flow before setup.
	_go(CHARACTER_SELECT if _has_career_slot() else NEW_GAME)


func _has_career_slot() -> bool:
	if not FileAccess.file_exists(CAREER_SLOTS_PATH):
		return false
	var file := FileAccess.open(CAREER_SLOTS_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Array:
		return false
	var slots := parsed as Array
	return not slots.is_empty() and slots.back() is Dictionary


func _on_learning_guide_requested() -> void:
	_go(TUTORIAL)


func _on_progress_pressed() -> void:
	_go(PROGRESS)


func _on_settings_pressed() -> void:
	_go(SETTINGS)


func _on_formulary_pressed() -> void:
	if _transitioning:
		return
	_play_ui_sound("ui_click")
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.call("open_formulary")
		return
	var overlay := FormularyOverlayScene.instantiate() as CanvasLayer
	overlay.name = "FormularyOverlay"
	overlay.layer = 100
	overlay.set("open_on_ready", false)
	overlay.set("pause_tree_on_open", false)
	overlay.set("demo_regimen_on_ready", false)
	_focus_before_formulary = get_viewport().gui_get_focus_owner() as Control
	_formulary_overlay = overlay
	add_child(overlay)
	overlay.connect("formulary_closed", Callable(self, "_on_formulary_closed"))
	overlay.call("open_formulary")


func _on_shift_scene_pressed() -> void:
	_go(SHIFT_SCENE_PATH)


func _on_formulary_closed() -> void:
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.queue_free()
	_formulary_overlay = null
	if is_instance_valid(_focus_before_formulary):
		_focus_before_formulary.call_deferred("grab_focus")
	else:
		_play_button.call_deferred("grab_focus")
	_focus_before_formulary = null


func _on_credits_pressed() -> void:
	_go(CREDITS)


func _on_exit_game_pressed() -> void:
	_play_ui_sound("ui_click")
	get_tree().quit()


func _on_bento_card_clicked(card_id: String) -> void:
	match card_id:
		"career_shift":
			# PLAY owns save detection and the Continue/New Game choices.
			_go(PLAY)
		"new_practice":
			# Keep the established setup path; a card must never skip the career,
			# encounter or character-selection steps and enter gameplay unconfigured.
			_go(NEW_GAME)
		"progress", "daily_challenge":
			_go(PROGRESS)


func _on_tab_pressed(index: int) -> void:
	_select_tab(index)


func _cycle_tab(direction: int) -> void:
	if _tabs.is_empty():
		return
	_select_tab(wrapi(_selected_tab + direction, 0, _tabs.size()))
	_tabs[_selected_tab].grab_focus()


func _select_tab(index: int) -> void:
	if _tabs.is_empty():
		return
	var next_tab := wrapi(index, 0, _tabs.size())
	if next_tab != _selected_tab:
		_play_ui_sound("ui_tab")
	_selected_tab = next_tab
	for tab_index in _tabs.size():
		_tabs[tab_index].button_pressed = tab_index == _selected_tab
	if _selected_tab == 0:
		_clear_notice()
	else:
		_show_notice(TAB_HINTS[_selected_tab])


func _show_notice(message: String) -> void:
	_notice_label.text = message
	_notice_panel.visible = true
	if _notice_tween != null and _notice_tween.is_running():
		_notice_tween.kill()
	_notice_panel.modulate.a = 0.0 if not UiSettings.reduced_motion() else 1.0
	if UiSettings.reduced_motion():
		return
	_notice_tween = create_tween()
	_notice_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_notice_tween.tween_property(_notice_panel, "modulate:a", 1.0, 0.12)


func _clear_notice() -> void:
	if _notice_tween != null and _notice_tween.is_running():
		_notice_tween.kill()
	_notice_panel.visible = false
	_notice_panel.modulate.a = 1.0


func _go(path: String) -> void:
	if _transitioning:
		return
	if path.is_empty() or not ResourceLoader.exists(path):
		_show_notice("This section is not available in the current build.")
		return
	_transitioning = true
	_play_ui_sound("ui_click")
	var opened: bool = await MenuStyle.transition_to(get_tree(), path)
	if not opened and is_instance_valid(self):
		_transitioning = false


func _ensure_tab_actions() -> void:
	_ensure_tab_action("tab_prev", KEY_Q, JOY_BUTTON_LEFT_SHOULDER)
	_ensure_tab_action("tab_next", KEY_E, JOY_BUTTON_RIGHT_SHOULDER)


func _ensure_tab_action(action_name: String, key_code: Key, joy_button: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var has_key := false
	var has_joy_button := false
	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.keycode == key_code or key_event.physical_keycode == key_code:
				has_key = true
		elif event is InputEventJoypadButton:
			if (event as InputEventJoypadButton).button_index == joy_button:
				has_joy_button = true
	if not has_key:
		var key_event := InputEventKey.new()
		key_event.keycode = key_code
		key_event.physical_keycode = key_code
		InputMap.action_add_event(action_name, key_event)
	if not has_joy_button:
		var joy_event := InputEventJoypadButton.new()
		joy_event.button_index = joy_button
		InputMap.action_add_event(action_name, joy_event)
