extends SceneTree
## UI smoke tests. Run with:
##   godot --headless --path . --script res://tests/ui_test.gd

const SPLASH_SCENE := "res://scenes/ui/splash.tscn"
const BOOT_SPLASH_SCENE := "res://scenes/ui/boot_splash_screen.tscn"
const LIVE_TITLE_SCENE := "res://scenes/ui/live_title_screen.tscn"
const TitleMarkScript := preload("res://scripts/ui/pps_title_mark.gd")
const GraphicsQualityScript := preload("res://scripts/graphics/graphics_quality.gd")
const FormularyDatabaseScript := preload("res://scripts/data/formulary_database.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const SCENES := [
	BOOT_SPLASH_SCENE,
	LIVE_TITLE_SCENE,
	SPLASH_SCENE,
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/play_menu.tscn",
		"res://scenes/ui/new_game_mode.tscn",
		"res://scenes/ui/save_slot_create.tscn",
		"res://scenes/ui/character_select.tscn",
		"res://scenes/ui/settings_menu.tscn",
	"res://scenes/ui/help.tscn",
	"res://scenes/ui/progress_screen.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/results_screen.tscn",
	"res://scenes/ui/hud.tscn",
		"res://scenes/ui/shift_hud.tscn",
	"res://scenes/ui/formulary_overlay.tscn",
	"res://scenes/ui/feedback_banner.tscn",
	"res://scenes/ui/medicine_info.tscn",
	"res://scenes/ui/inventory_panel.tscn",
	"res://scenes/ui/measurements_card.tscn",
	"res://scenes/ui/dispensing_panel.tscn",
	"res://scenes/ui/player_settings.tscn",
]
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const LearningRecordPopoverScript := preload("res://scripts/ui/learning_record_popover.gd")
const CareerHeroCardScript := preload("res://scripts/ui/career_hero_card.gd")
const AnalyticsViewScript := preload("res://scripts/ui/tab_analytics_view.gd")
const ShiftsViewScript := preload("res://scripts/ui/tab_shifts_view.gd")
const ShiftPayoutRulesScript := preload("res://scripts/gameplay/shift_payout.gd")
const EncounterContextScript := preload("res://scripts/gameplay/encounter_context.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const UI_SELECTOR_TEST_SAVE := "user://pps_ui_character_select_test.json"
const InventoryCommandCenterScript := preload("res://scripts/ui/inventory_command_center.gd")
const FormularyOverlayScript := preload("res://scripts/ui/formulary_overlay.gd")


class LearningRecordFixture extends Node:
	var profile: Dictionary = {}
	var shift_history: Array[Dictionary] = []

	func get_profile() -> Dictionary:
		return profile.duplicate(true)

	func get_shift_history() -> Array[Dictionary]:
		return shift_history.duplicate(true)


class ProfileStoreFixture extends Node:
	const Identity := preload("res://scripts/profile/profile_identity.gd")
	const CharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")

	var profile: Dictionary = {}
	var identity_writes := 0

	func get_profile() -> Dictionary:
		return profile.duplicate(true)

	func update_profile_identity(pharmacist_name: String, character_id: String) -> int:
		profile["pharmacist_name"] = Identity.normalize_pharmacist_name(pharmacist_name)
		profile["selected_character_id"] = CharacterCatalog.resolve_character_id(character_id)
		identity_writes += 1
		return OK


class AnalyticsSaveFixture extends Node:
	signal profile_updated(profile: Dictionary)

	var profile: Dictionary = {}
	var shift_history: Array[Dictionary] = []

	func get_profile() -> Dictionary:
		return profile.duplicate(true)

	func get_shift_history() -> Array[Dictionary]:
		return shift_history.duplicate(true)

	func replace_data(next_profile: Dictionary, next_history: Array[Dictionary]) -> void:
		profile = next_profile.duplicate(true)
		shift_history = next_history.duplicate(true)
		profile_updated.emit(get_profile())


class AnalyticsCareerFixture extends RefCounted:
	signal state_changed(state: Dictionary)

	var state: Dictionary = {}
	var ranks: Array[Dictionary] = []

	func _init() -> void:
		state = {
			"clinical_xp": 0,
			"rank_id": "pharmacy_student",
			"safety_rating": 0.0,
			"safety_attempts": 0,
			"accuracy_attempts": 0,
			"accuracy_total": 0.0,
			"critical_errors": 0,
			"red_flag_cases": 0,
			"red_flags_caught": 0,
			"competencies": {},
		}
		ranks = [
			{"rank_id": "pharmacy_student", "label": "Pharmacy Student", "minimum_xp": 0},
			{"rank_id": "clinical_clerkship_student", "label": "Pre-Registration Intern", "minimum_xp": 1000},
			{"rank_id": "pre_registration_intern", "label": "Registered Pharmacist", "minimum_xp": 3000},
			{"rank_id": "registered_community_pharmacist", "label": "Senior Community Pharmacist", "minimum_xp": 6000},
		]

	func snapshot() -> Dictionary:
		return state.duplicate(true)

	func rank_definitions() -> Array[Dictionary]:
		return ranks.duplicate(true)

	func replace_state(next_state: Dictionary) -> void:
		state = next_state.duplicate(true)
		state_changed.emit(snapshot())


class ShiftsSaveFixture extends Node:
	signal profile_updated(profile: Dictionary)

	var profile: Dictionary = {"shift_day": 7, "shifts_completed": 3}
	var shift_history: Array[Dictionary] = [
		{"rotation_id": "case_codeine_review", "accuracy": 92.0, "case_log": []},
	]

	func get_profile() -> Dictionary:
		return profile.duplicate(true)

	func get_shift_history() -> Array[Dictionary]:
		return shift_history.duplicate(true)


class ShiftsCareerFixture extends RefCounted:
	signal state_changed(state: Dictionary)

	func can_access(scenario_id: String, sandbox_override: bool = false) -> bool:
		if sandbox_override:
			return true
		return scenario_id in [
			"lern_headache_guided_foundation",
			"lern_diarrhoea_independent_foundation",
		]

	func access_requirement(scenario_id: String) -> String:
		return "LOCKED · requires Pre-Registration Intern" if not can_access(scenario_id) else "AVAILABLE"

	func current_rank_definition() -> Dictionary:
		return {"rank_id": "pharmacy_student", "label": "Pharmacy Student"}

	func snapshot() -> Dictionary:
		return {"rank_id": "pharmacy_student", "clinical_xp": 0}


class InventoryCareerFixture extends RefCounted:
	var total_xp := 0
	var award_ids: Array[String] = []

	func award_bonus_xp(amount: int, source: String = "bonus", award_id: String = "") -> Dictionary:
		if not award_id.is_empty() and award_ids.has(award_id):
			return {"ok": true, "duplicate": true, "xp_gained": 0, "total_xp": total_xp}
		if amount <= 0:
			return {"ok": false, "xp_gained": 0}
		total_xp += amount
		if not award_id.is_empty():
			award_ids.append(award_id)
		return {"ok": true, "duplicate": false, "xp_gained": amount,
			"total_xp": total_xp, "source": source}


var _checks: int = 0
var _failures: int = 0
var _hero_launch_ids: Array[String] = []
var _analytics_launch_count := 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	test_every_ui_scene_instantiates()
	test_luminous_ui_theme_and_price_contracts()
	await test_boot_splash_contract()
	await test_live_title_screen_contract()
	await test_live_title_reduced_motion()
	await test_interactive_controls_have_actions_and_game_scale_targets()
	test_opening_flow_has_cinematic_backdrop()
	await test_stable_backdrop_and_reference_rows()
	await test_splash_transition_guard_and_reduced_motion()
	await test_splash_data_backed_menu_panels()
	await test_game_first_menu_copy_and_backdrop_asset()
	await test_main_menu_dashboard_and_tab_controls()
	await test_main_menu_shifts_workspace()
	await test_main_menu_inventory_workspace()
	await test_main_menu_analytics_workspace()
	await test_main_menu_credits_overlay()
	await test_main_menu_learning_panel_responsive_layout()
	await test_menu_lists_clear_the_controls_hint()
	await test_secondary_controls_keep_their_own_width()
	await test_unavailable_rows_leave_the_selection_order()
	await test_career_name_field_accepts_enter()
	test_play_menu_contract()
	test_character_selection_contract()
	await test_career_setup_live_selection_sync()
	await test_character_select_command_hub_layout()
	await test_career_contract_wizard_steps()
	await test_new_game_shell_responsive_layout()
	test_consolidated_setup_interaction()
	test_settings_categories_toggle()
	await test_settings_compact_layout()
	await test_fullscreen_is_the_first_launch_default()
	test_graphics_quality_scales_with_display_resolution()
	test_hud_contract()
	await test_hud_reference_state()
	await test_shift_hud_contract()
	test_formulary_database()
	await test_formulary_overlay_modes_and_pause()
	await test_main_menu_formulary_button()
	await test_shift_hud_formulary_flow()
	test_play_scene_uses_compatible_shift_hud()
	test_hud_legend_lists_every_binding()
	await test_patient_console_is_a_bottom_panel()
	await test_patient_console_current_patient()
	test_the_third_person_camera_is_reachable_and_never_inside_the_body()
	test_pharmacy_ambience_has_an_explicit_owner_and_control()
	test_the_generated_theme_plays_until_a_supplied_one_lands()
	test_the_supplied_soundtrack_is_present_and_in_order()
	test_dialogue_is_spoken_in_two_voices_and_stops_with_the_card()
	test_music_starts_with_the_first_screen()
	test_play_scene_starts_the_pharmacist_behind_the_counter()
	await test_selected_pharmacist_spawns_in_gameplay()
	test_escape_is_owned_by_one_node_in_play()
	test_mouse_capture_follows_the_engine_state()
	await test_pause_menu_opens_without_router()
	test_exit_routes_use_confirm_action_modal()
	await test_confirmation_modal_is_cancel_first_and_reusable()
	await test_duty_desk_exit_actions_keep_confirmation_geometry()
	test_results_screen_renders_schema1_assessment()
	await test_progression_scenario_gating_and_results_delta()
	test_disclaimers_present()
	await test_live_ui_scale_layout()
	print("UI TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("TEST %s PASS" % description)
	else:
		_failures += 1
		push_error("TEST %s FAIL" % description)


func _record_hero_launch(card_id: String) -> void:
	_hero_launch_ids.append(card_id)


func _record_analytics_launch() -> void:
	_analytics_launch_count += 1


func test_luminous_ui_theme_and_price_contracts() -> void:
	var outer := ThemeFactory.create_luminous_panel("emerald", 10)
	var inner := ThemeFactory.create_luminous_inner_panel("gold", 8)
	var shared_panel := PanelContainer.new()
	MenuStyle.style_panel(shared_panel)
	var shared_style := shared_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var slider := HSlider.new()
	MenuStyle.style_slider(slider)
	var slider_track := slider.get_theme_stylebox("slider") as StyleBoxFlat
	var slider_fill := slider.get_theme_stylebox("grabber_area") as StyleBoxFlat
	var sheen := ThemeFactory.create_luminous_sheen_texture(ThemeFactory.COL_EMERALD)
	var illustration := ThemeFactory.create_dosage_form_illustration(
		"capsule", ThemeFactory.COL_GOLD)
	var tokens := load("res://theme/tokens.tres") as Theme
	var global_panel := tokens.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	var global_button := tokens.get_stylebox("normal", "Button") as StyleBoxFlat
	_check(global_panel.bg_color.r < 0.05 and global_panel.border_color.g > global_panel.border_color.r
		and global_button.bg_color.r < 0.05 and global_button.border_color.g > 0.6
		and tokens.get_color("font_color", "Label").r > 0.9,
		"the project-wide controls use an obsidian surface, emerald frame and readable ivory text")
	_check(outer.bg_color.is_equal_approx(ThemeFactory.COL_OBSIDIAN)
		and outer.border_width_top == 2 and outer.border_color.a > 0.8,
		"luminous outer panels use an opaque obsidian fill and emerald keyline")
	_check(inner.bg_color.is_equal_approx(ThemeFactory.COL_OBSIDIAN_RAISED)
		and inner.corner_radius_top_left == 8 and inner.border_color.r > 0.8,
		"recessed panels retain the raised surface and gold accent resolver")
	_check(shared_style != null and shared_style.border_width_top == 2
		and shared_panel.get_node_or_null("PPSLuminousSheen") != null,
		"shared menu panels keep the bright top keyline and attach a draw-only sheen layer")
	_check(slider_track != null and slider_track.border_color.g > slider_track.border_color.r
		and slider_fill != null and slider_fill.bg_color.g > slider_fill.bg_color.r
		and slider.custom_minimum_size.y >= 24.0,
		"sliders use a recessed obsidian rail and luminous emerald progress/focus styles")
	_check(sheen.width == 64 and sheen.height == 24 and sheen.gradient != null,
		"the shared sheen is a compact gradient texture rather than a shader dependency")
	_check(illustration != null
		and str(illustration.get("dosage_form")) == "capsule",
		"dosage-form illustrations preserve their semantic form")
	illustration.free()
	slider.free()
	shared_panel.free()

	var selectable_row := ThemeFactory.FFXVISelectableRow.new()
	_check(not selectable_row.cursor_visible,
		"selectable rows keep the cursor glyph hidden until its stray-mark source is confirmed")
	selectable_row.free()

	var formulary := FormularyOverlayScript.new()
	var numeric_price := str(formulary.call("_format_nhis_price", 8.5))
	var labeled_price := str(formulary.call("_format_nhis_price", "GHS 12.99"))
	var usd_price := str(formulary.call("_format_nhis_price", "$12.99"))
	var negative_price := str(formulary.call("_format_nhis_price", -1.0))
	var missing_price := str(formulary.call("_format_nhis_price", null))
	_check(numeric_price == "GHS 8.50" and labeled_price == "GHS 12.99"
		and usd_price == "PRICE NOT LISTED" and negative_price == "PRICE NOT LISTED"
		and missing_price == "PRICE NOT LISTED",
		"NHIS price formatting accepts explicit GHS values and never invents invalid or missing prices")
	formulary.free()


func test_every_ui_scene_instantiates() -> void:
	for path in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			_check(false, "scene loads: %s" % path)
			continue
		var instance: Node = packed.instantiate()
		if instance == null:
			_check(false, "scene instantiates: %s" % path)
			continue
		root.add_child(instance)
		_check(is_instance_valid(instance), "scene instantiates: %s" % path)
		instance.free()


func test_boot_splash_contract() -> void:
	_check(str(ProjectSettings.get_setting("application/run/main_scene", "")) == BOOT_SPLASH_SCENE,
		"black BootSplashScreen is registered as the application's real startup scene")
	var packed := load(BOOT_SPLASH_SCENE) as PackedScene
	if packed == null:
		_check(false, "boot splash scene loads for startup contract checks")
		return
	var boot := packed.instantiate() as Control
	if boot == null:
		_check(false, "boot splash root instantiates as a Control")
		return
	root.add_child(boot)
	await process_frame
	var background := boot.find_child("PitchBlackBackground", true, false) as ColorRect
	var glow := boot.find_child("BootRadialGlow", true, false) as Control
	var mark := boot.find_child("BootPPSMark", true, false) as Label
	var practice := boot.find_child("BootPracticeLine", true, false) as Label
	_check(background != null and background.color == Color.BLACK
		and glow != null and mark != null and mark.text == "PPS"
		and practice != null and practice.text == "THE PRACTICE",
		"boot splash draws a black card, centered PPS lettering and a lightweight radial glow")
	var source := FileAccess.get_file_as_string("res://scripts/ui/boot_splash_screen.gd")
	_check("FADE_IN_SECONDS := 0.5" in source and "HOLD_SECONDS := 2.2" in source
		and "CROSSFADE_SECONDS := 0.45" in source
		and "func _is_skip_input(event: InputEvent)" in source,
		"boot splash preserves the 0.5 second fade, 2.2 second hold and input-skip crossfade")
	_check('const LIVE_TITLE_SCENE := "res://scenes/ui/live_title_screen.tscn"' in source
		and '"ui_open"' in source and "_play_ui_cue" in source,
		"boot splash plays the saved-volume UI cue and hands off to the existing live title scene")
	boot.free()
	await process_frame


func test_live_title_screen_contract() -> void:
	_check(str(ProjectSettings.get_setting("application/run/main_scene", "")) == BOOT_SPLASH_SCENE,
		"the boot sequence, rather than the title screen, is the application entry point")
	var packed := load(LIVE_TITLE_SCENE) as PackedScene
	if packed == null:
		_check(false, "live title screen scene loads for contract checks")
		return
	var title := packed.instantiate() as Control
	if title == null:
		_check(false, "live title screen root instantiates as a Control")
		return
	root.add_child(title)
	await process_frame
	await process_frame
	var key_art := title.find_child("KeyArt", true, false) as TextureRect
	var art_motion := title.find_child("KeyArtMotion", true, false) as Node2D
	var artwork_viewport := title.find_child("ArtworkViewport", true, false) as Control
	_check(title.clip_contents and artwork_viewport != null and artwork_viewport.clip_contents
		and artwork_viewport.size.x < title.size.x
		and key_art != null and key_art.texture != null and bool(title.get("_has_clean_art"))
		and key_art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
		and key_art.size.x > title.size.x and key_art.size.y > title.size.y,
		"live title crops the overscanned pharmacist key art to the left lane only")
	_check(art_motion != null and is_equal_approx(art_motion.scale.x, 1.045)
		and is_equal_approx(art_motion.scale.x, art_motion.scale.y),
		"key-art overscan stays at a stable, edge-covering scale")
	var sunbeams := title.find_child("Sunbeams", true, false) as Node2D
	var beam_groups := sunbeams.get_children() if sunbeams != null else []
	var additive_shafts := beam_groups.size() == 3
	for beam_value in beam_groups:
		var beam := beam_value as Node2D
		if beam == null or beam.get_child_count() != 3:
			additive_shafts = false
			continue
		for shaft_value in beam.get_children():
			var shaft := shaft_value as Polygon2D
			var material := shaft.material as CanvasItemMaterial if shaft != null else null
			if material == null or material.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD:
				additive_shafts = false
	_check(additive_shafts,
		"three softly feathered additive Polygon2D sunbeams hold a quiet static pose")
	_check(not title.is_processing() and title.find_child("SunlitDust", true, false) == null,
		"the title stage avoids continuous camera, particle and prompt-pulse processing")
	var mark := title.find_child("PPSTitleMark", true, false) as Control
	var tagline := title.find_child("PracticeTagline", true, false) as Label
	var subtitle := title.find_child("CommunitySubtitle", true, false) as Label
	_check(mark != null and mark.visible and mark.custom_minimum_size == Vector2(540.0, 108.0)
		and tagline != null and tagline.text == "THE PRACTICE"
		and tagline.get_theme_color("font_color") == ThemeFactory.FFXVI_GOLD
		and subtitle != null and subtitle.text == "GHANAIAN COMMUNITY PHARMACY SIMULATION",
		"wide-tracked ivory PPS wordmark, gold THE PRACTICE line and Ghana pharmacy subtitle render under clean art")
	var prompt := title.find_child("BeginShiftPrompt", true, false) as Label
	var press_prompt := title.find_child("PressEnterPrompt", true, false) as Label
	var disclaimer := title.find_child("EducationalDisclaimer", true, false) as Label
	var vignette := title.find_child("LowerThirdVignette", true, false) as TextureRect
	var keycaps := title.find_child("StartAndQuitKeycaps", true, false) as HBoxContainer
	var keycap_hint_text := ""
	if keycaps != null:
		for label_value in keycaps.find_children("*", "Label", true, false):
			keycap_hint_text += " " + (label_value as Label).text
	_check(prompt != null and prompt.text == "SELECT A COMMAND"
		and press_prompt != null and press_prompt.text == "PRESS [ENTER] TO PLAY"
		and keycaps != null and keycap_hint_text.contains("↑ / ↓")
		and keycap_hint_text.contains("NAVIGATE") and keycap_hint_text.contains("ENTER")
		and keycap_hint_text.contains("SELECT") and keycap_hint_text.contains("ESC")
		and keycap_hint_text.contains("QUIT")
		and disclaimer != null and disclaimer.text.contains("not accredited training")
		and vignette != null and vignette.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"bottom hint explains command navigation, selection and quit with the educational disclaimer")
	var command_list := title.find_child("TitleCommandList", true, false) as VBoxContainer
	var command_titles: Array[String] = []
	if command_list != null:
		for command_value in command_list.get_children():
			var command_button := command_value as Button
			var command_title := command_button.find_child("CommandTitle", true, false) as Label
			command_titles.append(command_title.text if command_title != null else "")
	var active_command := command_list.get_child(0) as Button if command_list != null \
		and command_list.get_child_count() > 0 else null
	var command_frame := active_command.find_child("FFXVISelectionFrame", true, false) \
		as Control if active_command != null else null
	var command_flare := command_frame.find_child("SelectionFlare", true, false) \
		as TextureRect if command_frame != null else null
	var command_style := active_command.get_theme_stylebox("normal") as StyleBoxFlat \
		if active_command != null else null
	_check(command_titles == ["CONTINUE", "NEW GAME", "LOAD CAREER", "SETTINGS", "QUIT"]
		and active_command != null and active_command.has_focus()
		and command_frame != null and bool(command_frame.get("frame_only"))
		and command_flare != null and command_flare.texture is GradientTexture2D
		and command_style != null and is_zero_approx(command_style.bg_color.a)
		and command_style.border_width_left == 0,
		"title command stack includes Load Career and marks the focused action with a gradient flare, diamond and clear row")
	_check(title.has_method("_begin_transition") and title.has_method("_change_to_main_menu"),
		"title screen exposes guarded start and menu-transition handlers")
	var title_script_source := FileAccess.get_file_as_string(
		"res://scripts/ui/live_title_screen.gd")
	_check('const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"' in title_script_source
		and "TITLE_TRANSITION_SECONDS := 0.35" in title_script_source
		and "_commit_main_menu_transition" in title_script_source
		and '"ui_confirm"' in title_script_source,
		"Play uses confirmation audio and a 0.35-second direct main-menu crossfade")
	_check('const TOP_LEVEL_MENU_SCENE := "res://scenes/ui/splash.tscn"' in title_script_source
		and "func _change_to_top_level_menu_legacy()" in title_script_source,
		"the established splash path remains available to existing integrations")
	_check('const LOAD_CAREER_SCENE := "res://scenes/ui/main_menu.tscn"' in title_script_source
		and '"LoadCareer":\n\t\t\t_route_to_scene(LOAD_CAREER_SCENE)' in title_script_source,
		"Load Career opens the existing active-career duty desk route")
	_check("MenuStyle.transition_to(get_tree(), TOP_LEVEL_MENU_SCENE)" in title_script_source
		and "set_loops()" not in title_script_source,
		"the legacy top-level route retains the shared transition helper without looping animation")
	_check('"start_pharmacy_ambience"' in title_script_source
		and '"stop_pharmacy_ambience"' in title_script_source
		and "saved Sound settings" in title_script_source,
		"title ambience is lifecycle-bound and leaves the saved Sound-bus level untouched")
	title.call("_request_quit_to_desktop")
	await process_frame
	var exit_modal := title.get("_exit_confirmation") as Control
	var exit_title := exit_modal.find_child("DialogTitle", true, false) as Label \
		if exit_modal != null else null
	_check(exit_modal != null and exit_title != null
		and exit_title.text == "EXIT PPS — THE PRACTICE?",
		"title Escape confirmation uses the EXIT PPS — THE PRACTICE? modal heading")
	title.free()


func test_live_title_reduced_motion() -> void:
	var previous_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(true)
	var packed := load(LIVE_TITLE_SCENE) as PackedScene
	if packed == null:
		_check(false, "reduced-motion title scene loads")
		UiSettings.set_reduced_motion(previous_motion)
		return
	var title := packed.instantiate() as Control
	root.add_child(title)
	await process_frame
	var art_motion := title.find_child("KeyArtMotion", true, false) as Node2D
	var prompt := title.find_child("BeginShiftPrompt", true, false) as Label
	var sunbeams := title.find_child("Sunbeams", true, false) as Node2D
	var first_beam := sunbeams.get_child(0) as Node2D if sunbeams != null \
		and sunbeams.get_child_count() > 0 else null
	var initial_position := art_motion.position if art_motion != null else Vector2.ZERO
	var initial_scale := art_motion.scale if art_motion != null else Vector2.ZERO
	var initial_beam_alpha := first_beam.modulate.a if first_beam != null else -1.0
	await create_timer(0.22).timeout
	_check(not title.is_processing() and prompt != null and is_equal_approx(prompt.modulate.a, 1.0)
		and art_motion != null and art_motion.position.is_equal_approx(initial_position)
		and art_motion.scale.is_equal_approx(initial_scale)
		and first_beam != null and is_equal_approx(first_beam.modulate.a, initial_beam_alpha)
		and title.find_child("SunlitDust", true, false) == null,
		"reduced motion keeps title art, prompt and shafts still and omits particle motion")
	title.free()
	UiSettings.set_reduced_motion(previous_motion)


func test_opening_flow_has_cinematic_backdrop() -> void:
	for path in [
		SPLASH_SCENE,
		"res://scenes/ui/main_menu.tscn",
		"res://scenes/ui/character_select.tscn",
		"res://scenes/ui/settings_menu.tscn",
	]:
		var scene := (load(path) as PackedScene).instantiate()
		_check(scene.get_node_or_null("CinematicBackdrop") != null,
			"opening screen has cinematic pharmacy backdrop: %s" % path)
		if path.ends_with("splash.tscn"):
			_check(scene.get_node_or_null("Column/Continue") is Button,
				"splash exposes a visible continue action")
		scene.free()


func test_stable_backdrop_and_reference_rows() -> void:
	var previous_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(false)
	var backdrop := (load("res://scenes/ui/cinematic_backdrop.tscn") as PackedScene).instantiate()
	root.add_child(backdrop)
	await process_frame
	var pharmacy := backdrop.get_node("Pharmacy") as TextureRect
	var material := pharmacy.material as ShaderMaterial
	_check(pharmacy.scale.is_equal_approx(Vector2.ONE)
		and pharmacy.pivot_offset.is_equal_approx(Vector2.ZERO),
		"cinematic backdrop never moves its Control transform")
	_check(material != null and material.shader.code.contains("texture(TEXTURE, UV)")
		and not material.shader.code.contains("live_uv")
		and not material.shader.code.contains("sample_uv")
		and float(material.get_shader_parameter("motion_enabled")) == 1.0,
		"cinematic backdrop samples fixed UVs with live lighting")
	var first_clock := float(material.get_shader_parameter("motion_time"))
	await create_timer(0.05).timeout
	var advanced_clock := float(material.get_shader_parameter("motion_time"))
	_check(advanced_clock > first_clock,
		"cinematic backdrop advances its lighting clock")
	backdrop.call("set_motion_enabled", false)
	_check(is_equal_approx(float(material.get_shader_parameter("motion_enabled")), 0.0)
		and is_equal_approx(float(material.get_shader_parameter("motion_time")), 0.0)
		and not backdrop.is_processing(),
		"reduced motion disables and resets the backdrop lighting")
	backdrop.free()

	for path in ["res://scenes/ui/new_game_mode.tscn", "res://scenes/ui/save_slot_create.tscn"]:
		var scene := (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		await process_frame
		var reference_rows := true
		var primary_plate := true
		for child in scene.get_node("Column").get_children():
			if not child is Button:
				continue
			var row := child as Button
			var normal := row.get_theme_stylebox("normal") as StyleBoxFlat
			var form_primary: bool = path.ends_with("save_slot_create.tscn") and child.name == "Create"
			if form_primary:
				if normal == null or normal.bg_color.a <= 0.0:
					primary_plate = false
			elif normal == null or normal.bg_color.a != 0.0:
				reference_rows = false
			if not row.scale.is_equal_approx(Vector2.ONE):
				reference_rows = false
		_check(reference_rows, "%s uses stable consistent row styling" % path)
		if path.ends_with("save_slot_create.tscn"):
			_check(primary_plate, "career creation keeps a visible primary-action plate")
			var field := scene.get_node("Column/CareerName") as LineEdit
			_check(field.has_theme_stylebox_override("normal")
				and field.has_theme_color_override("caret_color"),
				"career name field uses the shared dark and gold text treatment")
		var primary := scene.get_node("Column/Career" if path.ends_with("new_game_mode.tscn") else "Column/Create") as Button
		primary.grab_focus()
		await process_frame
		_check(primary.scale.is_equal_approx(Vector2.ONE),
			"%s keeps its focused row at unit scale" % path)
		scene.free()
	UiSettings.set_reduced_motion(previous_motion)


func test_splash_transition_guard_and_reduced_motion() -> void:
	var previous_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(false)
	var splash := (load(SPLASH_SCENE) as PackedScene).instantiate()
	root.add_child(splash)
	await process_frame
	var logo := splash.get_node("Column/Logo") as Control
	var splash_source := FileAccess.get_file_as_string(SPLASH_SCENE)
	_check(logo != null and logo.get_script() == TitleMarkScript
		and "pps_title_mark.gd" in splash_source
		and not ("PPS_OFFICIAL_LOGO_PRIMARY.png" in splash_source),
		"splash uses the lightweight PPS wordmark instead of the old crest logo")
	_check(not ("res://icon.svg" in splash_source),
		"splash no longer references the retired placeholder icon")
	var brand_panel := splash.get_node_or_null("BrandPanel")
	_check(brand_panel == null,
		"splash keeps the pharmacy artwork full-bleed without the old opaque brand box")
	var rule := splash.get_node("Column/Rule") as ColorRect
	var hint := splash.get_node_or_null("Column/Hint") as Label
	_check(rule != null and rule.custom_minimum_size.x <= 180.0 and hint != null,
		"splash keeps a compact gold divider and explicit input guidance")
	var nav_names := ["Continue", "ScenarioSelect", "Formulary", "Career", "Controls", "Quit"]
	var nav_copy_valid := true
	for nav_name in nav_names:
		var nav_button := splash.get_node_or_null("Column/" + nav_name) as Button
		if nav_button == null:
			nav_copy_valid = false
			continue
		if nav_button.get_node_or_null("Content/Copy/Title") == null \
				or nav_button.get_node_or_null("Content/Copy/Subtitle") == null:
			nav_copy_valid = false
	_check(nav_copy_valid,
		"splash exposes six title-and-micro-subtitle navigation actions")
	var splash_primary := splash.get_node("Column/Continue") as Button
	var splash_pill := splash_primary.get_node("PPSNavigationPill") as Panel
	var splash_pill_style := splash_pill.get_theme_stylebox("panel") as StyleBoxFlat
	var splash_frame := splash_primary.get_node("FFXVISelectionFrame") as Control
	var splash_content := splash_primary.get_node("Content") as Control
	var splash_normal := splash_primary.get_theme_stylebox("normal") as StyleBoxFlat
	var splash_focus := splash_primary.get_theme_stylebox("focus") as StyleBoxFlat
	var splash_number := splash_primary.get_node("Content/Number") as Label
	var splash_title := splash_primary.get_node("Content/Copy/Title") as Label
	_check(splash_pill_style != null
		and splash_pill_style.bg_color.is_equal_approx(MenuStyle.NAV_GOLD)
		and splash_pill.offset_right - splash_pill.offset_left == 4.0
		and splash_pill.offset_bottom - splash_pill.offset_top == 34.0
		and is_zero_approx(splash_pill.self_modulate.a)
		and splash_frame != null and bool(splash_frame.get("frame_only"))
		and bool(splash_frame.get("cursor_visible"))
		and splash_content != null and splash_content.offset_left >= 32.0
		and splash_normal != null and splash_focus != null
		and is_zero_approx(splash_normal.bg_color.a)
		and splash_focus.border_width_left == 0 and splash_focus.border_width_bottom == 0
		and splash_number.get_theme_color("font_shadow_color").is_equal_approx(MenuStyle.NAV_TEXT_SHADOW)
		and splash_title.get_theme_color("font_shadow_color").is_equal_approx(MenuStyle.NAV_TEXT_SHADOW),
		"splash uses an active-only frame/diamond, reserves cursor space, and hides the legacy pill")
	_check(splash.get_node_or_null("CareerStatusPill") is PanelContainer
		and splash.get_node_or_null("FeatureCards") is HBoxContainer,
		"splash builds the career pill and bottom-right feature cards")
	var splash_profile_button := splash.find_child("ProfileCardToggle", true, false) as Button
	var splash_profile_name := splash.find_child("ProfileName", true, false) as Label
	var splash_portrait := splash.find_child("ProfileAvatar", true, false) as TextureRect
	var splash_popover := splash.get_node_or_null("ProfilePopover") as ProfilePopover
	_check(splash_profile_button != null and splash_profile_button.custom_minimum_size.x >= 44.0
		and splash_profile_name != null and splash_profile_name.text.begins_with("DR. ")
		and splash_portrait != null and splash_portrait.texture != null
		and splash_popover != null,
		"the top-level menu profile card also binds identity, portrait and the reusable editor")
	var left_vignette := FileAccess.get_file_as_string("res://scenes/ui/cinematic_backdrop.tscn")
	var splash_grade := splash.get_node_or_null("CinematicBackdrop/Grade") as ColorRect
	_check("left_fade" in left_vignette and "smoothstep" in left_vignette
		and "mix(0.015, 0.88" in left_vignette
		and splash_grade != null and splash_grade.visible,
		"shared backdrop grade remains on splash while the main-menu navigation disables it")
	var project_source := FileAccess.get_file_as_string("res://project.godot")
	_check("res://assets/ui/PPS_OFFICIAL_LOGO_SECONDARY.png" in project_source,
		"project icon is the official PPS game logo")
	var continue_button := splash.get_node("Column/Continue") as Button
	_check(continue_button.text == "ENTER SHIFT",
		"splash labels the primary action ENTER SHIFT")
	var splash_script_source := FileAccess.get_file_as_string("res://scripts/ui/splash.gd")
	_check('const DUTY_DESK_SCENE := "res://scenes/ui/main_menu.tscn"' in splash_script_source
		and "MenuStyle.transition_to(get_tree(), DUTY_DESK_SCENE)" in splash_script_source,
		"ENTER SHIFT routes to the pre-shift duty desk")
	_check(root.gui_get_focus_owner() == continue_button,
		"splash auto-focuses ENTER SHIFT after entering the scene tree")
	_check(bool(splash.call("_try_start_transition")),
		"splash accepts its first transition request")
	_check(not bool(splash.call("_try_start_transition")),
		"splash rejects repeated transition requests")
	_check((splash.get_node("Column/Continue") as Button).disabled,
		"splash disables ENTER SHIFT while transitioning")
	splash.free()

	UiSettings.set_reduced_motion(true)
	var reduced := (load(SPLASH_SCENE) as PackedScene).instantiate()
	root.add_child(reduced)
	await process_frame
	var reduced_column := reduced.get_node("Column") as Control
	_check(reduced_column.modulate.a == 1.0
		and reduced_column.scale.is_equal_approx(Vector2.ONE),
		"reduced motion keeps the splash entrance static and readable")
	reduced.free()
	UiSettings.set_reduced_motion(previous_motion)


func test_splash_data_backed_menu_panels() -> void:
	var splash := (load(SPLASH_SCENE) as PackedScene).instantiate()
	root.add_child(splash)
	await process_frame
	var scenarios: Array = splash.get("_scenario_records")
	var drugs: Array = splash.get("_formulary_drugs")
	_check(scenarios.size() == 6,
		"splash scenario selector reads the six repository learning records")
	_check(not drugs.is_empty(),
		"splash formulary feature count is sourced from the formulary database")

	splash.call("_open_scenario_selector")
	await process_frame
	var scenario_buttons: Dictionary = splash.get("_scenario_buttons")
	_check(scenario_buttons.size() == scenarios.size(),
		"scenario overlay builds one selectable card per data record")
	var selected_scenario := str(splash.get("_scenario_selected_id"))
	var accessible_scenarios: Array[String] = []
	for scenario_value in scenarios:
		if scenario_value is Dictionary:
			var scenario_id := str((scenario_value as Dictionary).get("scenario_id", ""))
			if bool(splash.call("_scenario_accessible", scenario_id)):
				accessible_scenarios.append(scenario_id)
	if accessible_scenarios.is_empty():
		var scenario_status := splash.get("_scenario_status") as Label
		var scenario_start := splash.get("_scenario_start_button") as Button
		_check(selected_scenario.is_empty() and scenario_start != null and scenario_start.disabled
			and scenario_status != null
			and scenario_status.text == "NO CASES ARE CURRENTLY AVAILABLE AT THIS RANK.",
			"scenario overlay fails closed while all real cases await clinical review/assignment")
	else:
		_check(selected_scenario in accessible_scenarios,
			"scenario overlay preselects an accessible real case")
	splash.call("_close_modal", "scenario")
	await process_frame

	(splash.get_node("Column/Formulary") as Button).emit_signal("pressed")
	await process_frame
	var formulary_overlay := splash.get_node_or_null("FormularyOverlay")
	_check(formulary_overlay != null and bool(formulary_overlay.call("is_open"))
		and not (formulary_overlay.get("_all_drugs") as Array).is_empty(),
		"splash opens the live formulary overlay using medicine records")
	if formulary_overlay != null:
		formulary_overlay.call("close_formulary")
	await process_frame

	splash.call("_open_career_panel")
	await process_frame
	var career_overlay := splash.get_node_or_null("CareerCompetenciesOverlay") as Control
	var rank_cards := career_overlay.get_node_or_null("CareerFrame/CareerMargin/CareerContent/CareerBody/RankLadderPanel/RankLadderContent/RankScroll/RankCards") as VBoxContainer \
		if career_overlay != null else null
	var kpi_row := career_overlay.get_node_or_null("CareerFrame/CareerMargin/CareerContent/CareerBody/PerformanceColumn/KpiRow") as HBoxContainer \
		if career_overlay != null else null
	var competency_grid := career_overlay.get_node_or_null("CareerFrame/CareerMargin/CareerContent/CareerBody/PerformanceColumn/CompetencyGrid") as GridContainer \
		if career_overlay != null else null
	_check(career_overlay != null and rank_cards != null and rank_cards.get_child_count() == 4,
		"career overlay presents all four selectable progression tiers")
	_check(kpi_row != null and kpi_row.get_child_count() == 3
		and career_overlay.find_child("Ring", true, false) != null,
		"career overlay renders clinical XP, safety and accuracy as radial KPI cards")
	_check(competency_grid != null and competency_grid.get_child_count() == 4,
		"career overlay provides four mastery-guided clinical competency cards")
	var career_snapshot: Dictionary = splash.get("_career_snapshot")
	_check(career_snapshot.has("clinical_xp") and career_snapshot.has("safety_attempts")
		and career_snapshot.has("accuracy_attempts"),
		"career overlay reads persisted progression and optional accuracy fields")
	if career_overlay != null:
		var escape_event := InputEventAction.new()
		escape_event.action = "ui_cancel"
		escape_event.pressed = true
		splash.call("_unhandled_input", escape_event)
		await create_timer(0.2).timeout
	_check(splash.get_node_or_null("CareerCompetenciesOverlay") == null,
		"Escape closes the full-screen career overlay and returns to the menu")
	splash.free()
	await process_frame


func test_game_first_menu_copy_and_backdrop_asset() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	menu.call("_layout_menu")
	var logo := menu.get_node("BrandLogo") as Control
	var main_menu_source := FileAccess.get_file_as_string("res://scenes/ui/main_menu.tscn")
	var brand_subtitle := menu.get_node("BrandSubtitle") as Label
	var wordmark_source := FileAccess.get_file_as_string("res://scripts/ui/pps_title_mark.gd")
	_check(logo != null and logo.get_script() == TitleMarkScript
		and "pps_title_mark.gd" in main_menu_source
		and not ("PPS_OFFICIAL_LOGO_PRIMARY.png" in main_menu_source)
		and "WORDMARK := \"P   P   S\"" in wordmark_source
		and brand_subtitle != null and brand_subtitle.text == "THE PRACTICE"
		and brand_subtitle.get_theme_color("font_color") == ThemeFactory.FFXVI_GOLD,
		"duty desk uses a wide-tracked ivory PPS wordmark and gold THE PRACTICE header")
	var left_rail := menu.get_node("MenuGlass") as Control
	var home_reference_scale := float(menu.get("_home_layout_scale"))
	_check(left_rail.visible
		and left_rail.position.is_equal_approx(Vector2(32.0, 147.0) * home_reference_scale)
		and left_rail.size.is_equal_approx(Vector2(483.0, 522.0) * home_reference_scale)
		and menu.find_child("ContextHelper", true, false) == null
		and menu.find_child("ContextTitle", true, false) == null,
		"the six-action glass rail follows the supplied reference and keeps the pharmacy center clear")
	var backdrop := menu.get_node("CinematicBackdrop/Pharmacy") as TextureRect
	var backdrop_scene := FileAccess.get_file_as_string("res://scenes/ui/cinematic_backdrop.tscn")
	_check(FileAccess.file_exists("res://assets/ui/pps_menu_backdrop_cinematic.jpg")
		and "pps_menu_backdrop_cinematic.jpg" in backdrop_scene,
		"cinematic backdrop references the checked-in pharmacy artwork")
	_check(backdrop != null, "main menu contains the cinematic pharmacy image layer")
	var backdrop_grade := menu.get_node("CinematicBackdrop/Grade") as ColorRect
	var menu_glass := menu.get_node("MenuGlass") as Panel
	var glass_style := menu_glass.get_theme_stylebox("panel") as StyleBoxFlat
	_check(backdrop_grade != null and not backdrop_grade.visible
		and backdrop != null and backdrop.texture.resource_path.ends_with("home_dashboard_background.png")
		and menu_glass != null and menu_glass.visible
		and glass_style != null and is_equal_approx(glass_style.bg_color.a, 0.76)
		and glass_style.border_width_left == 2
		and glass_style.border_color == Color("#62E83B"),
		"the clean pharmacy photo sits behind the reference's translucent emerald-framed rail")

	var play_button := menu.get_node("MenuColumn/Play") as Button
	var rest := play_button.get_theme_stylebox("normal") as StyleBoxFlat
	var hover := play_button.get_theme_stylebox("hover") as StyleBoxFlat
	var selected := play_button.get_theme_stylebox("focus") as StyleBoxFlat
	var pill := play_button.get_node("PPSNavigationPill") as Panel
	var frame := play_button.get_node("FFXVISelectionFrame") as Control
	_check(play_button.custom_minimum_size.y >= 44.0
		and rest != null and hover != null and selected != null
		and rest.bg_color.a > 0.7 and hover.bg_color.a > 0.8
		and selected.bg_color.a > 0.8
		and rest.border_width_left == 2 and rest.border_color == Color("#FFE21F")
		and hover.border_width_left == 2 and hover.border_color == Color("#FFE21F")
		and selected.border_width_left == 2 and selected.border_color == Color("#FFE21F")
		and frame != null and bool(frame.get("frame_only"))
		and not bool(frame.get("cursor_visible")) and pill != null
		and is_zero_approx(pill.self_modulate.a),
		"the focused numbered row uses the reference's dark glass, yellow keyline and no extra cursor glyph")
	var nav_specs := [
		["Play", "01", "ENTER PHARMACY", "Continue a saved shift or set up a new one"],
		["Tutorial", "02", "LEARNING MODES", "Choose a case and challenge inline"],
		["Progress", "03", "FORMULARY & CLINICAL DATA", "Medicines • Monographs • Interactions"],
		["Settings", "04", "SYSTEM SETTINGS", "Sound • Display • Camera • Controls"],
		["Credits", "05", "CREDITS", "Contributors & Acknowledgements"],
		["ExitGame", "06", "QUIT", "Leave the practice"],
	]
	var nav_rows_valid := true
	for spec in nav_specs:
		var row_button := menu.get_node("MenuColumn/" + str(spec[0])) as Button
		var number := row_button.get_node("ActionContent/ActionNumber") as Label
		var title := row_button.get_node("ActionContent/ActionCopy/ActionTitle") as Label
		var subtitle := row_button.get_node("ActionContent/ActionCopy/ActionSubtitle") as Label
		var chevron := row_button.find_child("ActionArrow", true, false) as Label
		var normal_style := row_button.get_theme_stylebox("normal") as StyleBoxFlat
		var hover_style := row_button.get_theme_stylebox("hover") as StyleBoxFlat
		var focus_style := row_button.get_theme_stylebox("focus") as StyleBoxFlat
		var row_pill := row_button.get_node("PPSNavigationPill") as Panel
		var row_pill_style := row_pill.get_theme_stylebox("panel") as StyleBoxFlat
		var row_frame := row_button.get_node("FFXVISelectionFrame") as Control
		var labels_shadowed := true
		for label in [number, title, subtitle, chevron]:
			if not label.get_theme_color("font_shadow_color").is_equal_approx(
					MenuStyle.NAV_TEXT_SHADOW):
				labels_shadowed = false
		nav_rows_valid = nav_rows_valid and number.text == str(spec[1]) \
			and title.text == str(spec[2]) and subtitle.text == str(spec[3]) \
			and title.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART \
			and title.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING \
			and row_frame != null and bool(row_frame.get("frame_only")) \
			and chevron.text == ">" \
			and (row_button.tooltip_text == "" if row_button.name == "Credits" else true) \
			and number.get_theme_color("font_color").is_equal_approx(Color("#FFE52C") \
				if row_button.has_focus() else Color("#F8FBF8")) \
			and title.get_theme_color("font_color").is_equal_approx(Color("#FFFFFF")) \
			and subtitle.get_theme_color("font_color").is_equal_approx(Color("#F0F2ED")) \
			and chevron.get_theme_color("font_color").is_equal_approx(Color("#FFE52C")) \
			and normal_style != null and normal_style.bg_color.a > 0.7 \
			and hover_style != null and focus_style != null \
			and hover_style.border_width_bottom >= 2 and focus_style.border_width_bottom >= 2 \
			and row_pill_style != null and row_pill_style.bg_color.is_equal_approx(MenuStyle.NAV_GOLD) \
			and labels_shadowed
	_check(nav_rows_valid,
		"all six numbered rows preserve their reference copy, readable contrast, and gold focus border")
	_check(rest != null and selected != null and rest.bg_color.a > 0.7
		and selected.bg_color.a > 0.8,
		"navigation rows retain the screenshot's dark glass surface in resting and focused states")
	var tutorial := menu.get_node("MenuColumn/Tutorial") as Button
	tutorial.grab_focus()
	await create_timer(0.22).timeout
	var tutorial_number := tutorial.get_node("ActionContent/ActionNumber") as Label
	var tutorial_title := tutorial.get_node("ActionContent/ActionCopy/ActionTitle") as Label
	var tutorial_arrow := tutorial.find_child("ActionArrow", true, false) as Label
	var tutorial_focus := tutorial.get_theme_stylebox("focus") as StyleBoxFlat
	var tutorial_pill := tutorial.get_node("PPSNavigationPill") as Panel
	var tutorial_pill_style := tutorial_pill.get_theme_stylebox("panel") as StyleBoxFlat
	var tutorial_frame := tutorial.get_node("FFXVISelectionFrame") as Control
	var arrow_base_right := float(tutorial_arrow.get_meta("pps_reference_arrow_base_right"))
	_check(root.gui_get_focus_owner() == tutorial
		and tutorial_number.get_theme_color("font_color").is_equal_approx(Color("#FFE52C"))
		and tutorial_title.get_theme_color("font_color").is_equal_approx(Color("#FFFFFF"))
		and tutorial_arrow.get_theme_color("font_color").is_equal_approx(Color("#FFE52C"))
		and is_equal_approx(tutorial_arrow.offset_right, arrow_base_right + 4.0)
		and is_equal_approx(tutorial_pill.modulate.a, 1.0)
		and is_zero_approx(pill.modulate.a)
		and tutorial_pill_style.bg_color.is_equal_approx(MenuStyle.NAV_GOLD)
		and tutorial_frame != null and bool(tutorial_frame.get("frame_only"))
		and tutorial_focus.border_width_bottom >= 2,
		"hover/focus highlights the numbered row and chevron while keeping its hit target and selection frame")
	var expected := ["PLAY", "TUTORIAL", "PROGRESS", "SETTINGS", "CREDITS", "QUIT"]
	var actual: Array[String] = []
	for child in menu.get_node("MenuColumn").get_children():
		if child is Button:
			actual.append((child as Button).text)
	_check(actual == expected, "main menu exposes the exact six navigation options")
	var formulary_button := menu.get_node("FormularyButton") as Button
	_check(formulary_button.text == "FORMULARY"
		and formulary_button.custom_minimum_size.y >= 44.0
		and not formulary_button.get_signal_connection_list("pressed").is_empty(),
		"main menu exposes a focused, keyboard-accessible FORMULARY action")
	var shift_button := menu.get_node("ShiftSceneButton") as Button
	var menu_script := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	_check(shift_button.text == "START SHIFT"
		and shift_button.custom_minimum_size.y >= 44.0
		and not shift_button.get_signal_connection_list("pressed").is_empty()
		and 'const SHIFT_SCENE_PATH := "res://scenes/gameplay/pharmacy_play.tscn"' in menu_script
		and ResourceLoader.exists("res://scenes/gameplay/pharmacy_play.tscn"),
		"the root-level START SHIFT action targets the production 3D pharmacy scene")
	var enter_pharmacy_title := menu.get_node(
		"MenuColumn/Play/ActionContent/ActionCopy/ActionTitle") as Label
	_check(enter_pharmacy_title != null and enter_pharmacy_title.text == "ENTER PHARMACY"
		and "func _on_play_pressed() -> void:\n\t_clear_rotation_launch_configuration()\n\t_pending_launch_sandbox_override = false\n\t_pending_route_to_selected_pharmacy = true\n\t_go(SHIFT_SCENE_PATH)" in menu_script,
		"the duty desk ENTER PHARMACY action launches the saved pharmacy without stale career or rotation setup")
	_check('const TOP_LEVEL_MENU := "res://scenes/ui/splash.tscn"' in menu_script,
		"the duty desk defines the top-level menu as its Escape return destination")
	menu.free()


func test_main_menu_dashboard_and_tab_controls() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	menu.call("_layout_menu")
	await process_frame

	var tabs := menu.get_node("TopBar/Tabs") as HBoxContainer
	_check(tabs.get_child_count() == 4
		and (tabs.get_child(0) as Button).text == "HOME"
		and (tabs.get_child(3) as Button).text == "ANALYTICS",
		"the main-menu dashboard exposes its four named section tabs")
	var ribbon_plate := menu.get_node("TopBar/RibbonPlate") as Panel
	var ribbon_style := ribbon_plate.get_theme_stylebox("panel") as StyleBoxFlat
	var home_tab := tabs.get_child(0) as Button
	var home_normal := home_tab.get_theme_stylebox("normal") as StyleBoxFlat
	var home_hover := home_tab.get_theme_stylebox("hover") as StyleBoxFlat
	var home_underline := home_tab.get_node("FFXVIActiveUnderline") as Control
	_check(ribbon_style != null and is_equal_approx(ribbon_style.bg_color.a, 0.86)
		and ribbon_style.border_width_left == 0 and ribbon_style.border_width_bottom == 2
		and home_normal != null and home_hover != null
		and home_normal.bg_color.a > 0.9 and home_hover.bg_color.a > 0.0
		and home_normal.border_width_bottom >= 2
		and home_underline != null and bool(home_underline.get("underline_only"))
		and bool(home_underline.get("selected")),
		"the dark full-width ribbon and luminous HOME tab match the supplied navigation header")
	_check(menu.get_node("ProfileButton") is Button
		and menu.get_node("ControlsHint/Disclaimer") is Label
		and menu.get_node("ControlsHint/KeyPrompts") is HBoxContainer,
		"the dashboard provides a profile action, disclaimer and key prompts")
	var profile_button := menu.get_node("ProfileButton") as Button
	var profile_title := menu.get_node("ProfileButton/ProfileContent/Identity/ProfileTitle") as Label
	var profile_portrait := menu.get_node("ProfileButton/ProfileContent/Avatar/Portrait") as TextureRect
	var profile_popover := menu.get_node("ProfilePopover") as ProfilePopover
	_check(profile_title != null and profile_title.text.begins_with("DR. ")
		and profile_portrait != null and profile_portrait.texture != null
		and profile_popover != null and profile_popover.custom_minimum_size.x == 340.0,
		"profile card binds the saved identity, Ghanaian pharmacist portrait and 340 px editor")
	var avatar_choices := profile_popover.find_child("AvatarChoices", true, false) as HBoxContainer
	var first_avatar := avatar_choices.get_child(0).get_child(0) as Button \
		if avatar_choices != null and not avatar_choices.get_children().is_empty() else null
	_check(profile_popover.find_child("PharmacistNameEdit", true, false) is LineEdit
		and avatar_choices != null and avatar_choices.get_child_count() == PharmacistCharacterCatalog.characters().size()
		and first_avatar != null and first_avatar.custom_minimum_size == Vector2(64, 64)
		and first_avatar.get_signal_connection_list("pressed").size() > 0
		and profile_popover.find_child("ViewCompetencies", true, false) is Button,
		"profile popover exposes identity editing, clickable 64 px portrait choices and competency navigation")
	profile_button.pressed.emit()
	await process_frame
	_check(profile_popover.visible and profile_popover.modulate.a > 0.0,
		"profile card opens its animated profile popover")
	var name_edit := profile_popover.find_child("PharmacistNameEdit", true, false) as LineEdit
	var save_manager := root.get_node_or_null("SaveManager")
	var saved_profile_before: Dictionary = save_manager.call("get_profile") if save_manager != null else {}
	var saved_name_before := str(saved_profile_before.get("pharmacist_name", "Pharmacist"))
	var saved_character_before := str(saved_profile_before.get("selected_character_id",
		"PPS_CHAR_PHARMACIST"))
	if name_edit != null and save_manager != null:
		name_edit.text = "Dr. Ama Serwaa"
		profile_popover.call("_on_name_text_changed", name_edit.text)
		_check(profile_title.text == "DR. AMA SERWAA",
			"editing the pharmacist name updates the profile card immediately")
		await create_timer(0.55).timeout
		var saved_identity: Dictionary = save_manager.call("get_profile")
		_check(str(saved_identity.get("pharmacist_name", "")) == "Ama Serwaa"
			and str(saved_identity.get("selected_character_id", "")) == saved_character_before,
			"debounced identity editing persists the normalized name and avatar")
		save_manager.call("update_profile_identity", saved_name_before, saved_character_before)
		await process_frame
	profile_popover.call("close_popover")
	await create_timer(0.2).timeout
	profile_button.pressed.emit()
	await create_timer(0.2).timeout
	profile_button.pressed.emit()
	await create_timer(0.2).timeout
	_check(not profile_popover.visible,
		"clicking the profile card again toggles the popover closed")
	profile_button.pressed.emit()
	await create_timer(0.2).timeout
	var escape_event := InputEventAction.new()
	escape_event.action = "ui_cancel"
	escape_event.pressed = true
	menu.call("_unhandled_input", escape_event)
	await create_timer(0.2).timeout
	_check(not profile_popover.visible,
		"Escape dismisses the open profile popover")
	profile_button.pressed.emit()
	await create_timer(0.2).timeout
	var outside_click := InputEventMouseButton.new()
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.pressed = true
	outside_click.position = Vector2(50.0, 650.0)
	menu.call("_input", outside_click)
	await create_timer(0.2).timeout
	_check(not profile_popover.visible,
		"an outside click dismisses the profile popover")
	var footer_disclaimer := menu.get_node("ControlsHint/Disclaimer") as Label
	var credits_link := menu.get_node_or_null("ControlsHint/CreditsLink") as Button
	_check(footer_disclaimer != null and credits_link == null
		and not footer_disclaimer.text.contains("CREDITS"),
		"the overlapping footer Credits link is removed while the disclaimer remains")
	var key_prompts := menu.get_node("ControlsHint/KeyPrompts") as HBoxContainer
	var prompt_copy_parts: Array[String] = []
	var keycaps_have_named_labels := true
	for prompt_value in key_prompts.get_children():
		var prompt_group := prompt_value as Control
		var key_label := prompt_group.get_node_or_null("Keycap/KeyLabel") as Label
		var action_label := prompt_group.get_node_or_null("ActionLabel") as Label
		if key_label != null and action_label != null:
			prompt_copy_parts.append("%s %s" % [key_label.text, action_label.text])
		for keycap_value in prompt_group.get_children():
			if not keycap_value is PanelContainer:
				continue
			var keycap := keycap_value as PanelContainer
			var named_key_label := keycap.get_node_or_null("KeyLabel") as Label
			if named_key_label == null:
				named_key_label = keycap.get_node_or_null("KeyLabelSecondary") as Label
			if named_key_label == null:
				keycaps_have_named_labels = false
	var prompt_copy := " • ".join(prompt_copy_parts)
	_check(prompt_copy == "ENTER SELECT • Q SWITCH TABS • ↑ NAVIGATE • ESC EXIT"
		and keycaps_have_named_labels,
		"footer keycaps keep named labels for responsive layout while exposing the reference actions")
	var switch_keys := key_prompts.get_child(1).get_node_or_null("KeycapSecondary/KeyLabelSecondary") as Label
	var navigate_keys := key_prompts.get_child(2).get_node_or_null("KeycapSecondary/KeyLabelSecondary") as Label
	_check(switch_keys != null and switch_keys.text == "E"
		and navigate_keys != null and navigate_keys.text == "↓",
		"switch-tab and navigation hints render their two separate keycaps")

	menu.size = Vector2(1280.0, 720.0)
	menu.call("_layout_menu")
	await process_frame
	var bento := menu.get_node("BentoRow") as Control
	var lower_bento := bento.get_node("SecondaryBentoRow") as HBoxContainer
	var card_names := ["Card_NewPractice", "Card_Progress", "Card_DailyChallenge"]
	var cards_interactive := true
	for card_name in card_names:
		var card := lower_bento.get_node(card_name) as Button
		if card == null or card.focus_mode == Control.FOCUS_NONE \
				or card.custom_minimum_size.y < 44.0 \
				or card.get_signal_connection_list("pressed").is_empty() \
				or card.get_signal_connection_list("card_clicked").is_empty():
			cards_interactive = false
	_check(cards_interactive,
		"the Learning Record and Today's Goal Bento buttons retain keyboard actions")
	var career_bento_card := bento.get_node("CareerHeroCard") as Button
	var learning_card := lower_bento.get_node("Card_Progress") as Button
	var goal_card := lower_bento.get_node("Card_DailyChallenge") as Button
	var hero_rect := career_bento_card.get_global_rect()
	var lower_row_rect := lower_bento.get_global_rect()
	var learning_rect := learning_card.get_global_rect()
	var goal_rect := goal_card.get_global_rect()
	var footer_rect := (menu.get_node("ControlsHint") as Control).get_global_rect()
	_check(career_bento_card.visible and learning_card.visible and goal_card.visible
		and not hero_rect.intersects(lower_row_rect)
		and not learning_rect.intersects(goal_rect)
		and lower_row_rect.end.y <= footer_rect.position.y,
		"the three dashboard cards occupy distinct bottom lanes with clearance above the footer")
	var learning_description := learning_card.get_node("Body/Subtitle") as Label
	var learning_title := learning_card.get_node("Body/Title") as Label
	var learning_heading := learning_card.get_node("Body/TagRow/Tag") as Label
	var learning_shifts := learning_card.find_child("LearningRecordShiftsValue", true, false) as Label
	var goal_heading := goal_card.get_node("Body/TagRow/Tag") as Label
	var goal_xp := goal_card.find_child("DailyGoalXpLabel", true, false) as Label
	var goal_progress := goal_card.find_child("DailyGoalProgress", true, false) as ProgressBar
	var menu_save_manager := root.get_node_or_null("SaveManager")
	var menu_profile: Dictionary = menu_save_manager.call("get_profile") \
		if menu_save_manager != null else {}
	var home_scale := float(menu.get("_home_layout_scale"))
	var hero_content := career_bento_card.get_node("CareerHeroContent") as VBoxContainer
	var hero_style := career_bento_card.get_theme_stylebox("normal") as StyleBoxFlat
	var hero_status := career_bento_card.find_child("CareerShiftStatusLabel", true, false) as Label
	var hero_dot := career_bento_card.find_child("CareerShiftStatusDot", true, false) as Label
	var hero_mark := career_bento_card.find_child("CareerShiftMark", true, false) as TextureRect
	var hero_calendar := career_bento_card.find_child("CareerShiftCalendarIcon", true, false) as TextureRect
	var hero_day := career_bento_card.find_child("CareerShiftDayLabel", true, false) as Label
	var hero_day_badge := career_bento_card.find_child("CareerShiftDayBadge", true, false) as PanelContainer
	var hero_title := career_bento_card.find_child("CareerHeroTitle", true, false) as Label
	var hero_subtitle := career_bento_card.find_child("CareerHeroSubtitle", true, false) as Label
	var hero_cta := career_bento_card.find_child("LaunchCTA", true, false) as Button
	var hero_cta_plate := career_bento_card.find_child("LaunchCTAPlate", true, false) as PanelContainer
	var hero_cta_label := career_bento_card.find_child("LaunchLabel", true, false) as Label
	var hero_key_label := career_bento_card.find_child("EnterKeyLabel", true, false) as Label
	var hero_chevron := career_bento_card.find_child("LaunchChevron", true, false) as Label
	var hero_art := career_bento_card.find_child("HeroArtworkLayer", true, false) as Control
	var normal_style := hero_cta_plate.get_theme_stylebox("panel") as StyleBoxFlat \
		if hero_cta_plate != null else null
	career_bento_card.call("update_career_progress", 1, 0, false)
	var start_shift_copy_ok := hero_title.text == "Start Shift Rotation" \
		and hero_day.text == "DAY 01 • 0 SHIFTS"
	menu.call("_on_profile_updated", menu_profile)
	_check(career_bento_card.get_script() == CareerHeroCardScript
		and career_bento_card.custom_minimum_size == Vector2(360.0, 166.0)
		and career_bento_card.tooltip_text.is_empty()
		and career_bento_card.clip_contents and hero_content != null
		and hero_content.clip_contents and is_equal_approx(
			float(hero_content.get_theme_constant("separation")), roundi(12.0 * home_scale))
		and hero_style != null and hero_style.bg_color == Color(0.04, 0.09, 0.07, 0.94)
		and hero_style.border_width_left == maxi(2, roundi(2.5 * home_scale))
		and hero_style.border_color == Color("#FFE128")
		and hero_style.corner_radius_top_left == 12
		and hero_art != null and hero_art.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and hero_day_badge != null
		and career_bento_card.get_global_rect().encloses(hero_day_badge.get_global_rect())
		and career_bento_card.get_global_rect().end.y <= lower_bento.get_global_rect().position.y,
		"CareerHeroCard is a clipped 360×166 gold-emerald panel above the lower Bento row")
	_check(start_shift_copy_ok and hero_status != null and hero_status.text == "CAREER SHIFT"
		and hero_status.get_theme_font_size("font_size") == maxi(10, roundi(17.0 * home_scale))
		and hero_status.get_theme_color("font_color") == Color("#21B873")
		and hero_status.get_theme_constant("font_spacing") == 1
		and hero_status.get_theme_font("font") is FontVariation
		and hero_dot != null and hero_dot.text == "●" and not hero_dot.visible
		and hero_mark != null and hero_mark.texture != null
		and hero_calendar != null and hero_calendar.texture != null
		and hero_day != null and hero_day.text == "DAY %02d • %d SHIFTS" % [
			maxi(1, int(menu_profile.get("shift_day", 1))),
			maxi(0, int(menu_profile.get("shifts_completed", 0)))
		]
		and hero_day.get_theme_font_size("font_size") == maxi(9, roundi(17.0 * home_scale))
		and hero_day.get_theme_color("font_color") == Color("#E0BA42")
		and hero_title != null and hero_title.text in ["Continue Practice", "Start Shift Rotation"]
		and hero_title.get_theme_font_size("font_size") == maxi(17, roundi(34.0 * home_scale))
		and hero_title.get_theme_color("font_color") == Color("#F3F6F1")
		and hero_subtitle != null and hero_subtitle.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
		and hero_subtitle.get_theme_font_size("font_size") == maxi(10, roundi(19.0 * home_scale))
		and hero_subtitle.get_theme_color("font_color") == Color("#A9B8AF"),
		"the hero header, live day-shift pill, progress title and wrapping subtitle are bound")
	_check(hero_cta != null and is_equal_approx(
		hero_cta.custom_minimum_size.y, 68.0 * home_scale)
		and is_equal_approx(hero_cta.size.y, 68.0 * home_scale)
		and career_bento_card.get_global_rect().encloses(hero_cta.get_global_rect())
		and hero_cta.tooltip_text.is_empty() and hero_cta_plate != null
		and normal_style != null and normal_style.bg_color == Color(0.025, 0.70, 0.22, 0.99)
		and normal_style.border_width_left == maxi(2, roundi(2.0 * home_scale))
		and normal_style.corner_radius_top_left == maxi(9, roundi(15.0 * home_scale))
		and hero_cta_label != null and hero_cta_label.text == "ENTER PHARMACY FLOOR"
		and hero_cta_label.get_theme_font_size("font_size") == maxi(10, roundi(19.0 * home_scale))
		and hero_cta_label.get_theme_color("font_color") == Color("#F3F6F1")
		and hero_key_label != null and hero_key_label.text == "ENTER"
		and hero_chevron != null and hero_chevron.text == ">"
		and career_bento_card.find_child("LaunchPlayIcon", true, false) is Control,
		"the reference-size CTA keeps its play icon, compact ENTER keycap and chevron")
	var hero_script_text := FileAccess.get_file_as_string("res://scripts/ui/career_hero_card.gd")
	var hero_audio_manager := root.get_node_or_null("AudioManager")
	_check(hero_audio_manager != null and hero_audio_manager.has_method("play_ui")
		and hero_script_text.contains("/root/AudioManager")
		and hero_script_text.contains("audio_manager.call(\"play_ui\", cue)")
		and hero_script_text.contains("_play_ui(\"ui_hover\")")
		and hero_script_text.contains("_play_ui(\"ui_click\")")
		and hero_script_text.contains("Vector2.ONE * (1.028 if active else 1.0), 0.15")
		and hero_script_text.contains("Color(0.13, 0.72, 0.45, 0.08)")
		and hero_script_text.contains("HERO_EMERALD.lerp(HERO_GOLD")
		and hero_script_text.contains("position:x")
		and hero_script_text.contains("set_loops()")
		and hero_script_text.contains("GradientTexture2D.new()"),
		"hover/focus uses the requested tween and audio while lightweight vector artwork stays available")
	var previous_hero_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(false)
	career_bento_card.call("_set_active", false)
	career_bento_card.call("_set_active", true)
	await create_timer(0.17).timeout
	var active_hero_style := career_bento_card.get_theme_stylebox("normal") as StyleBoxFlat
	var active_cta_style := hero_cta_plate.get_theme_stylebox("panel") as StyleBoxFlat
	_check(career_bento_card.scale.is_equal_approx(Vector2(1.028, 1.028))
		and active_hero_style != null and is_equal_approx(active_hero_style.border_color.a, 1.0)
		and active_cta_style != null and normal_style != null
		and active_cta_style.border_color != normal_style.border_color,
		"hover/focus scales the hero to 1.028 and brightens the gold-emerald frame")
	career_bento_card.call("_set_active", false)
	await create_timer(0.17).timeout
	UiSettings.set_reduced_motion(previous_hero_motion)
	var shift_scene_path := "res://scenes/gameplay/pharmacy_play.tscn"
	_hero_launch_ids.clear()
	career_bento_card.connect("card_clicked", _record_hero_launch)
	menu.set("_transitioning", true)
	hero_cta.pressed.emit()
	career_bento_card.pressed.emit()
	menu.set("_transitioning", false)
	career_bento_card.disconnect("card_clicked", _record_hero_launch)
	var hero_menu_script := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	_check(_hero_launch_ids == ["career_shift", "career_shift"]
		and ResourceLoader.exists(shift_scene_path)
		and 'const SHIFT_SCENE_PATH := "res://scenes/gameplay/pharmacy_play.tscn"' in hero_menu_script
		and "_go(SHIFT_SCENE_PATH, false)" in hero_menu_script,
		"CTA and card activation both route through the canonical pharmacy shift scene")
	_check(career_bento_card.tooltip_text.is_empty() and learning_card.tooltip_text.is_empty()
		and goal_card.tooltip_text.is_empty()
		and learning_title.text == "Practice & Shift History"
		and learning_description.text == "%d cases reviewed • Audit past prescriptions" \
			% int(menu_profile.get("total_prescriptions_verified", 0))
		and not learning_description.text.contains("Educational simulation only"),
		"the career, Learning Record and Today's Goal cards suppress native tooltips while telemetry stays live")
	_check(learning_heading.text == "LEARNING RECORD"
		and learning_heading.get_theme_font_size("font_size") == 11
		and learning_heading.get_theme_color("font_color") == ThemeFactory.COL_EMERALD
		and learning_title.get_theme_font_size("font_size") == 18
		and learning_shifts.text == "%d SHIFTS" % int(menu_profile.get("shifts_completed", 0)),
		"Learning Record has its tracked emerald header, crisp title and live metallic shift badge")
	var goal_progress_fill := goal_progress.get_theme_stylebox("fill") as StyleBoxFlat
	_check(goal_heading.get_theme_font_size("font_size") == 11
		and goal_heading.get_theme_color("font_color") == ThemeFactory.COL_EMERALD
		and goal_xp.get_theme_font_size("font_size") == 11
		and goal_xp.get_theme_color("font_color") == ThemeFactory.COL_GOLD
		and is_equal_approx(goal_progress.custom_minimum_size.y, 7.0 * home_scale)
		and goal_progress_fill != null and goal_progress_fill.bg_color == ThemeFactory.COL_GOLD,
		"Today's Goal uses the emerald heading, gold XP pill and scaled progress bar")
	var goals_popover := menu.get_node("DailyGoalsPopover") as DailyGoalsPopover
	_check(goals_popover.custom_minimum_size == Vector2(370.0, 350.0)
		and goals_popover.find_child("StartShiftForGoal", true, false) is Button
		and (goals_popover.find_child("StartShiftForGoal", true, false) as Button).text
			== "START SHIFT FOR GOAL  >"
		and goals_popover.find_child("GoalIcon", true, false) != null
		and str(goals_popover.find_child("GoalIcon", true, false).get("icon_type")) == "rx_check",
		"daily goals popover has the requested width, vector rows and shift CTA")
	var menu_script := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	_check('const SHIFT_SCENE_PATH := "res://scenes/gameplay/pharmacy_play.tscn"' in menu_script
		and "_go(SHIFT_SCENE_PATH)" in menu_script
		and goals_popover.get_signal_connection_list("start_shift_requested").size() == 1,
		"the daily-goal CTA is wired to the production pharmacy shift scene")
	menu.size = Vector2(1280.0, 720.0)
	menu.call("_layout_menu")
	await process_frame
	var goal_card_rest_y := goal_card.position.y
	goal_card.pressed.emit()
	await create_timer(0.19).timeout
	var goal_card_style := goal_card.get_theme_stylebox("normal") as StyleBoxFlat
	_check(goals_popover.is_open()
		and goals_popover.get_global_rect().end.y <= goal_card.get_global_rect().position.y
		and goal_card_style != null and goal_card_style.border_width_left == 2
		and goal_card_style.shadow_size >= 1
		and goal_card.position.y <= goal_card_rest_y - 2.5,
		"Today's Goal opens above its card with a luminous 2 px border and a 3 px lift")
	var goal_escape := InputEventAction.new()
	goal_escape.action = "ui_cancel"
	goal_escape.pressed = true
	menu.call("_unhandled_input", goal_escape)
	await create_timer(0.19).timeout
	_check(not goals_popover.is_open(), "Escape dismisses the daily goals popover")
	goal_card.pressed.emit()
	await create_timer(0.19).timeout
	var goal_outside_click := InputEventMouseButton.new()
	goal_outside_click.button_index = MOUSE_BUTTON_LEFT
	goal_outside_click.pressed = true
	goal_outside_click.position = Vector2(50.0, 650.0)
	menu.call("_input", goal_outside_click)
	await create_timer(0.19).timeout
	_check(not goals_popover.is_open(), "an outside click dismisses the daily goals popover")

	var learning_popover := menu.get_node("LearningRecordPopover") as PanelContainer
	var learning_telemetry := learning_popover.find_child("LearningRecordTelemetry", true, false) as HBoxContainer
	var cases_caption := learning_telemetry.find_child("MetricCaption", true, false) as Label
	var catches_tile := learning_popover.find_child("CatchesMetricTile", true, false) as PanelContainer
	var catches_caption := catches_tile.find_child("MetricCaption", true, false) as Label \
		if catches_tile != null else null
	var grade_tile := learning_popover.find_child("BestGradeMetricTile", true, false) as PanelContainer
	var grade_caption := grade_tile.find_child("MetricCaption", true, false) as Label \
		if grade_tile != null else null
	var full_analytics_button := learning_popover.find_child("OpenFullAnalytics", true, false) as Button
	var stored_shift_history: Array = menu_save_manager.call("get_shift_history") \
		if menu_save_manager != null else []
	_check(learning_popover is PanelContainer
		and learning_popover.custom_minimum_size.x == 380.0
		and learning_popover.find_child("ClipboardHeaderIcon", true, false) != null
		and (learning_popover.find_child("LearningRecordPopoverTitle", true, false) as Label).text
			== "PRACTICE & SHIFT LOG"
		and learning_popover.find_child("RecentRotationsLabel", true, false) is Label,
		"Learning Record opens a 380 px PanelContainer with vector clipboard and rotation header")
	_check(learning_telemetry != null and learning_telemetry.get_child_count() == 3
		and cases_caption != null and cases_caption.text == "CASES"
		and catches_caption != null and catches_caption.text == "CATCHES"
		and grade_caption != null and grade_caption.text == "BEST GRADE"
		and full_analytics_button != null
		and full_analytics_button.text == "OPEN FULL ANALYTICS  >"
		and full_analytics_button.custom_minimum_size.y >= 44.0,
		"performance tiles show CASES, CATCHES, BEST GRADE and the full analytics action")
	if stored_shift_history.is_empty():
		_check(learning_popover.find_child("LearningRecordEmptyState", true, false) is PanelContainer
			and learning_popover.find_child("EmptyStateClipboardEmblem", true, false) != null
			and (learning_popover.find_child("EmptyStateTitle", true, false) as Label).text
				== "No Shifts Logged Yet"
			and (learning_popover.find_child("EmptyStateGuidance", true, false) as Label).autowrap_mode
				== TextServer.AUTOWRAP_WORD_SMART,
			"empty shift history renders the vector clipboard emblem and centered guidance")
	else:
		var shift_rows := learning_popover.find_child("RecentShiftRows", true, false) as VBoxContainer
		_check(shift_rows != null and shift_rows.get_child_count() <= 3
			and shift_rows.get_child(0).find_child("ClinicalGradeBadge", true, false) is PanelContainer
			and shift_rows.get_child(0).find_child("ShiftSubDetail", true, false) is Label
			and shift_rows.get_child(0).find_child("ShiftXPPill", true, false) is PanelContainer,
			"recent shift history renders up to three compact graded rotation rows")

	var learning_fixture := LearningRecordFixture.new()
	learning_fixture.profile = {
		"shift_day": 5,
		"shifts_completed": 4,
		"total_prescriptions_verified": 26,
		"total_clinical_catches": 7,
	}
	var fixture_history: Array[Dictionary] = [
		{"shift_day": 1, "shift_title": "SHIFT COMPLETE • OSU", "accuracy": 88.0,
			"completed": 4, "total": 5, "safety_percent": 75.0, "xp_earned": 100, "case_log": []},
		{"shift_day": 2, "shift_title": "SHIFT COMPLETE • KUMASI", "accuracy": 91.0,
			"completed": 5, "total": 5, "safety_percent": 89.7, "xp_earned": 200, "case_log": []},
		{"shift_day": 3, "shift_title": "SHIFT COMPLETE • TAMALE", "accuracy": 80.0,
			"completed": 3, "total": 5, "safety_percent": 91.2, "xp_earned": 250, "case_log": []},
		{"shift_day": 4, "shift_title": "SHIFT COMPLETE • CAPE COAST", "accuracy": 99.0,
			"completed": 5, "total": 5, "safety_percent": 98.6, "xp_earned": 350, "case_log": []},
	]
	learning_fixture.shift_history = fixture_history
	learning_popover.configure(learning_fixture)
	learning_popover.refresh_record()
	menu.call("_on_profile_updated", learning_fixture.profile)
	_check(hero_day.text == "DAY 05 • 4 SHIFTS"
		and hero_title.text == "Continue Practice",
		"profile updates immediately refresh the hero pill and saved-career action copy")
	var fixture_cases := learning_popover.find_child("CasesMetricTile", true, false) \
		.find_child("MetricValue", true, false) as Label
	var fixture_catches := learning_popover.find_child("CatchesMetricTile", true, false) \
		.find_child("MetricValue", true, false) as Label
	var fixture_grade := learning_popover.find_child("BestGradeMetricTile", true, false) \
		.find_child("MetricValue", true, false) as Label
	var fixture_rows := learning_popover.find_child("RecentShiftRows", true, false) as VBoxContainer
	var newest_fixture_row := fixture_rows.get_child(0) as Control if fixture_rows != null \
		and fixture_rows.get_child_count() == 3 else null
	var newest_fixture_title := newest_fixture_row.find_child("ShiftTitle", true, false) as Label \
		if newest_fixture_row != null else null
	var newest_fixture_detail := newest_fixture_row.find_child("ShiftSubDetail", true, false) as Label \
		if newest_fixture_row != null else null
	var newest_fixture_xp := newest_fixture_row.find_child("ShiftXP", true, false) as Label \
		if newest_fixture_row != null else null
	_check(learning_shifts.text == "4 SHIFTS"
		and learning_description.text == "26 cases reviewed • Audit past prescriptions"
		and fixture_cases != null and fixture_cases.text == "26"
		and fixture_catches != null and fixture_catches.text == "7"
		and fixture_grade != null and fixture_grade.text == "S"
		and fixture_rows != null and fixture_rows.get_child_count() == 3
		and newest_fixture_title != null and newest_fixture_title.text.begins_with("Shift 04")
		and newest_fixture_detail != null and newest_fixture_detail.text == "5/5 Verified • 99% Safety"
		and newest_fixture_xp != null and newest_fixture_xp.text == "+350 XP",
		"Learning Record refreshes verified-case, catch, best-grade and newest-shift telemetry")
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	var history_popover_rect := learning_popover.get_global_rect()
	var history_rows_rect := fixture_rows.get_global_rect()
	var analytics_rect := full_analytics_button.get_global_rect()
	var history_rows_fit := fixture_rows.get_child_count() == 3
	for row_value in fixture_rows.get_children():
		var row_rect := (row_value as Control).get_global_rect()
		if row_rect.size.y < 50.0 or row_rect.position.y < history_rows_rect.position.y \
				or row_rect.end.y > analytics_rect.position.y:
			history_rows_fit = false
	_check(learning_popover.is_open()
		and is_equal_approx(history_popover_rect.size.x, 380.0)
		and is_equal_approx(history_popover_rect.size.y, 360.0)
		and history_rows_rect.position.y >= history_popover_rect.position.y
		and history_rows_fit and history_rows_rect.end.y <= analytics_rect.position.y,
		"recent-history rows fit between the telemetry and Analytics action inside the anchored panel")
	menu.call("_close_learning_record_popover", true)
	learning_popover.configure(menu_save_manager)
	learning_popover.refresh_record()
	menu.call("_on_profile_updated", menu_profile)
	learning_fixture.free()

	goal_card.pressed.emit()
	await create_timer(0.19).timeout
	var learning_card_rest_y := learning_card.position.y
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	var learning_card_style := learning_card.get_theme_stylebox("normal") as StyleBoxFlat
	var pointer_x := float(learning_popover.get("_pointer_x"))
	var pointer_expected := learning_card.get_global_rect().get_center().x \
		- learning_popover.position.x
	_check(learning_popover.is_open() and not goals_popover.is_open()
		and not profile_popover.is_open()
		and absf(learning_popover.get_global_rect().end.y
			- learning_card.get_global_rect().position.y) <= 4.0
		and is_equal_approx(pointer_x, pointer_expected)
		and learning_card_style != null and learning_card_style.border_width_left == 2
		and learning_card_style.shadow_size >= 1
		and learning_card.position.y <= learning_card_rest_y - 2.5,
		"Learning Record anchors above its card with a centered pointer, luminous border and lift")
	learning_card.call("_refresh_motion", true)
	await create_timer(0.17).timeout
	_check(learning_card.scale.is_equal_approx(Vector2(1.02, 1.02)),
		"Learning Record hover motion reaches 1.02 with its 0.14-second Tween")
	var learning_escape := InputEventAction.new()
	learning_escape.action = "ui_cancel"
	learning_escape.pressed = true
	menu.call("_unhandled_input", learning_escape)
	await create_timer(0.19).timeout
	_check(not learning_popover.is_open(), "Escape dismisses the Learning Record popover")
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	var learning_outside_click := InputEventMouseButton.new()
	learning_outside_click.button_index = MOUSE_BUTTON_LEFT
	learning_outside_click.pressed = true
	learning_outside_click.position = Vector2(50.0, 650.0)
	menu.call("_input", learning_outside_click)
	await create_timer(0.19).timeout
	_check(not learning_popover.is_open(), "outside click dismisses the Learning Record popover")
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	full_analytics_button.pressed.emit()
	await create_timer(0.19).timeout
	_check(not learning_popover.is_open() and menu.get("_selected_tab") == 3
		and (tabs.get_child(3) as Button).button_pressed,
		"OPEN FULL ANALYTICS closes the popover and selects the ANALYTICS tab")
	menu.call("_select_tab", 0)
	await create_timer(0.19).timeout
	profile_button.pressed.emit()
	await create_timer(0.19).timeout
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	_check(learning_popover.is_open() and not profile_popover.is_open()
		and not goals_popover.is_open(),
		"opening Learning Record immediately dismisses the ProfilePopover")
	learning_card.pressed.emit()
	await create_timer(0.19).timeout
	_check(not learning_popover.is_open() and not profile_popover.is_open()
		and not goals_popover.is_open(),
		"clicking Learning Record again toggles its popover closed")
	menu.call("_select_tab", 0)

	var has_q := false
	var has_e := false
	var has_left_shoulder := false
	var has_right_shoulder := false
	for event in InputMap.action_get_events("tab_prev"):
		if event is InputEventKey and ((event as InputEventKey).keycode == KEY_Q \
				or (event as InputEventKey).physical_keycode == KEY_Q):
			has_q = true
		elif event is InputEventJoypadButton \
				and (event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER:
			has_left_shoulder = true
	for event in InputMap.action_get_events("tab_next"):
		if event is InputEventKey and ((event as InputEventKey).keycode == KEY_E \
				or (event as InputEventKey).physical_keycode == KEY_E):
			has_e = true
		elif event is InputEventJoypadButton \
				and (event as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_SHOULDER:
			has_right_shoulder = true
	_check(has_q and has_e and has_left_shoulder and has_right_shoulder,
		"Q/E and gamepad shoulders are bound to previous/next tab actions")
	var e_key := InputEventKey.new()
	e_key.keycode = KEY_E
	e_key.physical_keycode = KEY_E
	e_key.pressed = true
	menu.call("_unhandled_input", e_key)
	_check(menu.get("_selected_tab") == 1,
		"the E key moves the active tab forward through the menu input handler")
	var left_shoulder := InputEventJoypadButton.new()
	left_shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER
	left_shoulder.pressed = true
	menu.call("_unhandled_input", left_shoulder)
	_check(menu.get("_selected_tab") == 0,
		"the previous-tab gamepad shoulder cycles back through the menu handler")

	menu.call("_cycle_tab", 1)
	_check(menu.get("_selected_tab") == 1
		and (tabs.get_child(1) as Button).button_pressed
		and root.gui_get_focus_owner() == tabs.get_child(1),
		"cycling tabs updates the active tab and moves keyboard focus")
	menu.call("_cycle_tab", -1)
	_check(menu.get("_selected_tab") == 0
		and not (menu.get_node("SectionNotice") as Control).visible,
		"cycling back to Home clears the contextual tab notice")
	menu.call("_select_tab", 2)
	var inventory_view := menu.get_node("TabInventoryView") as Control
	_check(menu.get("_selected_tab") == 2 and inventory_view.visible
		and not (menu.get_node("SectionNotice") as Control).visible
		and not (menu.get_node("MenuColumn") as Control).visible
		and not (menu.get_node("BentoRow") as Control).visible,
		"the Inventory tab opens its dedicated full-page workspace")
	menu.call("_select_tab", 0)

	menu.size = Vector2(960.0, 540.0)
	menu.call("_layout_menu")
	await process_frame
	var medium_card := menu.get_node("BentoRow") as Control
	var footer := menu.get_node("ControlsHint") as Control
	var career_card := menu.get_node("BentoRow/CareerHeroCard") as Control
	var medium_secondary := menu.get_node("BentoRow/SecondaryBentoRow") as Control
	_check(medium_card.visible and not medium_secondary.visible
		and career_card.custom_minimum_size == Vector2(360.0, 166.0)
		and career_card.get_global_rect().end.y <= footer.get_global_rect().position.y,
		"the medium layout keeps the standalone hero above the footer and hides lower cards")
	var learning_panel := menu.get_node("LearningPanel") as Control
	if bool(learning_panel.call("is_open")):
		learning_panel.call("close_panel")
	menu.size = Vector2(1672.0, 941.0)
	menu.call("_layout_menu")
	await process_frame
	var reference_rail := menu.get_node("MenuGlass") as Control
	var reference_top_bar := menu.get_node("TopBar") as Control
	var reference_profile := menu.get_node("ProfileButton") as Control
	var reference_hero := menu.get_node("BentoRow/CareerHeroCard") as Control
	var reference_lower := menu.get_node("BentoRow/SecondaryBentoRow") as Control
	var reference_hint := menu.get_node("ControlsHint") as Control
	var reference_prompt_plate := menu.get_node("HomeKeyPromptPlate") as Control
	var reference_geometry := reference_rail.position.is_equal_approx(Vector2(32.0, 147.0)) \
		and reference_rail.size.is_equal_approx(Vector2(483.0, 522.0)) \
		and reference_top_bar.size.is_equal_approx(Vector2(1672.0, 112.0)) \
		and reference_profile.position.is_equal_approx(Vector2(1210.0, 17.0)) \
		and reference_profile.size.is_equal_approx(Vector2(338.0, 94.0)) \
		and reference_hero.position.is_equal_approx(Vector2(638.0, 422.0)) \
		and reference_hero.size.is_equal_approx(Vector2(744.0, 245.0)) \
		and reference_lower.position.is_equal_approx(Vector2(556.0, 678.0)) \
		and reference_lower.size.is_equal_approx(Vector2(987.0, 136.0)) \
		and (menu.get_node("HomeTagline") as Control).position.is_equal_approx(Vector2(13.0, 785.0)) \
		and (menu.get_node("HomeTagline") as Control).size.is_equal_approx(Vector2(394.0, 52.0)) \
		and reference_hint.position.is_equal_approx(Vector2(934.0, 829.0)) \
		and reference_prompt_plate.position.is_equal_approx(Vector2(920.0, 824.0))
	_check(reference_geometry,
		"the 1672×941 Home layout follows image-31's header, rail, hero, tiles and footer geometry")
	var learning_icon := menu.find_child("HomeFeatureIcon", true, false) as TextureRect
	var tagline_art := menu.get_node("HomeTaglineSlashArt") as Control
	_check(learning_icon != null and learning_icon.texture != null
		and tagline_art != null and tagline_art.size.is_equal_approx(Vector2(68.0, 52.0)),
		"the reference-only pharmacy marks and lower-card icons are present")
	menu.free()


func _visible_inventory_ids(view: Control) -> Array[String]:
	var result: Array[String] = []
	var values: Array = view.call("_filtered_items") as Array
	for value in values:
		var item: Dictionary = value as Dictionary
		result.append(str(item.get("medicine_id", "")))
	return result


func _inventory_text_layout_safe(node: Node) -> bool:
	if node is Label:
		var label := node as Label
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if label.custom_minimum_size.x <= 0.0 \
					or label.size_flags_horizontal != Control.SIZE_EXPAND_FILL:
				return false
		if (label.name.ends_with("Cell") or label.name.begins_with("Metric")
				or label.name.begins_with("Bay")) \
				and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			return false
	for child in node.get_children():
		if not _inventory_text_layout_safe(child):
			return false
	return true


func test_main_menu_shifts_workspace() -> void:
	var config_path := "user://pps_encounter.cfg"
	var had_config := FileAccess.file_exists(config_path)
	var previous_config := FileAccess.get_file_as_string(config_path) if had_config else ""
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	menu.call("_layout_menu")
	await process_frame
	var save_fixture := ShiftsSaveFixture.new()
	root.add_child(save_fixture)
	var career_fixture := ShiftsCareerFixture.new()
	var shifts := menu.get_node("TabShiftsView") as Control
	shifts.call("configure_data", save_fixture, career_fixture)
	var tabs := menu.get_node("TopBar/Tabs") as HBoxContainer
	var home_navigation := menu.get_node("MenuColumn") as Control
	var bento := menu.get_node("BentoRow") as Control
	var shifts_tab := tabs.get_child(1) as Button
	_check(not shifts.visible and shifts.get_script() == ShiftsViewScript
		and (shifts.call("get_rotation_catalog") as Array).size() == 6,
		"SHIFTS starts hidden and loads six source-linked rotations from the data deck")
	var catalog: Array = shifts.call("get_rotation_catalog")
	var first_rotation: Dictionary = catalog[0] as Dictionary
	_check(str(first_rotation.get("kind", "")) == "career_day"
		and str(first_rotation.get("rotation_id", "")) == "career_day_outpatient"
		and (first_rotation.get("patient_records", []) as Array).size() == 5
		and not str(first_rotation.get("clinical_scenario_id", "")).is_empty(),
		"the active Career Day rotation is first and resolves its real patient and clinical records")
	shifts_tab.pressed.emit()
	_check(menu.get("_selected_tab") == 1 and shifts.visible
		and shifts.modulate.a <= 0.01 and not home_navigation.visible
		and not bento.visible and not (menu.get_node("SectionNotice") as Control).visible,
		"clicking SHIFTS hides HOME navigation and Bento cards as its workspace fades in")
	await create_timer(0.24).timeout
	var scrim := shifts.get_node("ShiftsScrim") as ColorRect
	var ribbon := shifts.get_node("DispatchRibbon") as Control
	var catalog_panel := shifts.get_node("RotationCatalogPanel") as Control
	var briefing_panel := shifts.get_node("TacticalBriefingPanel") as Control
	var rotation_rows := shifts.find_child("RotationRows", true, false) as VBoxContainer
	_check(is_equal_approx(shifts.modulate.a, 1.0)
		and scrim.color.is_equal_approx(Color(0.02, 0.04, 0.03, 0.88))
		and scrim.get_global_rect().size.is_equal_approx(menu.size)
		and ribbon.size.y == 62.0 and rotation_rows.get_child_count() == 6,
		"SHIFTS fades over a full-page dark scrim with its dispatch ribbon and six-row catalog")
	var column_ratio := catalog_panel.size.x / maxf(1.0, catalog_panel.size.x + briefing_panel.size.x)
	var gauge := shifts.find_child("FourAxisFocusGauge", true, false) as Control
	var selected_title := shifts.find_child("BriefingTitle", true, false) as Label
	var review_badge := shifts.find_child("ContentReviewBadge", true, false) as Label
	var catalog_style := catalog_panel.get("theme_override_styles/panel") as StyleBoxFlat
	var briefing_style := briefing_panel.get("theme_override_styles/panel") as StyleBoxFlat
	_check(column_ratio >= 0.59 and column_ratio <= 0.61 and gauge != null
		and catalog_style != null and briefing_style != null
		and catalog_style.corner_radius_top_left == 10 and briefing_style.corner_radius_top_left == 10
		and selected_title.text == str(first_rotation.get("title", ""))
		and review_badge.visible and review_badge.text == "CONTENT UNDER REVIEW",
		"the briefing keeps the 60/40 split, a four-axis gauge and the source review status")
	var career_launch_configuration: Dictionary = shifts.call("build_launch_configuration")
	var career_patient_ids: Array = career_launch_configuration.get(
		"rotation_patient_scenario_ids", []) as Array
	_check(career_launch_configuration.get("rotation_id", "") == "career_day_outpatient"
		and career_launch_configuration.get("scenario_id", "") == "lern_headache_guided_foundation"
		and career_patient_ids.size() == 5
		and not bool(career_launch_configuration.get("sandbox_override", true)),
		"Career Day launch carries its selected learning case and five existing patient records")
	var launch_connections := shifts.get_signal_connection_list("launch_shift_requested")
	var launch_routed := false
	for connection_value in launch_connections:
		var connection: Dictionary = connection_value
		var callback: Callable = connection.get("callable", Callable())
		if callback.get_object() == menu and callback.get_method() == "_on_shifts_launch_requested":
			launch_routed = true
	_check(launch_routed and "_go(SHIFT_SCENE_PATH)" in FileAccess.get_file_as_string(
			"res://scripts/ui/main_menu.gd"),
		"the launch CTA is routed through the menu's existing click-cued production scene transition")

	var clinical_filter := shifts.find_child("Filter_clinical_challenge", true, false) as Button
	clinical_filter.pressed.emit()
	await process_frame
	var rows_after_filter := shifts.find_child("RotationRows", true, false) as VBoxContainer
	_check(rows_after_filter.get_child_count() == 5,
		"the clinical-case filter retains every real learning/clinical rotation")
	shifts.call("select_rotation", "case_chest_pain_emergency")
	await process_frame
	var locked_launch := shifts.find_child("LaunchRotation", true, false) as Button
	var gate_badge := shifts.find_child("RankGateBadgeText", true, false) as Label
	var gate_detail := shifts.find_child("RankGateDetail", true, false) as Label
	_check(gate_badge.text == "LOCKED" and gate_detail.text.contains("Pre-Registration Intern")
		and locked_launch.disabled,
		"an advanced rotation respects CareerProgression gating without sandbox override")
	shifts.call("set_sandbox_override", true)
	var sandbox_badge := shifts.find_child("SandboxBadge", true, false) as PanelContainer
	var sandbox_badge_text := shifts.find_child("SandboxBadgeText", true, false) as Label
	var sandbox_style := sandbox_badge.get("theme_override_styles/panel") as StyleBoxFlat
	gate_badge = shifts.find_child("RankGateBadgeText", true, false) as Label
	_check(sandbox_badge.visible and sandbox_badge_text.text == "SANDBOX · ACTIVE"
		and sandbox_style != null
		and sandbox_style.border_color.is_equal_approx(Color(ThemeFactory.COL_GOLD.r,
			ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.72))
		and sandbox_style.border_width_left == 1 and sandbox_style.corner_radius_top_left == 10
		and not locked_launch.disabled
		and gate_badge.text == "SANDBOX",
		"sandbox bypass unlocks gated cases and displays the framed gold override badge")

	shifts.call("set_duty_modifier", "after_hours")
	var payout_value := shifts.find_child("PayoutValue", true, false) as Label
	var station_source := FileAccess.get_file_as_string(
		"res://scripts/gameplay/prescription_station_controller.gd")
	_check(payout_value.text == "375 CR"
		and ShiftPayoutRulesScript.calculate_payout(250, 1.5) == 375
		and ShiftPayoutRulesScript.calculate_payout(250, 9.0) == 500
		and "ShiftPayoutRules.calculate_payout(base_credits, _shift_multiplier)" in station_source,
		"the duty modifier dynamically projects and applies capped credits at shift completion")
	shifts.call("select_rotation", "case_codeine_review")
	var grade_seal := shifts.find_child("RotationGradeSeal", true, false)
	var grade_caption := shifts.find_child("GradeCaption", true, false) as Label
	_check(str(grade_seal.get("grade")) == "A" and grade_caption.text == "BEST RECORDED",
		"the briefing derives its best-grade medallion from saved rotation history")
	shifts.call("set_pre_duty_option", "review_allergies", false)
	var launch_configuration: Dictionary = shifts.call("build_launch_configuration")
	_check(launch_configuration.get("scenario_id", "") == "lern_cough_codeine_guided_intermediate"
		and launch_configuration.get("rotation_id", "") == "case_codeine_review"
		and launch_configuration.get("shift_modifier", "") == "after_hours"
		and is_equal_approx(float(launch_configuration.get("projected_multiplier", 0.0)), 1.5)
		and bool(launch_configuration.get("sandbox_override", false))
		and not bool((launch_configuration.get("pre_duty_options", {}) as Dictionary).get(
			"review_allergies", true)),
		"launch configuration persists the selected scenario, modifier, sandbox and pre-duty options")
	var menu_script := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	var stale_career_config := ConfigFile.new()
	stale_career_config.load(config_path)
	stale_career_config.set_value("encounter", "career_shift", true)
	stale_career_config.set_value("encounter", "blind_shift", true)
	stale_career_config.set_value("encounter", "patient_queue_count", 5)
	stale_career_config.save(config_path)
	var persisted := bool(menu.call("_persist_shifts_configuration", launch_configuration))
	var encounter_config := ConfigFile.new()
	var loaded_config := encounter_config.load(config_path) == OK
	var saved_pre_duty: Variant = encounter_config.get_value("encounter", "pre_duty_options", {})
	var saved_patient_ids: Variant = encounter_config.get_value(
		"encounter", "rotation_patient_scenario_ids", PackedStringArray())
	_check(persisted and loaded_config
		and encounter_config.get_value("encounter", "scenario_id", "") == "lern_cough_codeine_guided_intermediate"
		and encounter_config.get_value("encounter", "rotation_id", "") == "case_codeine_review"
		and encounter_config.get_value("encounter", "shift_modifier", "") == "after_hours"
		and is_equal_approx(float(encounter_config.get_value("encounter", "projected_multiplier", 0.0)), 1.5)
		and bool(encounter_config.get_value("encounter", "sandbox_override", false))
		and saved_pre_duty is Dictionary and not bool((saved_pre_duty as Dictionary).get("review_allergies", true))
		and saved_patient_ids is PackedStringArray
		and not bool(encounter_config.get_value("encounter", "career_shift", false))
		and not bool(encounter_config.get_value("encounter", "blind_shift", false))
		and int(encounter_config.get_value("encounter", "patient_queue_count", 0)) == 0
		and "ui_click" in menu_script,
		"rotation launch overwrites stale career-shift flags while round-tripping its selected case")
	var loaded_encounter := EncounterContextScript.load_selected()
	_check(loaded_encounter.is_valid()
		and loaded_encounter.scenario_id == "lern_cough_codeine_guided_intermediate"
		and loaded_encounter.dialogue_scenario_id == "scn_cough_adult"
		and "ShiftPayoutRules.calculate_payout" in station_source
		and '"pre_duty_options": _pre_duty_options.duplicate(true)' in station_source,
		"the gameplay encounter context consumes the chosen learning case and station summary retains setup metadata")

	for node_value in shifts.find_children("*", "Label", true, false):
		var label := node_value as Label
		if label.name in ["BriefingTitle", "SandboxBadgeText", "RankGateBadgeText", "GradeCaption",
				"RotationTitle", "GateText", "PayoutHeading", "PayoutValue", "PayoutDetail"]:
			_check(label.autowrap_mode == TextServer.AUTOWRAP_OFF
				or label.custom_minimum_size.x > 0.0,
				"SHIFTS badge/header typography stays horizontal: " + label.name)

	menu.call("_select_tab", 0)
	var next_tab := InputEventAction.new()
	next_tab.action = "tab_next"
	next_tab.pressed = true
	menu.call("_unhandled_input", next_tab)
	await create_timer(0.24).timeout
	_check(menu.get("_selected_tab") == 1 and shifts.visible
		and not home_navigation.visible and not bento.visible,
		"Q/E tab cycling also opens the full-page SHIFTS workspace")
	menu.size = Vector2(854.0, 480.0)
	menu.call("_layout_menu")
	await process_frame
	var compact_footer := menu.get_node("ControlsHint") as Control
	_check(catalog_panel.get_global_rect().end.y <= compact_footer.get_global_rect().position.y - 11.0
		and briefing_panel.get_global_rect().end.y <= compact_footer.get_global_rect().position.y - 11.0
		and catalog_panel.size.x > 0.0 and briefing_panel.size.x > 0.0,
		"compact 854×480 SHIFTS columns stay inside the footer-safe layout bounds")
	menu.free()
	save_fixture.free()
	await process_frame
	if had_config:
		var restore := FileAccess.open(config_path, FileAccess.WRITE)
		if restore != null:
			restore.store_string(previous_config)
			restore.close()
	else:
		var user_dir := DirAccess.open("user://")
		if user_dir != null and FileAccess.file_exists(config_path):
			user_dir.remove("pps_encounter.cfg")
	await process_frame


func test_main_menu_inventory_workspace() -> void:
	var previous_motion := UiSettings.reduced_motion()
	UiSettings.set_reduced_motion(false)
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.size = Vector2(1280.0, 720.0)
	root.add_child(menu)
	await process_frame
	menu.call("_layout_menu")
	await process_frame

	var inventory := menu.get_node("TabInventoryView") as Control
	var navigation := menu.get_node("MenuColumn") as Control
	var bento := menu.get_node("BentoRow") as Control
	var lower_bento := menu.get_node("BentoRow/SecondaryBentoRow") as Control
	var tabs := menu.get_node("TopBar/Tabs") as HBoxContainer
	var career := InventoryCareerFixture.new()
	inventory.call("configure_career_progression", career)
	_check(inventory.get_script() == InventoryCommandCenterScript
		and not inventory.visible and navigation.visible and bento.visible and lower_bento.visible,
		"HOME starts with the framed navigation and full Bento dashboard beside the hidden Inventory view")

	var inventory_tab := tabs.get_child(2) as Button
	inventory_tab.pressed.emit()
	_check(menu.get("_selected_tab") == 2 and inventory.visible
		and inventory.modulate.a <= 0.01 and not navigation.visible
		and not bento.visible and not lower_bento.visible,
		"clicking INVENTORY hides HOME surfaces and begins the 0.18-second workspace fade")
	await create_timer(0.22).timeout
	var scrim := inventory.get_node("InventoryScrim") as ColorRect
	var telemetry := inventory.find_child("TelemetryGrid", true, false) as GridContainer
	var lower := inventory.find_child("LowerZone", true, false) as Control
	var catalog := inventory.find_child("CatalogPanel", true, false) as Control
	var inspector := inventory.find_child("InspectorPanel", true, false) as Control
	var scrim_matches := scrim.color.is_equal_approx(Color(0.02, 0.04, 0.03, 0.88)) \
		and scrim.size.is_equal_approx(menu.size)
	var equal_kpis := telemetry.get_child_count() == 4
	var kpi_width := (telemetry.get_child(0) as Control).size.x if equal_kpis else 0.0
	for card_value in telemetry.get_children():
		if absf((card_value as Control).size.x - kpi_width) > 1.0:
			equal_kpis = false
	var split_ratio := catalog.size.x / maxf(1.0, lower.size.x)
	_check(scrim_matches and is_equal_approx(inventory.modulate.a, 1.0)
		and equal_kpis and inspector.size.x > 0.0
		and split_ratio >= 0.60 and split_ratio <= 0.64,
		"Inventory settles over the obsidian-emerald scrim with four equal telemetry cards and a 62/38 catalog-inspector split")
	var catalog_header := inventory.find_child("CatalogHeaderRow", true, false) as HBoxContainer
	var first_catalog_row := inventory.find_child(
		"MedicineRow_paracetamol_500_tablet", true, false) as Button
	var state_column_aligned := false
	if catalog_header != null and catalog_header.get_child_count() == 5 \
			and first_catalog_row != null:
		var header_state := catalog_header.get_child(4) as Control
		var row_state := first_catalog_row.get_node_or_null(
			"CatalogRowContent/StateCell") as Control
		if row_state != null:
			state_column_aligned = absf(
				header_state.get_global_rect().end.x - row_state.get_global_rect().end.x) <= 5.0
	_check(state_column_aligned,
		"Inventory STATE header and row cells stay aligned at the right edge beside the scrollbar gutter")
	var reference_card := inventory.find_child("MetricCard_REFERENCES", true, false) as Control
	var reference_heading := reference_card.find_child("MetricHeading", true, false) as Label
	var reference_detail := reference_card.find_child("MetricDetail", true, false) as Label
	_check(reference_heading.text == "STG / NHIS SOURCE MENTIONS"
		and reference_detail.text.ends_with("SOURCE MENTIONS ONLY")
		and not reference_heading.text.contains("COVERAGE"),
		"STG/NHIS telemetry labels source mentions only and does not imply verified clinical coverage")
	var catalog_card := inventory.find_child("MetricCard_FORMULATIONS", true, false) as Control
	var catalog_heading := catalog_card.find_child("MetricHeading", true, false) as Label \
		if catalog_card != null else null
	_check(catalog_heading != null and catalog_heading.text == "CATALOG / SHELF"
		and not catalog_heading.text.contains("VERIFIED"),
		"Inventory KPI describes catalog and shelf counts without claiming verification")

	var bay_a := inventory.find_child("Bay_ANTIBIOTICS", true, false) as Button
	var bay_b := inventory.find_child("Bay_CARDIOVASCULAR", true, false) as Button
	var bay_c := inventory.find_child("Bay_ANALGESICS_GI", true, false) as Button
	var cold_chain := inventory.find_child("Bay_COLD_CHAIN", true, false) as Button
	var controlled_vault := inventory.find_child("Bay_CONTROLLED_VAULT", true, false) as Button
	bay_a.pressed.emit()
	var ids := _visible_inventory_ids(inventory)
	_check(str(inventory.get("_active_bay")) == "ANTIBIOTICS"
		and ids.has("amoxicillin") and ids.has("azithromycin")
		and not ids.has("lisinopril"),
		"Bay A filters the catalog to the existing antibiotic formulary entries")
	bay_b.pressed.emit()
	ids = _visible_inventory_ids(inventory)
	_check(str(inventory.get("_active_bay")) == "CARDIOVASCULAR"
		and ids.has("lisinopril") and ids.has("warfarin")
		and not ids.has("amoxicillin"),
		"Bay B filters the catalog to cardiovascular references")
	bay_c.pressed.emit()
	ids = _visible_inventory_ids(inventory)
	_check(str(inventory.get("_active_bay")) == "ANALGESICS_GI"
		and ids.has("paracetamol_500_tablet")
		and ids.has("oral_rehydration_salts_sachet")
		and ids.has("ibuprofen"),
		"Bay C filters analgesic and gastrointestinal stock/formulary records")
	cold_chain.pressed.emit()
	_check(str(inventory.get("_active_bay")) == "COLD_CHAIN"
		and _visible_inventory_ids(inventory).is_empty(),
		"the cold-chain bay filters cleanly to an empty-state when no cold-chain stock is seeded")
	controlled_vault.pressed.emit()
	_check(str(inventory.get("_active_bay")) == "CONTROLLED_VAULT"
		and _visible_inventory_ids(inventory).is_empty(),
		"the controlled vault does not invent medicines when the schedule data is empty")

	bay_c.pressed.emit()
	inventory.call("_on_search_text_changed", "ibuprofen")
	ids = _visible_inventory_ids(inventory)
	_check(ids.size() == 1 and ids[0] == "ibuprofen",
		"catalog search narrows the selected bay by medicine identity")
	inventory.call("_on_search_text_changed", "")
	var paracetamol_row := inventory.find_child("MedicineRow_paracetamol_500_tablet", true, false) as Button
	paracetamol_row.pressed.emit()
	var selected_bay := inventory.find_child("Bay_ANALGESICS_GI", true, false) as Button
	var selected_bay_style := selected_bay.get_theme_stylebox("normal") as StyleBoxFlat
	var selected_bay_edge_is_gold := selected_bay_style != null \
		and is_equal_approx(selected_bay_style.border_color.r, ThemeFactory.COL_GOLD.r) \
		and is_equal_approx(selected_bay_style.border_color.g, ThemeFactory.COL_GOLD.g) \
		and is_equal_approx(selected_bay_style.border_color.b, ThemeFactory.COL_GOLD.b) \
		and selected_bay_style.border_color.a >= 0.7
	_check(inventory.get("_selected_medicine_id") == "paracetamol_500_tablet"
		and inventory.get("_active_bay") == "ANALGESICS_GI"
		and (inventory.find_child("SelectedMedicineName", true, false) as Label).text == "Paracetamol"
		and selected_bay_edge_is_gold,
		"selecting a row selects its bay and updates the identity inspector")
	var safety_callout := inventory.find_child("SafetyCalloutText", true, false) as Label
	_check(safety_callout != null
		and safety_callout.text.begins_with("SOURCE CHECKED • DRAFT")
		and not safety_callout.text.contains("2026-12-06"),
		"Inventory inspector shows source-checked data as draft and hides its pending check date")
	inventory.call("_on_filter_pressed", "LOW")
	ids = _visible_inventory_ids(inventory)
	_check(str(inventory.get("_active_filter")) == "LOW"
		and ids.has("oral_rehydration_salts_sachet")
		and not ids.has("paracetamol_500_tablet"),
		"LOW filters use the live ledger-derived reorder flags")
	inventory.call("_on_filter_pressed", "ALL")
	paracetamol_row = inventory.find_child("MedicineRow_paracetamol_500_tablet", true, false) as Button
	paracetamol_row.pressed.emit()

	var monograph_button := inventory.find_child("OpenMonographButton", true, false) as Button
	monograph_button.pressed.emit()
	await process_frame
	var overlay := menu.get_node_or_null("FormularyOverlay")
	var formulary_matches := FormularyDatabaseScript.search_drugs("Paracetamol")
	var overlay_drug_is_match := false
	if overlay != null:
		for value in formulary_matches:
			if str((value as Dictionary).get("id", "")) == str(overlay.get("_selected_drug_id")):
				overlay_drug_is_match = true
	_check(overlay != null and bool(overlay.call("is_open"))
		and str(overlay.get("_search_query")) == "Paracetamol"
		and overlay_drug_is_match,
		"the inspector routes the selected medicine into the existing Formulary search and opens its matching monograph")
	if overlay != null:
		overlay.call("close_formulary")
	await process_frame

	var inventory_service := inventory.get_node("InventoryService")
	var ors_row := inventory.find_child("MedicineRow_oral_rehydration_salts_sachet", true, false) as Button
	ors_row.pressed.emit()
	var readiness_card := inventory.find_child("MetricCard_READINESS", true, false) as Control
	var readiness_value := readiness_card.find_child("MetricValue", true, false) as Label
	var readiness_before := readiness_value.text
	var stock_bar := inventory.find_child("StockReadinessBar", true, false) as ProgressBar
	var stock_bar_before := stock_bar.value
	var ors_before := int(inventory_service.call("total_for", "oral_rehydration_salts_sachet"))
	var replenishment := inventory.find_child("PrimaryInventoryAction", true, false) as Button
	_check(replenishment.text == "REPLENISH +15" and not replenishment.disabled,
		"a low but in-date selected lot exposes the +15 replenishment action")
	replenishment.pressed.emit()
	_check(int(inventory_service.call("total_for", "oral_rehydration_salts_sachet")) == ors_before + 15
		and readiness_value.text != readiness_before,
		"receiving 15 units updates the ledger and live shelf-readiness KPI")
	await create_timer(0.30).timeout
	var replenishment_toast := inventory.find_child("InventoryToast", true, false) as Control
	_check(stock_bar.value > stock_bar_before and replenishment_toast.visible
		and (replenishment_toast.find_child("ToastMessage", true, false) as Label).text.contains("+15 UNITS"),
		"replenishment animates the stock bar and confirms the receipt with a toast")

	inventory.call("_on_bay_pressed", "ALL")
	inventory.call("_on_search_text_changed", "demonstration syrup")
	var syrup_row := inventory.find_child("MedicineRow_demo_placeholder_syrup", true, false) as Button
	_check(syrup_row != null and not syrup_row.disabled
		and str(inventory.get("_selected_medicine_id")) == "demo_placeholder_syrup",
		"search reaches the seeded expired demonstration lot without exposing clinical prose")
	var expiry_kpi := inventory.find_child("MetricCard_ALERTS", true, false).find_child(
		"MetricValue", true, false) as Label
	var old_batch_id := "BAT_demo_placeholder_syrup_001"
	var old_batch_number := str(((inventory_service.get("batches") as Dictionary)
		.get(old_batch_id, {}) as Dictionary).get("batch_number", ""))
	var alerted_action := inventory.find_child("PrimaryInventoryAction", true, false) as Button
	_check(alerted_action.text == "QUARANTINE + REPLACE"
		and expiry_kpi.text == "01",
		"the expired seed lot is surfaced as an actionable batch alert")
	alerted_action.pressed.emit()
	var replacement_batch: Dictionary = {}
	for batch_value in (inventory_service.get("batches") as Dictionary).values():
		var batch: Dictionary = batch_value as Dictionary
		if str(batch.get("batch_number", "")) == "LOT-26N":
			replacement_batch = batch
	var replacement_id := str(replacement_batch.get("batch_id", ""))
	var quarantine_movement := false
	for movement_value in inventory_service.get("movements") as Array:
		var movement: Dictionary = movement_value as Dictionary
		if str(movement.get("batch_id", "")) == old_batch_id \
				and str(movement.get("reason", "")) == "quarantined":
			quarantine_movement = true
	var quarantine_toast := inventory.find_child("InventoryToast", true, false) as Control
	var quarantine_message := (quarantine_toast.find_child("ToastMessage", true, false) as Label).text
	_check(int(inventory_service.call("quantity_of", old_batch_id)) == 0
		and quarantine_movement and replacement_id != ""
		and str(replacement_batch.get("expiry", "")) == "2029-06"
		and int(inventory_service.call("quantity_of", replacement_id)) == 15,
		"quarantine is audited and registers the requested LOT-26N replacement through InventoryService")
	_check(career.total_xp == 25 and career.award_ids.size() == 1
		and old_batch_number in quarantine_message
		and quarantine_message.contains("LOT-26N") and quarantine_message.contains("+25 XP")
		and expiry_kpi.text == "00",
		"successful lot replacement awards exactly 25 career XP, clears the expiry KPI and confirms the toast")

	var home_tab := tabs.get_child(0) as Button
	home_tab.pressed.emit()
	await create_timer(0.22).timeout
	var play_style := (menu.get_node("MenuColumn/Play") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	_check(menu.get("_selected_tab") == 0 and not inventory.visible
		and navigation.visible and bento.visible and lower_bento.visible
		and play_style != null and play_style.bg_color.a > 0.7,
		"returning HOME restores the framed navigation rail and Bento cards")
	var e_key := InputEventKey.new()
	e_key.keycode = KEY_E
	e_key.physical_keycode = KEY_E
	e_key.pressed = true
	menu.call("_unhandled_input", e_key)
	menu.call("_unhandled_input", e_key)
	_check(menu.get("_selected_tab") == 2 and inventory.visible and not navigation.visible,
		"Q/E tab navigation reaches the Inventory workspace from HOME")
	await create_timer(0.22).timeout
	var q_key := InputEventKey.new()
	q_key.keycode = KEY_Q
	q_key.physical_keycode = KEY_Q
	q_key.pressed = true
	menu.call("_unhandled_input", q_key)
	menu.call("_unhandled_input", q_key)
	await create_timer(0.22).timeout
	_check(menu.get("_selected_tab") == 0 and not inventory.visible and navigation.visible
		and play_style != null and play_style.bg_color.a > 0.7,
		"Q/E navigation back to HOME restores the framed rail without leaving the workspace scrim")

	menu.size = Vector2(854.0, 480.0)
	menu.call("_layout_menu")
	var responsive_tab := tabs.get_child(2) as Button
	responsive_tab.pressed.emit()
	await create_timer(0.22).timeout
	var workspace_scroll := inventory.find_child("WorkspaceScroll", true, false) as ScrollContainer
	var lower_zone := inventory.find_child("LowerZone", true, false) as Control
	var expected_inventory_width: float = menu.size.x - 2.0 * clampf(
		minf(menu.size.x * 0.035, menu.size.y * 0.055), 18.0, 46.0)
	_check(workspace_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO
		and lower_zone.custom_minimum_size.y >= 632.0
		and absf(lower_zone.size.x - expected_inventory_width) <= 1.0
		and _inventory_text_layout_safe(inventory),
		"854×480 collapses the split into a scrollable stack and keeps pills/table text horizontal")
	var compact_widths: Array = inventory.get("_column_widths") as Array
	var compact_column_total := 0.0
	for width_value in compact_widths:
		compact_column_total += float(width_value)
	_check(compact_widths.size() == 5 and absf(
		compact_column_total + 16.0 - (catalog.size.x - 78.0)) <= 2.0,
		"responsive Inventory reserves its margins, row inset, and scrollbar gutter before sizing columns")
	inventory.call("_on_search_text_changed", "")
	inventory.call("_on_filter_pressed", "ALL")
	bay_a = inventory.find_child("Bay_ANTIBIOTICS", true, false) as Button
	bay_a.pressed.emit()
	_check(str(inventory.get("_active_bay")) == "ANTIBIOTICS"
		and _visible_inventory_ids(inventory).has("amoxicillin"),
		"responsive Inventory keeps the interactive bay filters available")
	var q_compact := InputEventKey.new()
	q_compact.keycode = KEY_Q
	q_compact.physical_keycode = KEY_Q
	q_compact.pressed = true
	menu.call("_unhandled_input", q_compact)
	await create_timer(0.22).timeout
	menu.free()
	await process_frame
	UiSettings.set_reduced_motion(previous_motion)


func test_main_menu_analytics_workspace() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	menu.call("_layout_menu")
	await process_frame

	var analytics := menu.get_node("TabAnalyticsView") as Control
	var navigation := menu.get_node("MenuColumn") as Control
	var bento := menu.get_node("BentoRow") as Control
	var lower_bento := menu.get_node("BentoRow/SecondaryBentoRow") as Control
	var tabs := menu.get_node("TopBar/Tabs") as HBoxContainer
	_check(menu.get("_selected_tab") == 0 and not analytics.visible
		and navigation.visible and bento.visible and lower_bento.visible,
		"HOME starts with the left navigation and Bento dashboard visible")

	var analytics_tab := tabs.get_child(3) as Button
	analytics_tab.pressed.emit()
	_check(menu.get("_selected_tab") == 3 and analytics.visible
		and analytics.modulate.a <= 0.01,
		"clicking ANALYTICS hides HOME content and starts the workspace fade-in")
	await create_timer(0.22).timeout
	var scrim := analytics.get_node("AnalyticsScrim") as ColorRect
	var rank_ribbon := analytics.get_node("RankRibbon") as Control
	var kpi_row := analytics.get_node("KpiRow") as HBoxContainer
	var lower_zone := analytics.get_node("LowerZone") as HBoxContainer
	_check(not navigation.visible and not bento.visible and not lower_bento.visible
		and is_equal_approx(analytics.modulate.a, 1.0)
		and scrim.color.is_equal_approx(Color(0.02, 0.04, 0.03, 0.88))
		and scrim.get_global_rect().size.is_equal_approx(menu.size),
		"ANALYTICS fades in over the exact full-page 0.88 scrim and hides both Bento rows")
	var kpi_width := (kpi_row.get_child(0) as Control).size.x
	var kpis_equal_width := true
	for card_value in kpi_row.get_children():
		if absf((card_value as Control).size.x - kpi_width) > 1.0:
			kpis_equal_width = false
	_check(is_equal_approx(rank_ribbon.size.y, 54.0) and kpi_row.get_child_count() == 4
		and kpis_equal_width and lower_zone.size.y > 0.0,
		"Analytics lays out the 54 px rank ribbon, four equal KPI cards and lower workspace")
	var rank_sheen := rank_ribbon.get_node_or_null("PPSLuminousSheen")
	var xp_card := kpi_row.find_child("KpiCard_Xp", true, false) as Control
	var xp_sheen := xp_card.get_node_or_null("PPSLuminousSheen") if xp_card != null else null
	_check(rank_sheen != null and xp_sheen != null,
		"Analytics rank and KPI surfaces use the shared draw-only luminous sheen")
	var lower_width := lower_zone.size.x
	var left_width := (analytics.get_node("LowerZone/LeftColumnScroll") as Control).size.x
	var audit_width := (analytics.get_node("LowerZone/ShiftAuditLog") as Control).size.x
	var trend_panel := analytics.get_node(
		"LowerZone/LeftColumnScroll/AnalyticsLeftColumn/TrendPanel") as Control
	var left_ratio := left_width / maxf(1.0, lower_width)
	_check(left_ratio >= 0.58 and left_ratio <= 0.66
		and audit_width > 0.0 and trend_panel.custom_minimum_size.y == 126.0,
		"lower Analytics columns keep the 62/38 split and the 126 px trend panel")
	var launch_connections := analytics.get_signal_connection_list("launch_shift_requested")
	var launch_is_routed := false
	for connection_value in launch_connections:
		var connection: Dictionary = connection_value
		var callback: Callable = connection.get("callable", Callable())
		if callback.get_object() == menu and callback.get_method() == "_on_shift_scene_pressed":
			launch_is_routed = true
	_check(launch_is_routed
		and "func _on_shift_scene_pressed() -> void:\n\t_clear_rotation_launch_configuration()\n\t_pending_launch_sandbox_override = false\n\t_pending_route_to_selected_pharmacy = true\n\t_go(SHIFT_SCENE_PATH)" in FileAccess.get_file_as_string(
			"res://scripts/ui/main_menu.gd"),
		"the first-shift Analytics CTA routes through the existing production pharmacy launch")

	var next_tab := InputEventAction.new()
	next_tab.action = "tab_next"
	next_tab.pressed = true
	menu.call("_unhandled_input", next_tab)
	await create_timer(0.22).timeout
	var home_style := (menu.get_node("MenuColumn/Play") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	_check(menu.get("_selected_tab") == 0 and not analytics.visible
		and navigation.visible and bento.visible and lower_bento.visible
		and home_style != null and home_style.bg_color.a > 0.7,
		"Q/E tab cycling back to HOME restores its framed navigation and Bento cards")

	menu.size = Vector2(854.0, 480.0)
	menu.call("_layout_menu")
	menu.call("_select_tab", 3)
	await create_timer(0.22).timeout
	var compact_rank := analytics.get_node("RankRibbon") as Control
	var compact_kpis := analytics.get_node("KpiRow") as Control
	var compact_lower := analytics.get_node("LowerZone") as Control
	var compact_audit := analytics.get_node("LowerZone/ShiftAuditLog") as Control
	_check(compact_rank.get_global_rect().end.y <= 420.1
		and compact_kpis.get_global_rect().end.y <= 420.1
		and compact_lower.get_global_rect().end.y <= 420.1
		and compact_audit.get_global_rect().end.y <= 420.1,
		"compact 854×480 Analytics remains inside the footer-safe workspace bounds")
	menu.free()
	await process_frame

	var data_view := AnalyticsViewScript.new() as Control
	data_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	data_view.size = Vector2(1280.0, 720.0)
	root.add_child(data_view)
	var save_fixture := AnalyticsSaveFixture.new()
	root.add_child(save_fixture)
	var career_fixture := AnalyticsCareerFixture.new()
	save_fixture.replace_data({
		"shifts_completed": 0,
		"total_prescriptions_verified": 0,
		"total_clinical_catches": 0,
	}, [])
	data_view.call("configure_data", save_fixture, career_fixture)
	data_view.call("configure_layout", Vector2(1280.0, 720.0), 86.0, 660.0, 40.0)
	_analytics_launch_count = 0
	data_view.connect("launch_shift_requested", Callable(self, "_record_analytics_launch"))
	var empty_state := data_view.find_child("HistoryEmptyState", true, false) as Control
	var launch_button := data_view.find_child("LaunchFirstShift", true, false) as Button
	_check(empty_state.visible and launch_button.visible
		and launch_button.text == "LAUNCH FIRST SHIFT  >"
		and launch_button.custom_minimum_size.y >= 44.0,
		"an empty audit log shows its clipboard state and accessible first-shift CTA")
	launch_button.pressed.emit()
	_check(_analytics_launch_count == 1,
		"the empty-audit CTA emits a single gameplay launch request")

	var fixture_profile := {
		"shifts_completed": 2,
		"total_prescriptions_verified": 18,
		"total_clinical_catches": 3,
	}
	var fixture_history: Array[Dictionary] = [
		{
			"shift_day": 1,
			"shift_title": "Opening Rotation",
			"accuracy": 96.0,
			"safety_percent": 94.0,
			"catches": 2,
			"xp_earned": 150,
			"case_log": [],
		},
		{
			"shift_day": 2,
			"shift_title": "Dispensing Rotation",
			"accuracy": 83.0,
			"safety_percent": 88.0,
			"catches": 1,
			"xp_earned": 225,
			"case_log": [{"status": "ERROR"}],
		},
	]
	var fixture_career := {
		"clinical_xp": 1250,
		"rank_id": "clinical_clerkship_student",
		"safety_rating": 92.4,
		"safety_attempts": 10,
		"accuracy_attempts": 5,
		"accuracy_total": 450.0,
		"critical_errors": 1,
		"red_flag_cases": 4,
		"red_flags_caught": 3,
		"competencies": {
			"prescription_audit": 3,
			"interactions": 2,
			"formulary_alignment": 1,
			"communication": 4,
		},
	}
	save_fixture.replace_data(fixture_profile, fixture_history)
	career_fixture.replace_state(fixture_career)
	await process_frame
	var second_rank_tier := data_view.get_node(
		"RankRibbon/RankRibbonContent/CareerRankTiers/RankTier02") as Control
	var rank_title := second_rank_tier.find_child("RankTitle", true, false) as Label
	var promotion_copy := data_view.find_child("PromotionProgressLabel", true, false) as Label
	var safety_value := data_view.get_node(
		"KpiRow/KpiCard_Safety/KpiBody/KpiCopy/KpiValue") as Label
	var accuracy_value := data_view.get_node(
		"KpiRow/KpiCard_Accuracy/KpiBody/KpiCopy/KpiValue") as Label
	var catches_value := data_view.get_node(
		"KpiRow/KpiCard_Catches/KpiBody/KpiCopy/KpiValue") as Label
	_check(rank_title.text.to_upper().contains("PRE-REGISTRATION INTERN")
		and promotion_copy.text == "250 / 2,000 XP · 1,750 XP REMAINING"
		and safety_value.text == "92% SAFETY"
		and accuracy_value.text == "90% ACCURACY"
		and catches_value.text == "3 TRAPS CAUGHT",
		"rank, promotion progress and four clinical KPI values reflect saved career data")
	var competency_grid := data_view.find_child("CompetencyGrid", true, false) as GridContainer
	var competency_card := competency_grid.get_node("CompetencyCard_01") as Button
	var mastery_label := competency_card.find_child("CompetencyLevel", true, false) as Label
	var coaching_label := data_view.find_child("CoachingAdvice", true, false) as Label
	_check(competency_grid.columns == 2 and competency_grid.get_child_count() == 4
		and mastery_label.text == "LEVEL 3"
		and coaching_label.text.contains("Check the patient, prescriber, dose"),
		"four interactive 2×2 competency cards show real mastery and targeted coaching")
	var formulary_competency := competency_grid.get_node("CompetencyCard_03") as Button
	formulary_competency.pressed.emit()
	_check(coaching_label.text.contains("Ghana STG and NHIS formulary guidance")
		and ((formulary_competency.get_theme_stylebox("normal") as StyleBoxFlat).border_width_left == 2),
		"selecting the formulary competency updates its coaching strip and selected-card styling")
	var trend_graph := data_view.find_child("TrendGraph", true, false) as Control
	var history_rows := data_view.find_child("HistoryRows", true, false) as VBoxContainer
	var history_empty := data_view.find_child("HistoryEmptyState", true, false) as Control
	_check(trend_graph.get("has_history") and (trend_graph.get("safety_values") as Array).size() == 2
		and history_rows.get_child_count() == 2 and not history_empty.visible,
		"recent saved rotations populate both safety/accuracy curves and audit cards")
	var sa_filter := data_view.find_child("Filter_Sa", true, false) as Button
	var review_filter := data_view.find_child("Filter_Review", true, false) as Button
	sa_filter.pressed.emit()
	_check(history_rows.get_child_count() == 1
		and ((history_rows.get_child(0) as Control).find_child("GradeValue", true, false) as Label).text == "S",
		"the S/A audit filter retains only high-grade rotations")
	review_filter.pressed.emit()
	_check(history_rows.get_child_count() == 1
		and ((history_rows.get_child(0) as Control).find_child("GradeValue", true, false) as Label).text == "B",
		"the review filter retains shifts below the A-grade safety threshold")
	var all_filter := data_view.find_child("Filter_All", true, false) as Button
	all_filter.pressed.emit()
	var updated_profile := fixture_profile.duplicate(true)
	updated_profile["total_clinical_catches"] = 4
	updated_profile["total_prescriptions_verified"] = 21
	save_fixture.replace_data(updated_profile, fixture_history)
	var updated_career := fixture_career.duplicate(true)
	updated_career["clinical_xp"] = 1700
	career_fixture.replace_state(updated_career)
	_check(catches_value.text == "4 TRAPS CAUGHT"
		and promotion_copy.text == "700 / 2,000 XP · 1,300 XP REMAINING",
		"profile and career signals refresh the Analytics workspace without reopening it")
	data_view.free()
	save_fixture.free()
	await process_frame


func test_main_menu_credits_overlay() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	var credits_button := menu.get_node("MenuColumn/Credits") as Button
	credits_button.grab_focus()
	credits_button.pressed.emit()
	await process_frame
	await process_frame

	var scrim := menu.get_node_or_null("CreditsScrim") as ColorRect
	var overlay := menu.get_node_or_null("CreditsOverlay") as PanelContainer
	var panel_style := overlay.get_theme_stylebox("panel") as StyleBoxFlat \
		if overlay != null else null
	var title := overlay.find_child("CreditsTitle", true, false) as Label \
		if overlay != null else null
	var close_button := overlay.find_child("CloseButton", true, false) as Button \
		if overlay != null else null
	var headings: Array[String] = []
	if overlay != null:
		for heading_value in overlay.find_children("Heading", "Label", true, false):
			headings.append((heading_value as Label).text)
	_check(scrim != null and scrim.color.is_equal_approx(Color(0.02, 0.04, 0.03, 0.82))
		and overlay is PanelContainer and panel_style != null
		and panel_style.corner_radius_top_left == 10
		and is_equal_approx(overlay.size.x, 520.0)
		and Vector2(overlay.position.x + overlay.size.x * 0.5,
			overlay.position.y + overlay.size.y * 0.5).is_equal_approx(menu.size * 0.5),
		"Credits opens in a centered 520 px glass panel above the specified translucent scrim")
	_check(title != null and title.text == "CREDITS & ACKNOWLEDGEMENTS"
		and close_button != null and close_button.text == "[ESC] CLOSE"
		and headings.has("PROJECT & CLINICAL DESIGN")
		and headings.has("ENGINEERING & 3D ENVIRONMENT")
		and headings.has("EDUCATIONAL NOTICE"),
		"Credits modal includes the requested header, close prompt and three attribution sections")
	_check(close_button != null and root.gui_get_focus_owner() == close_button,
		"opening Credits focuses its keyboard-accessible CLOSE button")

	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	menu.call("_unhandled_input", escape)
	await create_timer(0.2).timeout
	_check(menu.get_node_or_null("CreditsOverlay") == null
		and root.gui_get_focus_owner() == credits_button,
		"Escape dismisses Credits with its Tween and restores focus to 05 CREDITS")

	credits_button.pressed.emit()
	await process_frame
	var outside_scrim := menu.get_node_or_null("CreditsScrim") as ColorRect
	var outside_click := InputEventMouseButton.new()
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.pressed = true
	outside_click.position = Vector2(8.0, 8.0)
	var outside_click_wired := outside_scrim != null \
		and outside_scrim.mouse_filter == Control.MOUSE_FILTER_STOP
	menu.call("_on_credits_scrim_input", outside_click)
	await create_timer(0.2).timeout
	_check(outside_click_wired and menu.get_node_or_null("CreditsOverlay") == null
		and root.gui_get_focus_owner() == credits_button,
		"clicking outside the glass panel dismisses Credits and restores menu focus")

	credits_button.pressed.emit()
	await process_frame
	var close_again := menu.find_child("CloseButton", true, false) as Button
	var close_button_wired := close_again != null \
		and not close_again.get_signal_connection_list("pressed").is_empty()
	if close_again != null:
		close_again.pressed.emit()
	await create_timer(0.2).timeout
	_check(close_button_wired and menu.get_node_or_null("CreditsOverlay") == null
		and root.gui_get_focus_owner() == credits_button,
		"the modal CLOSE control dismisses Credits and restores menu focus")
	menu.free()
	await process_frame


func test_main_menu_learning_panel_responsive_layout() -> void:
	var original_scale := UiSettings.ui_scale()
	var original_factor := root.content_scale_factor
	var original_size := root.size
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var panel := menu.get_node("LearningPanel") as Control
	var viewport_sizes := [
		Vector2(1920.0, 1080.0),
		Vector2(1280.0, 720.0),
		Vector2(854.0, 480.0),
		Vector2(640.0, 360.0),
		Vector2(480.0, 360.0),
	]
	for viewport_size in viewport_sizes:
		menu.size = viewport_size
		menu.call("_layout_menu")
		await process_frame
		var view_before_open := Rect2(Vector2.ZERO, menu.size)
		var rail := menu.get_node("MenuColumn") as Control
		var footer_before_open := menu.get_node("ControlsHint") as Control
		var action_rows_fit := true
		var last_action_bottom := rail.get_global_rect().position.y
		for child in rail.get_children():
			if child is Control and (child as Control).visible:
				var row := child as Control
				var row_rect := row.get_global_rect()
				if not view_before_open.encloses(row_rect) or row.custom_minimum_size.y < 44.0:
					action_rows_fit = false
				last_action_bottom = maxf(last_action_bottom, row_rect.end.y)
		if footer_before_open.is_visible_in_tree() \
				and last_action_bottom > footer_before_open.get_global_rect().position.y:
			action_rows_fit = false
		_check(action_rows_fit,
			"visible menu actions fit above the footer at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])
		menu.call("_on_tutorial_pressed")
		menu.call("_layout_menu")
		await process_frame
		await process_frame

		var view := Rect2(Vector2.ZERO, menu.size)
		var panel_rect := panel.get_global_rect()
		_check(view.encloses(panel_rect),
			"learning selector fits the %d×%d menu viewport" % [
				int(viewport_size.x), int(viewport_size.y)])
		var hint := menu.get_node("ControlsHint") as Control
		_check(not hint.is_visible_in_tree()
			or not hint.get_global_rect().intersects(panel_rect),
			"learning selector does not cover navigation hints at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])

		var compact_overlay: bool = viewport_size.x < 720.0 or viewport_size.y < 480.0
		_check((menu.get_node("MenuColumn") as Control).visible != compact_overlay,
			"compact learning layout presents one focused panel at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])
		var selected_id := str(panel.get("_selected_scenario_id"))
		var scenario_buttons := panel.get("_scenario_buttons") as Dictionary
		var selected_button := scenario_buttons.get(selected_id) as Button
		_check(selected_button != null and root.gui_get_focus_owner() == selected_button,
			"opening learning modes focuses its selected scenario at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])
		_check(not (menu.get_node("FormularyButton") as Control).visible
			and not (menu.get_node("ShiftSceneButton") as Control).visible
			and (menu.get_node("MenuColumn/Credits") as Control).visible,
			"only legacy quick actions stay hidden and Credits remains in the rail at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])

		var cancel := InputEventAction.new()
		cancel.action = "ui_cancel"
		cancel.pressed = true
		menu.call("_unhandled_input", cancel)
		await process_frame
		await process_frame
		_check(not panel.visible and root.gui_get_focus_owner() == menu.get_node("MenuColumn/Tutorial"),
			"closing learning modes restores Tutorial focus at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])
		_check((menu.get_node("MenuColumn") as Control).visible,
			"closing compact learning modes restores the menu rail at %d×%d" % [
				int(viewport_size.x), int(viewport_size.y)])

	menu.free()
	await process_frame
	root.content_scale_factor = original_factor
	root.size = original_size
	UiSettings.set_ui_scale(original_scale)


func test_menu_lists_clear_the_controls_hint() -> void:
	# Assert the actual list and footer geometry. The experience view now uses a
	# right-side dossier; there is no long availability sentence under the rows.
	for entry in [["res://scenes/ui/main_menu.tscn", "MenuColumn", "ControlsHint"],
			["res://scenes/ui/play_menu.tscn", "Column", "ControlsHint"],
			["res://scenes/ui/new_game_mode.tscn", "Column", "ControlsHint"],
			["res://scenes/ui/save_slot_create.tscn", "Column", "ControlsHint"]]:
		var scene := (load(entry[0]) as PackedScene).instantiate()
		root.add_child(scene)
		await process_frame
		var column := scene.get_node(entry[1]) as Control
		var hint := scene.get_node(entry[2]) as Control
		var hint_top := hint.get_global_rect().position.y
		var last_bottom := column.get_global_rect().position.y
		for child in column.get_children():
			if child is Control:
				var rect := (child as Control).get_global_rect()
				last_bottom = maxf(last_bottom, rect.position.y + rect.size.y)
		_check(last_bottom <= hint_top,
			"%s keeps its content clear of the controls hint" % entry[0])
		if entry[0].ends_with("play_menu.tscn"):
			var dossier := scene.get_node("ModeDossier") as PanelContainer
			var dossier_rect := dossier.get_global_rect()
			_check(not scene.has_node("Availability")
				and is_equal_approx(dossier_rect.size.x, 460.0)
				and dossier_rect.position.y + dossier_rect.size.y <= hint_top,
				"experience dossier is 460 px wide, clears the controls prompt and replaces the old footer")
		scene.free()


func test_play_menu_contract() -> void:
	var play := (load("res://scenes/ui/play_menu.tscn") as PackedScene).instantiate()
	root.add_child(play)
	await process_frame
	var expected := ["CONTINUE", "NEW GAME", "MULTIPLAYER", "PPS ARENA", "ONLINE", "BACK"]
	var actual: Array[String] = []
	for child in play.get_node("Column").get_children():
		if child is Button:
			actual.append((child as Button).text)
	_check(actual == expected, "experience menu exposes the five numbered modes and BACK control")
	var mode_specs := [
		["Continue", "01", "CONTINUE", "RESUME YOUR ACTIVE CAREER"],
		["NewGame", "02", "NEW GAME", "START A NEW SIX-TIER CAREER"],
		["Multiplayer", "03", "MULTIPLAYER", "PRACTISE TOGETHER IN SHARED SHIFTS"],
		["PpsArena", "04", "PPS ARENA", "ENTER CLINICAL CHALLENGES"],
		["Online", "05", "ONLINE", "CONNECT TO THE PRACTICE COMMUNITY"],
	]
	var reference_rows := true
	for spec in mode_specs:
		var row := play.get_node("Column/" + str(spec[0])) as Button
		var normal := row.get_theme_stylebox("normal") as StyleBoxFlat
		var hover := row.get_theme_stylebox("hover") as StyleBoxFlat
		var focus := row.get_theme_stylebox("focus") as StyleBoxFlat
		var number := row.get_node("NavigationContent/Index") as Label
		var title := row.get_node("NavigationContent/Copy/Title") as Label
		var subtitle := row.get_node("NavigationContent/Copy/Subtitle") as Label
		var chevron := row.find_child("Chevron", true, false) as Label
		var pill := row.get_node("PPSNavigationPill") as Panel
		var pill_style := pill.get_theme_stylebox("panel") as StyleBoxFlat
		var selection_frame := row.get_node("FFXVISelectionFrame") as Control
		var row_content := row.get_node("NavigationContent") as Control
		reference_rows = reference_rows and normal != null and hover != null and focus != null \
			and is_zero_approx(normal.bg_color.a) and is_zero_approx(hover.bg_color.a) \
			and is_zero_approx(focus.bg_color.a) \
			and normal.border_width_left == 0 and normal.border_width_bottom == 0 \
			and hover.border_width_left == 0 and hover.border_width_bottom == 0 \
			and focus.border_width_left == 0 and focus.border_width_bottom == 0 \
			and number.text == str(spec[1]) and title.text == str(spec[2]) \
			and subtitle.text == str(spec[3]) and chevron.text == ">" \
			and pill_style != null and pill_style.bg_color.is_equal_approx(MenuStyle.NAV_GOLD) \
			and pill.offset_right - pill.offset_left == 4.0 \
			and pill.offset_bottom - pill.offset_top == 34.0 \
			and is_zero_approx(pill.self_modulate.a) \
			and selection_frame != null and bool(selection_frame.get("frame_only")) \
			and row_content != null and row_content.offset_left >= 32.0
	_check(reference_rows,
		"experience rows keep clear surfaces, reserve the diamond cursor, and suppress the legacy pill")
	var continue_button := play.get_node("Column/Continue") as Button
	var new_game_button := play.get_node("Column/NewGame") as Button
	var expected_focus := continue_button if not continue_button.disabled else new_game_button
	_check(expected_focus.has_focus(),
		"experience menu focuses Continue when a saved career exists, otherwise New Game")
	var unavailable_focusable := 0
	for name in ["Multiplayer", "PpsArena", "Online"]:
		var row := play.get_node("Column/" + name) as Button
		if not row.disabled or row.focus_mode != Control.FOCUS_NONE:
			unavailable_focusable += 1
	_check(unavailable_focusable == 0,
		"unavailable mode previews stay visible but leave keyboard activation order")
	var brand_mark := play.get_node("BrandMark") as Control
	var brand_subtitle := play.get_node("BrandSubtitle") as Label
	var career_status := play.get_node("Column/CareerStatus") as Label
	var play_source := FileAccess.get_file_as_string("res://scripts/ui/play_menu.gd")
	var scene_source := FileAccess.get_file_as_string("res://scenes/ui/play_menu.tscn")
	_check(brand_mark.get_script() == TitleMarkScript
		and brand_subtitle.text == "P P S   •   THE PRACTICE"
		and career_status.text.contains("CLINICAL XP")
		and "PPS_OFFICIAL_LOGO_SECONDARY.png" not in scene_source
		and not play.has_node("Availability") and not play.has_node("Column/Rule")
		and (play.get_node("ControlsHint") as Label).text ==
			"[ENTER] SELECT • [↑↓] NAVIGATE • [ESC] BACK",
		"experience header is minimalist, career status is live, and the collision-prone footer is gone")
	var dossier := play.get_node("ModeDossier") as PanelContainer
	var dossier_style := dossier.get_theme_stylebox("panel") as StyleBoxFlat
	var dossier_cta := play.get_node("ModeDossier/DossierContent/DossierCTA") as Button
	_check(dossier_style != null and dossier_style.corner_radius_top_left == 5
		and is_equal_approx(dossier.size.x, 460.0) and dossier_cta != null,
		"bottom-right mode dossier is a rounded 460 px glass panel with a dedicated CTA")

	play.call("_set_active_mode", "new_game", false)
	await process_frame
	var dossier_body := play.get_node("ModeDossier/DossierContent/DossierBody") as VBoxContainer
	var dossier_status := play.get_node("ModeDossier/DossierContent/DossierStatus") as Label
	var tier_row_count := 0
	var tier_rows_fit := true
	for tier_row in dossier_body.get_children():
		if tier_row.name.begins_with("DifficultyCareer_"):
			tier_row_count += 1
			var row_rect := (tier_row as Control).get_global_rect()
			var body_top := dossier_body.get_global_rect().position.y
			var status_top := dossier_status.get_global_rect().position.y
			var row_is_outside := row_rect.position.y < body_top or row_rect.end.y > status_top
			if row_is_outside:
				tier_rows_fit = false
	_check(tier_row_count == 6 and tier_rows_fit
		and dossier_cta.text.contains("CREATE NEW CAREER")
		and "independent" in (play.get_node("ModeDossier/DossierContent/DossierDescription") as Label).text.to_lower(),
		"NEW GAME dossier fits six independent tier careers above its creation CTA")
	play.call("_set_active_mode", "continue", false)
	var continue_dossier := play.get_node("ModeDossier/DossierContent/DossierBody")
	_check(continue_dossier.find_child("CareerProgress", true, false) is ProgressBar
		and continue_dossier.find_child("NextRankCaption", true, false) is Label,
		"CONTINUE dossier shows live career telemetry, progression and rank progress")
	for mode_id in ["multiplayer", "pps_arena", "online"]:
		play.call("_set_active_mode", mode_id, false)
		var status := play.get_node("ModeDossier/DossierContent/DossierStatus") as Label
		_check(status.text == "LOCKED • IN DEVELOPMENT" and dossier_cta.disabled,
			"%s dossier is visibly locked and unavailable" % mode_id)
	var selector_path := "res://scenes/ui/character_select.tscn"
	_check('const GAMEPLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"' in play_source
		and "_go(GAMEPLAY_SCENE)" in play_source
		and 'const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"' in play_source
		and "_go(NEW_GAME)" in play_source
		and "character_select.tscn" in FileAccess.get_file_as_string(
			"res://scripts/ui/save_slot_create.gd")
		and ResourceLoader.exists(selector_path),
		"Continue launches the production pharmacy scene and New Game reaches the six-tier/four-pharmacy selector flow")
	play.free()


func test_secondary_controls_keep_their_own_width() -> void:
	# BACK is a secondary action. Stretched to the width of the option list it
	# reads as a third, equal choice and its plate runs to the right edge.
	for path in ["res://scenes/ui/play_menu.tscn",
			"res://scenes/ui/new_game_mode.tscn",
			"res://scenes/ui/save_slot_create.tscn"]:
		var scene := (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		await process_frame
		var back := scene.get_node("Column/Back") as Button
		_check(back.size.x <= back.custom_minimum_size.x + 1.0,
			"%s keeps BACK at its own width" % path)
		scene.free()


func test_unavailable_rows_leave_the_selection_order() -> void:
	var mode_scene := (load("res://scenes/ui/new_game_mode.tscn") as PackedScene).instantiate()
	root.add_child(mode_scene)
	await process_frame
	var locum := mode_scene.get_node("Column/Locum") as Button
	_check(locum.disabled and locum.focus_mode == Control.FOCUS_NONE,
		"LOCUM is skipped by the keyboard while no career pharmacy exists")
	var career := mode_scene.get_node("Column/Career") as Button
	_check(root.gui_get_focus_owner() == career,
		"NEW GAME puts the selection on CAREER MODE, never on LOCUM")
	mode_scene.free()


func test_career_name_field_accepts_enter() -> void:
	var scene := (load("res://scenes/ui/save_slot_create.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var field := scene.get_node("Column/CareerName") as LineEdit
	_check(field != null
		and not field.get_signal_connection_list("text_submitted").is_empty(),
		"ENTER in the career name field accepts the typed name")
	scene.free()


func _make_character_select_test_screen() -> Control:
	_remove_character_select_test_save()
	var packed := load("res://scenes/ui/character_select.tscn") as PackedScene
	var screen := packed.instantiate() as Control
	screen.set("_career_progression", CareerProgressionScript.new(UI_SELECTOR_TEST_SAVE))
	root.add_child(screen)
	return screen


func _remove_character_select_test_save() -> void:
	for path in [UI_SELECTOR_TEST_SAVE, UI_SELECTOR_TEST_SAVE + ".tmp"]:
		var absolute := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(absolute):
			DirAccess.remove_absolute(absolute)


func test_character_selection_contract() -> void:
	var screen := _make_character_select_test_screen()
	var character_asset := "res://production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb"
	_check(FileAccess.file_exists(character_asset),
		"profile catalog references an available Ghanaian pharmacist character asset")
	var grid := screen.find_child("SetupGrid", true, false) as GridContainer
	_check(grid != null and grid.get_child_count() == 4,
		"Build Your Shift presents four command-hub cards in a 2x2 grid")
	var expected_cards := [
		["IdentityCard", "PHARMACIST IDENTITY"],
		["DifficultyCard", "CLINICAL DIFFICULTY"],
		["FacilityCard", "DISPENSARY FACILITY"],
		["DispatchCard", "SHIFT DISPATCH BRIEFING"],
	]
	for card_spec in expected_cards:
		var card := screen.find_child(str(card_spec[0]), true, false)
		var title := card.find_child("CardTitle", true, false) as Label if card != null else null
		_check(title != null and title.text == str(card_spec[1]) and title.is_visible_in_tree(),
			"command-hub card is visible and labeled: %s" % str(card_spec[1]))
	var title_label := screen.find_child("Title", true, false) as Label
	var eyebrow := screen.find_child("Eyebrow", true, false) as Label
	var wordmark := screen.find_child("PPSWordmark", true, false) as Label
	var layout_root := screen.find_child("LayoutRoot", true, false) as Control
	var wizard_chrome := screen.find_child("CareerWizardChrome", true, false) as Control
	_check(title_label != null and title_label.text == "BUILD YOUR SHIFT"
		and title_label.get_theme_color("font_color") == Color.WHITE
		and eyebrow != null and eyebrow.text == "NEW GAME  •  FINAL SHIFT CONFIGURATION"
		and wordmark != null and wordmark.text == "PPS"
		and layout_root != null and is_equal_approx(layout_root.modulate.a, 1.0)
		and wizard_chrome != null and not wizard_chrome.visible
		and screen.find_child("Rule", true, false) == null
		and screen.find_child("TitleUnderline", true, false) == null
		and screen.find_child("BrandLogo", true, false) == null,
		"flagship header is clean and the live command hub—not the legacy wizard—is the visible setup surface")
	var start := screen.find_child("StartShift", true, false) as Button
	_check(start != null and "START SHIFT" in start.text and "+750 XP" in start.text
		and "BASE XP" not in start.text and start.custom_minimum_size.y >= 52.0,
		"flagship launch CTA shows the selected tier's projected five-patient XP payout")
	var footer := screen.find_child("Footer", true, false) as HBoxContainer
	var footer_keys := ""
	if footer != null:
		for label_value in footer.find_children("*", "Label", true, false):
			footer_keys += " " + (label_value as Label).text
	_check(screen.find_child("Back", true, false) is Button
		and footer_keys.contains("[ARROWS]  NAVIGATE")
		and footer_keys.contains("[ENTER]  START SHIFT")
		and footer_keys.contains("[ESC]  BACK"),
		"command hub provides a reversible back action and footer keyboard keycaps")
	var preview_viewport := screen.find_child("PreviewViewport", true, false) as SubViewport
	_check(screen.find_child("PreviewWorld", true, false) != null
		and screen.find_child("Model", true, false) != null
		and screen.find_child("StageArtwork", true, false) != null
		and preview_viewport != null
		and preview_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"right showcase keeps the selected pharmacist live in its 3D stage above custom pedestal artwork")
	var selected_character_id := str(screen.get("_character_id"))
	var preview_model := screen.find_child("Model", true, false) as Node3D
	var header_avatar := screen.find_child("ProfileAvatar", true, false) as TextureRect
	var preview_name := screen.find_child("PreviewName", true, false) as Label
	var display_name := ProfileIdentity.display_pharmacist_name(str(screen.get("_profile_name")))
	_check(preview_model != null
		and preview_model.scene_file_path == PharmacistCharacterCatalog.model_path_for_id(
			selected_character_id)
		and header_avatar != null and header_avatar.texture != null
		and preview_name != null and preview_name.text == display_name
		and not preview_name.text.begins_with("DR. DR."),
		"saved identity, header portrait, DR.-normalized plaque and 3D model all use the selected character")
	var tier_buttons := screen.find_child("TierButtons", true, false) as HBoxContainer
	_check(tier_buttons != null and tier_buttons.get_child_count() == 6,
		"clinical difficulty selector is data-backed and exposes all six tier profiles")
	var visible_tier_labels: Array[String] = []
	if tier_buttons != null:
		for tier_button_value in tier_buttons.get_children():
			if tier_button_value is Button:
				visible_tier_labels.append((tier_button_value as Button).text)
	_check(visible_tier_labels == ["OBSERVER", "STUDENT", "INTERN", "PHARMACIST",
		"SPECIALIST", "CONSULTANT"],
		"the six-tier selector retains every full difficulty name, including CONSULTANT")
	var facility_names: Array[String] = []
	var facility_rows := screen.find_child("FacilityRows", true, false) as VBoxContainer
	if facility_rows != null:
		for row in facility_rows.get_children():
			var facility_name := row.find_child("FacilityName", true, false) as Label
			if facility_name != null:
				facility_names.append(facility_name.text)
	_check(facility_names == ["DADMUM PHARMACY", "KRONUM COMMUNITY PHARMACY",
		"ADOM PHARMACY", "J & J PHARMACY"],
		"facility selector preserves the required Dadmum to Kronum to Adom to J & J order")
	_check(screen.find_child("SandboxOverride", true, false) == null,
		"career setup omits the retired sandbox/practice toggle")
	var menu_launch_source := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	var session_launch_source := FileAccess.get_file_as_string("res://scripts/gameplay/play_session.gd")
	_check("sandbox_override = sandbox_override and OS.is_debug_build()" in menu_launch_source
		and "and OS.is_debug_build()" in session_launch_source,
		"release career launch and runtime sanitize persisted sandbox flags before gameplay")
	var option_buttons := screen.find_children("*", "OptionButton", true, false)
	_check(option_buttons.is_empty()
		and screen.find_child("BlindQueueSummary", true, false) != null
		and "BLIND UNSCRIPTED PATIENT QUEUE • 5 PATIENTS" in
			(screen.find_child("BlindQueueSummary", true, false) as Label).text,
		"spoiler-free dispatch uses the blind five-patient queue with no encounter dropdown")
	var visible_copy := ""
	for node in screen.find_children("*", "Label", true, false):
		var visible_label := node as Label
		if visible_label.is_visible_in_tree():
			visible_copy += " " + visible_label.text.to_upper()
	_check("THE MORNING HEADACHE" not in visible_copy
		and "NO CAREER CREDIT" not in visible_copy
		and "PRACTICE / SANDBOX" not in visible_copy,
		"visible setup copy hides case spoilers, sandbox language and retired no-credit copy")
	var header_status := screen.find_child("CareerStatusText", true, false) as Label
	var status_pill := screen.find_child("CareerStatusPill", true, false) as PanelContainer
	_check(header_status != null and "CAREER MODE" in header_status.text
		and header_status.autowrap_mode == TextServer.AUTOWRAP_OFF
		and not header_status.clip_text and header_status.size.x >= header_status.get_minimum_size().x
		and status_pill != null and wordmark != null,
		"Career/Locum status pill is one-line and un-clipped beside the clean PPS wordmark")
	var backdrop_script := FileAccess.get_file_as_string(
		"res://scripts/ui/cinematic_backdrop.gd")
	var backdrop_scene := FileAccess.get_file_as_string(
		"res://scenes/ui/cinematic_backdrop.tscn")
	_check(FileAccess.file_exists("res://scripts/ui/cinematic_backdrop.gd")
		and "set_motion_enabled" in backdrop_script
		and "UiSettings.reduced_motion()" in backdrop_script
		and "live_uv" not in backdrop_scene and "sample_uv" not in backdrop_scene,
		"shared menu backdrops use fixed UVs with reduced-motion-aware lighting")
	var setup_script := FileAccess.get_file_as_string("res://scripts/ui/character_select.gd")
	_check("character_select.tscn" in FileAccess.get_file_as_string(
			"res://scripts/ui/save_slot_create.gd")
		and "pharmacy_scene_path" in setup_script
		and "start_or_continue_tier" in setup_script
		and "await MENU_STYLE.transition_to(get_tree(), scene_path)" in setup_script
		and "learning_mode.tscn" not in setup_script
		and "level_select.tscn" not in setup_script
		and "scenario_select.tscn" not in setup_script,
		"Career slot flow persists tier and facility context, then routes directly to that pharmacy's entry scene")
	_check("Guided Learning" in FileAccess.get_file_as_string("res://scenes/ui/help.tscn")
		and "Foundation, Intermediate and Advanced" in FileAccess.get_file_as_string(
			"res://scenes/ui/help.tscn"),
		"tutorial retains the explanations removed from the setup menu")
	screen.free()
	_remove_character_select_test_save()


func test_career_setup_live_selection_sync() -> void:
	var screen := _make_character_select_test_screen()
	await process_frame
	var profile_store := ProfileStoreFixture.new()
	root.add_child(profile_store)
	screen.set("_save_manager", profile_store)
	screen.call("_on_name_changed", "Dr. Ama")
	await process_frame
	var name_edit := screen.find_child("PharmacistName", true, false) as LineEdit
	var preview_name := screen.find_child("PreviewName", true, false) as Label
	var header_avatar := screen.find_child("ProfileAvatar", true, false) as TextureRect
	var preview_model := screen.get("_preview_model") as Node3D
	var selected_character := str(screen.get("_character_id"))
	_check(name_edit != null and name_edit.text == "Ama"
		and preview_name != null and preview_name.text == ProfileIdentity.display_pharmacist_name("Ama")
		and profile_store.identity_writes > 0
		and str(profile_store.profile.get("pharmacist_name", "")) == "Ama"
		and str(profile_store.profile.get("selected_character_id", "")) == selected_character
		and header_avatar != null and header_avatar.texture != null
		and preview_model != null and preview_model.scene_file_path
			== PharmacistCharacterCatalog.model_path_for_id(selected_character),
		"normalized pharmacist identity, saved profile, portrait and live 3D model stay synchronized")
	if preview_model != null:
		var rotation_before := preview_model.rotation.y
		screen.call("_on_rotate_pressed")
		var rotate_tween := screen.get("_rotate_tween") as Tween
		var rotation_live := not is_equal_approx(preview_model.rotation.y, rotation_before) \
			if UiSettings.reduced_motion() else is_instance_valid(rotate_tween) and rotate_tween.is_running()
		_check(rotation_live, "showcase ROTATE control updates the live pharmacist model")

	screen.call("_on_tier_pressed", "intern")
	await process_frame
	var career := screen.get("_career_progression") as Object
	var intern_state: Dictionary = career.call("get_tier_save_state", "intern")
	var preview_meta := screen.find_child("PreviewMeta", true, false) as Label
	var projected_xp := screen.find_child("ProjectedXP", true, false) as Label
	var launch := screen.find_child("StartShift", true, false) as Button
	_check(str(career.call("get_active_difficulty")) == "intern"
		and preview_meta != null and preview_meta.text == "DADMUM PHARMACY  •  INTERN"
		and projected_xp != null and projected_xp.text == "+862 XP"
		and launch != null and "+862 XP" in launch.text
		and int(intern_state.get("current_pharmacy_index", -1)) == 0
		and not bool(intern_state.get("has_started", true)),
		"tier, facility plaque, projected ranked XP, launch CTA and saved career context update together")
	var focus_lines := screen.find_child("DispatchCard", true, false).find_children(
		"FocusBar", "Control", true, false)
	_check(focus_lines.size() == 4,
		"ranked dispatch telemetry retains four clinical focus meters")

	screen.free()
	profile_store.free()
	await process_frame
	_remove_character_select_test_save()


func test_character_select_command_hub_layout() -> void:
	var original_size := root.size
	var original_scale := root.content_scale_factor
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var screen := _make_character_select_test_screen()
	await process_frame
	await process_frame
	var viewport_rect := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))
	var layout := screen.find_child("LayoutRoot", true, false) as VBoxContainer
	var main := screen.find_child("MainZones", true, false) as HBoxContainer
	var left := screen.find_child("ConfigurationZone", true, false) as VBoxContainer
	var right := screen.find_child("ShowcaseZone", true, false) as VBoxContainer
	var grid := screen.find_child("SetupGrid", true, false) as GridContainer
	var all_zones_fit := layout != null and main != null and left != null and right != null and grid != null
	for node_name in ["IdentityCard", "DifficultyCard", "FacilityCard", "DispatchCard", "PreviewFrame", "StartShift"]:
		var control := screen.find_child(node_name, true, false) as Control
		if control == null or not viewport_rect.encloses(control.get_global_rect()):
			all_zones_fit = false
	_check(all_zones_fit
		and left.size.x > right.size.x
		and not screen.find_child("SetupGrid", true, false).get_child(0).get_global_rect().intersects(
			screen.find_child("SetupGrid", true, false).get_child(1).get_global_rect()),
		"1280×720 command hub keeps its 64/36 columns and 2×2 cards inside the viewport")
	var status := screen.find_child("CareerStatusText", true, false) as Label
	var title := screen.find_child("Title", true, false) as Label
	var status_font := status.get_theme_font("font") if status != null else null
	var status_text_width := status_font.get_string_size(status.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, status.get_theme_font_size("font_size")).x if status != null and status_font != null else INF
	_check(status != null and status.size.x >= status.get_minimum_size().x
		and status_text_width <= status.size.x + 0.5
		and title != null and title.size.x >= title.get_minimum_size().x
		and _horizontal_label_guardrail_passes(screen),
		"command-hub headings and badge typography remain one-line without clipping")
	var tier_buttons := screen.find_child("TierButtons", true, false) as HBoxContainer
	var tier_text_fits := tier_buttons != null and tier_buttons.get_child_count() == 6
	if tier_buttons != null:
		for tier_button_value in tier_buttons.get_children():
			var tier_button := tier_button_value as Button
			var style := tier_button.get_theme_stylebox("normal") as StyleBox
			var font := tier_button.get_theme_font("font")
			if style == null or font == null:
				tier_text_fits = false
				continue
			var content_width := tier_button.size.x \
				- style.get_content_margin(SIDE_LEFT) - style.get_content_margin(SIDE_RIGHT)
			var text_width := font.get_string_size(tier_button.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, tier_button.get_theme_font_size("font_size")).x
			if text_width > content_width + 0.5:
				tier_text_fits = false
	_check(tier_text_fits,
		"all six difficulty labels fit their horizontal selectors without clipped text")
	var setup_source := FileAccess.get_file_as_string("res://scripts/ui/character_select.gd")
	_check(screen.find_child("PracticeDiamond", true, false) == null
		and "icon_guided.svg" not in setup_source
		and "TitleUnderline" not in setup_source,
		"rebuilt setup screen contains no floating practice diamond or decorative title underline")
	screen.free()
	_remove_character_select_test_save()
	root.size = original_size
	root.content_scale_factor = original_scale


func test_career_contract_wizard_steps() -> void:
	var original_size := root.size
	var original_factor := root.content_scale_factor
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var wizard := root.get_node("CareerWizard")
	var previous_state: Dictionary = wizard.call("contract_snapshot")
	wizard.call("begin_new_career", "career")

	var mode := (load("res://scenes/ui/new_game_mode.tscn") as PackedScene).instantiate() as Control
	root.add_child(mode)
	await process_frame
	await process_frame
	var mode_chrome := mode.get_node("CareerWizardChrome") as Control
	var mode_ribbon := mode_chrome.get_node("CareerProgressRibbon") as Control
	var mode_dossier := mode_chrome.get_node("CareerContractDossier") as PanelContainer
	var mode_nodes := mode_ribbon.get_node("StepNodes") as HBoxContainer
	var step_counter := mode_chrome.find_child("StepCounter", true, false) as Label
	var locum_button := mode.get_node("Column/Locum") as Button
	_check(mode_ribbon.get("active_step") == 1 and mode_nodes.get_child_count() == 5
		and step_counter != null and step_counter.text == "STEP 01  /  05"
		and (mode.find_child("Title", true, false) as Label).text == "CHOOSE MODE & NAME YOUR SLOT"
		and locum_button.disabled,
		"NEW CAREER combines mode and named-slot creation as step 01/05 with five connected progress nodes")
	var wizard_wordmark := mode.find_child("PPSWordmark", true, false) as Label
	var wizard_brand := mode.find_child("PPSBrandPractice", true, false) as Label
	_check(wizard_wordmark != null and wizard_wordmark.text == "P   P   S"
		and wizard_brand != null and wizard_brand.text == "THE PRACTICE"
		and wizard_brand.get_theme_color("font_color") == Color("#E0BA42")
		and (mode.find_child("BrandSubtitle", true, false) as Label).text
			== "GHANAIAN COMMUNITY PHARMACY SIMULATION"
		and mode_dossier.size.x == 460.0 and not mode.has_node("BrandLogo")
		and not mode.has_node("Column/Rule"),
		"mode screen uses the clean PPS header, a fixed-width live dossier and no legacy crest or gold rule")
	_check((mode_dossier.find_child("ModeValue", true, false) as Label).text == "CAREER MODE"
		and (mode_dossier.find_child("InsightStep", true, false) as Label).text == "STEP 01 INSIGHT",
		"step 01 starts with a live career-mode dossier and contextual guidance")
	var mode_name_field := mode.get_node("Column/CareerName") as LineEdit
	mode_name_field.text = "Community Care"
	mode.call("_on_career_name_changed", mode_name_field.text)
	_check(mode_name_field.text == "Community Care"
		and (mode_dossier.find_child("ModeDetail", true, false) as Label).text
			== "SLOT · COMMUNITY CARE",
		"step 01 keeps the typed slot name in the dossier before save")
	var wizard_viewport := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))
	var mode_page_rect := (mode_chrome.get_node("WizardPagePanel") as Control).get_global_rect()
	var mode_dossier_rect := mode_dossier.get_global_rect()
	_check(wizard_viewport.encloses(mode_page_rect) and wizard_viewport.encloses(mode_dossier_rect)
		and not mode_page_rect.intersects(mode_dossier_rect)
		and mode.find_child("Rule", true, false) == null,
		"step 01 page and 460 px dossier fit without overlap at 1280×720")
	mode.free()
	await process_frame

	# The old slot-only route remains available for compatibility, but is now
	# labeled as another presentation of the consolidated first step.
	var slot := (load("res://scenes/ui/save_slot_create.tscn") as PackedScene).instantiate() as Control
	root.add_child(slot)
	await process_frame
	await process_frame
	var slot_chrome := slot.get_node("CareerWizardChrome") as Control
	var slot_ribbon := slot_chrome.get_node("CareerProgressRibbon") as Control
	var slot_dossier := slot_chrome.get_node("CareerContractDossier") as PanelContainer
	var quick_names := slot.get_node("Column/QuickNameBento/PresetContent/QuickNameOptions") as HBoxContainer
	var slot_field := slot.get_node("Column/CareerName") as LineEdit
	_check(slot_ribbon.get("active_step") == 1 and quick_names.get_child_count() == 3
		and slot_dossier.size.x == 460.0
		and (slot_dossier.find_child("ModeDetail", true, false) as Label).text
			== "SLOT · COMMUNITY CARE"
		and (slot_dossier.find_child("InsightStep", true, false) as Label).text == "STEP 01 INSIGHT",
		"legacy slot-only route stays on step 01/05 and updates its persistent dossier live")
	_check(not slot_field.get_signal_connection_list("text_submitted").is_empty()
		and (slot.find_child("Eyebrow", true, false) as Label).text == "NEW CAREER  ·  01 / 05",
		"compatibility slot form keeps ENTER wired and displays the consolidated step count")
	var slot_page_rect := (slot_chrome.get_node("WizardPagePanel") as Control).get_global_rect()
	var slot_dossier_rect := slot_dossier.get_global_rect()
	_check(wizard_viewport.encloses(slot_page_rect) and wizard_viewport.encloses(slot_dossier_rect)
		and not slot_page_rect.intersects(slot_dossier_rect)
		and slot.find_child("Rule", true, false) == null,
		"step 01 compatibility form and 460 px dossier fit without overlap at 1280×720")
	slot.free()
	await process_frame

	wizard.call("set_slot", "wizard_contract_test", "Community Care")
	wizard.call("set_profile", "Ama", "PPS_CHAR_PHARMACIST")
	var screen := _make_character_select_test_screen()
	await process_frame
	await process_frame
	var chrome := screen.get_node("CareerWizardChrome") as Control
	var progress := chrome.get_node("CareerProgressRibbon") as Control
	var dossier := chrome.get_node("CareerContractDossier") as PanelContainer
	var profile_portrait := dossier.find_child("PharmacistPortrait", true, false) as TextureRect
	_check(screen.get("_wizard_step") == 2 and progress.get("active_step") == 2
		and chrome.visible and profile_portrait != null and profile_portrait.texture != null
		and (dossier.find_child("PharmacistValue", true, false) as Label).text == "DR. AMA"
		and (dossier.find_child("ModeDetail", true, false) as Label).text == "SLOT · COMMUNITY CARE",
		"step 02 binds the selected pharmacist portrait and career slot into the live dossier")
	var panel_rect: Rect2 = chrome.get_node("WizardPagePanel").get_global_rect()
	var dossier_rect: Rect2 = dossier.get_global_rect()
	_check(is_equal_approx(dossier_rect.size.x, 460.0)
		and wizard_viewport.encloses(panel_rect) and wizard_viewport.encloses(dossier_rect)
		and not panel_rect.intersects(dossier_rect)
		and screen.find_child("Rule", true, false) == null,
		"1280×720 career pages and 460 px dossier fit in the viewport without yellow rules")

	screen.call("_set_wizard_step", 3, false)
	await process_frame
	var tier_choices := screen.find_child("WizardTierChoices", true, false) as GridContainer
	var intern_choice := screen.find_child("WizardTier_intern", true, false) as Button
	_check(progress.get("active_step") == 3 and tier_choices.get_child_count() == 6
		and (dossier.find_child("InsightStep", true, false) as Label).text == "STEP 03 INSIGHT",
		"step 03 exposes all six clinical tiers and updates the dossier guidance")
	screen.call("_on_tier_pressed", "intern")
	await process_frame
	var tier_pill := intern_choice.find_child("SelectionPill", true, false) as Control
	_check((dossier.find_child("DifficultyValue", true, false) as Label).text == "INTERN"
		and (dossier.find_child("DifficultyDetail", true, false) as Label).text == "1.1× XP MULTIPLIER"
		and tier_pill != null and is_equal_approx(tier_pill.size.x, 4.0)
		and is_equal_approx(tier_pill.size.y, 34.0),
		"tier selection updates difficulty and XP telemetry while retaining the exact 4×34 gold selection pill")

	screen.call("_set_wizard_step", 4, false)
	await process_frame
	var facility_choices := screen.find_child("WizardFacilityChoices", true, false) as GridContainer
	_check(progress.get("active_step") == 4 and facility_choices.get_child_count() == 4
		and (dossier.find_child("InsightStep", true, false) as Label).text == "STEP 04 INSIGHT",
		"step 04 exposes all four ordered pharmacies with a facility-specific dossier insight")
	screen.call("_on_wizard_facility_selected", "dadmum_pharmacy")
	await process_frame
	_check((dossier.find_child("FacilityValue", true, false) as Label).text == "DADMUM PHARMACY"
		and (dossier.find_child("InsightStep", true, false) as Label).text == "STEP 04 INSIGHT",
		"step 04 selection immediately updates the live facility tile and guidance")

	screen.call("_set_wizard_step", 5, false)
	await process_frame
	var launch := screen.find_child("WizardStartShift", true, false) as Button
	var scene_copy := screen.find_child("ReviewScenePath", true, false) as Label
	_check(progress.get("active_step") == 5 and launch != null and not launch.disabled
		and scene_copy != null and "res://scenes/gameplay/pharmacy_play.tscn" in scene_copy.text
		and (dossier.find_child("InsightStep", true, false) as Label).text == "STEP 05 INSIGHT",
		"step 05 reviews the production pharmacy destination and enables the career-shift launch")
	var wizard_bounds := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))
	for page_step in range(2, 6):
		screen.call("_set_wizard_step", page_step, false)
		await process_frame
		var page_rect := (chrome.get_node("WizardPagePanel") as Control).get_global_rect()
		var live_dossier_rect := dossier.get_global_rect()
		_check(wizard_bounds.encloses(page_rect) and wizard_bounds.encloses(live_dossier_rect)
			and not page_rect.intersects(live_dossier_rect)
			and screen.find_child("Rule", true, false) == null,
			"wizard step %02d keeps both surfaces inside the viewport with no yellow rule" % page_step)
	screen.free()
	await process_frame
	wizard.call("complete_setup")
	var direct_screen := _make_character_select_test_screen()
	await process_frame
	var direct_chrome := direct_screen.find_child("CareerWizardChrome", true, false) as Control
	_check(bool(wizard.get("active")) and not bool(wizard.get("wizard_open"))
		and direct_chrome != null and not direct_chrome.visible
		and int(direct_screen.get("_wizard_step")) == 5,
		"completed setup keeps the career slot but leaves Continue/results callers on the direct-to-shift hub")
	direct_screen.free()
	await process_frame
	_remove_character_select_test_save()
	for key in previous_state:
		wizard.set(str(key), previous_state[key])
	root.size = original_size
	root.content_scale_factor = original_factor


func test_new_game_shell_responsive_layout() -> void:
	var mode := (load("res://scenes/ui/new_game_mode.tscn") as PackedScene).instantiate() as Control
	root.add_child(mode)
	var chrome := mode.find_child("CareerWizardChrome", true, false) as Control
	var page_panel := chrome.get_node("WizardPagePanel") as Control if chrome != null else null
	var dossier := chrome.get_node("CareerContractDossier") as Control if chrome != null else null
	var column := mode.get_node("Column") as Control
	var career := mode.get_node("Column/Career") as Control
	var career_name := mode.get_node("Column/CareerName") as Control
	var layout_valid := chrome != null and page_panel != null and dossier != null
	mode.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for viewport_width in [1280.0, 960.0, 840.0]:
		mode.size = Vector2(viewport_width, 720.0)
		chrome.call("_layout")
		mode.call("_layout_column")
		await process_frame
		var page_rect := page_panel.get_global_rect()
		var column_rect := column.get_global_rect()
		var dossier_rect := dossier.get_global_rect()
		var screen_rect := Rect2(Vector2.ZERO, Vector2(viewport_width, 720.0))
		var surfaces_fit := screen_rect.encloses(page_rect)
		if dossier.visible:
			surfaces_fit = (surfaces_fit and screen_rect.encloses(dossier_rect)
				and page_rect.end.x <= dossier_rect.position.x)
		var page_contains_controls := true
		for child in column.get_children():
			var child_rect := (child as Control).get_global_rect()
			page_contains_controls = page_contains_controls and page_rect.encloses(child_rect)
			if dossier.visible:
				page_contains_controls = page_contains_controls and not child_rect.intersects(dossier_rect)
		layout_valid = (layout_valid and surfaces_fit and page_contains_controls
			and page_rect.encloses(career.get_global_rect())
			and page_rect.encloses(career_name.get_global_rect())
			and (not dossier.visible or not column_rect.intersects(dossier_rect)))
	var page_style := page_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var page_sheen := page_panel.get_node_or_null("PPSLuminousSheen")
	_check(page_style != null and page_style.border_width_top == 2
		and page_sheen != null,
		"Career wizard page uses the shared luminous frame and draw-only sheen layer")
	_check(layout_valid,
		"the Career entry column fits its page and stays clear of the dossier at wide, medium and compact sizes")
	mode.free()
	await process_frame


func test_consolidated_setup_interaction() -> void:
	var screen := _make_character_select_test_screen()
	var progression := screen.get("_career_progression") as Object
	screen.call("_on_sandbox_toggled", false)
	screen.call("_on_tier_pressed", "intern")
	for _shift in range(3):
		progression.call("complete_shift", "dadmum_pharmacy", "intern")
	screen.call("_refresh_all")
	var kronum := screen.find_child("Facility_02", true, false) as Button
	_check(kronum != null and not kronum.disabled,
		"Dadmum progress on INTERN unlocks the Kronum facility row")
	screen.call("_on_pharmacy_pressed", 1)
	var intern_facility_state: Dictionary = progression.call("get_tier_save_state", "intern")
	var live_facility_meta := screen.find_child("PreviewMeta", true, false) as Label
	_check(str(screen.get("_selected_facility_id")) == "kronum_pharmacy"
		and live_facility_meta != null and "KRONUM COMMUNITY PHARMACY" in live_facility_meta.text
		and int(intern_facility_state.get("current_pharmacy_index", -1)) == 1,
		"selected Kronum immediately persists to career progress and the live preview plaque")
	screen.call("_on_tier_pressed", "student")
	var selected_facility := str(screen.get("_selected_facility_id"))
	_check(selected_facility == "dadmum_pharmacy",
		"switching down to a locked lower-tier profile selects its highest unlocked facility")
	screen.call("_on_sandbox_toggled", true)
	var sandbox_button := screen.find_child("SandboxOverride", true, false) as Button
	var sandbox_status: Array = progression.call(
		"get_pharmacy_progression_status", str(screen.get("_active_tier_id")))
	var all_facilities_open := sandbox_status.size() == 4
	for status in sandbox_status:
		if not bool(status.get("unlocked", false)):
			all_facilities_open = false
	_check(bool(progression.call("is_sandbox_override_active")) == OS.is_debug_build()
		and sandbox_button == null and all_facilities_open == OS.is_debug_build(),
		"internal debug overrides still exercise all facility gates without exposing a Career Setup toggle")
	if OS.is_debug_build():
		_check(str(screen.get("_selected_facility_id")) == "jj_pharmacy"
			and not (screen.find_child("Facility_04", true, false) as Button).disabled,
			"one debug toggle selects and exposes J & J for environment inspection")
	else:
		_check(str(screen.get("_selected_facility_id")) == "dadmum_pharmacy",
			"release builds cannot use the sandbox to bypass facility progression")
	screen.call("_on_sandbox_toggled", false)
	_check(not bool(progression.call("is_sandbox_override_active")),
		"turning sandbox off restores normal CareerProgression gate checks")
	screen.free()
	_remove_character_select_test_save()


func test_interactive_controls_have_actions_and_game_scale_targets() -> void:
	var total := 0
	var disconnected: Array[String] = []
	var undersized: Array[String] = []
	var missing_button_states: Array[String] = []
	for path in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var scene := packed.instantiate()
		root.add_child(scene)
		await process_frame
		for node in scene.find_children("*", "Control", true, false):
			var signal_name := ""
			if node is CheckButton or node is CheckBox:
				signal_name = "toggled"
			elif node is OptionButton:
				signal_name = "item_selected"
			elif node is Slider or node is SpinBox:
				signal_name = "value_changed"
			elif node is BaseButton:
				signal_name = "pressed"
			if signal_name == "":
				continue
			total += 1
			if node.get_signal_connection_list(signal_name).is_empty():
				disconnected.append("%s:%s" % [path, node.name])
			if node is BaseButton:
				var button := node as BaseButton
				# A disabled control is deliberately out of the keyboard order: focus
				# must not stop on a row the player cannot enter.
				if not button.disabled and button.focus_mode == Control.FOCUS_NONE:
					disconnected.append("%s:%s (not keyboard-focusable)" % [path, node.name])
				var compact_hero_cta: bool = path == "res://scenes/ui/main_menu.tscn" \
					and node.name == "LaunchCTA" \
					and is_equal_approx(button.custom_minimum_size.y, 38.0)
				if button.get_combined_minimum_size().y < 44.0 and not compact_hero_cta:
					undersized.append("%s:%s" % [path, node.name])
				for state in ["normal", "hover", "pressed", "focus", "disabled"]:
					if button.get_theme_stylebox(state) == null:
						missing_button_states.append("%s:%s (%s)" % [path, node.name, state])
		scene.free()
	_check(total > 0 and disconnected.is_empty(),
		"all %d interactive controls are connected and keyboard-focusable: %s"
			% [total, ", ".join(disconnected)])
	_check(undersized.is_empty(),
		"button targets meet 44 px except CareerHeroCard's specified 38 px CTA: %s"
			% ", ".join(undersized))
	_check(missing_button_states.is_empty(),
		"all buttons define every visual state: %s" % ", ".join(missing_button_states))


func test_fullscreen_is_the_first_launch_default() -> void:
	const CONFIG_PATH := "user://pps_ui_settings.cfg"
	var save_manager := root.get_node_or_null("SaveManager")
	var saved_settings: Dictionary = save_manager.call("get_settings") \
		if save_manager != null else {"fullscreen": true}
	var original_fullscreen := bool(saved_settings.get("fullscreen", true))
	var existed := FileAccess.file_exists(CONFIG_PATH)
	var original := FileAccess.get_file_as_string(CONFIG_PATH) if existed else ""
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	if config.has_section_key("display", "fullscreen"):
		config.erase_section_key("display", "fullscreen")
	config.save(CONFIG_PATH)

	var settings := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate()
	root.add_child(settings)
	await process_frame
	var window_option := settings.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption"
	) as OptionButton
	_check(window_option.selected == 1,
		"first-launch display settings retain fullscreen as the default")
	window_option.select(0)
	window_option.emit_signal("item_selected", 0)
	_check(window_option.selected == 0
		and not bool(settings.get_node(
			"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow/ResolutionOption"
		).disabled),
		"windowed mode enables resolution selection")
	window_option.select(1)
	window_option.emit_signal("item_selected", 1)
	_check(window_option.selected == 1
		and bool(settings.get_node(
			"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow/ResolutionOption"
		).disabled),
		"fullscreen mode disables window-only resolution selection")
	settings.free()

	if existed:
		var restore := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
		if restore != null:
			restore.store_string(original)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))
	if save_manager != null:
		save_manager.call("update_settings", {"fullscreen": original_fullscreen})


func test_graphics_quality_scales_with_display_resolution() -> void:
	var graphics_quality: Node = root.get_node("GraphicsQuality")
	var settings: Dictionary = GraphicsQualityScript.SETTINGS
	var viewport_size := Vector2(3840, 2160)
	var low_size: Vector2i = settings[GraphicsQualityScript.Tier.LOW]["max_render_size"]
	var medium_size: Vector2i = settings[GraphicsQualityScript.Tier.MEDIUM]["max_render_size"]
	var high_size: Vector2i = settings[GraphicsQualityScript.Tier.HIGH]["max_render_size"]
	var ultra_size: Vector2i = settings[GraphicsQualityScript.Tier.ULTRA]["max_render_size"]
	var low_scale := float(graphics_quality.call("_render_scale_for", viewport_size, low_size))
	var medium_scale := float(graphics_quality.call("_render_scale_for", viewport_size, medium_size))
	var high_scale := float(graphics_quality.call("_render_scale_for", viewport_size, high_size))
	var ultra_scale := float(graphics_quality.call("_render_scale_for", viewport_size, ultra_size))
	var native_scale := float(graphics_quality.call(
		"_render_scale_for", viewport_size,
		settings[GraphicsQualityScript.Tier.ULTRA_PLUS]["max_render_size"]))
	_check(is_equal_approx(low_scale, 1.0 / 3.0),
		"performance preset caps 4K display rendering to 720p 3D")
	_check(is_equal_approx(medium_scale, 0.5),
		"balanced preset caps 4K display rendering to 1080p 3D")
	_check(is_equal_approx(high_scale, 2.0 / 3.0),
		"high preset caps 4K display rendering to 1440p 3D")
	_check(is_equal_approx(ultra_scale, 1.0) and is_equal_approx(native_scale, 1.0),
		"ultra presets retain native 4K 3D rendering")
	_check(int(graphics_quality.call(
		"_auto_tier", "Intel(R) HD Graphics 520")) == GraphicsQualityScript.Tier.LOW
		and int(graphics_quality.call(
			"_auto_tier", "NVIDIA GeForce RTX 5090")) == GraphicsQualityScript.Tier.ULTRA_PLUS,
		"hardware detection selects efficient low-end and native high-end presets")


func test_settings_categories_toggle() -> void:
	var settings: Control = (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate()
	root.add_child(settings)
	var audio := settings.get_node("SafeArea/Column/Scroll/Body/AudioCard") as Control
	var display := settings.get_node("SafeArea/Column/Scroll/Body/DisplayCard") as Control
	var controls := settings.get_node("SafeArea/Column/Scroll/Body/ControlsCard") as Control
	_check(audio.visible and not display.visible and not controls.visible,
		"settings opens on the sound tab")
	settings.get_node("SafeArea/Column/Tabs/DisplayTab").emit_signal("pressed")
	_check(display.visible and not audio.visible and not controls.visible,
		"display tab shows only display options")
	settings.get_node("SafeArea/Column/Tabs/ControlsTab").emit_signal("pressed")
	_check(controls.visible and not audio.visible and not display.visible,
		"controls tab shows only the controls reference")
	settings.get_node("SafeArea/Column/Tabs/SoundTab").emit_signal("pressed")
	_check(audio.visible and not display.visible and not controls.visible,
		"sound tab returns to audio options")
	_check(settings.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/QualityRow/QualityOption") is OptionButton,
		"display settings expose graphics quality")
	var graphics_quality: Node = root.get_node("GraphicsQuality")
	var initial_tier: int = int(graphics_quality.get("tier"))
	settings.call("_on_quality_selected", 2)
	_check(int(graphics_quality.get("tier")) == 2,
		"graphics quality selection applies at runtime")
	graphics_quality.call("set_tier", initial_tier)
	_check(settings.get_node(
		"SafeArea/Column/Tabs/SoundTab").text == "SOUND & AUDIO"
		and settings.get_node("SafeArea/Column/Tabs/DisplayTab").text == "DISPLAY & GRAPHICS"
		and settings.get_node("SafeArea/Column/Tabs/CameraTab").text == "CAMERA & GAMEPLAY"
		and settings.get_node("SafeArea/Column/Tabs/ControlsTab").text == "CONTROLS & ACCESSIBILITY"
		and settings.find_child("InspectorCanvas", true, false) != null,
		"full-size settings name their four system preference categories explicitly")
	var settings_sound_tab := settings.get_node("SafeArea/Column/Tabs/SoundTab") as Button
	var settings_tab_style := settings_sound_tab.get_theme_stylebox("normal") as StyleBoxFlat
	var settings_hover_style := settings_sound_tab.get_theme_stylebox("hover") as StyleBoxFlat
	var settings_underline := settings_sound_tab.get_node("FFXVIActiveUnderline") as Control
	var settings_audio_card := settings.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard") as PanelContainer
	var settings_card_style := settings_audio_card.get_theme_stylebox("panel") as StyleBoxFlat
	var settings_card_sheen := settings_audio_card.get_node_or_null("PPSLuminousSheen")
	var settings_row_inset := settings.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/BentoInsetLeft") as Control
	_check(settings_tab_style != null and settings_hover_style != null
		and is_zero_approx(settings_tab_style.bg_color.a)
		and is_zero_approx(settings_hover_style.bg_color.a)
		and settings_underline != null and bool(settings_underline.get("underline_only"))
		and settings_card_style != null and settings_card_style.border_width_left == 1
		and settings_card_style.corner_radius_top_left == 5 and settings_card_sheen != null
		and settings_row_inset != null and settings_row_inset.custom_minimum_size.x >= 17.0,
		"System settings use borderless tabs, one active hairline, compact cards, and cursor clearance")
	_check(settings.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption") is OptionButton,
		"display settings expose window mode")
	_check(settings.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResolutionRow/ResolutionOption") is OptionButton,
		"display settings expose resolution")
	settings.free()
	var player_settings := (load("res://scenes/ui/player_settings.tscn") as PackedScene).instantiate()
	_check(player_settings.get_node_or_null("Panel/Margin/VBox/ViewRow/DefaultView") is OptionButton,
		"gameplay camera settings expose perspective preference")
	_check(player_settings.get_node_or_null("Panel/Margin/VBox/FovRow/FovSlider") is HSlider,
		"gameplay camera settings expose field of view")
	player_settings.free()


func test_settings_compact_layout() -> void:
	var settings := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as Control
	root.add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var scroll := settings.get_node("SafeArea/Column/Scroll") as ScrollContainer
	var inspector := settings.get_node("SafeArea/Column/Inspector") as Control
	var sound_tab := settings.get_node("SafeArea/Column/Tabs/SoundTab") as Button
	var controls_tab := settings.get_node("SafeArea/Column/Tabs/ControlsTab") as Button
	var hint := settings.get_node("SafeArea/Column/Footer/KeyHints/HintText") as Label
	for viewport in [Vector2(1280.0, 720.0), Vector2(800.0, 600.0), Vector2(480.0, 800.0)]:
		settings.size = viewport
		settings.call("_setup_layout")
		await process_frame
		var scroll_rect := scroll.get_global_rect()
		var inspector_rect := inspector.get_global_rect()
		var footer_rect: Rect2 = (settings.get_node("SafeArea/Column/Footer") as Control).get_global_rect()
		_check((not bool(settings.get("_compact_layout")) and inspector.visible
			and scroll.anchor_right < 1.0 and scroll_rect.end.x <= inspector_rect.position.x)
			or (bool(settings.get("_compact_layout")) and not inspector.visible
			and is_equal_approx(scroll.anchor_right, 1.0)
			and scroll_rect.size.x > 300.0),
			"settings layout adapts safely to %d×%d" % [int(viewport.x), int(viewport.y)])
		_check(footer_rect.position.y >= 0.0 and footer_rect.end.y <= viewport.y
			and hint.get_parent().visible == (viewport.x >= 600.0 or not bool(settings.get("_compact_layout"))),
			"settings footer stays inside the viewport and trims keypad hints only when narrow")
	_check(sound_tab.text == "SOUND" and controls_tab.text == "CONTROLS"
		and controls_tab.focus_mode == Control.FOCUS_ALL,
		"compact settings use short category labels while preserving keyboard navigation")
	settings.free()
	await process_frame


func test_hud_contract() -> void:
	var packed: PackedScene = load("res://scenes/ui/hud.tscn")
	var hud := packed.instantiate()
	root.add_child(hud)
	_check(hud.has_method("set_objective"), "HUD sets objectives")
	_check(hud.has_method("clear_objective"), "HUD clears objectives")
	_check(hud.has_method("show_feedback"), "HUD shows feedback")
	_check(hud.has_method("set_perspective"), "HUD updates perspective control")
	_check(hud.has_signal("perspective_requested"), "HUD exposes perspective control")
	hud.free()


func test_shift_hud_contract() -> void:
	var previous_size := root.size
	var previous_scale_factor := root.content_scale_factor
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var packed := load("res://scenes/ui/shift_hud.tscn") as PackedScene
	var hud := packed.instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	await process_frame
	var card := hud.get_node("Root/PrescriptionCard") as Control
	var rx_number := card.get_node("CardLayout/RxHeader/RxNumber") as Label
	var patient_name := card.find_child("PatientName", true, false) as Label
	var drug := card.find_child("DrugAndStrength", true, false) as Label
	_check(rx_number.text == "RX #4092" and patient_name.text == "Ama Serwaa"
		and drug.text == "Amoxicillin 500 mg",
		"standalone shift HUD loads the fictional sample prescription")
	var review_scrim := hud.get_node("Root/PrescriptionReviewScrim") as ColorRect
	var review_rect := card.get_global_rect()
	var review_grid := card.find_child("Details", true, false) as GridContainer
	var medication_section := card.find_child("MedicationSection", true, false) as PanelContainer
	var medication_sheet: StyleBoxFlat
	if medication_section != null:
		medication_sheet = medication_section.get_theme_stylebox("panel") as StyleBoxFlat
	var drug_label := card.find_child("DrugAndStrength", true, false) as Label
	var focus_controls: Array[Control] = card.call("get_review_focus_controls")
	var focus_loop_valid := focus_controls.size() == 5
	var initial_focus_valid := not focus_controls.is_empty()
	if initial_focus_valid:
		initial_focus_valid = root.gui_get_focus_owner() == focus_controls[0]
	for index in focus_controls.size():
		var current_focus := focus_controls[index]
		var expected_next := focus_controls[(index + 1) % focus_controls.size()]
		if current_focus.get_node_or_null(current_focus.focus_next) != expected_next:
			focus_loop_valid = false
	await process_frame
	_check(review_scrim.visible and card.visible and review_scrim.z_index > 40
		and card.z_index > review_scrim.z_index and review_grid != null
		and medication_sheet != null and medication_sheet.bg_color.r >= 0.9
		and drug_label != null and drug_label.get_theme_color("font_color").r < 0.1
		and review_grid.columns == 2 and review_rect.position.x >= 0.0
		and review_rect.position.y >= 0.0 and review_rect.end.x <= root.size.x
		and review_rect.end.y <= root.size.y and initial_focus_valid and focus_loop_valid,
		"review centers responsively, traps focus and keeps the paper order legible")
	_check(hud.has_method("load_prescription") and hud.has_method("update_shift_stats")
		and hud.has_method("update_patient_queue") and hud.has_method("set_context_hint")
		and hud.has_method("show_feedback_toast"),
		"ShiftHUD exposes the station-facing update API")
	_check(hud.has_signal("dispense_submitted") and hud.has_signal("issue_flagged")
		and hud.has_signal("pause_requested"),
		"ShiftHUD exposes dispensing, issue and pause signals")

	var captured := {"rx_id": "", "checklist": {}}
	var submitted_callback: Callable = func(rx_id: String, state: Dictionary) -> void:
		captured["rx_id"] = rx_id
		captured["checklist"] = state
	hud.connect("dispense_submitted", submitted_callback)
	var checklist := card.find_child("ChecklistSection", true, false) as PanelContainer
	var checks := checklist.get_node("Content") as VBoxContainer
	for child in checks.get_children():
		if child is CheckBox:
			(child as CheckBox).button_pressed = true
	card.call("_refresh_dispense_state")
	var dispense := card.get_node("CardLayout/ActionRow/DispenseAndSign") as Button
	_check(not dispense.disabled, "dispensing unlocks only after all three checks are complete")
	dispense.emit_signal("pressed")
	_check(captured["rx_id"] == "4092"
		and (captured["checklist"] as Dictionary).size() == 3,
		"verified prescription submits its id and complete checklist")
	hud.call("load_prescription", {"rx_id": "RX-UNKNOWN"})
	var allergy_value := card.find_child("AllergyValue", true, false) as Label
	var quantity_value := card.find_child("Quantity", true, false) as Label
	var sig_value := card.find_child("SigInstructions", true, false) as Label
	_check(patient_name.text == "Not recorded" and allergy_value.text == "Not recorded"
		and drug.text == "Medicine not stated" and quantity_value.text == "QUANTITY  Not stated"
		and sig_value.text == "Directions not stated",
		"missing patient, allergy, medicine, quantity and directions stay unrecorded")
	hud.call("load_prescription", {
		"patient": {"name": "Ama Serwaa", "allergies": null},
	})
	_check(patient_name.text == "Ama Serwaa" and allergy_value.text == "Not recorded",
		"a null allergy field stays unknown rather than becoming a positive alert")
	var close_button := card.get_node("CardLayout/RxHeader/CloseReview") as Button
	var close_only_focus: Array[Control] = card.call("get_review_focus_controls")
	var no_order_check := card.find_child("patient_allergy_check", true, false) as CheckBox
	var flag_issue := card.get_node("CardLayout/ActionRow/FlagIssue") as Button
	var flagged := {"rx_id": "", "emitted": false}
	var flag_callback: Callable = func(rx_id: String) -> void:
		flagged["rx_id"] = rx_id
		flagged["emitted"] = true
	hud.connect("issue_flagged", flag_callback)
	_check(close_only_focus.size() == 1 and close_only_focus[0] == close_button
		and close_button.get_node_or_null(close_button.focus_next) == close_button
		and close_button.get_node_or_null(close_button.focus_previous) == close_button
		and no_order_check != null and no_order_check.disabled and flag_issue.disabled
		and rx_number.text == "RX —",
		"an unlinked prescription exposes only Close and cannot be flagged or verified")
	var no_order_checklist: Dictionary = card.call("get_checklist_state")
	for check_id in no_order_checklist:
		var unchecked := card.find_child(str(check_id), true, false) as CheckBox
		unchecked.button_pressed = true
	card.call("_refresh_dispense_state")
	card.call("_on_flag_issue_pressed")
	card.call("_on_dispense_pressed")
	_check(not flagged["emitted"] and captured["rx_id"] == "4092",
		"even forced button signals cannot submit an order without its Rx identifier")
	hud.call("load_prescription", {})

	hud.call("update_shift_stats", 0.875, 420, 4, 15)
	_check((hud.get_node("Root/TopRightStats/XpPill/Value") as Label).text == "XP: +420"
		and (hud.get_node("Root/TopRightStats/DispensedPill/Value") as Label).text == "DISPENSED: 4/15",
		"shift stat updates refresh XP and dispensing count")
	var queue: Array[Dictionary] = [
		{"id": "01", "name": "Ama Serwaa", "urgency": "routine", "patience": 72.0, "active": true},
		{"id": "02", "name": "Kojo Mensah", "urgency": "priority"},
		{"id": "03", "name": "Esi Owusu", "urgency": "urgent"},
	]
	hud.call("update_patient_queue", queue)
	await process_frame
	_check((hud.get_node("Root/PatientQueue") as HBoxContainer).get_child_count() == 3,
		"patient queue shows supplied waiting patients")
	hud.call("set_context_hint", "Inspecting the selected medicine")
	_check((hud.get_node("Root/BottomActionBar/FooterContent/ContextPrompt/ContextHint") as Label).text
		== "Inspecting the selected medicine", "context hint updates from gameplay")
	(card.get_node("CardLayout/ActionRow/FlagIssue") as Button).emit_signal("pressed")
	_check(flagged["rx_id"] == "4092", "flag issue emits the current prescription id")

	var tab_event := InputEventKey.new()
	tab_event.keycode = KEY_TAB
	tab_event.physical_keycode = KEY_TAB
	tab_event.pressed = true
	hud.call("_input", tab_event)
	_check(card.visible and review_scrim.visible
		and not (hud.get_node("Root/ToggleRx") as Button).visible,
		"Tab remains inside the open review instead of dismissing a focused checklist")
	var escape_event := InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.physical_keycode = KEY_ESCAPE
	escape_event.pressed = true
	hud.call("_input", escape_event)
	await process_frame
	var toggle_rx := hud.get_node("Root/ToggleRx") as Button
	_check(not card.visible and not review_scrim.visible and toggle_rx.visible
		and root.gui_get_focus_owner() == toggle_rx and not root.get_tree().paused,
		"Escape closes review, returns focus to its opener and preserves the shift state")
	hud.call("_input", tab_event)
	await process_frame
	_check(card.visible and root.gui_get_focus_owner() != toggle_rx,
		"Tab opens the review from its visible toggle and moves focus into the modal")
	var close_review := card.find_child("CloseReview", true, false) as Button
	close_review.emit_signal("pressed")
	await process_frame
	_check(not card.visible and toggle_rx.visible and root.gui_get_focus_owner() == toggle_rx,
		"the explicit Close Review action returns focus to the prescription toggle")
	root.size = Vector2i(640, 480)
	await process_frame
	hud.call("_layout_for_viewport")
	await process_frame
	hud.call("set_prescription_open", true, false)
	await process_frame
	var compact_rect := card.get_global_rect()
	_check(review_grid.columns == 1 and compact_rect.position.x >= 0.0
		and compact_rect.position.y >= 0.0 and compact_rect.end.x <= root.size.x
		and compact_rect.end.y <= root.size.y,
		"compact 640×480 review stacks its columns and stays inside the safe viewport")
	hud.call("_input", escape_event)
	await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	hud.call("_layout_for_viewport")
	await process_frame

	var pause_requested := {"value": false}
	var pause_callback: Callable = func() -> void: pause_requested["value"] = true
	hud.connect("pause_requested", pause_callback)
	hud.call("_input", escape_event)
	_check(root.get_tree().paused and pause_requested["value"]
		and bool(hud.get_node("Root/PauseModal").visible),
		"Escape opens and pauses the shift modal when prescription review is closed")
	(hud.get_node("Root/PauseModal/PausePanel/PauseContent/ResumeShift") as Button).emit_signal("pressed")
	_check(not root.get_tree().paused, "Resume Shift unpauses gameplay")
	hud.free()
	root.content_scale_factor = previous_scale_factor
	root.size = previous_size


func test_formulary_database() -> void:
	var drugs: Array[Dictionary] = FormularyDatabaseScript.get_all_drugs()
	_check(drugs.size() >= 13, "FormularyDatabase includes core medicines and data-backed Ghana records")
	var required_fields := [
		"id", "generic_name", "brand_names", "drug_class", "dosage_forms",
		"standard_adult_dose", "max_daily_dose", "contraindications",
		"common_side_effects", "counseling_points", "interactions",
	]
	var schema_valid := true
	for drug in drugs:
		for field in required_fields:
			if not drug.has(field):
				schema_valid = false
	_check(schema_valid, "every formulary entry carries the complete reference schema")
	var brand_search: Array[Dictionary] = FormularyDatabaseScript.search_drugs("Nurofen")
	var class_search: Array[Dictionary] = FormularyDatabaseScript.search_drugs("ACE", "CARDIOVASCULAR")
	var filtered_antibiotics: Array[Dictionary] = FormularyDatabaseScript.search_drugs("", "ANTIBIOTICS")
	var ors_search: Array[Dictionary] = FormularyDatabaseScript.search_drugs("oral rehydration", "REHYDRATION")
	_check(brand_search.size() == 1 and brand_search[0]["id"] == "ibuprofen",
		"formulary search matches brand names")
	_check(class_search.size() == 1 and class_search[0]["id"] == "lisinopril"
		and filtered_antibiotics.size() >= 2 and ors_search.size() == 1,
		"formulary search supports class, category, and rehydration filters")
	var warfarin_pair := FormularyDatabaseScript.check_pair_interaction("warfarin", "ibuprofen")
	var reverse_pair := FormularyDatabaseScript.check_pair_interaction("ibuprofen", "warfarin")
	_check(warfarin_pair["severity"] == "MAJOR"
		and reverse_pair["severity"] == "MAJOR"
		and "bleeding" in str(warfarin_pair["summary"]).to_lower(),
		"interaction checker detects major warfarin–ibuprofen bleeding risk symmetrically")
	var amoxicillin_methotrexate := FormularyDatabaseScript.check_pair_interaction(
		"amoxicillin", "methotrexate")
	_check(amoxicillin_methotrexate["severity"] == "MODERATE"
		and "renal clearance" in str(amoxicillin_methotrexate["summary"]).to_lower(),
		"Amoxicillin + Methotrexate pair remains searchable and severity-rated")
	var paracetamol := FormularyDatabaseScript.get_drug_by_id("paracetamol_500_tablet")
	var ors := FormularyDatabaseScript.get_drug_by_id("oral_rehydration_salts_sachet")
	_check(paracetamol.get("source_record_id", "") == "paracetamol_500_tablet"
		and ors.get("source_record_id", "") == "oral_rehydration_salts_sachet"
		and "No dose rule" in str(paracetamol.get("standard_adult_dose", "")),
		"paracetamol and ORS entries use in-repository records without inventing a fixed dose")
	var defensive_copy: Dictionary = drugs[0]
	defensive_copy["generic_name"] = "MUTATED"
	_check(FormularyDatabaseScript.get_drug_by_id("amoxicillin")["generic_name"] == "Amoxicillin",
		"formulary callers cannot mutate the shared reference dataset")


func test_formulary_overlay_modes_and_pause() -> void:
	var packed := load("res://scenes/ui/formulary_overlay.tscn") as PackedScene
	var overlay := packed.instantiate() as CanvasLayer
	root.add_child(overlay)
	await process_frame
	await process_frame
	var search := overlay.find_child("SearchField", true, false) as LineEdit
	var rows := overlay.find_child("DrugRows", true, false) as VBoxContainer
	var count_badge := overlay.find_child("DrugCountBadge", true, false) as Control
	var count_label := count_badge.find_child("BadgeLabel", true, false) as Label \
		if count_badge != null else null
	var tabs := overlay.find_child("ModeTabs", true, false) as HBoxContainer
	var hero := overlay.find_child("SelectedDrugHero", true, false) as Control
	var dosing_grid := overlay.find_child("DosingGrid", true, false) as GridContainer
	var detail_row := overlay.find_child("SafetyInteractionsCounseling", true, false) as HBoxContainer
	var formulary_action_has_f := false
	if InputMap.has_action("toggle_formulary"):
		for event in InputMap.action_get_events("toggle_formulary"):
			if event is InputEventKey and ((event as InputEventKey).keycode == KEY_F
					or (event as InputEventKey).physical_keycode == KEY_F):
				formulary_action_has_f = true
	_check(formulary_action_has_f,
		"Formulary registers the toggle_formulary F action if it was missing")
	_check(overlay.call("is_open") and search != null
		and root.gui_get_focus_owner() == search,
		"standalone formulary opens and focuses its live search")
	_check(overlay.find_child("HubTitle", true, false) != null
		and (overlay.find_child("HubTitle", true, false) as Label).text == "PPS PHARMACY HUB"
		and tabs != null and (overlay.get("_mode_buttons") as Array).size() == 4,
		"top strip shows PPS Pharmacy Hub and four selectable tabs")
	_check(hero != null and dosing_grid != null and dosing_grid.get_child_count() == 3
		and detail_row != null and detail_row.get_child_count() == 3,
		"selected medicine renders the three-row Bento hero, three dosing KPIs, and safety trio")
	var medicine_status := overlay.find_child("BrandNames", true, false) as Label
	_check(medicine_status != null
		and medicine_status.text.ends_with("DRAFT • PENDING REVIEW"),
		"unlinked formulary entries default to a pending draft status")
	var paracetamol_entry := FormularyDatabaseScript.get_drug_by_id("paracetamol_500_tablet")
	_check(str(overlay.call("_medicine_review_status", paracetamol_entry))
		== "SOURCE CHECKED • DRAFT",
		"source-checked medicine data is shown as a draft awaiting clinical review")
	var pending_with_reviewer := {
		"status": "source_checked", "needs_review": true,
		"reviewed_by": "Test Pharmacist", "date_checked": "2026-12-06",
	}
	_check(str(overlay.call("_format_medicine_review_status", pending_with_reviewer))
		== "SOURCE CHECKED • DRAFT",
		"pending-review records hide reviewer and check-date metadata")
	var draft_with_metadata := {
		"status": "draft", "needs_review": true,
		"reviewed_by": "Test Pharmacist", "date_checked": "2026-12-06",
	}
	_check(str(overlay.call("_format_medicine_review_status", draft_with_metadata))
		== "DRAFT • PENDING REVIEW",
		"draft records without a source check stay pending and hide reviewer metadata")
	var reviewed_without_reviewer := {
		"status": "clinically_reviewed", "needs_review": false,
		"reviewed_by": null, "date_checked": "2026-12-06",
	}
	_check(str(overlay.call("_format_medicine_review_status", reviewed_without_reviewer))
		== "REVIEW STATUS NOT RECORDED",
		"check dates are hidden when a non-pending record has no named reviewer")
	var reviewed_record := {
		"status": "clinically_reviewed", "needs_review": false,
		"reviewed_by": "Test Pharmacist", "date_checked": "2026-12-06",
	}
	_check(str(overlay.call("_format_medicine_review_status", reviewed_record))
		== "CLINICALLY REVIEWED BY Test Pharmacist • 2026-12-06",
		"reviewer and date appear only for a non-pending, named review")
	var index_pane := overlay.find_child("DrugIndexPane", true, false) as Control
	var detail_pane := overlay.find_child("MonographPane", true, false) as Control
	_check(index_pane != null and detail_pane != null
		and is_equal_approx(index_pane.size_flags_stretch_ratio, 0.32)
		and is_equal_approx(detail_pane.size_flags_stretch_ratio, 0.68),
		"formulary dashboard uses the 32 percent and 68 percent pane split")
	var class_badge := overlay.find_child("DrugClassBadge", true, false) as Control
	var class_text := class_badge.find_child("BadgeLabel", true, false) as Label \
		if class_badge != null else null
	_check(class_text != null and class_text.autowrap_mode == TextServer.AUTOWRAP_OFF,
		"drug-class labels never squeeze into letter-by-letter vertical wrapping")
	_check(_horizontal_label_guardrail_passes(overlay),
		"every wrapped label inside every HBox expands with a positive minimum width")
	_check(overlay.find_child("STGReferenceTag", true, false) != null
		and overlay.find_child("NHISReferenceTag", true, false) != null,
		"selected-medicine hero carries Ghana STG index and NHIS 2025 reference tags")
	var career_stats := overlay.find_child("CareerLiveStats", true, false) as Control
	_check(career_stats != null and career_stats.visible,
		"top strip displays saved career rank and available live career statistics")

	search.text = "Nurofen"
	search.emit_signal("text_changed", "Nurofen")
	await process_frame
	_check(rows.get_child_count() == 1 and rows.get_child(0).name == "DrugRow_ibuprofen"
		and overlay.get("_selected_drug_id") == "ibuprofen",
		"formulary search filters brand names live and selects the match")
	_check(count_label != null and count_label.text == "01 RESULTS",
		"medicine results badge reflects the live filtered search count")
	_check(overlay.find_child("CommonSideEffects", true, false) != null
		and overlay.find_child("Patient Counseling Points", true, false) != null,
		"monographs display common effects and patient counseling callouts")
	search.text = ""
	search.emit_signal("text_changed", "")
	overlay.call("_on_category_pressed", "ANTIBIOTICS")
	_check(rows.get_child_count() == 2,
		"quick category pills filter the monograph list")
	_check(count_label != null and count_label.text == "02 RESULTS",
		"medicine results badge updates to the selected category count")
	var down_key := InputEventKey.new()
	down_key.keycode = KEY_DOWN
	down_key.physical_keycode = KEY_DOWN
	down_key.pressed = true
	overlay.call("_input", down_key)
	_check(overlay.get("_selected_drug_id") == "azithromycin",
		"arrow keys select a drug while search retains focus")
	_check(_horizontal_label_guardrail_passes(overlay),
		"horizontal typography guardrail survives live search and category rerender")

	var checker_tab := overlay.find_child("InteractionCheckerTab", true, false) as Button
	checker_tab.emit_signal("pressed")
	await process_frame
	var major_alert := overlay.find_child("Alert_warfarin_ibuprofen", true, false) as Control
	var severity_badge := major_alert.find_child("BadgeLabel", true, false) as Label \
		if major_alert != null else null
	_check(overlay.get("_mode_index") == 1 and major_alert != null
		and severity_badge != null and severity_badge.text == "MAJOR",
		"interaction checker renders a color-coded major Warfarin + Ibuprofen alert")
	var summary := major_alert.find_child("MechanismSummary", true, false) as Label \
		if major_alert != null else null
	_check(summary != null and "bleeding" in summary.text.to_lower(),
		"interaction alert includes the mechanism summary and management guidance")
	overlay.call("_on_clear_regimen_pressed")
	overlay.call("_add_regimen_drug", "amoxicillin")
	overlay.call("_add_regimen_drug", "methotrexate")
	var amoxicillin_pair := overlay.find_child("Alert_amoxicillin_methotrexate", true, false) as Control
	var pair_badge := amoxicillin_pair.find_child("BadgeLabel", true, false) as Label \
		if amoxicillin_pair != null else null
	_check(pair_badge != null and pair_badge.text == "MODERATE"
		and "renal clearance" in str(amoxicillin_pair.find_child("MechanismSummary", true, false).get("text")).to_lower(),
		"interaction checker renders the existing Amoxicillin + Methotrexate moderate alert")
	overlay.call("_on_clear_regimen_pressed")
	for drug_id in ["amoxicillin", "methotrexate", "warfarin", "ibuprofen"]:
		overlay.call("_add_regimen_drug", drug_id)
	overlay.call("_add_regimen_drug", "salbutamol")
	_check((overlay.get("_regimen_ids") as Array).size() == 4
		and overlay.find_child("Alert_warfarin_ibuprofen", true, false) != null,
		"checker evaluates four distinct medicines and rejects a fifth")
	overlay.call("_on_clear_regimen_pressed")
	overlay.call("_add_regimen_drug", "amoxicillin")
	overlay.call("_add_regimen_drug", "salbutamol")
	var no_pair_alert := overlay.find_child("Alert_amoxicillin_salbutamol", true, false) as Control
	var safe_badge := no_pair_alert.find_child("BadgeLabel", true, false) as Label \
		if no_pair_alert != null else null
	var qualification := no_pair_alert.find_child("SafeQualification", true, false) as Label \
		if no_pair_alert != null else null
	_check(safe_badge != null and safe_badge.text == "SAFE*"
		and qualification != null and "not a clinical safety determination" in qualification.text.to_lower(),
		"unlisted pairs receive a qualified SAFE* status, never an unqualified safety claim")

	search.release_focus()
	var q_key := InputEventKey.new()
	q_key.keycode = KEY_Q
	q_key.physical_keycode = KEY_Q
	q_key.pressed = true
	overlay.call("_input", q_key)
	var e_key := InputEventKey.new()
	e_key.keycode = KEY_E
	e_key.physical_keycode = KEY_E
	e_key.pressed = true
	overlay.call("_input", e_key)
	_check(overlay.get("_tab_index") == 1 and overlay.get("_mode_index") == 1,
		"Q and E switch the four formulary tabs from the keyboard")
	overlay.call("_set_tab", 2)
	await process_frame
	_check((overlay.find_child("GhanaGuidance", true, false) as Control).visible
		and overlay.find_child("STGTopicList", true, false) != null
		and overlay.find_child("NHISCoverageCaution", true, false) != null,
		"Ghana STG and NHIS tab renders repository-backed references and scope limits")
	overlay.call("_set_tab", 3)
	_check(overlay.get("_tab_index") == 3
		and (overlay.find_child("DrugMonographs", true, false) as Control).visible,
		"Counselling tab keeps the selected medicine and focuses its counselling card")
	_check(_horizontal_label_guardrail_passes(overlay),
		"horizontal typography guardrail also holds in checker and Ghana guidance views")
	overlay.call("close_formulary")
	_check(not overlay.call("is_open"), "formulary exposes a clean close action")
	overlay.free()

	var paused_overlay := packed.instantiate() as CanvasLayer
	paused_overlay.set("open_on_ready", false)
	paused_overlay.set("pause_tree_on_open", true)
	paused_overlay.set("demo_regimen_on_ready", false)
	root.add_child(paused_overlay)
	paused_overlay.call("open_formulary")
	_check(root.get_tree().paused, "gameplay formulary can pause the scene tree while open")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	paused_overlay.call("_input", escape)
	_check(not root.get_tree().paused and not paused_overlay.call("is_open"),
		"Escape closes the formulary and restores the previous pause state")
	paused_overlay.free()


func _horizontal_label_guardrail_passes(node: Node, inside_hbox: bool = false) -> bool:
	var in_horizontal_row := inside_hbox or node is HBoxContainer
	if node is Label and in_horizontal_row:
		var label := node as Label
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			var expands := (label.size_flags_horizontal & Control.SIZE_EXPAND) != 0
			if not expands or label.custom_minimum_size.x <= 0.0:
				return false
	for child in node.get_children():
		if not _horizontal_label_guardrail_passes(child, in_horizontal_row):
			return false
	return true


func test_main_menu_formulary_button() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	var button := menu.get_node("FormularyButton") as Button
	button.emit_signal("pressed")
	await process_frame
	var overlay := menu.get_node_or_null("FormularyOverlay") as CanvasLayer
	_check(overlay != null and overlay.call("is_open")
		and not root.get_tree().paused and menu.get_parent() == root,
		"FORMULARY opens as a modal above the main menu without a scene transition")
	if overlay != null:
		overlay.call("close_formulary")
	await process_frame
	_check(menu.get_parent() == root and menu.get_node_or_null("FormularyOverlay") == null
		and not root.get_tree().paused,
		"closing the menu formulary returns cleanly to the main menu")
	menu.free()


func test_shift_hud_formulary_flow() -> void:
	var hud := (load("res://scenes/ui/shift_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	hud.call("load_prescription", {"drug_name": "Warfarin"})
	var f_key := InputEventKey.new()
	f_key.keycode = KEY_F
	f_key.physical_keycode = KEY_F
	f_key.pressed = true
	hud.call("_input", f_key)
	await process_frame
	var overlay := hud.get_node_or_null("FormularyOverlay") as CanvasLayer
	_check(overlay != null and overlay.call("is_open") and root.get_tree().paused,
		"F opens the formulary during a shift and pauses gameplay input")
	if overlay != null:
		_check(overlay.get("_selected_drug_id") == "warfarin"
			and "Warfarin" in (overlay.find_child("SearchField", true, false) as LineEdit).text,
			"shift formulary seeds search and checker from the loaded prescription")
		(overlay.find_child("LoadCurrentShiftRx", true, false) as Button).emit_signal("pressed")
		_check(overlay.get("_regimen_ids") == ["warfarin"],
			"Load Current Shift Rx uses the active shift prescription hook")
		hud.call("_input", f_key)
	_check(not root.get_tree().paused,
		"F closes the shift formulary and resumes gameplay cleanly")
	await process_frame
	hud.free()


func test_play_scene_uses_compatible_shift_hud() -> void:
	var play := FileAccess.get_file_as_string("res://scenes/gameplay/pharmacy_play.tscn")
	var shift_script := FileAccess.get_file_as_string("res://scripts/ui/shift_hud.gd")
	var station_script := FileAccess.get_file_as_string("res://scripts/gameplay/prescription_station_controller.gd")
	var save_script := FileAccess.get_file_as_string("res://scripts/autoload/save_manager.gd")
	var progression_script := FileAccess.get_file_as_string("res://scripts/progression/career_progression.gd")
	var medication_script := FileAccess.get_file_as_string("res://scripts/gameplay/interactable_medication.gd")
	var session := FileAccess.get_file_as_string("res://scripts/gameplay/play_session.gd")
	_check('path="res://scenes/ui/shift_hud.tscn" id="11_hud"' in play
		and '[node name="Hud" parent="." instance=ExtResource("11_hud")]' in play
		and "standalone_preview = false" in play
		and "external_pause_owner = true" in play,
		"production shift replaces its HUD in-place without changing the Hud node path")
	_check('path="res://scripts/gameplay/prescription_station_controller.gd" id="19_station"' in play
		and '[node name="PrescriptionStation" type="Node3D" parent="."]' in play
		and "class_name PrescriptionStationController" in station_script
		and "class_name InteractableMedication" in medication_script,
		"the production 3D pharmacy scene wires the modular prescription station")
	_check('func increment_daily_goal(goal_id: String, amount: int = 1) -> Dictionary' in save_script
		and 'func award_bonus_xp(amount: int, source: String = "bonus", award_id: String = "") -> Dictionary' in progression_script,
		"SaveManager increments persisted objectives and CareerProgression owns bonus Clinical XP")
	_check('_increment_daily_goal("verify_rx")' in station_script
		and '_increment_daily_goal("catch_traps")' in station_script
		and '_increment_daily_goal("high_safety_shift")' in station_script
		and '_is_allergy_or_interaction_trap(active_case)' in station_script,
		"valid dispensings, allergy/interaction flags and shift completion update the matching goals")
	_check('func _shift_safety_percent() -> float:' in station_script
		and 'safety_percent >= 90.0' in station_script
		and '"safety_percent": _shift_safety_percent()' in station_script
		and 'func _show_daily_goal_toast(' in station_script,
		"high-safety goal uses a separate case-level metric and sends a ShiftHUD toast")
	_check('signal dispense_submitted(rx_id: String, checklist_state: Dictionary)' in shift_script
		and 'signal issue_flagged(rx_id: String)' in shift_script
		and 'func open_formulary_for_drug(drug_id: String)' in shift_script,
		"ShiftHUD exposes prescription signals and a bottle-focused Formulary route")
	_check('ExtResource("12_pause")' in play and "$PauseMenu" in session
		and 'connect("menu_requested"' in session,
		"production retains its existing PauseMenu and menu signal route")
	for method_name in ["set_encounter", "set_shift", "set_patient_prompt", "set_perspective",
			"set_objective", "clear_objective", "show_feedback"]:
		_check(("func %s(" % method_name) in shift_script,
			"ShiftHUD preserves the existing Hud.%s hook" % method_name)
	for signal_name in ["menu_requested", "perspective_requested", "patient_prompt_requested"]:
		_check(("signal %s()" % signal_name) in shift_script,
			"ShiftHUD preserves the existing %s signal" % signal_name)


func test_hud_reference_state() -> void:
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	hud.call("set_encounter", 1, "Community pharmacy practice", "Take the patient's history")
	hud.call("set_shift", 1, 0.25)
	hud.call("set_patient_prompt", true, "Ama Serwaa")
	var objective := hud.get_node("Root/ObjectivePanel") as Control
	var prompt := hud.get_node("Root/PatientPrompt") as Button
	var progress := hud.get_node("Root/ShiftPanel/ShiftProgress") as ProgressBar
	_check(objective.visible and "Take the patient's history" in (
		hud.get_node("Root/ObjectivePanel/ObjectiveRow/ObjectiveText") as Label).text,
		"HUD shows the selected patient's history objective")
	_check(is_equal_approx(progress.value, 25.0),
		"HUD shift progress uses the queue's 0–1 value")
	_check(prompt.visible and "AMA SERWAA" in prompt.text,
		"HUD shows a patient-specific speak action")
	_check(prompt.get_combined_minimum_size().y >= 44.0,
		"the patient speak action keeps a 44 px target")
	hud.call("set_patient_prompt", false)
	_check(not prompt.visible, "HUD hides the speak action when no patient is ready")
	hud.free()


func test_hud_legend_lists_every_binding() -> void:
	var packed := load("res://scenes/ui/hud.tscn") as PackedScene
	var hud := packed.instantiate()
	root.add_child(hud)
	var panel := hud.get_node("Root/ControlsPanel") as Control
	var rows := panel.find_children("*", "Label", true, false)
	var legend := ""
	for row in rows:
		legend += (row as Label).text + "\n"
	# One clipped line cannot hold every binding, so the legend has to wrap onto
	# rows; a subset is worse than nothing because the player assumes the rest do
	# not exist.
	_check(rows.size() >= 2, "the controls legend wraps instead of clipping")
	# Jump is deliberately off in this scene (jump_velocity 0), so the legend must
	# not advertise it: a binding listed but dead is worse than one omitted.
	for key in ["W A S D", "Mouse", "Shift", "Wheel", "Q", "P", "V", "C", "R", "Esc"]:
		_check(key in legend, "the controls legend names the %s binding" % key)
	_check("Sit" in legend and "Stand" in legend,
		"the controls legend says how to sit down and get up")
	_check(not ("Jump" in legend) and not ("Space" in legend),
		"the controls legend does not advertise the disabled jump")
	hud.free()


func test_patient_console_is_a_bottom_panel() -> void:
	# The consultation reference uses a wide, bottom-anchored dialogue surface,
	# not the old narrow right-hand card. Use a real game viewport so the test
	# checks the delivered geometry rather than Godot's headless 64 px default.
	var previous_size := root.size
	var previous_scale_factor := root.content_scale_factor
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var console := CanvasLayer.new()
	console.set_script(load("res://scripts/ui/patient_console.gd"))
	root.add_child(console)
	await process_frame
	await process_frame
	var panel := console.get_node_or_null("Root/Panel") as Control
	_check(panel != null, "the patient console builds a bottom panel")
	if panel == null:
		console.free()
		root.content_scale_factor = previous_scale_factor
		root.size = previous_size
		return
	_check(not console.visible, "the console does not cover the room until it is opened")
	_check(is_equal_approx(panel.anchor_left, 0.5) and is_equal_approx(panel.anchor_right, 0.5)
		and is_equal_approx(panel.anchor_top, 1.0) and is_equal_approx(panel.anchor_bottom, 1.0),
		"the panel is centred on the bottom edge")
	_check(panel.size.x >= 1000.0 and panel.size.x <= 1120.0,
		"the bottom panel uses the wide reference layout (%.0f px)" % panel.size.x)
	_check(is_equal_approx(panel.size.y, 370.0),
		"the panel keeps its bounded height (%.0f px)" % panel.size.y)
	_check(panel.position.y >= 0.0 and panel.position.y + panel.size.y <= root.size.y,
		"the panel stays inside the viewport")
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(style != null and style.corner_radius_top_left >= 12
		and style.border_color.a > 0.2,
		"the panel is rounded with a visible keyline")
	_check(style != null and style.border_width_top >= 3 and style.border_width_left >= 3,
		"the panel carries a gold edge")
	_check(console.get_node_or_null("Root/Scrim") != null,
		"a bottom vignette sits behind the panel for text contrast")
	_check(console.get_node_or_null("Root/Panel/Margin/Column/Header/Titles/Eyebrow") != null,
		"the panel labels its own mode")
	_check(console.get_node_or_null("Root/Panel/Margin/Column/Body/Choices") != null,
		"questions have a dedicated column beside the transcript")
	var call_button := console.get_node_or_null(
		"Root/Panel/Margin/Column/Body/Dialogue/Reception/Call") as Button
	_check(call_button != null and call_button.get_combined_minimum_size().y >= 44.0,
		"the call button keeps the 44 px target")
	console.free()
	root.content_scale_factor = previous_scale_factor
	root.size = previous_size


func test_patient_console_current_patient() -> void:
	var console := CanvasLayer.new()
	console.set_script(load("res://scripts/ui/patient_console.gd"))
	root.add_child(console)
	await process_frame
	var engine := Node.new()
	engine.set_script(load("res://scripts/dialogue/dialogue_engine.gd"))
	root.add_child(engine)
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://data/scenarios/records/scn_headache_adult.json")) as Dictionary
	var load_error: String = engine.call("load_scenario", doc)
	_check(load_error == "", "the console regression uses a valid real scenario")
	if load_error != "":
		engine.free()
		console.free()
		return
	var session := Node.new()
	session.set_script(load("res://scripts/patient/patient_session.gd"))
	session.set("engine", engine)
	root.add_child(session)
	session.call("place_waiting", Vector3.ZERO)
	session.call("begin_consultation")
	console.call("_on_ready_to_serve", session)
	_check(console.get("_pending_session") == session,
		"patient readiness arms the console without opening it")
	_check(not console.visible, "patient readiness does not steal the room view")
	var opened: bool = console.call("open_current")
	_check(opened and console.visible and console.get("_session") == session,
		"open_current opens the ready patient's real consultation")
	console.call("dismiss")
	_check(not console.visible, "dismissing the card returns to the room")
	var reopened: bool = console.call("open_current")
	_check(reopened and console.visible and console.get("_session") == session,
		"open_current reopens the same live consultation")
	console.call("dismiss")
	session.free()
	engine.free()
	console.free()


func test_the_third_person_camera_is_reachable_and_never_inside_the_body() -> void:
	# "Which button does that" is a UI bug in its own right: the legend said "View".
	var hud := FileAccess.get_file_as_string("res://scenes/ui/hud.tscn")
	_check("V  1st/3rd" in hud, "the legend spells V out as first/third person")
	var project := FileAccess.get_file_as_string("res://project.godot")
	var at := project.find("toggle_perspective={")
	var block := project.substr(at, 400) if at >= 0 else ""
	_check('"physical_keycode":86' in block, "V is bound to the perspective toggle")
	var rig := FileAccess.get_file_as_string("res://scripts/player/camera_rig.gd")
	var player := FileAccess.get_file_as_string("res://scripts/player/player.gd")
	_check("func toggle_perspective()" in rig and "perspective_changed.emit" in rig,
		"the rig owns the switch and announces it")
	_check("perspective_toggled.connect" in player,
		"the router's V signal reaches the rig")
	_check("boom_collapsed" in rig and "is_boom_collapsed" in player,
		"a camera pushed inside the body hides the body instead of drawing its inside")
	_check("start_first_person = false" in FileAccess.get_file_as_string(
		"res://scenes/player/player.tscn"),
		"the room starts in third person, so V is the way back to first")


func test_pharmacy_ambience_has_an_explicit_owner_and_control() -> void:
	# Legacy AudioKit remains opt-in; title and play-session scenes use
	# PharmacyAudio's generated room bed with explicit lifecycle boundaries.
	var kit := FileAccess.get_file_as_string("res://scripts/audio/audio_kit.gd")
	_check('if ambience_key != "":' in kit,
		"legacy AudioKit only plays ambience when a scene asks for a key")
	var session := FileAccess.get_file_as_string("res://scripts/gameplay/play_session.gd")
	_check("start_pharmacy_ambience" in session and "stop_pharmacy_ambience" in session,
		"pharmacy room tone follows the active play-session lifecycle")
	var manager := FileAccess.get_file_as_string("res://scripts/audio/audio_manager.gd")
	_check("func start_pharmacy_ambience()" in manager
		and "func stop_pharmacy_ambience()" in manager,
		"the generated pharmacy ambience has explicit lifecycle methods")
	var settings := FileAccess.get_file_as_string("res://scenes/ui/settings_menu.tscn")
	_check("AmbienceRow" in settings and "AmbienceSlider" in settings,
		"settings exposes the active ambience bus level")


func test_the_supplied_soundtrack_is_present_and_in_order() -> void:
	# The three delivered tracks replaced the generated theme. Godot cannot import
	# .m4a/.aac, so they arrive as Ogg Vorbis; a delivery that silently fails to
	# import is a silent first screen with no error a player can report.
	var tracks := ["GEN Z III", "MANDY", "SOLIDAD"]
	var names := PackedStringArray()
	for track in tracks:
		var ogg := "res://assets/audio/music/%s.ogg" % track
		_check(FileAccess.file_exists(ogg), "%s.ogg is in the music folder" % track)
		_check(FileAccess.file_exists(ogg + ".import"),
			"%s.ogg has an import file, so a build sees it" % track)
		names.append("%s.ogg" % track)
	# The director sorts the folder; that sort decides the running order, so it is
	# asserted here rather than assumed.
	var expected := PackedStringArray(tracks)
	var sorted_names := PackedStringArray()
	names.sort()
	for name in names:
		sorted_names.append(name.get_basename())
	_check(sorted_names == expected,
		"alphabetical order is GEN Z III, MANDY, SOLIDAD")
	# The register is the record of where this music came from. A supplied track with
	# no copyright line is a track nobody can prove may be used, so the rule the docs
	# state is checked by machine instead of by memory.
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/audio/AUDIO_REGISTER.json"))
	_check(parsed is Dictionary, "the audio register parses as JSON")
	var supplied: Array = (parsed as Dictionary).get("supplied_music", []) if parsed is Dictionary else []
	_check(supplied.size() >= 3, "the register lists every supplied track")
	for entry in supplied:
		var track: Dictionary = entry
		_check(str(track.get("title", "")) != "" and str(track.get("copyright", "")) != "",
			"%s records a title and a copyright line" % str(track.get("file", "?")))


func test_the_generated_theme_plays_until_a_supplied_one_lands() -> void:
	var director := FileAccess.get_file_as_string("res://scripts/audio/music_director.gd")
	_check('const FALLBACK_DIR := "res://assets/audio/music/fallback"' in director,
		"the fallback folder is declared, not hard-coded twice")
	_check("var supplied := _scan(MUSIC_DIR)" in director
		and "if not supplied.is_empty():" in director,
		"a supplied track wins over the generated fallback")
	var ogg := "res://assets/audio/music/fallback/menu_theme.ogg"
	_check(FileAccess.file_exists(ogg),
		"the generated theme is present, so the first screen is not silent")
	_check(FileAccess.file_exists(ogg + ".import"),
		"the theme has an import file, so a build can see it without an editor pass")
	_check("loop=true" in FileAccess.get_file_as_string(ogg + ".import"),
		"the fallback loops in the stream itself; it is written to join without a seam")


func test_dialogue_is_spoken_in_two_voices_and_stops_with_the_card() -> void:
	var path := "res://scripts/audio/speech.gd"
	_check(ResourceLoader.exists(path), "the speech script exists")
	var source := FileAccess.get_file_as_string(path)
	var project := FileAccess.get_file_as_string("res://project.godot")
	_check('Speech="*res://scripts/audio/speech.gd"' in project,
		"speech is an autoload, so it survives the scene it is spoken in")
	_check("DisplayServer.tts_speak" in source and "DisplayServer.tts_get_voices" in source,
		"speech goes through the operating system's synthesiser")
	# Two speakers must not sound alike: either two installed voices, or one voice
	# with a pitch/rate difference.
	var pharmacist := _speech_number(source, "SPEAKER_PHARMACIST")
	var patient := _speech_number(source, "SPEAKER_PATIENT")
	_check(pharmacist > 0.0 and patient > 0.0 and not is_equal_approx(pharmacist, patient),
		"the two speakers are given different pitch values (%.2f vs %.2f)" % [pharmacist, patient])
	_check("func stop()" in source and "tts_stop" in source,
		"there is a way to stop talking")
	_check("is_bus_mute" in source,
		"speech follows the game's Mute, because OS speech bypasses the buses")
	var console := FileAccess.get_file_as_string("res://scripts/ui/patient_console.gd")
	# The card must not name the autoload directly: a project opened before the
	# autoload was registered refuses to parse `Speech.x()` and the whole card fails
	# to load — which is what happened, and it cost the console, not just the voice.
	_check("Speech." not in console,
		"the card resolves speech by path, so it parses before the autoload is known")
	_check("SpeechScript.new()" in console and "/root/Speech" in console,
		"the card stands a voice node up itself if the autoload is missing")
	_check('speech.call("patient_says", opening' in console,
		"the opening line is spoken as the card arrives")
	_check('voice.call("pharmacist_says", asked' in console
		and 'voice.call("patient_says", answer' in console,
		"the question and the answer are spoken by their own speakers, in that order")
	_check(console.count("_silence()") >= 4,
		"closing the card, dismissing it and leaving the scene all stop the voice")
	# A machine with no synthesiser must go quiet, not wedge.
	var speech: Node = load(path).new()
	root.add_child(speech)
	speech.call("pharmacist_says", "How can I help you today?")
	speech.call("patient_says", "I have had a headache for three days.")
	if bool(speech.call("has_voices")):
		_check(int(speech.call("queued_lines")) <= 2,
			"at most the question and its answer are queued")
	else:
		_check(int(speech.call("queued_lines")) == 0,
			"no synthesiser: nothing is queued and nothing waits forever")
	speech.call("stop")
	_check(not bool(speech.call("is_speaking")), "stop() ends the consultation's voice")
	speech.free()


## First number after "KEY: " in a source file, or 0.0 when absent.
func _speech_number(source: String, key: String) -> float:
	var at := source.find(key + ": ")
	if at < 0:
		return 0.0
	var tail := source.substr(at + key.length() + 2, 8)
	return float(tail.split(",")[0].strip_edges())


func test_music_starts_with_the_first_screen() -> void:
	# The bed is one autoload, so it starts before any screen asks for it and
	# survives scene changes without restarting its loop.
	var path := "res://scripts/audio/music_director.gd"
	_check(ResourceLoader.exists(path), "the music director script exists")
	var source := FileAccess.get_file_as_string(path)
	var project := FileAccess.get_file_as_string("res://project.godot")
	_check('Music="*res://scripts/audio/music_director.gd"' in project,
		"the music director is registered as an autoload")
	_check("func _ready()" in source and "_play()" in source,
		"the director starts the theme itself, not the first menu")
	# The rule is written as an allow-list of menu scenes: a deny-list ("not
	# gameplay") gives music to every scene added later, and a room with a
	# soundtrack is exactly what the GDD forbids.
	_check('const MENU_PREFIX := "res://scenes/ui/"' in source,
		"the theme is restricted to menu scenes, not excluded from gameplay")
	# A single track would still be a soundtrack; three supplied pieces need the
	# list, and the list is what "add this song too" becomes.
	_check("func load_tracks()" in source and "_on_finished" in source,
		"the soundtrack is a playlist that advances on each finished track")
	_check("names.sort()" in source,
		"the playlist order is deterministic, not the folder's listing order")
	_check(DirAccess.dir_exists_absolute("res://assets/audio/music"),
		"the music folder exists, so a delivered track has a home")
	_check("push_warning" in source,
		"a missing track warns instead of failing the boot")


func test_play_scene_starts_the_pharmacist_behind_the_counter() -> void:
	var play := FileAccess.get_file_as_string("res://scenes/gameplay/pharmacy_play.tscn")
	var env := FileAccess.get_file_as_string("res://scenes/environment/pharmacy_environment.tscn")
	_check('default_spawn_id = "behind counter"' in play,
		"the play scene starts the player behind the counter")
	_check('start_spawn_id = "behind counter"' in play,
		"the player rig agrees with the scene's spawn id")
	_check('metadata/spawn_id = "behind counter"' in env,
		"the environment defines the behind-counter spawn the scene asks for")
	var project := FileAccess.get_file_as_string("res://project.godot")
	var at := project.find("camera_reset={")
	var reset_block := project.substr(at, 500) if at >= 0 else ""
	# C was bound to both shoulder swap and camera reset, so reset never fired.
	_check('"physical_keycode":82' in reset_block,
		"camera reset is bound to R and no longer collides with shoulder swap")


func test_selected_pharmacist_spawns_in_gameplay() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	if player_scene == null:
		_check(false, "the playable pharmacist scene loads")
		return
	var player := player_scene.instantiate() as Node3D
	root.add_child(player)
	await process_frame
	var save_manager := root.get_node_or_null("SaveManager")
	var profile: Dictionary = save_manager.call("get_profile") if save_manager != null else {}
	var selected_id := PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	var model := player.get_node_or_null("Body/Visual/ModelSlot/Model") as Node3D
	var visual := player.get_node_or_null("Body/Visual")
	var model_animations := model.find_children("*", "AnimationPlayer", true, false) if model != null else []
	var model_animation := model_animations[0] as AnimationPlayer \
		if not model_animations.is_empty() else null
	var bound_animation := visual.get("_anim") as AnimationPlayer if visual != null else null
	var expected_model_path := PharmacistCharacterCatalog.model_path_for_id(selected_id)
	_check(model != null and str(model.get_meta("character_id", "")) == selected_id
		and model.scene_file_path == expected_model_path
		and model_animation != null and bound_animation == model_animation
		and bound_animation.is_playing(),
		"the saved pharmacist model spawns with its own AnimationPlayer bound and idle")
	player.free()
	await process_frame


func test_escape_is_owned_by_one_node_in_play() -> void:
	var session := FileAccess.get_file_as_string("res://scripts/gameplay/play_session.gd")
	var settings := FileAccess.get_file_as_string("res://scripts/ui/player_settings.gd")
	var pause := FileAccess.get_file_as_string("res://scripts/ui/pause_menu.gd")
	# The defect, twice over: first no play-scene script read "pause", so Escape did
	# nothing; then four siblings (three cards and the patient console) read it
	# unconditionally and marked it handled before the scene could. Escape has one
	# owner again.
	_check('is_action_pressed("pause")' in session and "_route_escape" in session,
		"the play scene routes Escape to the pause menu")
	_check("func _unhandled_input" not in settings,
		"the settings overlay leaves Escape to the one owner that can reopen the menu")
	_check("func is_open()" in pause, "the pause menu reports whether it is open")
	# The cards may close on Escape, but only while they are up.
	for path in ["res://scripts/ui/inventory_panel.gd",
			"res://scripts/ui/measurements_card.gd",
			"res://scripts/ui/medicine_info.gd"]:
		var card := FileAccess.get_file_as_string(path)
		_check('if _panel.visible and event.is_action_pressed("pause")' in card,
			"%s only claims Escape while it is open" % path.get_file())
	# The patient card is a permanent fixture of the room, so its CanvasLayer is
	# visible almost always; claiming Escape there would mean the menu never opens.
	var console_source := FileAccess.get_file_as_string("res://scripts/ui/patient_console.gd")
	_check("is_action_pressed" not in console_source,
		"the patient card leaves Escape alone and closes on P")
	_check('settings_requested' in pause and 'func _on_pause_settings_requested' in session,
		"the pause menu hands the settings overlay its camera state")


func test_mouse_capture_follows_the_engine_state() -> void:
	var router := FileAccess.get_file_as_string("res://scripts/player/input_router.gd")
	# The defect: a local flag said "captured" while the engine had released the
	# cursor, so look input was swallowed and the first click did nothing.
	_check("Input.mouse_mode == Input.MOUSE_MODE_CAPTURED" in router,
		"mouse look asks the engine whether the cursor is captured")
	_check("if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:" in router,
		"a click with the cursor loose takes it back instead of being eaten")
	_check("NOTIFICATION_WM_WINDOW_FOCUS_IN" in router,
		"returning to the window reclaims the cursor")


func test_pause_menu_opens_without_router() -> void:
	var packed: PackedScene = load("res://scenes/ui/pause_menu.tscn")
	var menu := packed.instantiate()
	root.add_child(menu)
	await process_frame
	menu.set("_kit", null)
	var panel := menu.get_node("Panel") as PanelContainer
	var navigation := menu.get_node("Panel/Margin/Bento/VBox") as VBoxContainer
	var telemetry := menu.get_node("Panel/Margin/Bento/ShiftTelemetry") as PanelContainer
	_check(is_equal_approx(panel.size.x, 820.0) and is_equal_approx(panel.size.y, 588.0),
		"pause menu uses the centered 820 × 588 px desktop footprint")
	var resume := navigation.get_node("Resume") as Button
	var pill := resume.get_node("PPSNavigationPill") as Control
	var selection_frame := resume.get_node("FFXVISelectionFrame") as Control
	var row_content := resume.get_node("NavigationContent") as Control
	var panel_style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	var telemetry_style := telemetry.get_theme_stylebox("panel") as StyleBoxFlat
	var panel_sheen := panel.get_node_or_null("PPSLuminousSheen")
	var telemetry_sheen := telemetry.get_node_or_null("PPSLuminousSheen")
	_check(is_equal_approx(pill.offset_right - pill.offset_left, 4.0)
			and is_equal_approx(pill.offset_bottom - pill.offset_top, 34.0)
			and is_zero_approx(pill.self_modulate.a)
			and selection_frame != null and bool(selection_frame.get("frame_only"))
			and row_content != null and row_content.offset_left >= 32.0,
		"pause rows reserve cursor space for the active-only diamond and suppress the legacy pill")
	var row_style := resume.get_theme_stylebox("normal") as StyleBoxFlat
	_check(row_style != null and row_style.border_width_top == 0
			and row_style.border_width_bottom == 0
			and panel_style != null and panel_style.corner_radius_top_left == 5
			and panel_style.shadow_size == 0 and panel_sheen != null
			and telemetry_style != null and telemetry_style.corner_radius_top_left == 5
			and telemetry_sheen != null,
		"pause uses borderless navigation, compact luminous panels, and no heavy modal shadow")
	_check(telemetry.get_node("TelemetryMargin/TelemetryContent/QuickControls") != null,
		"pause menu includes its live shift telemetry and quick-controls column")
	# No bind() call: standalone preview path must not crash.
	menu.open()
	_check(menu.get_node("Panel").visible, "pause menu opens without a router")
	_check(menu.get_node("Scrim").visible, "pause scrim opens with its panel")
	menu.close()
	_check(not menu.get_node("Panel").visible, "pause menu closes")
	_check(not menu.get_node("Scrim").visible, "pause scrim closes with its panel")
	menu.free()


func test_exit_routes_use_confirm_action_modal() -> void:
	var guarded_sources := {
		"live title screen": "res://scripts/ui/live_title_screen.gd",
		"top-level menu": "res://scripts/ui/splash.gd",
		"duty desk": "res://scripts/ui/main_menu.gd",
		"ShiftHUD": "res://scripts/ui/shift_hud.gd",
		"shift summary": "res://scripts/ui/shift_summary_overlay.gd",
		"results screen": "res://scripts/ui/results_screen.gd",
		"pause menu": "res://scripts/ui/pause_menu.gd",
	}
	for surface_name in guarded_sources:
		var source := FileAccess.get_file_as_string(str(guarded_sources[surface_name]))
		_check('ConfirmActionModalScript.present' in source,
			"%s routes exit/return actions through ConfirmActionModal" % surface_name)
	var duty_desk := FileAccess.get_file_as_string(str(guarded_sources["duty desk"]))
	_check("_request_return_to_top_level()" in duty_desk
			and "_close_learning_record_popover()" in duty_desk
			and "_close_daily_goals_popover()" in duty_desk,
		"duty-desk Escape dismisses existing popovers before reaching root confirmation")


func test_confirmation_modal_is_cancel_first_and_reusable() -> void:
	var modal_script := load("res://scripts/ui/confirm_action_modal.gd") as Script
	var modal: Control = modal_script.call("present", root,
		"RETURN TO MAIN MENU?", "Leave the active shift?",
		"UNSAVED · SHIFT PROGRESS MAY BE LOST", "gold", "RETURN TO MENU", "gold")
	await process_frame
	var cancel := modal.get_node("DialogPanel/DialogContent/Actions/CancelAction") as Button
	var confirm := modal.get_node("DialogPanel/DialogContent/Actions/ConfirmAction") as Button
	_check(modal.call("is_open") and modal.visible,
		"reusable action confirmation opens as a blocking modal")
	_check(cancel != null and cancel.has_focus() and cancel.text.contains("CANCEL"),
		"confirmation modal opens with CANCEL focused to prevent accidental acceptance")
	_check(confirm != null and confirm.text == "RETURN TO MENU",
		"confirmation modal uses the caller's action label")
	_check(modal.get_node("DialogPanel/DialogContent/SaveStatusPill/StatusText").text.contains("UNSAVED"),
		"confirmation modal presents the save/status warning pill")
	_check(modal.get_node("DialogPanel/DialogContent/Header/ExitShieldEmblem") != null
			and modal.get_node("GoldCoralEmeraldTopAccent") != null,
		"confirmation modal includes its vector emblem and three-tone accent")
	modal.call("_on_cancel_pressed")
	await create_timer(0.20).timeout
	_check(not is_instance_valid(modal) or not modal.call("is_open"),
		"confirmation modal can be cancelled without accepting")


func test_duty_desk_exit_actions_keep_confirmation_geometry() -> void:
	var original_size := root.size
	var original_scale := root.content_scale_factor
	var original_ui_scale := UiSettings.ui_scale()
	UiSettings.set_ui_scale(1.0)
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.0
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.size = Vector2(1280.0, 720.0)
	await process_frame
	menu.call("_layout_menu")

	var escape_event := InputEventAction.new()
	escape_event.action = "ui_cancel"
	escape_event.pressed = true
	menu.call("_unhandled_input", escape_event)
	await process_frame
	var escape_modal := menu.get("_confirmation") as Control
	var escape_title := escape_modal.get_node_or_null(
		"DialogPanel/DialogContent/Header/HeaderCopy/DialogTitle") as Label \
		if is_instance_valid(escape_modal) else null
	var escape_confirm := escape_modal.get_node_or_null(
		"DialogPanel/DialogContent/Actions/ConfirmAction") as Button \
		if is_instance_valid(escape_modal) else null
	_check(escape_title != null and escape_title.text == "RETURN TO MAIN MENU?"
		and escape_confirm != null and escape_confirm.text == "RETURN TO MENU"
		and _confirmation_has_callback(escape_modal, menu, "_confirm_return_to_top_level"),
		"duty-desk Escape keeps its return-to-title confirmation and destination")
	_check(is_instance_valid(escape_modal) and escape_modal.z_index == 4096,
		"duty-desk confirmation draws above the dashboard's own overlay layers")
	_check(_confirmation_geometry_is_compact(escape_modal, Vector2(root.size)),
		"duty-desk Escape renders a centered 460 × 300 dialog over a viewport-sized scrim")
	var cancel_event := InputEventAction.new()
	cancel_event.action = "ui_cancel"
	cancel_event.pressed = true
	if is_instance_valid(escape_modal):
		escape_modal.call("_input", cancel_event)
	await create_timer(0.20).timeout
	_check(not is_instance_valid(escape_modal) and not bool(menu.get("_transitioning")),
		"Escape dismisses the return confirmation without navigating away")

	var quit_button := menu.get_node("MenuColumn/ExitGame") as Button
	if quit_button != null:
		quit_button.pressed.emit()
	await process_frame
	var quit_modal := menu.get("_confirmation") as Control
	var quit_title := quit_modal.get_node_or_null(
		"DialogPanel/DialogContent/Header/HeaderCopy/DialogTitle") as Label \
		if is_instance_valid(quit_modal) else null
	var quit_confirm := quit_modal.get_node_or_null(
		"DialogPanel/DialogContent/Actions/ConfirmAction") as Button \
		if is_instance_valid(quit_modal) else null
	_check(quit_button != null and quit_title != null and quit_title.text == "QUIT TO DESKTOP?"
		and quit_confirm != null and quit_confirm.text == "QUIT TO DESKTOP"
		and _confirmation_has_callback(quit_modal, menu, "_confirm_quit_to_desktop"),
		"duty-desk Quit keeps its explicit quit confirmation without quitting on the first click")
	_check(_confirmation_geometry_is_compact(quit_modal, Vector2(root.size)),
		"duty-desk Quit renders the same compact confirmation instead of a full-height pane")
	if is_instance_valid(quit_modal):
		quit_modal.call("_on_cancel_pressed")
	await create_timer(0.20).timeout
	menu.free()
	UiSettings.set_ui_scale(original_ui_scale)
	root.size = original_size
	root.content_scale_factor = original_scale


func _confirmation_geometry_is_compact(modal: Control, viewport_size: Vector2) -> bool:
	if not is_instance_valid(modal):
		return false
	var panel := modal.get_node_or_null("DialogPanel") as Control
	var scrim := modal.get_node_or_null("Scrim") as Control
	if panel == null or scrim == null:
		return false
	var modal_rect := modal.get_global_rect()
	var panel_rect := panel.get_global_rect()
	var scrim_rect := scrim.get_global_rect()
	return is_equal_approx(modal_rect.size.x, viewport_size.x) \
		and is_equal_approx(modal_rect.size.y, viewport_size.y) \
		and is_equal_approx(scrim_rect.size.x, viewport_size.x) \
		and is_equal_approx(scrim_rect.size.y, viewport_size.y) \
		and is_equal_approx(panel_rect.size.x, 460.0) \
		and is_equal_approx(panel_rect.size.y, 300.0) \
		and panel_rect.position.x >= 0.0 and panel_rect.position.y >= 0.0 \
		and panel_rect.end.x <= viewport_size.x and panel_rect.end.y <= viewport_size.y


func _confirmation_has_callback(modal: Control, target: Object, method_name: String) -> bool:
	if not is_instance_valid(modal):
		return false
	for connection in modal.get_signal_connection_list("confirmed"):
		var callback: Callable = connection.get("callable", Callable())
		if callback.is_valid() and callback.get_object() == target \
				and callback.get_method() == method_name:
			return true
	return false


func test_results_screen_renders_schema1_assessment() -> void:
	var packed: PackedScene = load("res://scenes/ui/results_screen.tscn")
	var screen: CanvasLayer = packed.instantiate()
	root.add_child(screen)
	var assessment := {
		"schema_version": 1,
		"rubric_id": "pp_wf_rubric_v1",
		"score": {"score": 38.0, "raw": 38.0, "safety_capped": true},
		"feedback": {
			"did_well": [{"criterion_id": "C-01", "text": "Greeted properly"}],
			"missed": [{
				"criterion_id": "C-09",
				"what": "Missed the critical red-flag check",
				"why_it_matters": "Chest pain can be cardiac",
				"correct_approach": "Refer before supply",
				"references": ["GDD §7"],
			}],
			"improvement_areas": ["safety_screening"],
		},
	}
	screen.call("set_context", "lern_headache_guided_foundation", "guided", "foundation")
	screen.call("set_assessment", assessment)
	_check(screen.get_node("Panel/Margin/Column/Header/ScoreBlock/Score").text == "38",
		"results show the assessment score")
	_check(screen.get_node("Panel/Margin/Column/SafetyBanner").visible,
		"results show the safety cap")
	_check(screen.get_node("Panel/Margin/Column/Scroll/Body/MissedList").get_child_count() == 1,
		"results render missed criteria")
	screen.free()


func test_progression_scenario_gating_and_results_delta() -> void:
	var selector := _make_character_select_test_screen()
	await process_frame
	var career := selector.get("_career_progression") as Object
	var kronum_button := selector.find_child("Facility_02", true, false) as Button
	_check(kronum_button != null and kronum_button.disabled
		and (selector.find_child("Facility_04", true, false) as Button).disabled,
		"career setup closes gated pharmacy rows before qualifying shifts")
	selector.call("_on_sandbox_toggled", true)
	var sandbox_open := true
	for index in range(1, 5):
		var facility_button := selector.find_child("Facility_%02d" % index, true, false) as Button
		if facility_button == null or facility_button.disabled:
			sandbox_open = false
	_check(sandbox_open == OS.is_debug_build()
		and bool(career.call("is_sandbox_override_active")) == OS.is_debug_build(),
		"debug sandbox opens all four pharmacy rows without bypassing release guards")
	selector.free()
	_remove_character_select_test_save()

	var screen := (load("res://scenes/ui/results_screen.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	screen.call("set_progression_result", {"ok":true,"xp_gained":18,"rank_promoted":"clinical_clerkship_student","new_unlocks":["intermediate_cases"],"competency_levels_gained":["Triage · level 2"]}, {"rank_id":"clinical_clerkship_student","clinical_xp":268,"safety_rating":91.0,"zero_harm_streak":5})
	_check("+18 Clinical XP" in screen.get_node("Panel/Margin/Column/CareerSummary/CareerLine").text,
		"results render clinical XP and safety summary")
	_check("Promoted" in screen.get_node("Panel/Margin/Column/CareerSummary/CareerEvents").text,
		"results render promotion and unlock deltas")
	screen.call("set_progression_result", {"ok":true,"sandbox":true}, {"rank_id":"pharmacy_student"})
	_check("SANDBOX" in screen.get_node("Panel/Margin/Column/CareerSummary/CareerLine").text,
		"results safely render sandbox outcome")
	screen.free()

func test_disclaimers_present() -> void:
	var help_text := FileAccess.get_file_as_string("res://scenes/ui/help.tscn").to_lower()
	var results_text := FileAccess.get_file_as_string("res://scenes/ui/results_screen.tscn").to_lower()
	_check("accredit" in help_text, "help screen disclaims accreditation")
	_check("diagnostic" in help_text, "help screen disclaims diagnostics")
	_check("accredit" in results_text, "results screen disclaims accreditation")


func test_live_ui_scale_layout() -> void:
	var tokens := load("res://theme/tokens.tres") as Theme
	_check(tokens.get_color("accent_gold", "Colors").is_equal_approx(MenuStyle.GOLD)
		and tokens.get_color("accent_teal", "Colors").is_equal_approx(MenuStyle.TEAL)
		and tokens.get_color("glass", "Colors").is_equal_approx(MenuStyle.GLASS),
		"PPS theme tokens carry the exact glass, gold and teal palette")
	var original_scale := UiSettings.ui_scale()
	var original_factor := root.content_scale_factor
	var original_size := root.size
	root.size = Vector2i(1280, 720)
	for scale in [1.0, 1.25, 1.5]:
		UiSettings.set_ui_scale(scale)
		root.content_scale_factor = scale
		var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		await process_frame
		await process_frame
		var menu_view := Rect2(Vector2.ZERO, menu.size)
		var menu_inside := true
		for path in ["MenuGlass", "BrandLogo", "MenuColumn", "ControlsHint",
				"TopBar", "ProfileButton", "BentoRow", "BentoRow/CareerHeroCard",
				"BentoRow/SecondaryBentoRow", "ShiftSceneButton", "FormularyButton",
				"ControlsHint/KeyPrompts"]:
			var control := menu.get_node(path) as Control
			if control.is_visible_in_tree() and not menu_view.encloses(control.get_global_rect()):
				menu_inside = false
		_check(menu_inside, "main menu surfaces stay inside the viewport at %s%%" % (scale * 100.0))
		var rows_inside := true
		for child in menu.get_node("MenuColumn").get_children():
			if child is Control and not menu_view.encloses((child as Control).get_global_rect()):
				rows_inside = false
		_check(rows_inside, "all six main-menu actions remain visible at %s%%" % (scale * 100.0))
		menu.free()
		await process_frame

		var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
		root.add_child(hud)
		await process_frame
		hud.call("set_encounter", 1, "Community pharmacy practice",
			"Take the patient's history and check the prescription carefully")
		hud.call("set_patient_prompt", true, "Ama Serwaa")
		await process_frame
		await process_frame
		var hud_root := hud.get_node("Root") as Control
		var hud_view := Rect2(Vector2.ZERO, hud_root.size)
		var hud_inside := true
		for path in ["ObjectivePanel", "LocationPanel", "ShiftPanel", "PatientPrompt",
				"MenuButton", "PerspectiveButton", "QuickControls"]:
			var control := hud.get_node("Root/" + path) as Control
			if control.is_visible_in_tree() and not hud_view.encloses(control.get_global_rect()):
				hud_inside = false
		_check(hud_inside, "HUD regions stay inside the viewport at %s%%" % (scale * 100.0))
		var objective := hud.get_node("Root/ObjectivePanel") as PanelContainer
		_check(objective.size.y + 1.0 >= objective.get_combined_minimum_size().y,
			"HUD objective grows to fit its text at %s%%" % (scale * 100.0))
		hud.free()
		await process_frame
	UiSettings.set_ui_scale(original_scale)
	root.content_scale_factor = original_factor
	root.size = original_size
