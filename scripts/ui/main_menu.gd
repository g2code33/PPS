extends Control
## Main PPS menu: an interactive 3D career hub, accessible navigation,
## workspace views, and safe links into the existing game flows.

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const BentoCardScript := preload("res://scripts/ui/bento_card.gd")
const CareerHeroCardScript := preload("res://scripts/ui/career_hero_card.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const FormularyOverlayScene := preload("res://scenes/ui/formulary_overlay.tscn")
const FormularyOverlayScript := preload("res://scripts/ui/formulary_overlay.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")
const CreditsOverlayScript := preload("res://scripts/ui/credits_overlay.gd")
const ProfilePopoverScene := preload("res://scenes/ui/profile_popover.tscn")
const DailyGoalsPopoverScript := preload("res://scripts/ui/daily_goals_popover.gd")
const LearningRecordPopoverScript := preload("res://scripts/ui/learning_record_popover.gd")
const CareerOverlayScene := preload("res://scenes/ui/career_competencies_overlay.tscn")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const DifficultyCareerPanelScript := preload("res://scripts/ui/difficulty_career_panel.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")

const TOP_LEVEL_MENU := "res://scenes/ui/splash.tscn"
const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"
const TUTORIAL := "res://scenes/ui/help.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"
const HOME_BACKGROUND := preload("res://assets/ui/home_dashboard_background.png")
const HOME_BRAND_ICON := preload("res://assets/ui/icons/home_mortar_pestle.svg")
const HOME_REFERENCE_SIZE := Vector2(1440.0, 810.0)
const HOME_FEATURE_ICON_PATHS := {
	"progress": "res://assets/ui/icons/home_learning_record.svg",
	"daily_challenge": "res://assets/ui/icons/home_trophy.svg",
}
const TOP_TAB_ICON_PATHS := {
	"HOME": "res://assets/ui/icons/nav_home.svg",
	"SHIFTS": "res://assets/ui/icons/nav_calendar.svg",
	"INVENTORY": "res://assets/ui/icons/nav_inventory.svg",
	"ANALYTICS": "res://assets/ui/icons/nav_analytics.svg",
	"FORMULARY": "res://assets/ui/icons/nav_capsule.svg",
	"SYSTEM": "res://assets/ui/icons/nav_system.svg",
}
const ACTION_ICON_PATHS := {
	"Play": "res://assets/ui/icons/menu_play.svg",
	"NewCareer": "res://assets/ui/icons/nav_calendar.svg",
	"Tutorial": "res://assets/ui/icons/menu_book.svg",
	"Progress": "res://assets/ui/icons/menu_database.svg",
	"Settings": "res://assets/ui/icons/nav_system.svg",
	"Credits": "res://assets/ui/icons/menu_star.svg",
	"ExitGame": "res://assets/ui/icons/menu_door.svg",
}
## Direct F6-capable 3D shift with the interactive prescription station.
const SHIFT_SCENE_PATH := "res://scenes/gameplay/pharmacy_play.tscn"
const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const ENCOUNTER_CONFIG := "user://pps_encounter.cfg"
const CAREER_SLOTS_PATH := "user://pps_career_slots.json"

const TAB_NAMES := ["HOME", "SHIFTS", "INVENTORY", "ANALYTICS"]
const TAB_HINTS := [
	"HOME",
	"Enter Pharmacy starts today's shift; New Practice opens the setup flow.",
	"Review shelf stock, batch alerts and local formulary links.",
	"Review career progression, clinical skills and shift performance.",
]
const NAV_ICONS := {
	"Play": "res://assets/ui/icons/icon_continue.svg",
	"Tutorial": "res://assets/ui/icons/icon_help.svg",
	"Progress": "res://assets/ui/icons/icon_progress.svg",
	"Settings": "res://assets/ui/icons/icon_settings.svg",
	"Credits": "res://assets/ui/icons/icon_info.svg",
	"ExitGame": "res://assets/ui/icons/icon_quit.svg",
}


class HomeTaglineSlashArt extends Control:
	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		draw_line(Vector2(1.0, size.y - 2.0), Vector2(24.0, 2.0),
			Color("#FFE128"), 8.0, true)
		draw_line(Vector2(19.0, size.y - 2.0), Vector2(42.0, 2.0),
			Color("#21DFA1"), 7.0, true)
		draw_line(Vector2(39.0, size.y - 2.0), Vector2(61.0, 2.0),
			Color("#FFE128"), 5.0, true)


@onready var _play_button: Button = $MenuColumn/Play
@onready var _menu_column: VBoxContainer = $MenuColumn
@onready var _menu_glass: Panel = $MenuGlass
@onready var _brand_logo: Control = $BrandLogo
@onready var _brand_subtitle: Label = $BrandSubtitle
@onready var _learning_panel: Control = $LearningPanel
@onready var _controls_hint: HBoxContainer = $ControlsHint
@onready var _audio_kit: Node = $AudioKit
@onready var _formulary_button: Button = $FormularyButton
@onready var _shift_scene_button: Button = $ShiftSceneButton
@onready var _career_hub: Control = $CareerHubViewport
@onready var _analytics_view: Control = $TabAnalyticsView
@onready var _shifts_view: Control = $TabShiftsView
@onready var _inventory_view: Control = $TabInventoryView

var _top_bar: Control
var _ribbon_plate: Panel
var _header_brand: HBoxContainer
var _header_brand_name: Label
var _header_brand_subtitle: Label
var _header_divider: ColorRect
var _tabs_row: HBoxContainer
var _route_tabs_row: HBoxContainer
var _tabs: Array[Button] = []
var _route_tabs: Array[Button] = []
var _tab_visuals: Dictionary = {}
var _route_tab_visuals: Dictionary = {}
var _tab_group: ButtonGroup
var _selected_tab := 0
var _active_top_route := -1
var _arc_backdrop: Control
var _profile_button: Button
var _profile_avatar: PanelContainer
var _profile_portrait: TextureRect
var _profile_title: Label
var _profile_subtitle: Label
var _profile_metrics: Label
var _profile_xp: ProgressBar
var _profile_popover: ProfilePopover
var _daily_goals_popover: DailyGoalsPopover
var _learning_record_popover
var _learning_record_card: BentoCard
var _learning_record_subtitle: Label
var _learning_record_shifts_label: Label
var _daily_goal_card: BentoCard
var _daily_goal_title: Label
var _daily_goal_subtitle: Label
var _daily_goal_progress: ProgressBar
var _daily_goal_xp_label: Label
var _career_overlay: CareerCompetenciesOverlay
var _career_progression: RefCounted
var _difficulty_career_panel: Control
var _active_context_label: Label
var _case_setup_handoff := false
var _pending_launch_tier_id := ""
var _pending_launch_pharmacy_id := ""
var _pending_launch_sandbox_override := false
var _pending_route_to_selected_pharmacy := false
var _prepared_pharmacy_scene_path := ""
var _focus_before_profile: Control
var _action_visuals: Dictionary = {}
var _save_manager: Node
var _audio_manager: Node
var _bento_row: Control
var _secondary_bento_row: HBoxContainer
var _feature_cards: Dictionary = {}
var _disclaimer: Label
var _tagline_panel: PanelContainer
var _tagline_label: Label
var _tagline_artwork: Control
var _home_layout_scale := 1.0
var _key_prompt_plate: Panel
var _key_prompts: HBoxContainer
var _notice_panel: PanelContainer
var _notice_label: Label
var _hub_mission_board: PanelContainer
var _hub_mission_status: Label
var _hub_rail_title: Label
var _hub_rail_caption: Label
var _notice_tween: Tween
var _analytics_tween: Tween
var _shifts_tween: Tween
var _inventory_tween: Tween
var _focus_tweens: Dictionary = {}
var _formulary_overlay: CanvasLayer
var _focus_before_formulary: Control
var _career_hero_card: Control
var _credits_button: Button
var _credits_overlay: PanelContainer
var _credits_scrim: ColorRect
var _credits_scrim_tween: Tween
var _credits_close_started := false
var _transitioning := false
var _confirmation: Control


func _ready() -> void:
	# The career hub keeps a visible cursor; mouse look belongs to its orbit camera,
	# never to the gameplay InputRouter.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The shared static/cinematic backdrop belongs to the title screen; Home uses
	# the live SubViewport pharmacy below instead.
	var backdrop_grade := get_node_or_null("CinematicBackdrop/Grade") as CanvasItem
	if backdrop_grade != null:
		backdrop_grade.hide()
	var home_backdrop := get_node_or_null("CinematicBackdrop") as Control
	var home_pharmacy_photo := get_node_or_null("CinematicBackdrop/Pharmacy") as TextureRect
	if home_pharmacy_photo != null:
		home_pharmacy_photo.texture = HOME_BACKGROUND
		home_pharmacy_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		home_pharmacy_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if home_backdrop != null:
		home_backdrop.hide()
	_menu_glass.hide()

	_audio_manager = get_node_or_null("/root/PharmacyAudio")
	_save_manager = get_node_or_null("/root/SaveManager")
	_career_progression = CareerProgressionScript.new()
	if _career_progression.has_signal("state_changed"):
		var career_callback := Callable(self, "_on_career_progression_changed")
		if not _career_progression.is_connected("state_changed", career_callback):
			_career_progression.connect("state_changed", career_callback)
	if _save_manager != null and _save_manager.has_method("configure_career_progression"):
		_save_manager.call("configure_career_progression", _career_progression)
	_analytics_view.call("configure_data", _save_manager, _career_progression)
	_analytics_view.connect("launch_shift_requested", Callable(self, "_on_shift_scene_pressed"))
	_analytics_view.connect("exit_requested", Callable(self, "_on_exit_game_pressed"))
	_shifts_view.call("configure_data", _save_manager, _career_progression)
	_shifts_view.connect("launch_shift_requested", Callable(self, "_on_shifts_launch_requested"))
	_inventory_view.call("configure_career_progression", _career_progression)
	_inventory_view.connect("monograph_requested",
		Callable(self, "_on_inventory_monograph_requested"))
	UiSettings.apply_ui_scale(get_tree())
	_ensure_tab_actions()
	FormularyOverlayScript.ensure_toggle_action()
	_build_dashboard()
	_style_menu()
	_connect_menu_actions()
	_create_difficulty_career_panel()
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


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not (event as InputEventMouseButton).pressed \
			or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	var click_position := (event as InputEventMouseButton).position
	if is_instance_valid(_profile_popover) and _profile_popover.is_open():
		var inside_profile := _profile_popover.get_global_rect().has_point(click_position) \
			or (is_instance_valid(_profile_button) \
				and _profile_button.get_global_rect().has_point(click_position))
		if not inside_profile:
			_profile_popover.close_popover()
	if is_instance_valid(_daily_goals_popover) and _daily_goals_popover.is_open():
		var daily_anchor := _hub_link_anchor("OpenDailyGoals")
		var inside_daily_goals := _daily_goals_popover.get_global_rect().has_point(click_position) \
			or (is_instance_valid(_daily_goal_card) \
				and _daily_goal_card.get_global_rect().has_point(click_position)) \
			or (daily_anchor != null and daily_anchor.get_global_rect().has_point(click_position))
		if not inside_daily_goals:
			_close_daily_goals_popover()
	if is_instance_valid(_learning_record_popover) and _learning_record_popover.is_open():
		var learning_anchor := _hub_link_anchor("OpenCareerLog")
		var inside_learning_record: bool = _learning_record_popover.get_global_rect().has_point(click_position) \
			or (is_instance_valid(_learning_record_card) \
				and _learning_record_card.get_global_rect().has_point(click_position)) \
			or (learning_anchor != null and learning_anchor.get_global_rect().has_point(click_position))
		if not inside_learning_record:
			_close_learning_record_popover()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_credits_overlay):
		_close_credits_overlay()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_career_overlay):
		_career_overlay.close_overlay()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_difficulty_career_panel) \
			and bool(_difficulty_career_panel.call("is_open")):
		_difficulty_career_panel.call("close_panel")
		get_viewport().set_input_as_handled()
		_play_ui_sound("ui_back")
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_learning_record_popover) \
			and _learning_record_popover.is_open():
		_close_learning_record_popover()
		var record_anchor := _hub_link_anchor("OpenCareerLog")
		if record_anchor != null:
			record_anchor.call_deferred("grab_focus")
		get_viewport().set_input_as_handled()
		_play_ui_sound("ui_back")
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_daily_goals_popover) \
			and _daily_goals_popover.is_open():
		_close_daily_goals_popover()
		var daily_anchor := _hub_link_anchor("OpenDailyGoals")
		if daily_anchor != null:
			daily_anchor.call_deferred("grab_focus")
		get_viewport().set_input_as_handled()
		_play_ui_sound("ui_back")
		return
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_profile_popover) \
			and _profile_popover.is_open():
		_profile_popover.close_popover()
		_profile_button.call_deferred("grab_focus")
		get_viewport().set_input_as_handled()
		_play_ui_sound("ui_back")
		return
	if event.is_action_pressed("ui_cancel") and _selected_tab != 0:
		_select_tab(0)
		if not _tabs.is_empty():
			_tabs[0].call_deferred("grab_focus")
		get_viewport().set_input_as_handled()
		_play_ui_sound("ui_back")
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
			_request_return_to_top_level()


func _request_return_to_top_level() -> void:
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RETURN TO MAIN MENU?", "Leave the duty desk and return to the PPS title menu?",
		"WARNING · YOU WILL LEAVE THE ACTIVE DUTY DESK", "gold", "RETURN TO MENU", "gold",
		Callable(self, "_confirm_return_to_top_level"))


func _confirm_return_to_top_level() -> void:
	_go(TOP_LEVEL_MENU)


func _build_arc_backdrop() -> void:
	_arc_backdrop = ThemeFactory.FFXVIArcBackdrop.new() as Control
	_arc_backdrop.name = "FFXVIArcBackdrop"
	_arc_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arc_backdrop.overlay_color = Color(0.0, 0.0, 0.0, 0.0)
	_arc_backdrop.curve_color = Color(0.90, 0.92, 0.88, 0.055)
	_arc_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arc_backdrop)
	var backdrop := get_node_or_null("CinematicBackdrop") as Control
	if backdrop != null:
		move_child(_arc_backdrop, backdrop.get_index() + 1)


func _build_dashboard() -> void:
	_build_action_visuals()
	_build_top_tabs()
	_build_profile()
	_build_bento_cards()
	_build_footer()
	_build_notice()
	_build_hub_rail_heading()
	_build_hub_mission_board()


func _build_hub_rail_heading() -> void:
	_hub_rail_title = Label.new()
	_hub_rail_title.name = "CareerHubRailTitle"
	_hub_rail_title.text = "DUTY DESK"
	_hub_rail_title.add_theme_font_size_override("font_size", 12)
	_hub_rail_title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	_hub_rail_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hub_rail_title)
	_hub_rail_caption = Label.new()
	_hub_rail_caption.name = "CareerHubRailCaption"
	_hub_rail_caption.text = "COMMUNITY PHARMACY  /  CAREER"
	_hub_rail_caption.add_theme_font_size_override("font_size", 8)
	_hub_rail_caption.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_hub_rail_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hub_rail_caption)


func _create_difficulty_career_panel() -> void:
	_difficulty_career_panel = DifficultyCareerPanelScript.new()
	_difficulty_career_panel.name = "DifficultyCareerPanel"
	_difficulty_career_panel.z_index = 70
	_difficulty_career_panel.call("configure", _career_progression)
	_difficulty_career_panel.connect("close_requested",
		Callable(self, "_on_difficulty_panel_closed"))
	_difficulty_career_panel.connect("launch_requested",
		Callable(self, "_on_difficulty_launch_requested"))
	_difficulty_career_panel.connect("case_setup_requested",
		Callable(self, "_on_difficulty_case_setup_requested"))
	add_child(_difficulty_career_panel)


func _build_action_visuals() -> void:
	# Keep the established scene buttons and signals while making the rail a small
	# set of useful destinations around the live pharmacy floor.
	var actions := [
		["Play", "01", "ENTER PHARMACY", "Continue into today's shift"],
		["NewCareer", "02", "NEW CAREER", "Create a career and save slot"],
		["Tutorial", "03", "LEARNING MODES", "Choose a guided case or challenge"],
		["Progress", "04", "FORMULARY & CLINICAL DATA", "Medicines • Monographs • Interactions"],
		["Settings", "05", "SYSTEM SETTINGS", "Sound • Display • Camera • Controls"],
		["Credits", "06", "CREDITS", "Contributors & acknowledgements"],
		["ExitGame", "07", "QUIT", "Leave the practice"],
	]
	for action in actions:
		var button := get_node("MenuColumn/" + str(action[0])) as Button
		if button == null:
			continue
		var selection_frame := ThemeFactory.FFXVISelectableRow.new() as Control
		selection_frame.name = "FFXVISelectionFrame"
		button.add_child(selection_frame)
		button.move_child(selection_frame, 0)
		selection_frame.call("bind_to", button)

		var number_badge := PanelContainer.new()
		number_badge.name = "ActionNumberBadge"
		number_badge.anchor_top = 0.5
		number_badge.anchor_bottom = 0.5
		number_badge.offset_left = 10.0
		number_badge.offset_right = 56.0
		number_badge.offset_top = -25.0
		number_badge.offset_bottom = 25.0
		number_badge.custom_minimum_size = Vector2(46.0, 50.0)
		number_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(number_badge)
		button.move_child(number_badge, 0)

		var content := HBoxContainer.new()
		content.name = "ActionContent"
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 16.0
		content.offset_right = -30.0
		content.add_theme_constant_override("separation", 12)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)

		var number := Label.new()
		number.name = "ActionNumber"
		number.text = str(action[1])
		number.custom_minimum_size.x = 46.0
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.add_theme_font_size_override("font_size", 22)
		number.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(number)

		var icon := TextureRect.new()
		icon.name = "ActionIcon"
		icon.texture = load(str(ACTION_ICON_PATHS.get(str(action[0]), ""))) as Texture2D
		icon.custom_minimum_size = Vector2(34.0, 34.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon)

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
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(title)

		var subtitle := Label.new()
		subtitle.name = "ActionSubtitle"
		subtitle.text = str(action[3])
		subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
		subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		subtitle.add_theme_font_size_override("font_size", 13)
		subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(subtitle)

		var context_label: Label
		if button.name == "Play":
			context_label = Label.new()
			_active_context_label = context_label
			context_label.name = "ActiveCareerContext"
			context_label.text = "Student - Dadumw Pharmacy"
			context_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			context_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			context_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			context_label.add_theme_font_size_override("font_size", 13)
			context_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
			context_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			copy.add_child(context_label)

		var arrow := Label.new()
		arrow.name = "ActionArrow"
		arrow.text = ">"
		arrow.add_theme_font_size_override("font_size", 30)
		arrow.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(arrow)

		# Preserve the established Button text/API and action wiring. The child
		# composition owns the visible copy, icon, number tile, and chevron.
		var invisible_text := Color(0, 0, 0, 0)
		for state in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, invisible_text)
		button.icon = null
		button.tooltip_text = "" if button.name == "Credits" \
			else "%s — %s" % [str(action[2]), str(action[3])]
		button.custom_minimum_size.y = 56.0
		_action_visuals[button.name] = {
			"title": title, "subtitle": subtitle, "number": number,
			"context": context_label, "icon": icon, "badge": number_badge,
			"arrow": arrow,
		}


func _build_top_tabs() -> void:
	_top_bar = Control.new()
	_top_bar.name = "TopBar"
	_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_top_bar)

	_ribbon_plate = Panel.new()
	_ribbon_plate.name = "RibbonPlate"
	_ribbon_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ribbon_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_ribbon_plate)

	_header_brand = HBoxContainer.new()
	_header_brand.name = "HomeBrandLockup"
	_header_brand.add_theme_constant_override("separation", 5)
	_header_brand.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_header_brand)
	var brand_icon := TextureRect.new()
	brand_icon.name = "MortarAndPestleMark"
	brand_icon.texture = HOME_BRAND_ICON
	brand_icon.custom_minimum_size = Vector2(64.0, 68.0)
	brand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_brand.add_child(brand_icon)
	var brand_copy := VBoxContainer.new()
	brand_copy.name = "BrandCopy"
	brand_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_copy.add_theme_constant_override("separation", 0)
	brand_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_brand.add_child(brand_copy)
	_header_brand_name = Label.new()
	_header_brand_name.name = "PPSWordmark"
	_header_brand_name.text = "PPS"
	_header_brand_name.add_theme_font_size_override("font_size", 43)
	_header_brand_name.add_theme_color_override("font_color", Color("#F6F7F5"))
	_header_brand_name.add_theme_constant_override("outline_size", 1)
	_header_brand_name.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	_header_brand_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_copy.add_child(_header_brand_name)
	_header_brand_subtitle = Label.new()
	_header_brand_subtitle.name = "BrandSubtitle"
	_header_brand_subtitle.text = "THE PRACTICE"
	_header_brand_subtitle.add_theme_font_size_override("font_size", 15)
	_header_brand_subtitle.add_theme_color_override("font_color", Color("#FFE42A"))
	_header_brand_subtitle.add_theme_constant_override("font_spacing", 1)
	_header_brand_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_copy.add_child(_header_brand_subtitle)

	_header_divider = ColorRect.new()
	_header_divider.name = "BrandDivider"
	_header_divider.color = Color(0.94, 0.96, 0.92, 0.78)
	_header_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_header_divider)

	_tabs_row = HBoxContainer.new()
	_tabs_row.name = "Tabs"
	_tabs_row.add_theme_constant_override("separation", 0)
	_tabs_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_bar.add_child(_tabs_row)

	_route_tabs_row = HBoxContainer.new()
	_route_tabs_row.name = "RouteTabs"
	_route_tabs_row.add_theme_constant_override("separation", 0)
	_route_tabs_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_bar.add_child(_route_tabs_row)

	_tab_group = ButtonGroup.new()
	_tab_group.allow_unpress = false
	for index in TAB_NAMES.size():
		var tab := Button.new()
		tab.name = "Tab" + TAB_NAMES[index].capitalize()
		tab.text = TAB_NAMES[index]
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.button_pressed = index == 0
		tab.custom_minimum_size = Vector2(70.0, 80.0)
		tab.size_flags_horizontal = Control.SIZE_FILL
		tab.focus_mode = Control.FOCUS_ALL
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.add_theme_font_size_override("font_size", 1)
		tab.tooltip_text = "Select the %s dashboard section." % TAB_NAMES[index].capitalize()
		_attach_ribbon_underline(tab, index == 0)
		_tab_visuals[tab.name] = _add_top_tab_visual(tab, TAB_NAMES[index])
		tab.pressed.connect(_on_tab_pressed.bind(index))
		tab.focus_entered.connect(_on_menu_control_focus_entered.bind(tab))
		tab.focus_exited.connect(_animate_control.bind(tab, false))
		tab.mouse_entered.connect(_on_control_mouse_entered.bind(tab))
		_tabs_row.add_child(tab)
		_tabs.append(tab)

	for route_spec in [["Formulary", "FORMULARY"], ["System", "SYSTEM"]]:
		var route := Button.new()
		route.name = str(route_spec[0]) + "Tab"
		route.text = str(route_spec[1])
		route.custom_minimum_size = Vector2(82.0, 80.0)
		route.size_flags_horizontal = Control.SIZE_FILL
		route.focus_mode = Control.FOCUS_ALL
		route.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		route.add_theme_font_size_override("font_size", 1)
		route.tooltip_text = "Open %s." % str(route_spec[1]).capitalize()
		_attach_ribbon_underline(route, false)
		_route_tab_visuals[route.name] = _add_top_tab_visual(route, str(route_spec[1]))
		route.focus_entered.connect(_on_menu_control_focus_entered.bind(route))
		route.focus_exited.connect(_animate_control.bind(route, false))
		route.mouse_entered.connect(_on_control_mouse_entered.bind(route))
		if str(route_spec[0]) == "Formulary":
			route.pressed.connect(_on_formulary_tab_pressed)
		else:
			route.pressed.connect(_on_settings_pressed)
		_route_tabs_row.add_child(route)
		_route_tabs.append(route)


func _add_top_tab_visual(button: Button, title: String) -> Dictionary:
	var content := VBoxContainer.new()
	content.name = "TabVisual"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_top = 7.0
	content.offset_bottom = -5.0
	content.add_theme_constant_override("separation", 4)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	var icon := TextureRect.new()
	icon.name = "TabIcon"
	icon.texture = load(str(TOP_TAB_ICON_PATHS.get(title, ""))) as Texture2D
	icon.custom_minimum_size = Vector2(26.0, 26.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var label := Label.new()
	label.name = "TabLabel"
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#F8FBF8"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)
	return {"icon": icon, "label": label, "content": content}


func _attach_ribbon_underline(button: Button, selected: bool) -> void:
	var indicator := ThemeFactory.FFXVISelectableRow.new() as Control
	indicator.name = "FFXVIActiveUnderline"
	indicator.underline_only = true
	indicator.cursor_visible = false
	indicator.flare_visible = false
	button.add_child(indicator)
	button.move_child(indicator, 0)
	indicator.call("bind_to", button)
	indicator.call("set_selected", selected)


func _on_formulary_tab_pressed() -> void:
	_active_top_route = 4
	_update_top_tab_indicators()
	_on_formulary_pressed()


func _update_top_tab_indicators() -> void:
	var scale_factor := _home_layout_scale
	for index in _tabs.size():
		var tab := _tabs[index]
		var selected := index == _selected_tab
		var active := selected or tab.has_focus()
		var indicator := tab.get_node_or_null("FFXVIActiveUnderline")
		if indicator != null:
			indicator.call("set_selected", selected)
		var visual: Dictionary = _tab_visuals.get(tab.name, {}) as Dictionary
		_apply_top_tab_visual(tab, visual, active, scale_factor)
	for index in _route_tabs.size():
		var route := _route_tabs[index]
		var selected := _active_top_route == index + 4
		var active := selected or route.has_focus()
		var indicator := route.get_node_or_null("FFXVIActiveUnderline")
		if indicator != null:
			indicator.call("set_selected", selected)
		var visual: Dictionary = _route_tab_visuals.get(route.name, {}) as Dictionary
		_apply_top_tab_visual(route, visual, active, scale_factor)


func _apply_top_tab_visual(button: Button, visual: Dictionary,
		active: bool, scale_factor: float) -> void:
	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	resting.border_color = Color(0.89, 0.93, 0.90, 0.13)
	resting.border_width_right = 1
	resting.set_corner_radius_all(0)
	resting.content_margin_left = 2.0 * scale_factor
	resting.content_margin_right = 2.0 * scale_factor
	resting.content_margin_top = 2.0 * scale_factor
	resting.content_margin_bottom = 2.0 * scale_factor
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = Color(0.015, 0.27, 0.065, 0.94)
	highlight.border_color = Color("#53FF33")
	highlight.set_border_width_all(maxi(1, roundi(1.5 * scale_factor)))
	highlight.border_width_bottom = maxi(2, roundi(3.0 * scale_factor))
	highlight.set_corner_radius_all(maxi(7, roundi(12.0 * scale_factor)))
	highlight.content_margin_left = 4.0 * scale_factor
	highlight.content_margin_right = 4.0 * scale_factor
	highlight.content_margin_top = 3.0 * scale_factor
	highlight.content_margin_bottom = 3.0 * scale_factor
	highlight.shadow_color = Color(0.20, 1.0, 0.10, 0.64)
	highlight.shadow_size = maxi(3, roundi(11.0 * scale_factor))
	highlight.shadow_offset = Vector2.ZERO
	var hover := resting.duplicate(true) as StyleBoxFlat
	hover.bg_color = Color(0.08, 0.20, 0.09, 0.68)
	hover.border_color = Color(0.26, 0.89, 0.22, 0.72)
	hover.border_width_bottom = maxi(1, roundi(2.0 * scale_factor))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, resting.duplicate(true))
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", highlight.duplicate(true))
	button.add_theme_stylebox_override("pressed", highlight.duplicate(true))
	if active:
		button.add_theme_stylebox_override("normal", highlight.duplicate(true))
		button.add_theme_stylebox_override("disabled", highlight.duplicate(true))
	button.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	var label := visual.get("label") as Label
	if label != null:
		label.add_theme_color_override("font_color", Color("#F8FBF8"))
	var icon := visual.get("icon") as TextureRect
	if icon != null:
		icon.modulate = Color("#F8FBF8")


func _build_profile() -> void:
	_profile_button = Button.new()
	_profile_button.name = "ProfileButton"
	_profile_button.text = ""
	_profile_button.custom_minimum_size = Vector2(250.0, 68.0)
	_profile_button.focus_mode = Control.FOCUS_ALL
	_profile_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# The profile opens on click; suppress the native tooltip so it cannot cover
	# the anchored popover or the compact right-side menu card.
	_profile_button.tooltip_text = ""
	add_child(_profile_button)

	var row := HBoxContainer.new()
	row.name = "ProfileContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10.0
	row.offset_right = -10.0
	row.offset_top = 5.0
	row.offset_bottom = -5.0
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_button.add_child(row)

	_profile_avatar = PanelContainer.new()
	_profile_avatar.name = "Avatar"
	_profile_avatar.custom_minimum_size = Vector2(42.0, 42.0)
	_profile_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_profile_avatar)
	_profile_portrait = TextureRect.new()
	_profile_portrait.name = "Portrait"
	_profile_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_portrait.offset_left = 2.0
	_profile_portrait.offset_top = 2.0
	_profile_portrait.offset_right = -2.0
	_profile_portrait.offset_bottom = -2.0
	_profile_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_profile_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_profile_portrait.clip_contents = true
	_profile_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_avatar.add_child(_profile_portrait)

	var identity := VBoxContainer.new()
	identity.name = "Identity"
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 1)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(identity)

	_profile_title = Label.new()
	_profile_title.name = "ProfileTitle"
	_profile_title.text = "DR. PHARMACIST"
	_profile_title.add_theme_font_size_override("font_size", 11)
	_profile_title.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_title.clip_text = true
	_profile_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_title)

	_profile_subtitle = Label.new()
	_profile_subtitle.name = "ProfileSubtitle"
	_profile_subtitle.text = "PHARMACY STUDENT"
	_profile_subtitle.add_theme_font_size_override("font_size", 8)
	_profile_subtitle.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_profile_subtitle.clip_text = true
	_profile_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_subtitle)

	_profile_metrics = Label.new()
	_profile_metrics.name = "ProfileCareerMetrics"
	_profile_metrics.text = "XP 0 / 1,000  ·  SAFE —  ·  ACC —"
	_profile_metrics.add_theme_font_size_override("font_size", 7)
	_profile_metrics.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_profile_metrics.clip_text = true
	_profile_metrics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_metrics)

	_profile_xp = ProgressBar.new()
	_profile_xp.name = "ProfileXP"
	_profile_xp.custom_minimum_size = Vector2(0.0, 4.0)
	_profile_xp.min_value = 0.0
	_profile_xp.max_value = 1000.0
	_profile_xp.show_percentage = false
	_profile_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(_profile_xp)

	var chevron := Label.new()
	chevron.name = "Chevron"
	chevron.text = "›"
	chevron.add_theme_font_size_override("font_size", 22)
	chevron.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chevron)

	var popover := ProfilePopoverScene.instantiate() as ProfilePopover
	_profile_popover = popover
	_profile_popover.name = "ProfilePopover"
	_profile_popover.configure(_save_manager, _career_progression)
	_profile_popover.z_index = 30
	_profile_popover.identity_preview_changed.connect(_on_profile_identity_preview)
	_profile_popover.competencies_requested.connect(_open_career_overlay)
	_profile_popover.close_requested.connect(_close_profile_popover)
	add_child(_profile_popover)

	_profile_button.focus_entered.connect(_on_menu_control_focus_entered.bind(_profile_button))
	_profile_button.focus_exited.connect(_animate_control.bind(_profile_button, false))
	_profile_button.mouse_entered.connect(_on_control_mouse_entered.bind(_profile_button))


func _build_bento_cards() -> void:
	# This transparent layer keeps the dashboard cards independently placeable so
	# the hero and lower tiles can follow the reference's offset layout exactly.
	_bento_row = Control.new()
	_bento_row.name = "BentoRow"
	_bento_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bento_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bento_row)

	_secondary_bento_row = HBoxContainer.new()
	_secondary_bento_row.name = "SecondaryBentoRow"
	_secondary_bento_row.add_theme_constant_override("separation", 8)
	_secondary_bento_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_secondary_bento_row.mouse_filter = Control.MOUSE_FILTER_PASS

	_add_bento_card(
		"career_shift", "CAREER SHIFT", "Enter today's practice",
		"Open the 3D pharmacy and begin your active shift.", true)
	_bento_row.add_child(_secondary_bento_row)
	_add_bento_card(
		"new_practice", "NEW PRACTICE", "Set up a new scenario",
		"Choose a career path, case and challenge level.", false)
	_add_bento_card(
		"progress", "LEARNING RECORD", "Practice & Shift History",
		"0 cases reviewed • Audit past prescriptions", false)
	_add_bento_card(
		"daily_challenge", "TODAY'S GOAL", "Verify 5 prescriptions",
		"0 / 5 verified today", false)
	_daily_goals_popover = DailyGoalsPopoverScript.new() as DailyGoalsPopover
	_daily_goals_popover.name = "DailyGoalsPopover"
	_daily_goals_popover.configure(_save_manager)
	_daily_goals_popover.close_requested.connect(_close_daily_goals_popover)
	_daily_goals_popover.start_shift_requested.connect(_on_daily_goal_start_shift_requested)
	add_child(_daily_goals_popover)

	_learning_record_popover = LearningRecordPopoverScript.new()
	_learning_record_popover.name = "LearningRecordPopover"
	_learning_record_popover.configure(_save_manager)
	_learning_record_popover.close_requested.connect(_close_learning_record_popover)
	_learning_record_popover.analytics_requested.connect(_on_learning_record_analytics_requested)
	add_child(_learning_record_popover)


func _add_bento_card(
		id: String,
		tag: String,
		title: String,
		subtitle: String,
		featured: bool
) -> void:
	var card: Button
	var card_body: VBoxContainer
	if id == "career_shift":
		card = CareerHeroCardScript.new() as Button
		if card == null:
			push_error("MainMenu: could not instantiate the Career Hero Card.")
			return
		card.call("setup_hero")
		_career_hero_card = card
	else:
		card = BentoCardScript.new() as Button
		if card == null:
			push_error("MainMenu: could not instantiate the Bento card script.")
			return
		card.call("setup", id, tag, title, subtitle, 220.0, featured)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card_body = card.get_node("Body") as VBoxContainer
	if id == "progress":
		_learning_record_card = card as BentoCard
		_learning_record_card.tooltip_text = ""
		var tag_row := card.get_node("Body/TagRow") as HBoxContainer
		tag_row.add_theme_constant_override("separation", 5)
		var heading := card.get_node("Body/TagRow/Tag") as Label
		heading.add_theme_font_size_override("font_size", 11)
		heading.add_theme_constant_override("font_spacing", 1)
		heading.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		var arrow := card.get_node_or_null("Body/TagRow/Arrow")
		if arrow != null:
			tag_row.remove_child(arrow)
			arrow.queue_free()
		var shifts_badge := PanelContainer.new()
		shifts_badge.name = "LearningRecordShiftsBadge"
		shifts_badge.custom_minimum_size = Vector2(72.0, 21.0)
		var shifts_style := StyleBoxFlat.new()
		shifts_style.bg_color = Color(ThemeFactory.COL_GOLD.r,
			ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.12)
		shifts_style.border_color = ThemeFactory.COL_GOLD
		shifts_style.set_border_width_all(1)
		shifts_style.set_corner_radius_all(6)
		shifts_style.content_margin_left = 5.0
		shifts_style.content_margin_right = 5.0
		shifts_style.content_margin_top = 1.0
		shifts_style.content_margin_bottom = 1.0
		shifts_badge.add_theme_stylebox_override("panel", shifts_style)
		tag_row.add_child(shifts_badge)
		_learning_record_shifts_label = Label.new()
		_learning_record_shifts_label.name = "LearningRecordShiftsValue"
		_learning_record_shifts_label.text = "0 SHIFTS"
		_learning_record_shifts_label.add_theme_font_size_override("font_size", 8)
		_learning_record_shifts_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
		_learning_record_shifts_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_learning_record_shifts_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_learning_record_shifts_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shifts_badge.add_child(_learning_record_shifts_label)
		var title_label := card.get_node("Body/Title") as Label
		title_label.text = "Practice & Shift History"
		title_label.add_theme_font_size_override("font_size", 18)
		title_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		var subtitle_label := card.get_node("Body/Subtitle") as Label
		subtitle_label.text = "0 cases reviewed • Audit past prescriptions"
		subtitle_label.add_theme_font_size_override("font_size", 12)
		subtitle_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_learning_record_subtitle = subtitle_label
		card_body.add_theme_constant_override("separation", 5)
	elif id == "daily_challenge":
		_daily_goal_card = card as BentoCard
		var tag_row := card.get_node("Body/TagRow") as HBoxContainer
		var heading := card.get_node("Body/TagRow/Tag") as Label
		heading.add_theme_font_size_override("font_size", 11)
		heading.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		var arrow := card.get_node_or_null("Body/TagRow/Arrow")
		if arrow != null:
			tag_row.remove_child(arrow)
			arrow.queue_free()
		var reward_pill := PanelContainer.new()
		reward_pill.name = "DailyGoalXpPill"
		reward_pill.custom_minimum_size = Vector2(70.0, 22.0)
		var reward_style := StyleBoxFlat.new()
		reward_style.bg_color = Color(ThemeFactory.COL_GOLD.r,
			ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.13)
		reward_style.border_color = Color(ThemeFactory.COL_GOLD.r,
			ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.72)
		reward_style.set_border_width_all(1)
		reward_style.set_corner_radius_all(6)
		reward_style.content_margin_left = 5.0
		reward_style.content_margin_right = 5.0
		reward_style.content_margin_top = 1.0
		reward_style.content_margin_bottom = 1.0
		reward_pill.add_theme_stylebox_override("panel", reward_style)
		tag_row.add_child(reward_pill)
		_daily_goal_xp_label = Label.new()
		_daily_goal_xp_label.name = "DailyGoalXpLabel"
		_daily_goal_xp_label.text = "+250 XP"
		_daily_goal_xp_label.add_theme_font_size_override("font_size", 11)
		_daily_goal_xp_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
		_daily_goal_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_daily_goal_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_daily_goal_xp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_pill.add_child(_daily_goal_xp_label)

		_daily_goal_title = card.get_node("Body/Title") as Label
		_daily_goal_subtitle = card.get_node("Body/Subtitle") as Label
		_daily_goal_progress = ProgressBar.new()
		_daily_goal_progress.name = "DailyGoalProgress"
		_daily_goal_progress.custom_minimum_size = Vector2(0.0, 6.0)
		_daily_goal_progress.min_value = 0.0
		_daily_goal_progress.max_value = 5.0
		_daily_goal_progress.value = 0.0
		_daily_goal_progress.show_percentage = false
		_daily_goal_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var progress_background := StyleBoxFlat.new()
		progress_background.bg_color = Color(0.02, 0.045, 0.035, 0.96)
		progress_background.set_corner_radius_all(3)
		var progress_fill := StyleBoxFlat.new()
		progress_fill.bg_color = ThemeFactory.COL_GOLD
		progress_fill.set_corner_radius_all(3)
		_daily_goal_progress.add_theme_stylebox_override("background", progress_background)
		_daily_goal_progress.add_theme_stylebox_override("fill", progress_fill)
		card_body.add_child(_daily_goal_progress)
	card.connect("card_clicked", Callable(self, "_on_bento_card_clicked"))
	if id != "career_shift":
		card.focus_entered.connect(_on_menu_control_focus_entered.bind(card))
	var card_parent: Control = _bento_row if id == "career_shift" else _secondary_bento_row
	card_parent.add_child(card)
	_feature_cards[id] = card


func _on_profile_updated(profile: Dictionary) -> void:
	_refresh_career_profile(profile)


func _refresh_daily_goal_card(goals: Array[Dictionary]) -> void:
	if not is_instance_valid(_daily_goal_title):
		return
	var active_goal: Dictionary = {}
	var completed_count := 0
	var total_reward := 0
	for goal in goals:
		total_reward += maxi(0, int(goal.get("reward_xp", 0)))
		if bool(goal.get("completed", false)):
			completed_count += 1
		elif active_goal.is_empty():
			active_goal = goal
	var total_goals := maxi(1, goals.size())
	if active_goal.is_empty():
		_daily_goal_title.text = "All Daily Goals Complete"
		_daily_goal_subtitle.text = "%d / %d daily goals complete" % [completed_count, total_goals]
		_daily_goal_progress.max_value = total_goals
		_daily_goal_progress.value = completed_count
		_daily_goal_xp_label.text = "%d XP" % total_reward
	else:
		var target := maxi(1, int(active_goal.get("target", 1)))
		var progress := clampi(int(active_goal.get("progress", 0)), 0, target)
		_daily_goal_title.text = str(active_goal.get("card_title",
			active_goal.get("title", "Today's objective")))
		_daily_goal_subtitle.text = "%d / %d %s" % [progress, target,
			str(active_goal.get("progress_label", "complete today"))]
		_daily_goal_progress.max_value = target
		_daily_goal_progress.value = progress
		_daily_goal_xp_label.text = "+%d XP" % maxi(0, int(active_goal.get("reward_xp", 0)))
	_daily_goal_xp_label.add_theme_font_size_override("font_size", 11)
	_daily_goal_xp_label.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	if is_instance_valid(_hub_mission_status):
		_hub_mission_status.text = "%s\n%s" % [
			_daily_goal_title.text, _daily_goal_subtitle.text]
	if is_instance_valid(_daily_goals_popover):
		_daily_goals_popover.refresh_goals()


func _on_profile_xp_progress_changed(_value: float) -> void:
	# XP is driven by the saved profile, never by direct user input.
	pass


func _refresh_career_profile(profile: Dictionary) -> void:
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	if _career_progression.has_method("load_state"):
		_career_progression.call("load_state")
	var career_snapshot: Dictionary = _career_progression.call("snapshot")
	var current_rank: Dictionary = {}
	var next_rank: Dictionary = {}
	if _career_progression.has_method("current_rank_definition"):
		var current_value: Variant = _career_progression.call("current_rank_definition")
		if current_value is Dictionary:
			current_rank = current_value
	if _career_progression.has_method("next_rank_definition"):
		var next_value: Variant = _career_progression.call("next_rank_definition")
		if next_value is Dictionary:
			next_rank = next_value
	var pharmacist_name := ProfileIdentity.display_pharmacist_name(
		str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	var character_id := PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	var portrait := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
	if is_instance_valid(_profile_title):
		_profile_title.text = pharmacist_name
	if portrait != null and is_instance_valid(_profile_portrait):
		_profile_portrait.texture = portrait

	var xp := maxi(0, int(career_snapshot.get("clinical_xp", 0)))
	var rank_id := str(career_snapshot.get("rank_id", "pharmacy_student"))
	var rank_label := str(current_rank.get("label", _pretty_rank_label(rank_id))).to_upper()
	var threshold := maxi(xp, int(next_rank.get("minimum_xp", xp)))
	var safety_attempts := maxi(0, int(career_snapshot.get("safety_attempts", 0)))
	var safety := "—" if safety_attempts == 0 else "%d%%" % roundi(
		float(career_snapshot.get("safety_rating", 0.0)))
	var accuracy_attempts := maxi(0, int(career_snapshot.get("accuracy_attempts", 0)))
	var accuracy := "—"
	if accuracy_attempts > 0:
		accuracy = "%d%%" % roundi(float(career_snapshot.get("accuracy_total", 0.0))
			/ float(accuracy_attempts))
	if is_instance_valid(_profile_subtitle):
		_profile_subtitle.text = rank_label
	if is_instance_valid(_profile_metrics):
		var xp_progress_text := "XP %s · %s" % [_format_integer(xp), rank_label]
		if _career_progression.has_method("next_rank_definition"):
			xp_progress_text = "%s XP · MAX RANK" % _format_integer(xp) \
				if next_rank.is_empty() else "XP %s / %s" % [
					_format_integer(xp), _format_integer(threshold)]
		_profile_metrics.text = "%s  ·  SAFE %s  ·  ACC %s" % [
			xp_progress_text, safety, accuracy]
	if is_instance_valid(_profile_xp):
		_profile_xp.max_value = maxf(1.0, float(threshold))
		_profile_xp.value = clampf(float(xp), 0.0, _profile_xp.max_value)
	var shift_day := maxi(1, int(profile.get("shift_day", 1)))
	var completed_shifts := maxi(0, int(profile.get("shifts_completed", 0)))
	var has_saved_progress := completed_shifts > 0 or shift_day > 1 or xp > 0
	if is_instance_valid(_career_hero_card):
		_career_hero_card.call("update_career_progress", shift_day,
			completed_shifts, has_saved_progress)
	_refresh_active_career_presentation()
	var verified_cases := maxi(0, int(profile.get("total_prescriptions_verified", 0)))
	if is_instance_valid(_learning_record_shifts_label):
		_learning_record_shifts_label.text = "%d SHIFTS" % completed_shifts
	if is_instance_valid(_learning_record_subtitle):
		_learning_record_subtitle.text = "%d cases reviewed • Audit past prescriptions" % verified_cases
	if is_instance_valid(_learning_record_popover):
		_learning_record_popover.refresh_record()
	var daily_goals: Array[Dictionary] = []
	if _save_manager != null and _save_manager.has_method("get_daily_goals"):
		var raw_goals: Variant = _save_manager.call("get_daily_goals")
		if raw_goals is Array:
			for goal_value in raw_goals as Array:
				if goal_value is Dictionary:
					daily_goals.append((goal_value as Dictionary).duplicate(true))
	_refresh_daily_goal_card(daily_goals)
	if is_instance_valid(_profile_popover):
		_profile_popover.refresh_profile()


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result


func _pretty_rank_label(rank_id: String) -> String:
	return rank_id.replace("_", " ").capitalize() if not rank_id.is_empty() else "Pharmacy Student"


func _on_career_progression_changed(_state: Dictionary) -> void:
	# The progression object that emitted the signal is already current. Refresh
	# the active facility readout without reloading or switching save profiles.
	_refresh_active_career_presentation()


func _refresh_active_career_presentation() -> void:
	if _career_progression == null or not _career_progression.has_method("get_active_difficulty"):
		return
	var tier_id := str(_career_progression.call("get_active_difficulty"))
	var tier_label := tier_id.to_upper()
	if _career_progression.has_method("get_difficulty_tiers"):
		var tiers_value: Variant = _career_progression.call("get_difficulty_tiers")
		if tiers_value is Array:
			for tier_value in tiers_value as Array:
				if tier_value is Dictionary and str(tier_value.get("id", "")) == tier_id:
					tier_label = str(tier_value.get("label", tier_label)).to_upper()
					break
	var tier_profile: Dictionary = {}
	if _career_progression.has_method("get_tier_save_state"):
		var profile_value: Variant = _career_progression.call("get_tier_save_state", tier_id)
		if profile_value is Dictionary:
			tier_profile = profile_value
	var statuses: Array = []
	if _career_progression.has_method("get_pharmacy_progression_status"):
		var status_value: Variant = _career_progression.call(
			"get_pharmacy_progression_status", tier_id)
		if status_value is Array:
			statuses = status_value
	var pharmacy_index := int(tier_profile.get("current_pharmacy_index", 0))
	var pharmacy_name := "NO OPEN FACILITY"
	if pharmacy_index >= 0 and pharmacy_index < statuses.size() \
			and statuses[pharmacy_index] is Dictionary \
			and bool(statuses[pharmacy_index].get("unlocked", false)):
		pharmacy_name = str(statuses[pharmacy_index].get("name", pharmacy_name))
	else:
		for value in statuses:
			if value is Dictionary and bool(value.get("unlocked", false)):
				pharmacy_name = str(value.get("name", pharmacy_name))
				break
	var active_context := "%s - %s" % [tier_label.capitalize(), pharmacy_name]
	if is_instance_valid(_active_context_label):
		_active_context_label.text = active_context
		_active_context_label.add_theme_color_override("font_color", Color("#FFE52C"))
	if is_instance_valid(_career_hero_card):
		var hero_subtitle := _career_hero_card.find_child(
			"CareerHeroSubtitle", true, false) as Label
		if hero_subtitle != null:
			hero_subtitle.text = "%s TIER  ·  %s" % [tier_label, pharmacy_name.to_upper()]
			hero_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _on_profile_identity_preview(display_name: String, character_id: String) -> void:
	if is_instance_valid(_profile_title):
		_profile_title.text = display_name
	var portrait := PharmacistCharacterCatalog.portrait_texture_for_id(character_id)
	if portrait != null and is_instance_valid(_profile_portrait):
		_profile_portrait.texture = portrait


func _on_profile_button_pressed() -> void:
	if is_instance_valid(_career_overlay):
		return
	if not is_instance_valid(_profile_popover):
		return
	_play_ui_sound("ui_click")
	if _profile_popover.is_open():
		_close_profile_popover()
		return
	_close_other_dashboard_popovers("profile")
	_focus_before_profile = get_viewport().gui_get_focus_owner() as Control
	_position_profile_popover()
	_profile_popover.open_popover()


func _position_profile_popover() -> void:
	if not is_instance_valid(_profile_popover) or not is_instance_valid(_profile_button):
		return
	var screen := get_viewport_rect().size
	var popover_size := _profile_popover.custom_minimum_size
	var right_edge := screen.x - 10.0
	var left_edge := clampf(_profile_button.position.x + _profile_button.size.x - popover_size.x,
		10.0, maxf(10.0, right_edge - popover_size.x))
	var top_edge := _profile_button.position.y + _profile_button.size.y + 8.0
	top_edge = minf(top_edge, maxf(10.0, screen.y - popover_size.y - 10.0))
	_profile_popover.set_open_position(Vector2(left_edge, top_edge))


func _close_profile_popover(immediate: bool = false) -> void:
	if is_instance_valid(_profile_popover):
		_profile_popover.close_popover(immediate)


func _close_other_dashboard_popovers(active: String) -> void:
	if active != "profile":
		_close_profile_popover(true)
	if active != "daily":
		_close_daily_goals_popover(true)
	if active != "learning":
		_close_learning_record_popover(true)


func _toggle_daily_goals_popover() -> void:
	if not is_instance_valid(_daily_goals_popover):
		return
	_play_ui_sound("ui_click")
	if _daily_goals_popover.is_open():
		_close_daily_goals_popover()
		return
	_close_other_dashboard_popovers("daily")
	var anchor := _hub_link_anchor("OpenDailyGoals")
	if anchor == null:
		return
	_position_daily_goals_popover(anchor)
	if is_instance_valid(_daily_goal_card):
		_daily_goal_card.set_goal_popover_open(true)
	_daily_goals_popover.open_popover()
	_play_ui_sound("ui_open")


func _position_daily_goals_popover(anchor: Control = null) -> void:
	if not is_instance_valid(_daily_goals_popover):
		return
	if anchor == null:
		anchor = _hub_link_anchor("OpenDailyGoals")
	if anchor == null:
		return
	var card_rect := anchor.get_global_rect()
	var viewport_size := get_viewport_rect().size
	var full_size := Vector2(DailyGoalsPopover.POPOVER_SIZE.x,
		DailyGoalsPopover.POPOVER_SIZE.y + DailyGoalsPopover.POINTER_HEIGHT)
	var available_height := minf(viewport_size.y - 20.0,
		maxf(1.0, card_rect.position.y - 10.0))
	var scale_factor := _popover_fit_scale(viewport_size, full_size, available_height)
	_daily_goals_popover.scale = Vector2.ONE * scale_factor
	var popover_size := DailyGoalsPopover.POPOVER_SIZE * scale_factor
	var left_edge := clampf(card_rect.get_center().x - popover_size.x * 0.5,
		10.0, maxf(10.0, viewport_size.x - popover_size.x - 10.0))
	var top_edge := maxf(10.0, card_rect.position.y - popover_size.y \
		- DailyGoalsPopover.POINTER_HEIGHT * scale_factor)
	var global_position := Vector2(left_edge, top_edge)
	_daily_goals_popover.set_open_position(global_position)
	_daily_goals_popover.set_pointer_x((card_rect.get_center().x - left_edge) / scale_factor)


func _popover_fit_scale(viewport_size: Vector2, popover_size: Vector2,
		available_height: float = -1.0) -> float:
	var width_scale := maxf(1.0, viewport_size.x - 20.0) / maxf(1.0, popover_size.x)
	var height_limit := viewport_size.y - 20.0
	if available_height >= 0.0:
		height_limit = minf(height_limit, available_height)
	var height_scale := maxf(1.0, height_limit) / maxf(1.0, popover_size.y)
	return clampf(minf(1.0, minf(width_scale, height_scale)), 0.55, 1.0)


func _refresh_daily_goals_popover_layout() -> void:
	if not is_instance_valid(_daily_goals_popover) or not _daily_goals_popover.is_open():
		return
	var anchor := _hub_link_anchor("OpenDailyGoals")
	if anchor == null:
		_close_daily_goals_popover()
		return
	_position_daily_goals_popover(anchor)


func _hub_link_anchor(node_name: String) -> Control:
	if is_instance_valid(_hub_mission_board) and _hub_mission_board.visible:
		var hub_button := _hub_mission_board.get_node_or_null(
			"DutyBriefContent/DutyBriefLinks/" + node_name) as Control
		if hub_button != null and hub_button.is_visible_in_tree():
			return hub_button
	if is_instance_valid(_bento_row) and _bento_row.visible:
		var fallback: Control = _daily_goal_card if node_name == "OpenDailyGoals" \
			else _learning_record_card
		if is_instance_valid(fallback) and fallback.visible:
			return fallback
	return null


func _close_daily_goals_popover(immediate: bool = false) -> void:
	if is_instance_valid(_daily_goals_popover):
		_daily_goals_popover.close_popover(immediate)
	if is_instance_valid(_daily_goal_card):
		_daily_goal_card.set_goal_popover_open(false)


func _toggle_learning_record_popover() -> void:
	if not is_instance_valid(_learning_record_popover):
		return
	_play_ui_sound("ui_click")
	if _learning_record_popover.is_open():
		_close_learning_record_popover()
		return
	_close_other_dashboard_popovers("learning")
	var anchor := _hub_link_anchor("OpenCareerLog")
	if anchor == null:
		return
	if is_instance_valid(_learning_record_card):
		_learning_record_card.set_learning_record_popover_open(true)
	_position_learning_record_popover(anchor)
	_learning_record_popover.open_popover()
	_play_ui_sound("ui_open")


func _position_learning_record_popover(anchor: Control = null) -> void:
	if not is_instance_valid(_learning_record_popover):
		return
	if anchor == null:
		anchor = _hub_link_anchor("OpenCareerLog")
	if anchor == null:
		return
	var card_rect := anchor.get_global_rect()
	var viewport_size := get_viewport_rect().size
	var popover_size: Vector2 = LearningRecordPopoverScript.POPOVER_SIZE
	var scale_factor := _popover_fit_scale(viewport_size, popover_size,
		minf(viewport_size.y - 20.0, card_rect.position.y - 10.0))
	_learning_record_popover.scale = Vector2.ONE * scale_factor
	var scaled_size := popover_size * scale_factor
	var left_edge := clampf(card_rect.get_center().x - scaled_size.x * 0.5,
		10.0, maxf(10.0, viewport_size.x - scaled_size.x - 10.0))
	var top_edge := maxf(10.0, card_rect.position.y - scaled_size.y)
	var global_position := Vector2(left_edge, top_edge)
	_learning_record_popover.set_open_position(global_position)
	_learning_record_popover.set_pointer_x((card_rect.get_center().x - left_edge) / scale_factor)


func _refresh_learning_record_popover_layout() -> void:
	if not is_instance_valid(_learning_record_popover) or not _learning_record_popover.is_open():
		return
	var anchor := _hub_link_anchor("OpenCareerLog")
	if anchor == null:
		_close_learning_record_popover()
		return
	_position_learning_record_popover(anchor)


func _close_learning_record_popover(immediate: bool = false) -> void:
	if is_instance_valid(_learning_record_popover):
		_learning_record_popover.close_popover(immediate)
	if is_instance_valid(_learning_record_card):
		_learning_record_card.set_learning_record_popover_open(false)


func _on_learning_record_analytics_requested() -> void:
	_close_learning_record_popover()
	var analytics_index := TAB_NAMES.find("ANALYTICS")
	if analytics_index >= 0:
		_select_tab(analytics_index)
		_tabs[analytics_index].call_deferred("grab_focus")


func _on_daily_goal_start_shift_requested() -> void:
	_close_daily_goals_popover()
	_clear_rotation_launch_configuration()
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = true
	_go(SHIFT_SCENE_PATH)


func _open_career_overlay() -> void:
	if is_instance_valid(_career_overlay):
		return
	_close_other_dashboard_popovers("none")
	_focus_before_profile = get_viewport().gui_get_focus_owner() as Control
	_career_overlay = CareerOverlayScene.instantiate() as CareerCompetenciesOverlay
	_career_overlay.name = "CareerCompetenciesOverlay"
	_career_overlay.configure(_save_manager, _career_progression)
	_career_overlay.closed.connect(_on_career_overlay_closed)
	add_child(_career_overlay)
	_play_ui_sound("ui_open")


func _on_career_overlay_closed() -> void:
	_career_overlay = null
	if is_instance_valid(_profile_button):
		_profile_button.call_deferred("grab_focus")


func _build_footer() -> void:
	_controls_hint.add_theme_constant_override("separation", 10)
	_controls_hint.mouse_filter = Control.MOUSE_FILTER_PASS

	_disclaimer = Label.new()
	_disclaimer.name = "Disclaimer"
	_disclaimer.text = "Educational simulation only — not a diagnostic service or accredited training."
	_disclaimer.tooltip_text = _disclaimer.text
	_disclaimer.add_theme_font_size_override("font_size", 9)
	_disclaimer.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_disclaimer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disclaimer.visible = false
	_controls_hint.add_child(_disclaimer)

	var spacer := Control.new()
	spacer.name = "FooterSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_hint.add_child(spacer)

	_key_prompts = HBoxContainer.new()
	_key_prompts.name = "KeyPrompts"
	_key_prompts.add_theme_constant_override("separation", 15)
	_key_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_hint.add_child(_key_prompts)
	var prompts := [
		["ENTER", "SELECT"],
		["Q/E", "SWITCH TABS"],
		["↑/↓", "NAVIGATE"],
		["ESC", "EXIT"],
	]
	for index in prompts.size():
		var prompt: Array = prompts[index]
		var prompt_group := _make_key_prompt(str(prompt[0]), str(prompt[1]))
		if index > 0:
			var separator := Label.new()
			separator.name = "PromptSeparator"
			separator.text = "•"
			separator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			separator.add_theme_font_size_override("font_size", 8)
			separator.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
			separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
			separator.visible = false
			prompt_group.add_child(separator)
			prompt_group.move_child(separator, 0)
		_key_prompts.add_child(prompt_group)

	_key_prompt_plate = Panel.new()
	_key_prompt_plate.name = "HomeKeyPromptPlate"
	_key_prompt_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_prompt_plate.z_index = 19
	add_child(_key_prompt_plate)

	_tagline_panel = PanelContainer.new()
	_tagline_panel.name = "HomeTagline"
	_tagline_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tagline_panel.tooltip_text = "Beyond the Classroom. Into Practice. " + _disclaimer.text
	var tagline_row := HBoxContainer.new()
	tagline_row.name = "TaglineContent"
	tagline_row.add_theme_constant_override("separation", 10)
	tagline_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tagline_panel.add_child(tagline_row)
	var tagline_accent := ColorRect.new()
	tagline_accent.name = "TaglineAccent"
	tagline_accent.custom_minimum_size = Vector2(8.0, 28.0)
	tagline_accent.color = Color("#FFE128")
	tagline_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagline_row.add_child(tagline_accent)
	_tagline_label = Label.new()
	_tagline_label.name = "TaglineText"
	_tagline_label.text = "Beyond the Classroom. Into Practice."
	_tagline_label.add_theme_font_size_override("font_size", 18)
	_tagline_label.add_theme_color_override("font_color", Color("#FFE128"))
	_tagline_label.add_theme_constant_override("outline_size", 1)
	_tagline_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_tagline_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tagline_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagline_row.add_child(_tagline_label)
	_tagline_panel.z_index = 20
	add_child(_tagline_panel)
	_tagline_artwork = HomeTaglineSlashArt.new()
	_tagline_artwork.name = "HomeTaglineSlashArt"
	_tagline_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tagline_artwork.z_index = 21
	add_child(_tagline_artwork)


func _make_key_prompt(key_text: String, action_text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.add_theme_constant_override("separation", 7)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_parts := key_text.split("/")
	for index in key_parts.size():
		var keycap := PanelContainer.new()
		keycap.name = "Keycap" if index == 0 else "KeycapSecondary"
		keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key_label := Label.new()
		key_label.name = "KeyLabel" if index == 0 else "KeyLabelSecondary"
		key_label.text = str(key_parts[index])
		key_label.add_theme_font_size_override("font_size", 12)
		key_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keycap.add_child(key_label)
		var cap_width := 32.0
		if key_text == "ENTER":
			cap_width = 60.0
		elif key_text == "ESC":
			cap_width = 48.0
		keycap.custom_minimum_size = Vector2(cap_width, 31.0)
		prompt.add_child(keycap)

	var label := Label.new()
	label.name = "ActionLabel"
	label.text = action_text
	label.add_theme_font_size_override("font_size", 14)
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


func _build_hub_mission_board() -> void:
	_hub_mission_board = PanelContainer.new()
	_hub_mission_board.name = "CareerHubDutyBoard"
	_hub_mission_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_hub_mission_board.z_index = 18
	_hub_mission_board.visible = false
	var stack := VBoxContainer.new()
	stack.name = "DutyBriefContent"
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hub_mission_board.add_child(stack)

	var eyebrow := Label.new()
	eyebrow.name = "DutyBriefEyebrow"
	eyebrow.text = "TODAY AT THE COUNTER"
	eyebrow.add_theme_font_size_override("font_size", 8)
	eyebrow.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(eyebrow)

	_hub_mission_status = Label.new()
	_hub_mission_status.name = "DutyBriefMessage"
	_hub_mission_status.text = "CHECK WITH CARE. COUNSEL CLEARLY."
	_hub_mission_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_mission_status.add_theme_font_size_override("font_size", 12)
	_hub_mission_status.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_hub_mission_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_hub_mission_status)

	var links := HBoxContainer.new()
	links.name = "DutyBriefLinks"
	links.add_theme_constant_override("separation", 6)
	links.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.add_child(links)

	var goals_button := _create_hub_link_button("OpenDailyGoals", "TODAY'S GOALS")
	goals_button.pressed.connect(_toggle_daily_goals_popover)
	links.add_child(goals_button)
	var record_button := _create_hub_link_button("OpenCareerLog", "CAREER LOG")
	record_button.pressed.connect(_toggle_learning_record_popover)
	links.add_child(record_button)

	add_child(_hub_mission_board)
	for button in [goals_button, record_button]:
		button.focus_entered.connect(_on_menu_control_focus_entered.bind(button))
		button.focus_exited.connect(_animate_control.bind(button, false))
		button.mouse_entered.connect(_on_control_mouse_entered.bind(button))


func _create_hub_link_button(node_name: String, label_text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label_text
	_apply_hub_link_button_style(button)
	button.tooltip_text = "Open %s." % label_text.to_lower()
	return button


func _apply_hub_link_button_style(button: Button) -> void:
	button.custom_minimum_size = Vector2(0.0, 44.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 8)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.025, 0.067, 0.050, 0.90)
		style.border_color = Color(ThemeFactory.COL_EMERALD.r,
			ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.44)
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = 5.0
		style.content_margin_bottom = 5.0
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("hover", ThemeFactory.create_keycap_style())
	button.add_theme_stylebox_override("focus", ThemeFactory.create_keycap_style())
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)


func _style_hub_mission_board() -> void:
	if not is_instance_valid(_hub_mission_board):
		return
	var board_style := StyleBoxFlat.new()
	board_style.bg_color = Color(0.012, 0.025, 0.021, 0.91)
	board_style.border_color = Color(ThemeFactory.COL_GOLD.r,
		ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.54)
	board_style.set_border_width_all(1)
	board_style.set_corner_radius_all(7)
	board_style.content_margin_left = 13.0
	board_style.content_margin_right = 13.0
	board_style.content_margin_top = 9.0
	board_style.content_margin_bottom = 9.0
	_hub_mission_board.add_theme_stylebox_override("panel", board_style)
	var eyebrow := _hub_mission_board.find_child("DutyBriefEyebrow", true, false) as Label
	if eyebrow != null:
		eyebrow.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	if is_instance_valid(_hub_mission_status):
		_hub_mission_status.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	for button in _hub_mission_board.find_children("Open*", "Button", true, false):
		_apply_hub_link_button_style(button as Button)


func _style_menu() -> void:
	if is_instance_valid(_career_hero_card):
		# CareerHeroCard owns its exact colors, motion, and AudioManager cues;
		# exclude its outer Button and embedded CTA from the generic AudioKit hooks.
		_career_hero_card.set_meta("pps_menu_feedback_wired", true)
		var hero_cta := _career_hero_card.find_child("LaunchCTA", true, false) as Button
		if hero_cta != null:
			hero_cta.set_meta("pps_menu_feedback_wired", true)
	MenuStyle.apply(self)
	if is_instance_valid(_hub_rail_title):
		_hub_rail_title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	if is_instance_valid(_hub_rail_caption):
		_hub_rail_caption.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_style_hub_mission_board()
	if is_instance_valid(_shifts_view) and _shifts_view.has_method("reapply_styles"):
		_shifts_view.call("reapply_styles")
	if is_instance_valid(_career_hero_card):
		_career_hero_card.call("reapply_hero_style")
	if is_instance_valid(_learning_record_card):
		_learning_record_card.apply_pps_style()
	if is_instance_valid(_learning_record_popover):
		_learning_record_popover.call("reapply_record_styles")

	# A restrained dark duty rail lets the actual pharmacy floor stay dominant.
	var home_rail := StyleBoxFlat.new()
	home_rail.bg_color = Color(0.010, 0.023, 0.019, 0.88)
	home_rail.border_color = Color(0.82, 0.73, 0.47, 0.46)
	home_rail.set_border_width_all(1)
	home_rail.set_corner_radius_all(8)
	home_rail.content_margin_left = 6.0
	home_rail.content_margin_right = 6.0
	home_rail.content_margin_top = 7.0
	home_rail.content_margin_bottom = 7.0
	home_rail.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	home_rail.shadow_size = 14
	home_rail.shadow_offset = Vector2(0.0, 4.0)
	home_rail.anti_aliasing = true
	_menu_glass.add_theme_stylebox_override("panel", home_rail)
	_brand_subtitle.add_theme_color_override("font_color", ThemeFactory.FFXVI_GOLD)
	_brand_subtitle.add_theme_constant_override("font_spacing", 3)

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
		if not is_instance_valid(card):
			continue
		if card.has_method("apply_pps_style"):
			card.call("apply_pps_style")
		elif card.has_method("reapply_hero_style"):
			card.call("reapply_hero_style")


func _refresh_action_visuals() -> void:
	for action_name in _action_visuals.keys():
		var button := get_node_or_null("MenuColumn/" + str(action_name)) as Button
		var visual: Dictionary = _action_visuals[action_name]
		if button == null:
			continue
		MenuStyle.refresh_reference_row(button)
		_apply_action_row_style(button, visual, _home_layout_scale)


func _apply_action_row_style(button: Button, visual: Dictionary, scale_factor: float) -> void:
	var active := button.has_focus() or bool(button.get_meta("pps_reference_row_hovered", false))
	var normal := _home_action_row_style(false, scale_factor)
	var highlighted := _home_action_row_style(true, scale_factor)
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, normal.duplicate(true))
	button.add_theme_stylebox_override("hover", highlighted.duplicate(true))
	button.add_theme_stylebox_override("focus", highlighted.duplicate(true))
	button.add_theme_stylebox_override("pressed", highlighted.duplicate(true))
	if active:
		button.add_theme_stylebox_override("normal", highlighted.duplicate(true))
	var number := visual.get("number") as Label
	if number != null:
		number.add_theme_color_override("font_color",
			Color("#FFE52C") if active else Color("#F8FBF8"))
	var title := visual.get("title") as Label
	if title != null:
		title.add_theme_color_override("font_color", Color("#FFFFFF"))
	var subtitle := visual.get("subtitle") as Label
	if subtitle != null:
		subtitle.add_theme_color_override("font_color", Color("#F0F2ED"))
	var context := visual.get("context") as Label
	if context != null:
		context.add_theme_color_override("font_color", Color("#FFE52C"))
	var arrow := visual.get("arrow") as Label
	if arrow != null:
		arrow.add_theme_color_override("font_color", Color("#FFE52C"))
	var icon := visual.get("icon") as TextureRect
	if icon != null:
		icon.modulate = Color("#FFE52C") if active else Color("#F7FAF8")
	var badge := visual.get("badge") as PanelContainer
	if badge != null:
		badge.add_theme_stylebox_override("panel", _home_action_badge_style(active, scale_factor))


func _home_action_row_style(active: bool, scale_factor: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.034, 0.028, 0.80) if not active \
		else Color(0.065, 0.073, 0.040, 0.96)
	style.border_color = Color(0.78, 0.82, 0.74, 0.22) if not active \
		else Color(0.88, 0.74, 0.34, 0.94)
	style.set_border_width_all(maxi(1, roundi((1.0 if not active else 2.0) * scale_factor)))
	style.set_corner_radius_all(maxi(4, roundi(7.0 * scale_factor)))
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.anti_aliasing = true
	style.shadow_size = maxi(0, roundi((0.0 if not active else 6.0) * scale_factor))
	style.shadow_color = Color(0.55, 0.40, 0.10, 0.30 if active else 0.0)
	style.shadow_offset = Vector2.ZERO
	return style


func _home_action_badge_style(active: bool, scale_factor: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.28, 0.10, 0.82) if not active \
		else Color(0.44, 0.36, 0.0, 0.92)
	style.border_color = Color(0.10, 0.85, 0.30, 0.78) if not active \
		else Color("#FFE21F")
	style.set_border_width_all(maxi(1, roundi(1.3 * scale_factor)))
	style.set_corner_radius_all(maxi(5, roundi(9.0 * scale_factor)))
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _style_top_bar() -> void:
	# Dark translucent header with the thin gold-green lower keyline from the
	# supplied Home screen, while the photographic background stays visible.
	var header := StyleBoxFlat.new()
	header.bg_color = Color(0.015, 0.018, 0.014, 0.86)
	header.border_color = Color(0.84, 0.78, 0.31, 0.62)
	header.set_border_width_all(0)
	header.border_width_bottom = 2
	header.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	header.shadow_size = 8
	header.shadow_offset = Vector2(0.0, 3.0)
	_ribbon_plate.add_theme_stylebox_override("panel", header)
	_header_brand_name.add_theme_color_override("font_color", Color("#F6F7F5"))
	_header_brand_subtitle.add_theme_color_override("font_color", Color("#FFE42A"))
	for tab in _tabs + _route_tabs:
		tab.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
		tab.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
		tab.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
		tab.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
		tab.add_theme_font_size_override("font_size", 1)
	_update_top_tab_indicators()


func _style_profile() -> void:
	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(0.006, 0.012, 0.009, 0.91)
	resting.border_color = Color("#72E946")
	resting.set_border_width_all(2)
	resting.set_corner_radius_all(20)
	resting.content_margin_left = 10.0
	resting.content_margin_right = 10.0
	resting.content_margin_top = 6.0
	resting.content_margin_bottom = 6.0
	var active := resting.duplicate(true) as StyleBoxFlat
	active.bg_color = Color(0.012, 0.045, 0.020, 0.97)
	active.border_color = Color("#FFE52C")
	active.set_border_width_all(2)
	active.shadow_color = Color(0.28, 0.91, 0.18, 0.35)
	active.shadow_size = 8
	_profile_button.add_theme_stylebox_override("normal", resting)
	_profile_button.add_theme_stylebox_override("hover", active)
	_profile_button.add_theme_stylebox_override("pressed", active)
	_profile_button.add_theme_stylebox_override("focus", active)
	_profile_button.add_theme_stylebox_override("disabled", resting)
	_profile_button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	_profile_title.add_theme_color_override("font_color", Color("#FFE52C"))
	_profile_subtitle.add_theme_color_override("font_color", Color("#F5F7F2"))
	_profile_metrics.add_theme_color_override("font_color", Color("#E0E6E1"))

	var avatar_style := StyleBoxFlat.new()
	avatar_style.bg_color = Color(0.10, 0.20, 0.15, 0.96)
	avatar_style.border_color = Color("#71EE41")
	avatar_style.set_border_width_all(2)
	avatar_style.set_corner_radius_all(18)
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
	_disclaimer.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	var tagline_style := StyleBoxFlat.new()
	tagline_style.bg_color = Color(0.006, 0.012, 0.009, 0.88)
	tagline_style.border_color = Color("#FFE128")
	tagline_style.set_border_width_all(1)
	tagline_style.border_width_left = 0
	tagline_style.set_corner_radius_all(12)
	tagline_style.content_margin_left = 56.0
	tagline_style.content_margin_right = 14.0
	tagline_style.content_margin_top = 5.0
	tagline_style.content_margin_bottom = 5.0
	tagline_style.shadow_color = Color(0.90, 0.69, 0.0, 0.30)
	tagline_style.shadow_size = 8
	tagline_style.shadow_offset = Vector2.ZERO
	_tagline_panel.add_theme_stylebox_override("panel", tagline_style)
	_tagline_label.add_theme_color_override("font_color", Color("#FFE128"))

	var prompt_plate_style := StyleBoxFlat.new()
	prompt_plate_style.bg_color = Color(0.004, 0.010, 0.009, 0.88)
	prompt_plate_style.border_color = Color(0.10, 0.85, 0.72, 0.55)
	prompt_plate_style.set_border_width_all(1)
	prompt_plate_style.set_corner_radius_all(13)
	prompt_plate_style.content_margin_left = 12.0
	prompt_plate_style.content_margin_right = 12.0
	prompt_plate_style.content_margin_top = 7.0
	prompt_plate_style.content_margin_bottom = 7.0
	prompt_plate_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	prompt_plate_style.shadow_size = 8
	_key_prompt_plate.add_theme_stylebox_override("panel", prompt_plate_style)
	for prompt in _key_prompts.get_children():
		for prompt_child in prompt.get_children():
			if prompt_child is PanelContainer:
				var keycap := prompt_child as PanelContainer
				var key_style := StyleBoxFlat.new()
				key_style.bg_color = Color(0.004, 0.010, 0.009, 0.91)
				key_style.border_color = Color("#20D7B4")
				key_style.set_border_width_all(1)
				key_style.set_corner_radius_all(6)
				key_style.content_margin_left = 5.0
				key_style.content_margin_right = 5.0
				key_style.content_margin_top = 3.0
				key_style.content_margin_bottom = 3.0
				keycap.add_theme_stylebox_override("panel", key_style)
				for key_label_value in keycap.get_children():
					if key_label_value is Label:
						(key_label_value as Label).add_theme_color_override(
							"font_color", Color("#F6FBF8"))
			elif prompt_child is Label and prompt_child.name == "ActionLabel":
				(prompt_child as Label).add_theme_color_override(
					"font_color", Color("#F6FBF8"))


func _style_notice() -> void:
	var style := ThemeFactory.create_glass_panel(8, true)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_notice_panel.add_theme_stylebox_override("panel", style)


func _connect_menu_actions() -> void:
	_play_button.pressed.connect(_on_play_pressed)
	($MenuColumn/NewCareer as Button).pressed.connect(_on_new_career_pressed)
	($MenuColumn/Tutorial as Button).pressed.connect(_on_tutorial_pressed)
	# The visible fourth action is the formulary. Career history stays on the
	# in-world duty brief and the analytics workspace.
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
	_credits_button = $MenuColumn/Credits as Button
	_credits_button.pressed.connect(_on_credits_pressed)
	($MenuColumn/ExitGame as Button).pressed.connect(_on_exit_game_pressed)
	_profile_button.pressed.connect(_on_profile_button_pressed)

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
	for tab in _tabs + _route_tabs:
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
	var ribbon_tabs := _tabs + _route_tabs
	if _top_bar.visible and not ribbon_tabs.is_empty():
		for index in ribbon_tabs.size():
			if index > 0:
				ribbon_tabs[index].focus_neighbor_left = ribbon_tabs[index].get_path_to(ribbon_tabs[index - 1])
			else:
				ribbon_tabs[index].focus_neighbor_left = ribbon_tabs[index].get_path_to(_play_button)
			if index + 1 < ribbon_tabs.size():
				ribbon_tabs[index].focus_neighbor_right = ribbon_tabs[index].get_path_to(ribbon_tabs[index + 1])
			elif _profile_button.visible:
				ribbon_tabs[index].focus_neighbor_right = ribbon_tabs[index].get_path_to(_profile_button)
		ribbon_tabs[0].focus_neighbor_bottom = ribbon_tabs[0].get_path_to(_play_button)
		rows[0].focus_neighbor_top = rows[0].get_path_to(ribbon_tabs[0])
		for row in rows:
			row.focus_neighbor_right = row.get_path_to(ribbon_tabs[0])
		if _profile_button.visible:
			_profile_button.focus_neighbor_left = _profile_button.get_path_to(ribbon_tabs.back())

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
	if _secondary_bento_row.visible and visible_cards.size() >= 3:
		var hero_card := _feature_cards.get("career_shift") as Button
		var progress_card := _feature_cards.get("progress") as Button
		var goal_card := _feature_cards.get("daily_challenge") as Button
		if hero_card != null and progress_card != null and goal_card != null:
			hero_card.focus_neighbor_left = NodePath()
			hero_card.focus_neighbor_right = NodePath()
			hero_card.focus_neighbor_bottom = hero_card.get_path_to(progress_card)
			progress_card.focus_neighbor_top = progress_card.get_path_to(hero_card)
			goal_card.focus_neighbor_top = goal_card.get_path_to(hero_card)
			progress_card.focus_neighbor_right = progress_card.get_path_to(goal_card)
			goal_card.focus_neighbor_left = goal_card.get_path_to(progress_card)
	var shift_left: Control = ribbon_tabs.back() if _top_bar.visible and not ribbon_tabs.is_empty() else _play_button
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
		first_card if first_card != null and first_card.visible else _play_button)
	if _profile_button.visible:
		_profile_button.focus_neighbor_bottom = _profile_button.get_path_to(_shift_scene_button)
	if is_instance_valid(_hub_mission_board) and _hub_mission_board.visible:
		var goals_link := _hub_mission_board.get_node(
			"DutyBriefContent/DutyBriefLinks/OpenDailyGoals") as Button
		var record_link := _hub_mission_board.get_node(
			"DutyBriefContent/DutyBriefLinks/OpenCareerLog") as Button
		if not rows.is_empty():
			rows.back().focus_neighbor_bottom = rows.back().get_path_to(goals_link)
			goals_link.focus_neighbor_top = goals_link.get_path_to(rows.back())
			goals_link.focus_neighbor_bottom = goals_link.get_path_to(record_link)
			record_link.focus_neighbor_top = record_link.get_path_to(goals_link)
			record_link.focus_neighbor_bottom = record_link.get_path_to(rows[0])
		goals_link.focus_neighbor_left = goals_link.get_path_to(record_link)
		goals_link.focus_neighbor_right = goals_link.get_path_to(record_link)
		record_link.focus_neighbor_left = record_link.get_path_to(goals_link)
		record_link.focus_neighbor_right = record_link.get_path_to(goals_link)


func _set_career_hub_active(active: bool) -> void:
	if not is_instance_valid(_career_hub):
		return
	_career_hub.visible = active
	_career_hub.set_process(active)
	var hub_viewport := _career_hub.get_node_or_null(
		"SubViewportContainer/SubViewport") as SubViewport
	if hub_viewport != null:
		hub_viewport.render_target_update_mode = \
			SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		hub_viewport.process_mode = \
			Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _layout_menu() -> void:
	if not is_inside_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	var screen := size
	_set_career_hub_active(_selected_tab == 0)
	if is_instance_valid(_hub_mission_board):
		_hub_mission_board.visible = false
	if is_instance_valid(_hub_rail_title):
		_hub_rail_title.visible = false
	if is_instance_valid(_hub_rail_caption):
		_hub_rail_caption.visible = false
	var learning_open := bool(_learning_panel.call("is_open"))
	if _learning_panel.has_method("configure_viewport"):
		_learning_panel.call("configure_viewport", screen)
	if is_instance_valid(_difficulty_career_panel) \
			and _difficulty_career_panel.has_method("configure_viewport"):
		_difficulty_career_panel.call("configure_viewport", screen)
	var compact_learning_overlay := learning_open and (screen.x < 720.0 or screen.y < 480.0)
	if is_instance_valid(_key_prompt_plate):
		_key_prompt_plate.visible = false
	_tagline_panel.visible = false
	_tagline_artwork.visible = false
	if _selected_tab == 0 and not learning_open and screen.x >= 1024.0 and screen.y >= 560.0:
		_layout_home_dashboard(screen)
		return
	var shifts_active := _selected_tab == 1
	var inventory_active := _selected_tab == 2
	var analytics_active := _selected_tab == 3
	var full_workspace_active := shifts_active or inventory_active or analytics_active
	_learning_panel.z_index = 10 if compact_learning_overlay else 0
	if is_instance_valid(_difficulty_career_panel):
		_difficulty_career_panel.z_index = 70
	_shifts_view.z_index = 10
	_analytics_view.z_index = 10
	_inventory_view.z_index = 10
	_top_bar.z_index = 20
	_profile_button.z_index = 20
	_controls_hint.z_index = 20
	_menu_column.z_index = 20
	_header_brand.visible = false
	_header_divider.visible = false
	var margin := clampf(minf(screen.x * 0.035, screen.y * 0.055), 18.0, 46.0)
	var left_width := minf(390.0, maxf(244.0, screen.x * 0.315))
	left_width = minf(left_width, maxf(220.0, screen.x - margin * 2.0))
	var compact := screen.y < 620.0 or screen.x < 1080.0
	var very_compact := screen.y < 480.0
	var row_height := 54.0
	var row_gap := 4.0
	if compact:
		row_height = 48.0 if screen.y >= 500.0 else 44.0
		row_gap = 2.0

	# MenuGlass is retained only for compatibility; the left navigation has no
	# visible background panel, shade, or gradient over the pharmacy photo.
	_menu_glass.visible = false
	_menu_glass.position = Vector2(margin, margin)
	_menu_glass.size = Vector2(left_width, maxf(120.0, screen.y - margin * 2.0))

	var logo_height := clampf(screen.y * 0.10, 56.0, 68.0)
	if very_compact:
		logo_height = 40.0
	_brand_logo.visible = screen.y >= 480.0 and not compact_learning_overlay and not full_workspace_active
	_brand_logo.position = Vector2(margin + 4.0, maxf(8.0, margin * 0.22))
	var logo_width := minf(220.0, left_width - 20.0)
	_brand_logo.custom_minimum_size = Vector2(logo_width, logo_height)
	_brand_logo.size = Vector2(logo_width, logo_height)
	_brand_subtitle.visible = screen.y >= 480.0 and screen.x >= 600.0 \
		and not compact_learning_overlay and not full_workspace_active
	_brand_subtitle.position = Vector2(_brand_logo.position.x,
		_brand_logo.position.y + logo_height - 4.0)
	_brand_subtitle.size = Vector2(_brand_logo.size.x, 18.0)
	_brand_subtitle.add_theme_font_size_override("font_size", 9 if compact else 10)

	var inner_width := maxf(180.0, left_width - 24.0)
	var menu_top := _brand_logo.position.y + logo_height + 34.0
	if _brand_subtitle.visible:
		menu_top = _brand_subtitle.position.y + 26.0
	if not _brand_logo.visible:
		menu_top = margin + 42.0
	if very_compact:
		menu_top = margin + 18.0
	var visible_action_count := 0
	for child in _menu_column.get_children():
		if child is Button:
			visible_action_count += 1
	var actions_min_height := row_height * visible_action_count \
		+ row_gap * maxi(0, visible_action_count - 1)
	_menu_column.visible = not compact_learning_overlay and not full_workspace_active
	_menu_column.position = Vector2(margin + 12.0, menu_top)
	_menu_column.size = Vector2(inner_width, maxf(actions_min_height,
		screen.y - menu_top - margin - 54.0))
	_menu_column.add_theme_constant_override("separation", row_gap)
	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		button.visible = not full_workspace_active
		button.custom_minimum_size = Vector2(inner_width, row_height)
		button.size_flags_horizontal = Control.SIZE_FILL
		button.pivot_offset = Vector2(0.0, row_height * 0.5)
		button.add_theme_font_size_override("font_size", 16 if compact else 18)
		var action_visual: Dictionary = _action_visuals.get(button.name, {}) as Dictionary
		var action_title := action_visual.get("title") as Label
		var action_subtitle := action_visual.get("subtitle") as Label
		var career_context := action_visual.get("context") as Label
		if action_title != null:
			action_title.add_theme_font_size_override("font_size",
				11 if screen.x < 700.0 else (12 if compact else 14))
		if action_subtitle != null:
			action_subtitle.visible = screen.x >= 700.0
		if career_context != null:
			career_context.visible = screen.x >= 700.0

	var right_edge := screen.x - margin
	var content_left := margin + left_width + 18.0
	var content_width := maxf(0.0, right_edge - content_left)
	var profile_width := minf(248.0, maxf(210.0, screen.x * 0.20))
	var profile_visible := screen.x >= 900.0 and screen.y >= 600.0 \
		and not compact_learning_overlay
	if profile_visible:
		_profile_button.visible = true
		_profile_button.position = Vector2(right_edge - profile_width, 18.0)
		_profile_button.size = Vector2(profile_width, 64.0)
		_profile_button.custom_minimum_size = Vector2(profile_width, 60.0)
	else:
		_profile_button.visible = false
	if is_instance_valid(_profile_popover):
		if _profile_button.visible:
			_position_profile_popover()
		else:
			_profile_popover.close_popover()

	_top_bar.visible = screen.x >= 700.0 and screen.y >= 440.0 \
		and not compact_learning_overlay
	if _top_bar.visible:
		var reserved_left := margin + 8.0
		if _brand_logo.visible:
			reserved_left = _brand_logo.position.x + _brand_logo.size.x + 18.0
		var reserved_right := right_edge - 8.0
		if _profile_button.visible:
			reserved_right = _profile_button.position.x - 12.0
		var ribbon_width := minf(720.0, maxf(0.0, reserved_right - reserved_left))
		if ribbon_width < 348.0:
			_top_bar.visible = false
		else:
			_top_bar.position = Vector2(reserved_left
				+ (reserved_right - reserved_left - ribbon_width) * 0.5, 20.0)
			_top_bar.size = Vector2(ribbon_width, 52.0)
			var ribbon_content_width := maxf(0.0, ribbon_width - 12.0)
			var tab_width := ribbon_content_width / 6.0
			_tabs_row.position = Vector2(6.0, 4.0)
			_tabs_row.size = Vector2(tab_width * 4.0, 44.0)
			_route_tabs_row.position = Vector2(6.0 + tab_width * 4.0, 4.0)
			_route_tabs_row.size = Vector2(tab_width * 2.0, 44.0)
			for tab in _tabs + _route_tabs:
				tab.custom_minimum_size = Vector2(tab_width, 44.0)
				tab.add_theme_font_size_override("font_size", 8 if compact else 9)
	var hub_header_bottom := 0.0
	if _top_bar.visible:
		hub_header_bottom = maxf(hub_header_bottom,
			_top_bar.position.y + _top_bar.size.y)
	if _profile_button.visible:
		hub_header_bottom = maxf(hub_header_bottom,
			_profile_button.position.y + _profile_button.size.y)
	if is_instance_valid(_career_hub):
		_career_hub.call("configure_viewport", screen, hub_header_bottom, margin)

	# Keep the old root-level quick actions connected for scene/API compatibility;
	# the left rail and inline learning panel are the visible routes now.
	_shift_scene_button.visible = false
	_formulary_button.visible = false
	_shift_scene_button.custom_minimum_size = Vector2(180.0, 44.0)
	_formulary_button.custom_minimum_size = Vector2(180.0, 44.0)

	# The 3D pharmacy is the Home surface; keep legacy cards instantiated for
	# data hooks, but do not present them as a second dashboard.
	_bento_row.visible = false
	_secondary_bento_row.visible = false
	for card_value in _feature_cards.values():
		var card := card_value as Control
		if card != null:
			card.visible = false
	if is_instance_valid(_career_hero_card):
		_career_hero_card.visible = false
	if full_workspace_active or learning_open:
		_notice_panel.visible = false
	elif screen.x >= 460.0 and screen.y >= 340.0:
		var board_left_limit := _menu_column.position.x + _menu_column.size.x
		var board_available_width := screen.x - board_left_limit - margin * 2.0
		var board_width := minf(320.0, board_available_width)
		if board_width >= 188.0:
			var board_height := minf(132.0, maxf(108.0, screen.y * 0.30))
			_hub_mission_board.visible = true
			_hub_mission_board.position = Vector2(
				screen.x - margin - board_width, screen.y - board_height - 48.0)
			_hub_mission_board.size = Vector2(board_width, board_height)
			_hub_mission_board.z_index = 18
	_refresh_daily_goals_popover_layout()
	_refresh_learning_record_popover_layout()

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

	(_controls_hint.get_node("FooterSpacer") as Control).visible = true
	_controls_hint.add_theme_constant_override("separation", 6 if compact else 10)
	_controls_hint.position = Vector2(margin, screen.y - 48.0)
	_controls_hint.size = Vector2(maxf(0.0, screen.x - margin * 2.0), 44.0)
	_controls_hint.visible = not compact_learning_overlay \
		and not (learning_open and screen.y < 600.0) \
		and not (screen.y < 420.0 and not full_workspace_active)
	_disclaimer.visible = screen.x >= 1060.0 and screen.y >= 620.0
	_key_prompts.visible = screen.x >= 820.0
	_key_prompts.add_theme_constant_override("separation", 6 if compact else 10)
	for prompt_value in _key_prompts.get_children():
		var prompt_group := prompt_value as HBoxContainer
		prompt_group.add_theme_constant_override("separation", 4 if compact else 5)
		var key_label := prompt_group.get_node("Keycap/KeyLabel") as Label
		var action_label := prompt_group.get_node("ActionLabel") as Label
		var compact_prompt := action_label.text in ["SELECT", "EXIT"]
		prompt_group.visible = not compact or compact_prompt
		key_label.add_theme_font_size_override("font_size", 7 if compact else 8)
		action_label.add_theme_font_size_override("font_size", 7 if compact else 8)
	_controls_hint.size = Vector2(maxf(0.0, screen.x - margin * 2.0), 44.0)
	_controls_hint.queue_sort()

	var notice_width := minf(440.0, content_width)
	var notice_top := maxf(154.0, menu_top + 220.0)
	_notice_panel.position = Vector2(content_left + maxf(0.0,
		(content_width - notice_width) * 0.5), notice_top)
	_notice_panel.size = Vector2(notice_width, 46.0)
	var analytics_top := margin + 44.0
	if _top_bar.visible:
		analytics_top = maxf(analytics_top, _top_bar.position.y + _top_bar.size.y + 12.0)
	var analytics_bottom := maxf(analytics_top, _controls_hint.position.y - 12.0)
	_shifts_view.call("configure_layout", screen, analytics_top, analytics_bottom, margin)
	_analytics_view.call("configure_layout", screen, analytics_top, analytics_bottom, margin)
	_inventory_view.call("configure_layout", screen, analytics_top, analytics_bottom, margin)
	if is_instance_valid(_credits_overlay):
		_credits_overlay.call("configure_viewport", screen)
	_configure_focus()


func _layout_home_dashboard(screen: Vector2) -> void:
	_set_career_hub_active(true)
	var scale_factor := clampf(minf(screen.x / HOME_REFERENCE_SIZE.x,
		screen.y / HOME_REFERENCE_SIZE.y), 0.70, 1.15)
	_home_layout_scale = scale_factor
	var learning_open := bool(_learning_panel.call("is_open"))
	var margin := clampf(screen.x * 0.022, 18.0, 34.0)
	var header_height := maxf(62.0, 88.0 * scale_factor)

	# The pharmacy is the landing screen. Keep navigation as a thin desk header,
	# not a wall of dashboard tiles.
	_top_bar.visible = true
	_top_bar.z_index = 20
	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(screen.x, header_height)
	_ribbon_plate.position = Vector2.ZERO
	_ribbon_plate.size = _top_bar.size
	_header_brand.visible = true
	_header_divider.visible = true
	_header_brand.position = Vector2(18.0 * scale_factor, 5.0 * scale_factor)
	_header_brand.size = Vector2(208.0 * scale_factor, header_height - 10.0 * scale_factor)
	var brand_icon := _header_brand.get_node("MortarAndPestleMark") as TextureRect
	brand_icon.custom_minimum_size = Vector2(48.0 * scale_factor, 50.0 * scale_factor)
	_header_brand_name.add_theme_font_size_override("font_size", maxi(22, roundi(34.0 * scale_factor)))
	_header_brand_subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * scale_factor)))
	_header_divider.position = Vector2(232.0 * scale_factor, 15.0 * scale_factor)
	_header_divider.size = Vector2(1.0, header_height - 30.0 * scale_factor)

	var profile_width := maxf(190.0, minf(260.0 * scale_factor, screen.x * 0.23))
	var profile_height := maxf(56.0, header_height - 16.0 * scale_factor)
	_profile_button.visible = true
	_profile_button.z_index = 21
	_profile_button.position = Vector2(screen.x - margin - profile_width,
		8.0 * scale_factor)
	_profile_button.size = Vector2(profile_width, profile_height)
	_profile_button.custom_minimum_size = Vector2(profile_width, profile_height)
	var profile_row := _profile_button.get_node("ProfileContent") as HBoxContainer
	profile_row.offset_left = 7.0 * scale_factor
	profile_row.offset_right = -7.0 * scale_factor
	profile_row.offset_top = 5.0 * scale_factor
	profile_row.offset_bottom = -5.0 * scale_factor
	profile_row.add_theme_constant_override("separation", 6)
	_profile_avatar.custom_minimum_size = Vector2(43.0 * scale_factor, 43.0 * scale_factor)
	_profile_title.add_theme_font_size_override("font_size", maxi(9, roundi(12.0 * scale_factor)))
	_profile_subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(9.0 * scale_factor)))
	_profile_metrics.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * scale_factor)))
	_profile_xp.custom_minimum_size.y = 4.0 * scale_factor
	var profile_chevron := _profile_button.get_node("ProfileContent/Chevron") as Label
	profile_chevron.add_theme_font_size_override("font_size", maxi(15, roundi(22.0 * scale_factor)))
	_career_hub.call("configure_viewport", screen, header_height, margin)

	var tab_area_left := 250.0 * scale_factor
	var tab_area_right := _profile_button.position.x - 12.0 * scale_factor
	var tab_area_width := maxf(0.0, tab_area_right - tab_area_left)
	var tab_group_width := minf(624.0 * scale_factor, tab_area_width)
	var tab_left := tab_area_left + maxf(0.0, (tab_area_width - tab_group_width) * 0.5)
	var tab_width := tab_group_width / 6.0
	var tab_height := header_height - 12.0 * scale_factor
	_tabs_row.position = Vector2(tab_left, 6.0 * scale_factor)
	_tabs_row.size = Vector2(tab_width * 4.0, tab_height)
	_route_tabs_row.position = Vector2(tab_left + tab_width * 4.0, 6.0 * scale_factor)
	_route_tabs_row.size = Vector2(tab_width * 2.0, tab_height)
	for tab in _tabs + _route_tabs:
		tab.custom_minimum_size = Vector2(tab_width, tab_height)
		var visual: Dictionary = _tab_visuals.get(tab.name, {}) as Dictionary
		var icon := visual.get("icon") as TextureRect
		var label := visual.get("label") as Label
		if icon != null:
			icon.custom_minimum_size = Vector2(21.0 * scale_factor, 21.0 * scale_factor)
		if label != null:
			label.add_theme_font_size_override("font_size", maxi(8, roundi(10.0 * scale_factor)))
	_update_top_tab_indicators()
	if is_instance_valid(_profile_popover):
		_position_profile_popover()

	# The left side is a compact career/duty rail; most of the image remains an
	# unobstructed view into the pharmacy.
	var rail_top := header_height + 12.0 * scale_factor
	var rail_width := minf(420.0 * scale_factor, screen.x * 0.32)
	var rail_bottom := screen.y - 59.0 * scale_factor
	var rail_height := maxf(0.0, rail_bottom - rail_top)
	var rail_rect := Rect2(Vector2(margin, rail_top), Vector2(rail_width, rail_height))
	_menu_glass.visible = true
	_menu_glass.z_index = 18
	_menu_glass.position = rail_rect.position
	_menu_glass.size = rail_rect.size
	_brand_logo.visible = false
	_brand_subtitle.visible = false
	_hub_rail_title.visible = true
	_hub_rail_caption.visible = true
	_hub_rail_title.z_index = 20
	_hub_rail_caption.z_index = 20
	_hub_rail_title.position = rail_rect.position + Vector2(17.0, 11.0) * scale_factor
	_hub_rail_title.size = Vector2(rail_width - 34.0 * scale_factor, 20.0 * scale_factor)
	_hub_rail_caption.position = rail_rect.position + Vector2(17.0, 31.0) * scale_factor
	_hub_rail_caption.size = Vector2(rail_width - 34.0 * scale_factor, 15.0 * scale_factor)
	_menu_column.visible = true
	_menu_column.z_index = 20
	_menu_column.position = rail_rect.position + Vector2(10.0, 54.0) * scale_factor
	_menu_column.size = Vector2(rail_width - 20.0 * scale_factor,
		maxf(0.0, rail_height - 63.0 * scale_factor))
	var action_count := 0
	for child in _menu_column.get_children():
		if child is Button:
			action_count += 1
	var row_gap := 5.0 * scale_factor
	var row_height := minf(58.0 * scale_factor,
		(_menu_column.size.y - row_gap * float(maxi(0, action_count - 1)))
		/ maxf(1.0, float(action_count)))
	row_height = maxf(44.0, row_height)
	_menu_column.add_theme_constant_override("separation", roundi(row_gap))
	for child in _menu_column.get_children():
		if not child is Button:
			continue
		var button := child as Button
		button.visible = true
		button.custom_minimum_size = Vector2(_menu_column.size.x, row_height)
		button.size_flags_horizontal = Control.SIZE_FILL
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		button.pivot_offset = Vector2(0.0, row_height * 0.5)
		var visual: Dictionary = _action_visuals.get(button.name, {}) as Dictionary
		var number := visual.get("number") as Label
		var icon := visual.get("icon") as TextureRect
		var badge := visual.get("badge") as PanelContainer
		var title := visual.get("title") as Label
		var subtitle := visual.get("subtitle") as Label
		var context := visual.get("context") as Label
		var arrow := visual.get("arrow") as Label
		var content := button.get_node("ActionContent") as HBoxContainer
		content.offset_left = 8.0 * scale_factor
		content.offset_right = -18.0 * scale_factor
		content.add_theme_constant_override("separation", 9.0 * scale_factor)
		if number != null:
			number.custom_minimum_size.x = 32.0 * scale_factor
			number.add_theme_font_size_override("font_size", maxi(11, roundi(17.0 * scale_factor)))
		if icon != null:
			icon.custom_minimum_size = Vector2(25.0 * scale_factor, 25.0 * scale_factor)
		if badge != null:
			badge.offset_left = 6.0 * scale_factor
			badge.offset_right = 38.0 * scale_factor
			badge.offset_top = -18.0 * scale_factor
			badge.offset_bottom = 18.0 * scale_factor
			badge.custom_minimum_size = Vector2(32.0 * scale_factor, 36.0 * scale_factor)
		if title != null:
			title.add_theme_font_size_override("font_size", maxi(10, roundi(14.0 * scale_factor)))
		if subtitle != null:
			subtitle.visible = screen.x >= 1080.0 and screen.y >= 620.0
			subtitle.add_theme_font_size_override("font_size", maxi(8, roundi(9.0 * scale_factor)))
		if context != null:
			context.visible = button.name == "Play" and screen.x >= 1160.0 and screen.y >= 680.0
			context.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * scale_factor)))
		if arrow != null:
			arrow.add_theme_font_size_override("font_size", maxi(17, roundi(23.0 * scale_factor)))
		_apply_action_row_style(button, visual, scale_factor)
	_menu_column.queue_sort()

	# Retain the records and goal widgets for their existing data-backed behavior,
	# but do not layer another dashboard over the 3D room.
	_bento_row.visible = false
	_secondary_bento_row.visible = false
	for card_value in _feature_cards.values():
		var card := card_value as Control
		if card != null:
			card.visible = false
	if is_instance_valid(_career_hero_card):
		_career_hero_card.visible = false
	if is_instance_valid(_hub_mission_board):
		_hub_mission_board.visible = not learning_open
		_hub_mission_board.position = Vector2(
			screen.x - margin - minf(380.0 * scale_factor, screen.x * 0.30),
			screen.y - maxf(128.0, 132.0 * scale_factor) - 58.0 * scale_factor)
		_hub_mission_board.size = Vector2(minf(380.0 * scale_factor, screen.x * 0.30),
			maxf(128.0, 132.0 * scale_factor))
		_hub_mission_board.z_index = 18

	# Keep compact camera and education hints out of the 3D focal area.
	_tagline_panel.visible = false
	_tagline_artwork.visible = false
	_key_prompt_plate.visible = false
	_controls_hint.visible = not (learning_open and screen.y < 600.0)
	_controls_hint.z_index = 20
	_controls_hint.position = Vector2(margin, screen.y - 48.0 * scale_factor)
	_controls_hint.size = Vector2(screen.x - margin * 2.0, 40.0 * scale_factor)
	_controls_hint.add_theme_constant_override("separation", 8)
	(_controls_hint.get_node("FooterSpacer") as Control).visible = true
	_disclaimer.visible = screen.x >= 1100.0 and screen.y >= 640.0
	_key_prompts.visible = screen.x >= 760.0
	for prompt_value in _key_prompts.get_children():
		var prompt_group := prompt_value as HBoxContainer
		var key_label := prompt_group.get_node("Keycap/KeyLabel") as Label
		var action_label := prompt_group.get_node("ActionLabel") as Label
		if key_label != null:
			key_label.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * scale_factor)))
		if action_label != null:
			action_label.add_theme_font_size_override("font_size", maxi(7, roundi(8.0 * scale_factor)))
		if key_label != null and key_label.text in ["ENTER", "ESC"]:
			prompt_group.visible = true
		elif screen.x < 1100.0:
			prompt_group.visible = false

	var learning_width := minf(440.0 * scale_factor, maxf(320.0, screen.x * 0.34))
	var learning_height := minf(500.0 * scale_factor,
		maxf(300.0, screen.y - header_height - 86.0 * scale_factor))
	_learning_panel.position = Vector2(screen.x - learning_width - margin,
		header_height + 14.0 * scale_factor)
	_learning_panel.size = Vector2(learning_width, learning_height)
	_learning_panel.z_index = 30 if learning_open else 0
	if is_instance_valid(_difficulty_career_panel):
		_difficulty_career_panel.z_index = 70
	if is_instance_valid(_notice_panel):
		_notice_panel.visible = _notice_panel.visible and not learning_open
		_notice_panel.z_index = 50
		_notice_panel.position = Vector2(screen.x - margin - 390.0 * scale_factor,
			header_height + 18.0 * scale_factor)
		_notice_panel.size = Vector2(390.0 * scale_factor, 48.0 * scale_factor)

	_shift_scene_button.visible = false
	_formulary_button.visible = false
	_refresh_daily_goals_popover_layout()
	_refresh_learning_record_popover_layout()
	_configure_focus()


func _layout_home_hero_card(scale_factor: float) -> void:
	var card := _career_hero_card as CareerHeroCard
	if card == null:
		return
	var content := card.get_node("CareerHeroContent") as VBoxContainer
	content.offset_left = 32.0 * scale_factor
	content.offset_top = 18.0 * scale_factor
	content.offset_right = -32.0 * scale_factor
	content.offset_bottom = -18.0 * scale_factor
	content.add_theme_constant_override("separation", 12.0 * scale_factor)
	var status_row := card.get_node("CareerHeroContent/CareerHeroStatusRow") as HBoxContainer
	status_row.custom_minimum_size.y = 38.0 * scale_factor
	status_row.add_theme_constant_override("separation", 8.0 * scale_factor)
	var brand_mark := card.find_child("CareerShiftMark", true, false) as TextureRect
	if brand_mark == null:
		brand_mark = TextureRect.new()
		brand_mark.name = "CareerShiftMark"
		brand_mark.texture = HOME_BRAND_ICON
		brand_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		brand_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_row.add_child(brand_mark)
		status_row.move_child(brand_mark, 0)
	var status_dot := card.find_child("CareerShiftStatusDot", true, false) as Label
	if status_dot != null:
		status_dot.visible = false
	var day_badge := card.find_child("CareerShiftDayBadge", true, false) as PanelContainer
	if day_badge != null:
		day_badge.custom_minimum_size = Vector2(230.0 * scale_factor, 44.0 * scale_factor)
	var day_label := card.find_child("CareerShiftDayLabel", true, false) as Label
	if day_badge != null and day_label != null \
			and day_badge.get_node_or_null("CareerShiftDayBadgeContent") == null:
		day_badge.remove_child(day_label)
		var badge_content := HBoxContainer.new()
		badge_content.name = "CareerShiftDayBadgeContent"
		badge_content.add_theme_constant_override("separation", 8.0 * scale_factor)
		badge_content.alignment = BoxContainer.ALIGNMENT_CENTER
		badge_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		day_badge.add_child(badge_content)
		var calendar_icon := TextureRect.new()
		calendar_icon.name = "CareerShiftCalendarIcon"
		calendar_icon.texture = load("res://assets/ui/icons/nav_calendar.svg") as Texture2D
		calendar_icon.custom_minimum_size = Vector2(25.0 * scale_factor, 25.0 * scale_factor)
		calendar_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		calendar_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		calendar_icon.modulate = Color("#FFE52C")
		calendar_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_content.add_child(calendar_icon)
		badge_content.add_child(day_label)
	var day_badge_content := day_badge.get_node_or_null(
		"CareerShiftDayBadgeContent") as HBoxContainer if day_badge != null else null
	if day_badge_content != null:
		day_badge_content.add_theme_constant_override("separation", 8.0 * scale_factor)
	var day_badge_style := day_badge.get_theme_stylebox("panel") as StyleBoxFlat if day_badge != null else null
	if day_badge_style != null:
		day_badge_style = day_badge_style.duplicate(true) as StyleBoxFlat
		day_badge_style.bg_color = Color(0.15, 0.13, 0.015, 0.94)
		day_badge_style.border_color = Color("#FFE128")
		day_badge_style.set_border_width_all(maxi(1, roundi(1.5 * scale_factor)))
		day_badge_style.set_corner_radius_all(maxi(8, roundi(13.0 * scale_factor)))
		day_badge.add_theme_stylebox_override("panel", day_badge_style)
	if day_label != null:
		day_label.add_theme_font_size_override("font_size", maxi(9, roundi(17.0 * scale_factor)))
	var status_label := card.find_child("CareerShiftStatusLabel", true, false) as Label
	if status_label != null:
		status_label.add_theme_font_size_override("font_size", maxi(10, roundi(17.0 * scale_factor)))
	if brand_mark != null:
		brand_mark.custom_minimum_size = Vector2(30.0 * scale_factor, 30.0 * scale_factor)
	var hero_style := card.get_theme_stylebox("normal") as StyleBoxFlat
	if hero_style != null:
		hero_style = hero_style.duplicate(true) as StyleBoxFlat
		hero_style.border_color = Color("#FFE128")
		hero_style.set_border_width_all(maxi(2, roundi(2.5 * scale_factor)))
		hero_style.shadow_color = Color(0.88, 0.70, 0.0, 0.48)
		hero_style.shadow_size = maxi(9, roundi(14.0 * scale_factor))
		hero_style.shadow_offset = Vector2(0.0, 4.0 * scale_factor)
		card.add_theme_stylebox_override("normal", hero_style)
	var hover_style := hero_style.duplicate(true) as StyleBoxFlat if hero_style != null else null
	if hover_style != null:
		hover_style.bg_color = Color(0.035, 0.115, 0.065, 0.97)
		hover_style.shadow_color = Color(0.18, 0.94, 0.22, 0.50)
		hover_style.shadow_size = maxi(11, roundi(17.0 * scale_factor))
		for state in ["hover", "focus", "pressed"]:
			card.add_theme_stylebox_override(state, hover_style.duplicate(true))
	var title := card.find_child("CareerHeroTitle", true, false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size", maxi(17, roundi(34.0 * scale_factor)))
	var subtitle := card.find_child("CareerHeroSubtitle", true, false) as Label
	if subtitle != null:
		subtitle.add_theme_font_size_override("font_size", maxi(10, roundi(19.0 * scale_factor)))
	var cta := card.find_child("LaunchCTA", true, false) as Button
	if cta != null:
		var cta_height := 68.0 * scale_factor
		cta.custom_minimum_size.y = cta_height
		cta.size.y = cta_height
		var cta_plate := cta.find_child("LaunchCTAPlate", true, false) as PanelContainer
		if cta_plate != null:
			var cta_style := cta_plate.get_theme_stylebox("panel") as StyleBoxFlat
			if cta_style != null:
				cta_style = cta_style.duplicate(true) as StyleBoxFlat
				cta_style.bg_color = Color(0.025, 0.70, 0.22, 0.99)
				cta_style.border_color = Color("#43FF39")
				cta_style.set_border_width_all(maxi(2, roundi(2.0 * scale_factor)))
				cta_style.set_corner_radius_all(maxi(9, roundi(15.0 * scale_factor)))
				cta_style.shadow_color = Color(0.10, 0.90, 0.15, 0.42)
				cta_style.shadow_size = maxi(4, roundi(8.0 * scale_factor))
				cta_style.shadow_offset = Vector2.ZERO
				cta_plate.add_theme_stylebox_override("panel", cta_style)
		var cta_content := cta.get_node("LaunchCTAContent") as HBoxContainer
		cta_content.offset_left = 20.0 * scale_factor
		cta_content.offset_right = -20.0 * scale_factor
		cta_content.add_theme_constant_override("separation", 11.0 * scale_factor)
		var cta_label := cta.find_child("LaunchLabel", true, false) as Label
		if cta_label != null:
			cta_label.add_theme_font_size_override("font_size", maxi(10, roundi(19.0 * scale_factor)))
		var keycap := cta.find_child("EnterKeycap", true, false) as PanelContainer
		if keycap != null:
			keycap.custom_minimum_size = Vector2(62.0 * scale_factor, 34.0 * scale_factor)
		var key_label := cta.find_child("EnterKeyLabel", true, false) as Label
		if key_label != null:
			key_label.text = "ENTER"
			key_label.add_theme_font_size_override("font_size", maxi(8, roundi(12.0 * scale_factor)))
		var arrow_dock := cta.find_child("LaunchChevronDock", true, false) as Control
		if arrow_dock != null:
			arrow_dock.custom_minimum_size.x = 24.0 * scale_factor
		var arrow := cta.find_child("LaunchChevron", true, false) as Label
		if arrow != null:
			arrow.add_theme_font_size_override("font_size", maxi(14, roundi(27.0 * scale_factor)))


func _layout_home_bento_card(card: Control, card_id: String, scale_factor: float) -> void:
	var body := card.get_node_or_null("Body") as VBoxContainer
	var tag_row := card.get_node_or_null("Body/TagRow") as HBoxContainer
	if body == null or tag_row == null:
		return
	body.offset_left = 28.0 * scale_factor
	body.offset_top = 20.0 * scale_factor
	body.offset_right = -24.0 * scale_factor
	body.offset_bottom = -10.0 * scale_factor
	body.add_theme_constant_override("separation", 8.0 * scale_factor)
	tag_row.add_theme_constant_override("separation", 8.0 * scale_factor)
	var icon := tag_row.get_node_or_null("HomeFeatureIcon") as TextureRect
	if icon == null:
		icon = TextureRect.new()
		icon.name = "HomeFeatureIcon"
		icon.texture = load(str(HOME_FEATURE_ICON_PATHS.get(card_id, ""))) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_row.add_child(icon)
		tag_row.move_child(icon, 0)
	icon.custom_minimum_size = Vector2(27.0 * scale_factor, 27.0 * scale_factor)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tag := card.find_child("Tag", true, false) as Label
	if tag != null:
		tag.add_theme_font_size_override("font_size", maxi(8, roundi(15.0 * scale_factor)))
		tag.add_theme_color_override("font_color", Color("#39F77A"))
	var title := card.find_child("Title", true, false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size", maxi(12, roundi(23.0 * scale_factor)))
		title.add_theme_color_override("font_color", Color("#F8FBF8"))
	var subtitle := card.find_child("Subtitle", true, false) as Label
	if subtitle != null:
		subtitle.add_theme_font_size_override("font_size", maxi(9, roundi(17.0 * scale_factor)))
		subtitle.add_theme_color_override("font_color", Color("#E1E8E2"))
	var shifts_badge := card.find_child("LearningRecordShiftsBadge", true, false) as PanelContainer
	if shifts_badge != null:
		shifts_badge.custom_minimum_size = Vector2(104.0 * scale_factor, 29.0 * scale_factor)
		var shifts_badge_style := StyleBoxFlat.new()
		shifts_badge_style.bg_color = Color(0.12, 0.105, 0.008, 0.93)
		shifts_badge_style.border_color = Color("#FFE128")
		shifts_badge_style.set_border_width_all(maxi(1, roundi(1.2 * scale_factor)))
		shifts_badge_style.set_corner_radius_all(maxi(6, roundi(10.0 * scale_factor)))
		shifts_badge_style.content_margin_left = 7.0 * scale_factor
		shifts_badge_style.content_margin_right = 7.0 * scale_factor
		shifts_badge_style.content_margin_top = 3.0 * scale_factor
		shifts_badge_style.content_margin_bottom = 3.0 * scale_factor
		shifts_badge.add_theme_stylebox_override("panel", shifts_badge_style)
		var shifts_value := card.find_child("LearningRecordShiftsValue", true, false) as Label
		if shifts_value != null:
			shifts_value.add_theme_font_size_override("font_size", maxi(8, roundi(13.0 * scale_factor)))
			shifts_value.add_theme_color_override("font_color", Color("#FFE128"))
	var reward_badge := card.find_child("DailyGoalXpPill", true, false) as PanelContainer
	if reward_badge != null:
		reward_badge.custom_minimum_size = Vector2(108.0 * scale_factor, 29.0 * scale_factor)
		var reward_badge_style := StyleBoxFlat.new()
		reward_badge_style.bg_color = Color(0.12, 0.105, 0.008, 0.93)
		reward_badge_style.border_color = Color("#FFE128")
		reward_badge_style.set_border_width_all(maxi(1, roundi(1.2 * scale_factor)))
		reward_badge_style.set_corner_radius_all(maxi(6, roundi(10.0 * scale_factor)))
		reward_badge_style.content_margin_left = 7.0 * scale_factor
		reward_badge_style.content_margin_right = 7.0 * scale_factor
		reward_badge_style.content_margin_top = 3.0 * scale_factor
		reward_badge_style.content_margin_bottom = 3.0 * scale_factor
		reward_badge.add_theme_stylebox_override("panel", reward_badge_style)
		var reward_label := card.find_child("DailyGoalXpLabel", true, false) as Label
		if reward_label != null:
			reward_label.add_theme_font_size_override("font_size", maxi(8, roundi(15.0 * scale_factor)))
			reward_label.add_theme_color_override("font_color", Color("#FFE128"))
	var progress := card.find_child("DailyGoalProgress", true, false) as ProgressBar
	if progress != null:
		progress.custom_minimum_size.y = 7.0 * scale_factor
	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(0.004, 0.016, 0.011, 0.94)
	resting.border_color = Color("#E6C820")
	resting.set_border_width_all(maxi(2, roundi(2.0 * scale_factor)))
	resting.set_corner_radius_all(maxi(10, roundi(17.0 * scale_factor)))
	resting.content_margin_left = 0.0
	resting.content_margin_right = 0.0
	resting.content_margin_top = 0.0
	resting.content_margin_bottom = 0.0
	resting.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	resting.shadow_size = maxi(5, roundi(9.0 * scale_factor))
	resting.shadow_offset = Vector2(0.0, 3.0 * scale_factor)
	var active := resting.duplicate(true) as StyleBoxFlat
	active.border_color = Color("#FFE128")
	active.set_border_width_all(maxi(2, roundi(2.5 * scale_factor)))
	active.shadow_color = Color(0.78, 0.64, 0.0, 0.50)
	active.shadow_size = maxi(7, roundi(13.0 * scale_factor))
	for state in ["normal", "disabled"]:
		card.add_theme_stylebox_override(state, resting.duplicate(true))
	for state in ["hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(state, active.duplicate(true))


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
	_clear_rotation_launch_configuration()
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = true
	_go(SHIFT_SCENE_PATH)


func _on_new_career_pressed() -> void:
	if _transitioning:
		return
	_clear_rotation_launch_configuration()
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = false
	_go(NEW_GAME)


func _on_tutorial_pressed() -> void:
	if _career_progression != null:
		_career_progression.call("set_sandbox_override", false)
	_pending_launch_sandbox_override = false
	_play_ui_sound("ui_click")
	if is_instance_valid(_difficulty_career_panel) \
			and bool(_difficulty_career_panel.call("is_open")):
		_difficulty_career_panel.call("close_panel")
		return
	_clear_notice()
	var screen := get_viewport_rect().size
	var large_enough := screen.x >= 920.0 and screen.y >= 660.0
	if large_enough:
		if not bool(_learning_panel.call("is_open")):
			_learning_panel.call("open_panel")
		_close_other_dashboard_popovers("none")
		if is_instance_valid(_difficulty_career_panel):
			_difficulty_career_panel.call("open_panel", false)
	else:
		# On compact screens the selector is the first, accessible step. Its
		# CASE SETUP handoff opens the existing learning panel when needed.
		if bool(_learning_panel.call("is_open")):
			_learning_panel.call("close_panel")
		elif is_instance_valid(_difficulty_career_panel):
			_difficulty_career_panel.call("open_panel")
	_layout_menu()


func _on_difficulty_panel_closed() -> void:
	if not _case_setup_handoff and bool(_learning_panel.call("is_open")):
		_learning_panel.call("close_panel")
	_layout_menu()
	if not _case_setup_handoff:
		($MenuColumn/Tutorial as Button).call_deferred("grab_focus")


func _on_difficulty_case_setup_requested(tier_id: String, pharmacy_id: String) -> void:
	if _career_progression != null:
		_career_progression.call("set_sandbox_override", false)
	if _career_progression == null or tier_id.is_empty() or pharmacy_id.is_empty():
		_show_notice("Choose an available pharmacy and difficulty slot before case setup.")
		return
	if not bool(_career_progression.call("can_enter_pharmacy", pharmacy_id, tier_id)):
		_show_notice("That pharmacy gate is unavailable for this tier.")
		return
	var config := ConfigFile.new()
	var config_error := config.load(ENCOUNTER_CONFIG)
	if config_error != OK and config_error != ERR_FILE_NOT_FOUND:
		_show_notice("The selected tier could not be saved for case setup.")
		return
	config.set_value("encounter", "pharmacy_id", pharmacy_id)
	config.set_value("encounter", "difficulty_tier", tier_id)
	config.set_value("encounter", "sandbox_override", false)
	if config.save(ENCOUNTER_CONFIG) != OK:
		_show_notice("The selected tier could not be saved for case setup.")
		return
	if not bool(_career_progression.call("set_active_difficulty", tier_id)):
		_show_notice("The selected difficulty could not be activated. No case was started.")
		return
	_case_setup_handoff = true
	if is_instance_valid(_difficulty_career_panel):
		_difficulty_career_panel.call("close_panel")
	_case_setup_handoff = false
	if not bool(_learning_panel.call("is_open")):
		_learning_panel.call("open_panel")
	_layout_menu()


func _on_difficulty_launch_requested(tier_id: String, pharmacy_id: String) -> void:
	_pending_launch_tier_id = tier_id
	_pending_launch_pharmacy_id = pharmacy_id
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = true
	_go(SHIFT_SCENE_PATH)


func _on_learning_panel_closed() -> void:
	_layout_menu()
	($MenuColumn/Tutorial as Button).call_deferred("grab_focus")


func _on_learning_started(mode: String, level: String, scenario_id: String) -> void:
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = false
	if _career_progression != null:
		_career_progression.call("set_sandbox_override", false)
	if scenario_id.strip_edges().is_empty():
		_show_notice("Choose one of the available learning scenarios first.")
		return
	var config := ConfigFile.new()
	config.load(ENCOUNTER_CONFIG)
	config.set_value("encounter", "mode", mode)
	config.set_value("encounter", "level", level)
	config.set_value("encounter", "scenario_id", scenario_id)
	config.set_value("encounter", "sandbox_override", false)
	_clear_rotation_keys_from_config(config)
	_clear_career_shift_flags_from_config(config)
	if config.save(ENCOUNTER_CONFIG) != OK:
		_show_notice("The selected practice could not be saved. Your current progress is unchanged.")
		return
	var configured_tier := str(config.get_value("encounter", "difficulty_tier", ""))
	var active_tier := str(_career_progression.call("get_active_difficulty")) \
		if _career_progression != null else ""
	if configured_tier == active_tier:
		_pending_launch_tier_id = configured_tier
		_pending_launch_pharmacy_id = str(config.get_value("encounter", "pharmacy_id", ""))
	else:
		_pending_launch_tier_id = active_tier
		_pending_launch_pharmacy_id = ""
	# The selected tier and pharmacy are bound by _go before entering the
	# production 3D pharmacy scene; the saved case remains the encounter context.
	_go(SHIFT_SCENE_PATH)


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
	_active_top_route = 4
	_update_top_tab_indicators()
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


func _on_inventory_monograph_requested(medicine_id: String, initial_query: String) -> void:
	if _transitioning:
		return
	var query := initial_query.strip_edges()
	if query.is_empty():
		query = medicine_id.strip_edges()
	_play_ui_sound("ui_click")
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.call("open_formulary", query)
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
	# The overlay filters by this exact catalog name and selects its first result;
	# the medicine ID remains in the route for traceable UI tests and callbacks.
	overlay.call("open_formulary", query)


func _on_shift_scene_pressed() -> void:
	_clear_rotation_launch_configuration()
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = true
	_go(SHIFT_SCENE_PATH)


func _on_shifts_launch_requested(configuration: Dictionary) -> void:
	if not _persist_shifts_configuration(configuration):
		_show_notice("The selected rotation could not be saved. Your current progress is unchanged.")
		return
	_pending_launch_sandbox_override = bool(configuration.get("sandbox_override", false))
	_pending_route_to_selected_pharmacy = false
	_go(SHIFT_SCENE_PATH)


func _persist_shifts_configuration(configuration: Dictionary) -> bool:
	var scenario_id := str(configuration.get("scenario_id", "")).strip_edges()
	if scenario_id.is_empty() or not FileAccess.file_exists(
			"res://data/learning/scenarios/%s.json" % scenario_id):
		return false
	var config := ConfigFile.new()
	config.load(ENCOUNTER_CONFIG)
	_clear_career_shift_flags_from_config(config)
	for key in ["scenario_id", "mode", "level", "rotation_id", "rotation_kind",
			"shift_modifier", "projected_multiplier", "sandbox_override",
			"pre_duty_options"]:
		if configuration.has(key):
			config.set_value("encounter", key, configuration[key])
	var patient_scenario_ids := PackedStringArray()
	var raw_patient_ids: Variant = configuration.get("rotation_patient_scenario_ids", [])
	if raw_patient_ids is Array or raw_patient_ids is PackedStringArray:
		for patient_id_value in raw_patient_ids:
			patient_scenario_ids.append(str(patient_id_value))
	config.set_value("encounter", "rotation_patient_scenario_ids", patient_scenario_ids)
	return config.save(ENCOUNTER_CONFIG) == OK


func _clear_rotation_launch_configuration() -> void:
	var config := ConfigFile.new()
	if config.load(ENCOUNTER_CONFIG) != OK:
		return
	_clear_rotation_keys_from_config(config)
	_clear_career_shift_flags_from_config(config)
	for key in ["pharmacy_id", "pharmacy_scene_path", "difficulty_tier", "sandbox_override", "career_mode"]:
		if config.has_section_key("encounter", key):
			config.erase_section_key("encounter", key)
	config.save(ENCOUNTER_CONFIG)


func _clear_career_shift_flags_from_config(config: ConfigFile) -> void:
	for key in ["career_shift", "blind_shift", "patient_queue_count", "career_shift_base_xp"]:
		if config.has_section_key("encounter", key):
			config.erase_section_key("encounter", key)


func _clear_rotation_keys_from_config(config: ConfigFile) -> void:
	config.set_value("encounter", "rotation_id", "")
	config.set_value("encounter", "rotation_kind", "")
	config.set_value("encounter", "shift_modifier", "standard")
	config.set_value("encounter", "projected_multiplier", 1.0)
	config.set_value("encounter", "pre_duty_options", {})
	config.set_value("encounter", "rotation_patient_scenario_ids", PackedStringArray())


func _on_formulary_closed() -> void:
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.queue_free()
		_formulary_overlay = null
	_active_top_route = -1
	_update_top_tab_indicators()
	if is_instance_valid(_focus_before_formulary):
		_focus_before_formulary.call_deferred("grab_focus")
	else:
		_play_button.call_deferred("grab_focus")
	_focus_before_formulary = null


func _on_credits_pressed() -> void:
	_open_credits_overlay()


func _open_credits_overlay() -> void:
	if _transitioning or is_instance_valid(_credits_overlay):
		return
	_close_other_dashboard_popovers("none")
	if is_instance_valid(_career_overlay):
		_career_overlay.close_overlay()
	if bool(_learning_panel.call("is_open")):
		_learning_panel.call("close_panel")

	_credits_close_started = false
	_credits_scrim = ColorRect.new()
	_credits_scrim.name = "CreditsScrim"
	_credits_scrim.color = Color(0.02, 0.04, 0.03, 0.82)
	_credits_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_credits_scrim.focus_mode = Control.FOCUS_NONE
	_credits_scrim.z_index = 60
	_credits_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_scrim.modulate.a = 0.0
	_credits_scrim.gui_input.connect(_on_credits_scrim_input)
	add_child(_credits_scrim)

	_credits_overlay = CreditsOverlayScript.new() as PanelContainer
	_credits_overlay.name = "CreditsOverlay"
	_credits_overlay.z_index = 61
	_credits_overlay.modulate.a = 0.0
	_credits_overlay.connect("close_requested", Callable(self, "_close_credits_overlay"))
	add_child(_credits_overlay)
	_credits_overlay.call("configure_viewport", size)
	_credits_button.release_focus()

	_credits_scrim_tween = create_tween().set_parallel(true)
	_credits_scrim_tween.tween_property(_credits_scrim, "modulate:a", 1.0, 0.15)
	_credits_scrim_tween.tween_property(_credits_overlay, "modulate:a", 1.0, 0.15)
	_credits_overlay.call_deferred("focus_close_button")


func _on_credits_scrim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_close_credits_overlay()


func _close_credits_overlay() -> void:
	if _credits_close_started or not is_instance_valid(_credits_overlay):
		return
	_credits_close_started = true
	_credits_overlay.call("prepare_to_close")
	if _credits_scrim_tween != null and _credits_scrim_tween.is_running():
		_credits_scrim_tween.kill()
	_credits_scrim_tween = create_tween().set_parallel(true)
	_credits_scrim_tween.tween_property(_credits_scrim, "modulate:a", 0.0, 0.15)
	_credits_scrim_tween.tween_property(_credits_overlay, "modulate:a", 0.0, 0.15)
	_credits_scrim_tween.chain().tween_callback(_finish_close_credits_overlay)


func _finish_close_credits_overlay() -> void:
	if is_instance_valid(_credits_overlay):
		_credits_overlay.queue_free()
	if is_instance_valid(_credits_scrim):
		_credits_scrim.queue_free()
	_credits_overlay = null
	_credits_scrim = null
	_credits_scrim_tween = null
	_credits_close_started = false
	if not _transitioning and is_instance_valid(_credits_button) \
			and _credits_button.is_inside_tree():
		_credits_button.grab_focus()


func _on_exit_game_pressed() -> void:
	_play_ui_sound("ui_click")
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"QUIT TO DESKTOP?", "Close PPS — The Practice and leave the simulation?",
		"UNSAVED · SESSION PROGRESS MAY BE LOST", "gold", "QUIT TO DESKTOP", "coral",
		Callable(self, "_confirm_quit_to_desktop"))


func _confirm_quit_to_desktop() -> void:
	get_tree().quit()


func _on_bento_card_clicked(card_id: String) -> void:
	match card_id:
		"career_shift":
			# CareerHeroCard plays its own click cue; keep the route from doubling it.
			_clear_rotation_launch_configuration()
			_pending_launch_sandbox_override = false
			_pending_route_to_selected_pharmacy = true
			_go(SHIFT_SCENE_PATH, false)
		"new_practice":
			# Keep the established setup path; a card must never skip the career,
			# encounter or character-selection steps and enter gameplay unconfigured.
			_go(NEW_GAME)
		"progress":
			_toggle_learning_record_popover()
		"daily_challenge":
			_toggle_daily_goals_popover()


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
	var previous_tab := _selected_tab
	var next_tab := wrapi(index, 0, _tabs.size())
	if next_tab != _selected_tab:
		_play_ui_sound("ui_tab")
	_selected_tab = next_tab
	_active_top_route = -1
	for tab_index in _tabs.size():
		_tabs[tab_index].button_pressed = tab_index == _selected_tab
	_update_top_tab_indicators()

	var entering_shifts := _selected_tab == 1 and previous_tab != 1
	var leaving_shifts := previous_tab == 1 and _selected_tab != 1
	var entering_inventory := _selected_tab == 2 and previous_tab != 2
	var leaving_inventory := previous_tab == 2 and _selected_tab != 2
	var entering_analytics := _selected_tab == 3 and previous_tab != 3
	var leaving_analytics := previous_tab == 3 and _selected_tab != 3
	if _selected_tab in [1, 2, 3]:
		_clear_notice()
		_close_other_dashboard_popovers("none")
		if entering_shifts:
			_shifts_view.visible = true
			_shifts_view.modulate.a = 0.0
		if entering_inventory:
			_inventory_view.visible = true
			_inventory_view.modulate.a = 0.0
		if entering_analytics:
			_analytics_view.visible = true
			_analytics_view.modulate.a = 0.0
	elif _selected_tab == 0:
		_clear_notice()
	else:
		_show_notice(TAB_HINTS[_selected_tab])

	_layout_menu()
	if entering_shifts:
		_animate_shifts_view(true)
	elif leaving_shifts:
		_animate_shifts_view(false)
	if entering_inventory:
		_animate_inventory_view(true)
	elif leaving_inventory:
		_animate_inventory_view(false)
	if entering_analytics:
		_animate_analytics_view(true)
	elif leaving_analytics:
		_animate_analytics_view(false)


func _animate_shifts_view(show_view: bool) -> void:
	if _shifts_tween != null and _shifts_tween.is_running():
		_shifts_tween.kill()
	if not is_instance_valid(_shifts_view):
		return
	_shifts_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
	if show_view:
		_shifts_view.visible = true
		_shifts_view.modulate.a = 0.0
		_shifts_tween.set_ease(Tween.EASE_OUT)
		_shifts_tween.tween_property(_shifts_view, "modulate:a", 1.0, 0.20)
	else:
		_shifts_tween.set_ease(Tween.EASE_IN)
		_shifts_tween.tween_property(_shifts_view, "modulate:a", 0.0, 0.18)
		_shifts_tween.chain().tween_callback(_finish_shifts_exit)


func _finish_shifts_exit() -> void:
	if _selected_tab != 1 and is_instance_valid(_shifts_view):
		_shifts_view.visible = false
		_shifts_view.modulate.a = 1.0


func _animate_inventory_view(show_view: bool) -> void:
	if _inventory_tween != null and _inventory_tween.is_running():
		_inventory_tween.kill()
	if not is_instance_valid(_inventory_view):
		return
	_inventory_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
	if show_view:
		_inventory_view.visible = true
		_inventory_view.modulate.a = 0.0
		_inventory_tween.set_ease(Tween.EASE_OUT)
		_inventory_tween.tween_property(_inventory_view, "modulate:a", 1.0, 0.18)
	else:
		_inventory_tween.set_ease(Tween.EASE_IN)
		_inventory_tween.tween_property(_inventory_view, "modulate:a", 0.0, 0.18)
		_inventory_tween.chain().tween_callback(_finish_inventory_exit)


func _finish_inventory_exit() -> void:
	if _selected_tab != 2 and is_instance_valid(_inventory_view):
		_inventory_view.visible = false
		_inventory_view.modulate.a = 1.0


func _animate_analytics_view(show_view: bool) -> void:
	if _analytics_tween != null and _analytics_tween.is_running():
		_analytics_tween.kill()
	if not is_instance_valid(_analytics_view):
		return
	_analytics_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
	if show_view:
		_analytics_view.visible = true
		_analytics_view.modulate.a = 0.0
		_analytics_tween.set_ease(Tween.EASE_OUT)
		_analytics_tween.tween_property(_analytics_view, "modulate:a", 1.0, 0.18)
	else:
		_analytics_tween.set_ease(Tween.EASE_IN)
		_analytics_tween.tween_property(_analytics_view, "modulate:a", 0.0, 0.18)
		_analytics_tween.chain().tween_callback(_finish_analytics_exit)


func _finish_analytics_exit() -> void:
	if _selected_tab != 3 and is_instance_valid(_analytics_view):
		_analytics_view.visible = false
		_analytics_view.modulate.a = 1.0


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


func _go(path: String, play_click_sound: bool = true) -> void:
	if _transitioning:
		_clear_pending_launch_context()
		return
	if path.is_empty() or not ResourceLoader.exists(path):
		_clear_pending_launch_context()
		_show_notice("This section is not available in the current build.")
		return
	var destination_path := path
	if path == SHIFT_SCENE_PATH:
		var route_to_selected_pharmacy := _pending_route_to_selected_pharmacy
		if not _prepare_active_career_launch(
				_pending_launch_tier_id, _pending_launch_pharmacy_id,
				_pending_launch_sandbox_override, route_to_selected_pharmacy):
			_clear_pending_launch_context()
			return
		if route_to_selected_pharmacy:
			destination_path = _prepared_pharmacy_scene_path
			if destination_path.is_empty() or not ResourceLoader.exists(destination_path):
				_clear_pending_launch_context()
				_show_notice("The selected pharmacy entry scene is unavailable.")
				return
	_clear_pending_launch_context()
	_transitioning = true
	if play_click_sound:
		_play_ui_sound("ui_click")
	var opened: bool = await MenuStyle.transition_to(get_tree(), destination_path)
	if not opened and is_instance_valid(self):
		_transitioning = false


func _clear_pending_launch_context() -> void:
	_pending_launch_tier_id = ""
	_pending_launch_pharmacy_id = ""
	_pending_launch_sandbox_override = false
	_pending_route_to_selected_pharmacy = false
	_prepared_pharmacy_scene_path = ""


func _prepare_active_career_launch(requested_tier_id: String = "",
		requested_pharmacy_id: String = "", sandbox_override: bool = false,
		route_to_selected_pharmacy: bool = false) -> bool:
	if _career_progression == null:
		_show_notice("Career progression is unavailable. No shift was started.")
		return false
	sandbox_override = sandbox_override and OS.is_debug_build()
	_career_progression.call("set_sandbox_override", sandbox_override)
	var tier_id := requested_tier_id
	if tier_id.is_empty():
		tier_id = str(_career_progression.call("get_active_difficulty"))
	var profile_value: Variant = _career_progression.call("get_tier_save_state", tier_id)
	if not profile_value is Dictionary or (profile_value as Dictionary).is_empty():
		_show_notice("The selected difficulty save slot is unavailable.")
		return false
	var profile := profile_value as Dictionary
	var statuses_value: Variant = _career_progression.call(
		"get_pharmacy_progression_status", tier_id)
	if not statuses_value is Array or (statuses_value as Array).is_empty():
		_show_notice("No pharmacy progression data is available for this tier.")
		return false
	var statuses := statuses_value as Array
	var pharmacy_index := -1
	if not requested_pharmacy_id.is_empty():
		for index in range(statuses.size()):
			var entry: Variant = statuses[index]
			if entry is Dictionary and str(entry.get("id", "")) == requested_pharmacy_id:
				if bool(entry.get("unlocked", false)) and bool(entry.get("scene_available", false)) \
						and bool(_career_progression.call("can_enter_pharmacy",
							requested_pharmacy_id, tier_id)):
					pharmacy_index = index
				else:
					_show_notice("That pharmacy is locked for the selected tier.")
					return false
				break
		if pharmacy_index < 0:
			_show_notice("That pharmacy is not registered for this career.")
			return false
	else:
		var saved_index := int(profile.get("current_pharmacy_index", 0))
		if saved_index >= 0 and saved_index < statuses.size():
			var saved_status: Variant = statuses[saved_index]
			if saved_status is Dictionary and bool(saved_status.get("unlocked", false)) \
					and bool(saved_status.get("scene_available", false)) \
					and bool(_career_progression.call("can_enter_pharmacy",
						str(saved_status.get("id", "")), tier_id)):
				pharmacy_index = saved_index
		if pharmacy_index < 0:
			for index in range(statuses.size()):
				var entry: Variant = statuses[index]
				if entry is Dictionary and bool(entry.get("unlocked", false)) \
						and bool(entry.get("scene_available", false)) \
						and bool(_career_progression.call("can_enter_pharmacy",
							str(entry.get("id", "")), tier_id)):
					pharmacy_index = index
					break
	if pharmacy_index < 0:
		_show_notice("No open pharmacy gate is available for the selected tier.")
		return false
	var selected_status := statuses[pharmacy_index] as Dictionary
	var pharmacy_id := str(selected_status.get("id", ""))
	var pharmacy_scene_path := str(selected_status.get("scene_path", ""))
	if route_to_selected_pharmacy and (pharmacy_scene_path.is_empty()
			or not ResourceLoader.exists(pharmacy_scene_path)):
		_show_notice("The selected pharmacy entry scene is unavailable.")
		return false

	# Write encounter context before mutating a profile, so a storage error never
	# leaves a tier marked as started without a launchable scene configuration.
	var config := ConfigFile.new()
	var config_error := config.load(ENCOUNTER_CONFIG)
	if config_error != OK and config_error != ERR_FILE_NOT_FOUND:
		_show_notice("The selected tier and pharmacy could not be saved. No shift was started.")
		return false
	config.set_value("encounter", "pharmacy_id", pharmacy_id)
	config.set_value("encounter", "difficulty_tier", tier_id)
	config.set_value("encounter", "sandbox_override", sandbox_override)
	if route_to_selected_pharmacy:
		config.set_value("encounter", "pharmacy_scene_path", pharmacy_scene_path)
		for key in ["scenario_id", "rotation_id", "rotation_kind",
				"rotation_patient_scenario_ids", "shift_modifier", "projected_multiplier",
				"pre_duty_options"]:
			if config.has_section_key("encounter", key):
				config.erase_section_key("encounter", key)
		config.set_value("encounter", "scenario_id", "")
		config.set_value("encounter", "mode", "")
		config.set_value("encounter", "level", "")
		config.set_value("encounter", "career_shift", true)
		config.set_value("encounter", "blind_shift", true)
		config.set_value("encounter", "patient_queue_count", 5)
		config.set_value("encounter", "career_mode", "career")
		config.set_value("encounter", "career_shift_base_xp", 750)
	else:
		# Practice and rotation keep the legacy pharmacy_play route and must not
		# inherit a career-only scene destination from an earlier ranked shift.
		if config.has_section_key("encounter", "pharmacy_scene_path"):
			config.erase_section_key("encounter", "pharmacy_scene_path")
		_clear_career_shift_flags_from_config(config)
	if config.save(ENCOUNTER_CONFIG) != OK:
		_show_notice("The selected tier and pharmacy could not be saved. No shift was started.")
		return false

	var start_result: Dictionary = _career_progression.call(
		"start_or_continue_tier", tier_id, pharmacy_index)
	if not bool(start_result.get("ok", false)):
		_show_notice("The career save could not be prepared. No shift was launched.")
		return false
	_refresh_active_career_presentation()
	_prepared_pharmacy_scene_path = pharmacy_scene_path
	return true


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
