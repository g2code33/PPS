extends SceneTree
## UI smoke tests. Run with:
##   godot --headless --path . --script res://tests/ui_test.gd

const SPLASH_SCENE := "res://scenes/ui/splash.tscn"
const GraphicsQualityScript := preload("res://scripts/graphics/graphics_quality.gd")
const FormularyDatabaseScript := preload("res://scripts/data/formulary_database.gd")
const SCENES := [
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


var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	test_every_ui_scene_instantiates()
	await test_interactive_controls_have_actions_and_game_scale_targets()
	test_opening_flow_has_cinematic_backdrop()
	await test_stable_backdrop_and_reference_rows()
	await test_splash_transition_guard_and_reduced_motion()
	await test_splash_data_backed_menu_panels()
	test_game_first_menu_copy_and_backdrop_asset()
	await test_main_menu_dashboard_and_tab_controls()
	await test_main_menu_learning_panel_responsive_layout()
	await test_menu_lists_clear_the_controls_hint()
	await test_secondary_controls_keep_their_own_width()
	await test_unavailable_rows_leave_the_selection_order()
	await test_career_name_field_accepts_enter()
	test_play_menu_contract()
	test_character_selection_contract()
	test_consolidated_setup_interaction()
	test_settings_categories_toggle()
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
	test_escape_is_owned_by_one_node_in_play()
	test_mouse_capture_follows_the_engine_state()
	test_pause_menu_opens_without_router()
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
	var logo := splash.get_node("Column/Logo") as TextureRect
	var splash_source := FileAccess.get_file_as_string(SPLASH_SCENE)
	_check(logo != null and logo.texture != null
		and "PPS_OFFICIAL_LOGO_PRIMARY.png" in splash_source,
		"splash shows the official PPS game logo")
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
	_check(splash.get_node_or_null("CareerStatusPill") is PanelContainer
		and splash.get_node_or_null("FeatureCards") is HBoxContainer,
		"splash builds the career pill and bottom-right feature cards")
	var left_vignette := FileAccess.get_file_as_string("res://scenes/ui/cinematic_backdrop.tscn")
	_check("left_fade" in left_vignette and "smoothstep" in left_vignette,
		"splash backdrop keeps the lightweight left gradient vignette")
	var project_source := FileAccess.get_file_as_string("res://project.godot")
	_check("res://assets/ui/PPS_OFFICIAL_LOGO_SECONDARY.png" in project_source,
		"project icon is the official PPS game logo")
	var continue_button := splash.get_node("Column/Continue") as Button
	_check(continue_button.text == "ENTER SHIFT",
		"splash labels the primary action ENTER SHIFT")
	var splash_script_source := FileAccess.get_file_as_string("res://scripts/ui/splash.gd")
	_check("res://scenes/gameplay/pharmacy_play.tscn" in splash_script_source,
		"ENTER SHIFT targets the production pharmacy gameplay scene")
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
	_check(not selected_scenario.is_empty(),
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
	var career_stats := splash.find_child("CareerStats", true, false) as GridContainer
	_check(career_stats != null and career_stats.get_child_count() == 6,
		"career panel displays saved rank, XP, safety, accuracy and encounter stats")
	var career_snapshot: Dictionary = splash.get("_career_snapshot")
	_check(career_snapshot.has("clinical_xp") and career_snapshot.has("safety_attempts")
		and career_snapshot.has("accuracy_attempts"),
		"career panel reads its persisted progression and optional accuracy fields")
	splash.call("_close_modal", "career")
	splash.free()
	await process_frame


func test_game_first_menu_copy_and_backdrop_asset() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	var logo := menu.get_node("BrandLogo") as TextureRect
	_check(FileAccess.file_exists("res://assets/ui/PPS_OFFICIAL_LOGO_PRIMARY.png")
		and "PPS_OFFICIAL_LOGO_PRIMARY.png" in FileAccess.get_file_as_string(
			"res://scenes/ui/main_menu.tscn"),
		"main menu uses the official PPS game logo")
	var backdrop := menu.get_node("CinematicBackdrop/Pharmacy") as TextureRect
	var backdrop_scene := FileAccess.get_file_as_string("res://scenes/ui/cinematic_backdrop.tscn")
	_check(FileAccess.file_exists("res://assets/ui/pps_menu_backdrop_cinematic.jpg")
		and "pps_menu_backdrop_cinematic.jpg" in backdrop_scene,
		"cinematic backdrop references the checked-in pharmacy artwork")
	_check(backdrop != null, "main menu contains the cinematic pharmacy image layer")
	var play_button := menu.get_node("MenuColumn/Play") as Button
	var rest := play_button.get_theme_stylebox("normal") as StyleBoxFlat
	var selected := play_button.get_theme_stylebox("focus") as StyleBoxFlat
	_check(play_button.custom_minimum_size.y >= 44.0
		and rest != null and selected != null
		and selected.border_color.is_equal_approx(MenuStyle.GOLD),
		"actions keep a visible gold selection keyline and a 44 px+ target")
	# A solid gold face belongs to no button: a permanently lit first row competes
	# with the moving selection and leaves two highlights on screen at once.
	_check(rest != null and selected != null
		and not rest.bg_color.is_equal_approx(MenuStyle.GOLD)
		and not selected.bg_color.is_equal_approx(MenuStyle.GOLD),
		"no action is filled solid gold, resting or selected")
	var shared_rest := true
	for child in menu.get_node("MenuColumn").get_children():
		if child is Button:
			var box := (child as Button).get_theme_stylebox("normal") as StyleBoxFlat
			if box == null or rest == null or not box.bg_color.is_equal_approx(
					rest.bg_color):
				shared_rest = false
	_check(shared_rest,
		"every main-menu action rests on the same dark fill")
	var tutorial := menu.get_node("MenuColumn/Tutorial") as Button
	tutorial.grab_focus()
	_check(root.gui_get_focus_owner() == tutorial,
		"the selection moves off PLAY when another action takes focus")
	var expected := ["PLAY", "TUTORIAL", "PROGRESS", "SETTINGS", "CREDITS", "EXIT GAME"]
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
	menu.free()


func test_main_menu_dashboard_and_tab_controls() -> void:
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame

	var tabs := menu.get_node("TopBar/Tabs") as HBoxContainer
	_check(tabs.get_child_count() == 4
		and (tabs.get_child(0) as Button).text == "HOME"
		and (tabs.get_child(3) as Button).text == "ANALYTICS",
		"the main-menu dashboard exposes its four named section tabs")
	_check(menu.get_node("ProfileButton") is Button
		and menu.get_node("ControlsHint/Disclaimer") is Label
		and menu.get_node("ControlsHint/KeyPrompts") is HBoxContainer,
		"the dashboard provides a profile action, disclaimer and key prompts")

	var bento := menu.get_node("BentoRow") as HBoxContainer
	var card_names := ["Card_CareerShift", "Card_NewPractice", "Card_Progress"]
	var cards_interactive := true
	for card_name in card_names:
		var card := bento.get_node(card_name) as Button
		if card == null or card.focus_mode == Control.FOCUS_NONE \
				or card.custom_minimum_size.y < 44.0 \
				or card.get_signal_connection_list("pressed").is_empty() \
				or card.get_signal_connection_list("card_clicked").is_empty():
			cards_interactive = false
	_check(cards_interactive,
		"Bento cards are keyboard-focusable buttons with connected actions")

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
	_check((menu.get_node("SectionNotice") as Control).visible
		and "active pharmacy shift" in (menu.get_node("SectionNotice/Message") as Label).text,
		"the Inventory tab explains where its in-game feature lives")

	menu.size = Vector2(960.0, 540.0)
	menu.call("_layout_menu")
	await process_frame
	var medium_card := menu.get_node("BentoRow") as Control
	var footer := menu.get_node("ControlsHint") as Control
	var career_card := menu.get_node("BentoRow/Card_CareerShift") as Control
	_check(medium_card.visible
		and not (menu.get_node("BentoRow/Card_NewPractice") as Control).visible
		and career_card.get_global_rect().end.y <= footer.get_global_rect().position.y,
		"the medium layout collapses to one feature card above the footer")
	menu.free()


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
			and not (menu.get_node("MenuColumn/Credits") as Control).visible,
			"legacy quick actions stay hidden at %d×%d" % [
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
	# The PLAY list used to overrun its column and draw the availability line on
	# top of the BACK row, and the whole block ran into the controls hint. Assert
	# real geometry rather than trusting the offsets in the scene file.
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
			var footer := scene.get_node("Availability") as Control
			var footer_rect := footer.get_global_rect()
			_check(footer_rect.position.y >= last_bottom
				and footer_rect.position.y + footer_rect.size.y <= hint_top,
				"PLAY menu footer line sits between the list and the controls hint")
		scene.free()


func test_play_menu_contract() -> void:
	var play := (load("res://scenes/ui/play_menu.tscn") as PackedScene).instantiate()
	root.add_child(play)
	var expected := ["CONTINUE", "NEW GAME", "MULTIPLAYER", "PPS ARENA", "ONLINE", "BACK"]
	var actual: Array[String] = []
	for child in play.get_node("Column").get_children():
		if child is Button:
			actual.append((child as Button).text)
	_check(actual == expected, "PLAY menu exposes the required options and BACK control")
	var reference_rows := true
	for child in play.get_node("Column").get_children():
		if child is Button:
			var row_style := (child as Button).get_theme_stylebox("normal") as StyleBoxFlat
			if row_style == null or row_style.bg_color.a != 0.0:
				reference_rows = false
	_check(reference_rows, "PLAY rows use the reference transparent treatment")
	_check(play.get_node("Column/NewGame").has_focus(),
		"PLAY menu focuses NEW GAME when no saved practice is available")
	var unavailable_focusable := 0
	for name in ["Multiplayer", "PpsArena", "Online"]:
		var row := play.get_node("Column/" + name) as Button
		if not row.disabled or row.focus_mode != Control.FOCUS_NONE:
			unavailable_focusable += 1
	_check(play.get_node("Column/Multiplayer").disabled
		and play.get_node("Column/PpsArena").disabled
		and play.get_node("Column/Online").disabled,
		"unavailable network entries are visible but not falsely interactive")
	_check(unavailable_focusable == 0,
		"unavailable entries are skipped by keyboard navigation instead of taking the selection")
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


func test_character_selection_contract() -> void:
	var screen := (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	var character_asset := "res://production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb"
	_check(FileAccess.file_exists(character_asset),
		"character selection references an available pharmacist character asset")
	var grid := screen.get_node("SetupGrid") as GridContainer
	_check(grid.get_child_count() == 4,
		"one setup screen contains pharmacist, practice, challenge and encounter sections")
	for card in [["PharmacistCard", "PHARMACIST"], ["PracticeCard", "PRACTICE"],
			["ChallengeCard", "CHALLENGE"], ["EncounterCard", "ENCOUNTER"]]:
		var title := screen.get_node("SetupGrid/%s/Body/Header/Title" % card[0]) as Label
		_check(title != null and title.text == card[1] and title.is_visible_in_tree(),
			"setup section is visible and labeled: %s" % card[1])
	_check(screen.get_node("StartShift").text == "START SHIFT",
		"consolidated setup provides one clear Start Shift action")
	_check(screen.get_node("Back").text == "BACK",
		"consolidated setup provides a reversible back action")
	_check(screen.get_node_or_null("PreviewFrame/Preview/Viewport/PreviewWorld/Model") != null,
		"consolidated setup renders the approved pharmacist as a live 3D preview")
	var encounters := screen.get_node(
		"SetupGrid/EncounterCard/Body/EncounterOption") as OptionButton
	_check(encounters != null and encounters.item_count == 6,
		"encounter selector is populated from all six scenario files")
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
		and "character_id" in setup_script
		and "res://scenes/gameplay/pharmacy_play.tscn" in setup_script
		and "learning_mode.tscn" not in setup_script
		and "level_select.tscn" not in setup_script
		and "scenario_select.tscn" not in setup_script,
		"Career slot flow opens gameplay directly from the consolidated setup")
	_check("Guided Learning" in FileAccess.get_file_as_string("res://scenes/ui/help.tscn")
		and "Foundation, Intermediate and Advanced" in FileAccess.get_file_as_string(
			"res://scenes/ui/help.tscn"),
		"tutorial retains the explanations removed from the setup menu")
	screen.free()


func test_consolidated_setup_interaction() -> void:
	var screen := (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	# The four loadout combinations include advanced cases, so exercise these
	# synchronization checks through the intentional sandbox override.
	screen.call("_on_sandbox_toggled", true)
	var encounters := screen.get_node(
		"SetupGrid/EncounterCard/Body/EncounterOption") as OptionButton
	encounters.select(0)
	encounters.emit_signal("item_selected", 0)
	_check(screen.get("_mode") == "independent" and screen.get("_level") == "advanced"
		and screen.get("_selected_scenario_id") == "lern_chest_pain_independent_advanced",
		"choosing an encounter synchronizes its practice and challenge")
	var guided := screen.get_node(
		"SetupGrid/PracticeCard/Body/PracticeOptions/Guided") as Button
	guided.emit_signal("pressed")
	_check(screen.get("_mode") == "guided" and screen.get("_level") == "advanced"
		and screen.get("_selected_scenario_id") == "lern_severe_child_guided_advanced",
		"changing practice chooses the matching encounter")
	var foundation := screen.get_node(
		"SetupGrid/ChallengeCard/Body/ChallengeOptions/Foundation") as Button
	foundation.emit_signal("pressed")
	_check(screen.get("_mode") == "guided" and screen.get("_level") == "foundation"
		and screen.get("_selected_scenario_id") == "lern_headache_guided_foundation",
		"changing challenge chooses the matching encounter")
	var independent := screen.get_node(
		"SetupGrid/PracticeCard/Body/PracticeOptions/Independent") as Button
	independent.emit_signal("pressed")
	_check(screen.get("_mode") == "independent" and screen.get("_level") == "foundation"
		and screen.get("_selected_scenario_id") == "lern_diarrhoea_independent_foundation",
		"all four setup choices remain usable together")
	screen.free()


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
				if button.get_combined_minimum_size().y < 44.0:
					undersized.append("%s:%s" % [path, node.name])
				for state in ["normal", "hover", "pressed", "focus", "disabled"]:
					if button.get_theme_stylebox(state) == null:
						missing_button_states.append("%s:%s (%s)" % [path, node.name, state])
		scene.free()
	_check(total > 0 and disconnected.is_empty(),
		"all %d interactive controls are connected and keyboard-focusable: %s"
			% [total, ", ".join(disconnected)])
	_check(undersized.is_empty(),
		"all button targets meet the 44 px minimum: %s" % ", ".join(undersized))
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
	var packed := load("res://scenes/ui/shift_hud.tscn") as PackedScene
	var hud := packed.instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	var card := hud.get_node("Root/PrescriptionCard") as Control
	var rx_number := card.get_node("CardLayout/RxHeader/RxNumber") as Label
	var patient_name := card.get_node(
		"CardLayout/DetailsScroll/Details/PatientSection/Content/PatientName") as Label
	var drug := card.get_node(
		"CardLayout/DetailsScroll/Details/MedicationSection/Content/DrugAndStrength") as Label
	_check(rx_number.text == "RX #4092" and patient_name.text == "Ama Serwaa"
		and drug.text == "Amoxicillin 500 mg",
		"standalone shift HUD loads the fictional sample prescription")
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
	var checks := card.get_node(
		"CardLayout/DetailsScroll/Details/ChecklistSection/Content") as VBoxContainer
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
	var flagged := {"rx_id": ""}
	var flag_callback: Callable = func(rx_id: String) -> void: flagged["rx_id"] = rx_id
	hud.connect("issue_flagged", flag_callback)
	(card.get_node("CardLayout/ActionRow/FlagIssue") as Button).emit_signal("pressed")
	_check(flagged["rx_id"] == "4092", "flag issue emits the current prescription id")

	var tab_event := InputEventKey.new()
	tab_event.keycode = KEY_TAB
	tab_event.physical_keycode = KEY_TAB
	tab_event.pressed = true
	hud.call("_input", tab_event)
	_check((hud.get_node("Root/ToggleRx") as Button).text.contains("TOGGLE RX"),
		"Tab collapses the prescription clipboard")
	var pause_requested := {"value": false}
	var pause_callback: Callable = func() -> void: pause_requested["value"] = true
	hud.connect("pause_requested", pause_callback)
	var escape_event := InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.physical_keycode = KEY_ESCAPE
	escape_event.pressed = true
	hud.call("_input", escape_event)
	_check(root.get_tree().paused and pause_requested["value"]
		and bool(hud.get_node("Root/PauseModal").visible),
		"Escape opens and pauses the shift modal")
	(hud.get_node("Root/PauseModal/PausePanel/PauseContent/ResumeShift") as Button).emit_signal("pressed")
	_check(not root.get_tree().paused, "Resume Shift unpauses gameplay")
	hud.free()


func test_formulary_database() -> void:
	var drugs: Array[Dictionary] = FormularyDatabaseScript.get_all_drugs()
	_check(drugs.size() >= 10, "FormularyDatabase includes ten or more core medicines")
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
	_check(brand_search.size() == 1 and brand_search[0]["id"] == "ibuprofen",
		"formulary search matches brand names")
	_check(class_search.size() == 1 and class_search[0]["id"] == "lisinopril"
		and filtered_antibiotics.size() >= 2,
		"formulary search supports class and therapeutic category filters")
	var warfarin_pair := FormularyDatabaseScript.check_pair_interaction("warfarin", "ibuprofen")
	var reverse_pair := FormularyDatabaseScript.check_pair_interaction("ibuprofen", "warfarin")
	_check(warfarin_pair["severity"] == "MAJOR"
		and reverse_pair["severity"] == "MAJOR"
		and "bleeding" in str(warfarin_pair["summary"]).to_lower(),
		"interaction checker detects major warfarin–ibuprofen bleeding risk symmetrically")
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
	search.text = "Nurofen"
	search.emit_signal("text_changed", "Nurofen")
	await process_frame
	_check(rows.get_child_count() == 1 and rows.get_child(0).name == "DrugRow_ibuprofen"
		and overlay.get("_selected_drug_id") == "ibuprofen",
		"formulary search filters brand names live and selects the match")
	_check(overlay.find_child("CommonSideEffects", true, false) != null
		and overlay.find_child("Patient Counseling Points", true, false) != null,
		"monographs display common effects and patient counseling callouts")
	search.text = ""
	search.emit_signal("text_changed", "")
	overlay.call("_on_category_pressed", "ANTIBIOTICS")
	_check(rows.get_child_count() == 2,
		"quick category pills filter the monograph list")
	var down_key := InputEventKey.new()
	down_key.keycode = KEY_DOWN
	down_key.physical_keycode = KEY_DOWN
	down_key.pressed = true
	overlay.call("_input", down_key)
	_check(overlay.get("_selected_drug_id") == "azithromycin",
		"arrow keys select a drug while search retains focus")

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
	overlay.call("_add_regimen_drug", "salbutamol")
	var none_alert := overlay.find_child("Alert_amoxicillin_salbutamol", true, false) as Control
	var none_badge := none_alert.find_child("BadgeLabel", true, false) as Label \
		if none_alert != null else null
	_check(none_badge != null and none_badge.text == "NONE DETECTED",
		"unlisted medicine pairs are labelled NONE DETECTED, not as proven safe")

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
	_check(overlay.get("_mode_index") == 1,
		"Q and E switch formulary modes from the keyboard")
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
	# Legacy AudioKit remains opt-in; the shift's generated room bed has one
	# explicit start/stop owner and a user-facing ambience slider.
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
	menu.set("_kit", null)
	# No bind() call: standalone preview path must not crash.
	menu.open()
	_check(menu.get_node("Panel").visible, "pause menu opens without a router")
	_check(menu.get_node("Scrim").visible, "pause scrim opens with its panel")
	menu.close()
	_check(not menu.get_node("Panel").visible, "pause menu closes")
	_check(not menu.get_node("Scrim").visible, "pause scrim closes with its panel")
	menu.free()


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
	var selector := (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate()
	root.add_child(selector)
	await process_frame
	var option: OptionButton = selector.get_node("SetupGrid/EncounterCard/Body/EncounterOption")
	var saw_locked := false
	for i in range(option.item_count):
		if option.is_item_disabled(i) and "LOCKED" in option.get_item_text(i): saw_locked = true
	_check(saw_locked, "character setup marks gated scenarios locked")
	selector.call("_on_sandbox_toggled", true)
	option = selector.get_node("SetupGrid/EncounterCard/Body/EncounterOption")
	var sandbox_open := true
	for i in range(option.item_count):
		if option.is_item_disabled(i): sandbox_open = false
	_check(sandbox_open, "sandbox override makes locked scenarios selectable")
	selector.free()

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
				"TopBar", "ProfileButton", "BentoRow", "ShiftSceneButton", "FormularyButton", "ControlsHint/KeyPrompts"]:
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
