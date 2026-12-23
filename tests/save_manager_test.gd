extends SceneTree
## Persistence, migration, backup recovery, settings, and menu-binding checks.
## Run in an isolated Godot user-data directory, for example:
## HOME=/tmp/pps-save-tests godot --headless --path . --script res://tests/save_manager_test.gd

const SAVE_PATH := "user://pps_save.json"
const BACKUP_PATH := "user://pps_save.bak.json"
const DAILY_CAREER_SAVE := "user://saves/daily_goals_career_test.json"
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"

var _checks := 0
var _failures := 0
var _leveled_up_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("SAVE MANAGER TESTS")
	var manager := root.get_node_or_null("SaveManager")
	_check("SaveManager autoload is registered", manager != null)
	if manager == null:
		_report_and_quit()
		return

	manager.connect("leveled_up", Callable(self, "_on_level_up"))
	manager.call("reset_save")
	var defaults: Dictionary = manager.call("get_default_data")
	var profile: Dictionary = manager.call("get_profile")
	_check("defaults include versioned career, settings and shift-history data",
		int(defaults.get("save_version", 0)) == 1
			and defaults.get("profile", {}) is Dictionary
			and defaults.get("settings", {}) is Dictionary
			and defaults.get("shift_history", []) is Array)
	_check("career starts from the established Shift 01 training profile",
		int(profile.get("shift_day", 0)) == 1
			and int(profile.get("level", 0)) == 14
			and int(profile.get("current_xp", 0)) == 2450
			and int(profile.get("xp_per_level", 0)) == 3000)
	_check("rank titles resolve to the saved level", str(manager.call("get_rank_title", 14))
		== "SENIOR PHARMACIST")

	var daily_career_path := ProjectSettings.globalize_path(DAILY_CAREER_SAVE)
	if FileAccess.file_exists(daily_career_path):
		DirAccess.remove_absolute(daily_career_path)
	var daily_career = CareerProgressionScript.new(DAILY_CAREER_SAVE)
	manager.call("configure_career_progression", daily_career)
	var daily_goals: Array = manager.call("get_daily_goals")
	var expected_goals := [
		["verify_rx", 5, 250, "rx_check"],
		["catch_traps", 2, 300, "shield"],
		["high_safety_shift", 1, 200, "pulse"],
	]
	var daily_definitions_match := daily_goals.size() == expected_goals.size()
	for index in mini(daily_goals.size(), expected_goals.size()):
		var goal: Dictionary = daily_goals[index] as Dictionary
		var expected: Array = expected_goals[index] as Array
		if str(goal.get("goal_id", "")) != str(expected[0]) \
				or int(goal.get("target", 0)) != int(expected[1]) \
				or int(goal.get("reward_xp", 0)) != int(expected[2]) \
				or str(goal.get("icon", "")) != str(expected[3]):
			daily_definitions_match = false
	_check("three daily goals use the required ids, targets, Clinical XP rewards and vector icon types",
		daily_definitions_match and str(manager.get("_data").profile.daily_goals.date)
			== Time.get_date_string_from_system())
	var career_xp_before_goals: int = daily_career.snapshot().clinical_xp
	var partial_goal: Dictionary = manager.call("increment_daily_goal", "verify_rx", 3)
	_check("daily-goal progress increments without premature completion or XP",
		bool(partial_goal.get("updated", false)) and not bool(partial_goal.get("completed", true))
			and int(partial_goal.get("progress", 0)) == 3
			and daily_career.snapshot().clinical_xp == career_xp_before_goals)
	var completed_goal: Dictionary = manager.call("increment_daily_goal", "verify_rx", 99)
	_check("daily-goal progress clamps to target and awards the exact Clinical XP once",
		bool(completed_goal.get("just_completed", false))
			and int(completed_goal.get("progress", 0)) == 5
			and int(completed_goal.get("xp_awarded", 0)) == 250
			and daily_career.snapshot().clinical_xp == career_xp_before_goals + 250)
	var repeated_goal: Dictionary = manager.call("increment_daily_goal", "verify_rx")
	_check("a completed daily goal cannot increment again or repeat its XP reward",
		not bool(repeated_goal.get("updated", true))
			and daily_career.snapshot().clinical_xp == career_xp_before_goals + 250)
	manager.call("increment_daily_goal", "catch_traps", 2)
	manager.call("increment_daily_goal", "high_safety_shift")
	manager.call("save_game")
	manager.call("load_game")
	daily_goals = manager.call("get_daily_goals")
	var persisted_goal: Dictionary = daily_goals[0] as Dictionary
	_check("daily-goal progress and completion reload from pps_save.json",
		int(persisted_goal.get("progress", 0)) == 5
			and bool(persisted_goal.get("completed", false)))
	var saved_data: Dictionary = manager.get("_data")
	var saved_profile: Dictionary = saved_data.get("profile", {}) as Dictionary
	var old_daily_state: Dictionary = (saved_profile.get("daily_goals", {}) as Dictionary).duplicate(true)
	old_daily_state["date"] = "2001-01-01"
	saved_profile["daily_goals"] = old_daily_state
	saved_data["profile"] = saved_profile
	manager.set("_data", saved_data)
	daily_goals = manager.call("get_daily_goals")
	var reset_goal: Dictionary = daily_goals[0] as Dictionary
	_check("a Time.get_date_string_from_system() date change resets all three daily goals",
		str((manager.get("_data").profile.daily_goals as Dictionary).get("date", ""))
			== Time.get_date_string_from_system()
			and int(reset_goal.get("progress", -1)) == 0
			and not bool(reset_goal.get("completed", true)))
	manager.call("reset_save")
	manager.call("configure_career_progression", null)
	if FileAccess.file_exists(daily_career_path):
		DirAccess.remove_absolute(daily_career_path)

	var result := {
		"completion_id": "save-manager-test-first-shift",
		"shift_title": "SHIFT 01 COMPLETE • ACUTE CARE",
		"accuracy": 92.0,
		"safety_percent": 100.0,
		"completed": 7,
		"total": 7,
		"catches": 5,
		"total_traps": 5,
		"elapsed_seconds": 123,
		"xp_earned": 1250,
		"credits_earned": 850,
		"case_log": [{"status": "VERIFIED", "title": "Test prescription", "xp_delta": 150}],
	}
	var summary: Dictionary = manager.call("record_shift_completion", result)
	profile = manager.call("get_profile")
	_check("completion persists XP, scaled level-up, credits and career statistics",
		int(summary.get("xp_before", -1)) == 2450
			and int(summary.get("xp_after", -1)) == 700
			and int(summary.get("level_before", -1)) == 14
			and int(summary.get("level_after", -1)) == 15
			and int(summary.get("xp_per_level_after", -1)) == 3250
			and int(summary.get("credits_after", -1)) == 850
			and int(profile.get("shifts_completed", 0)) == 1
			and int(profile.get("total_prescriptions_verified", 0)) == 7
			and int(profile.get("total_clinical_catches", 0)) == 5
			and is_equal_approx(float(profile.get("best_accuracy", 0.0)), 92.0))
	var first_shift_history: Array = manager.call("get_shift_history")
	_check("case-level safety is persisted separately from station accuracy",
		is_equal_approx(float(summary.get("accuracy", 0.0)), 92.0)
			and is_equal_approx(float(summary.get("safety_percent", 0.0)), 100.0)
			and not first_shift_history.is_empty()
			and is_equal_approx(float(first_shift_history[0].get("safety_percent", 0.0)), 100.0))
	_check("daily challenge progress and the saved result carry before/after values",
		int(profile.get("daily_challenge_progress", 0)) == 7
			and int(summary.get("challenge_progress_before", -1)) == 0
			and int(summary.get("challenge_progress_after", -1)) == 7
			and int(summary.get("xp_per_level_before", -1)) == 3000
			and int(summary.get("xp_thresholds", []).size()) == 1)
	_check("level-up signal fires once for the level reached", _leveled_up_count == 1)

	manager.call("record_shift_completion", result)
	profile = manager.call("get_profile")
	_check("replaying the same completion id is idempotent",
		int(profile.get("shifts_completed", 0)) == 1
			and int(profile.get("credits", 0)) == 850
			and manager.call("get_shift_history").size() == 1)

	manager.call("advance_career_day")
	profile = manager.call("get_profile")
	_check("career day advances only when the next-shift action is committed",
		int(profile.get("shift_day", 0)) == 2)

	for index in range(21):
		manager.call("record_shift_completion", {
			"completion_id": "save-manager-history-%02d" % index,
			"shift_title": "HISTORY TEST SHIFT",
			"accuracy": 75.0,
			"completed": 0,
			"total": 0,
			"catches": 0,
			"total_traps": 0,
			"xp_earned": 0,
			"credits_earned": 0,
		})
	var history: Array = manager.call("get_shift_history")
	_check("shift history is capped at the newest twenty completed results",
		history.size() == 20
			and str(history.back().get("completion_id", "")) == "save-manager-history-20")

	var save_error: int = manager.call("update_settings", {
		"master_volume": 0.63,
		"sfx_volume": 0.27,
		"music_volume": 0.42,
		"ambience_volume": 0.54,
		"fullscreen": false,
	})
	var settings: Dictionary = manager.call("get_settings")
	_check("settings update immediately persists independent master, SFX, music, ambience, and fullscreen values",
		save_error == OK
			and is_equal_approx(float(settings.get("master_volume", 0.0)), 0.63)
			and is_equal_approx(float(settings.get("sfx_volume", 0.0)), 0.27)
			and is_equal_approx(float(settings.get("music_volume", 0.0)), 0.42)
			and is_equal_approx(float(settings.get("ambience_volume", 0.0)), 0.54)
			and not bool(settings.get("fullscreen", true)))

	manager.call("save_game")
	manager.call("load_game") # same as a process restart: discard runtime state and reread JSON
	profile = manager.call("get_profile")
	settings = manager.call("get_settings")
	_check("career progress and settings reload from disk across a restart",
		int(profile.get("shift_day", 0)) == 2
			and int(profile.get("level", 0)) == 15
			and int(profile.get("current_xp", -1)) == 700
			and int(profile.get("shifts_completed", 0)) == 22
			and manager.call("get_shift_history").size() == 20
			and is_equal_approx(float(settings.get("master_volume", 0.0)), 0.63)
			and is_equal_approx(float(settings.get("sfx_volume", 0.0)), 0.27)
			and is_equal_approx(float(settings.get("music_volume", 0.0)), 0.42)
			and is_equal_approx(float(settings.get("ambience_volume", 0.0)), 0.54)
			and not bool(settings.get("fullscreen", true)))

	var primary := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if primary != null:
		primary.store_string("{invalid json")
		primary.close()
	manager.call("load_game")
	profile = manager.call("get_profile")
	settings = manager.call("get_settings")
	_check("corrupt primary save recovers from the JSON backup",
		FileAccess.file_exists(BACKUP_PATH)
			and int(profile.get("shifts_completed", 0)) == 22
			and int(profile.get("level", 0)) == 15
			and is_equal_approx(float(settings.get("master_volume", 0.0)), 0.63)
			and JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH)) is Dictionary)

	var partial_save := {
		"save_version": 1,
		"profile": {
			"level": 8,
			"current_xp": 12,
			"credits": 80,
			"shift_day": 6,
			"shifts_completed": 3,
			"daily_challenge_progress": 4,
			"daily_challenge_goal": 8,
		},
		"settings": {"master_volume": 0.63, "sfx_volume": 0.27, "fullscreen": false},
	}
	var partial_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if partial_file != null:
		partial_file.store_string(JSON.stringify(partial_save))
		partial_file.close()
	manager.call("load_game")
	profile = manager.call("get_profile")
	settings = manager.call("get_settings")
	var merged_save: Dictionary = manager.get("_data")
	_check("older/missing keys merge with defaults and migrate to the current schema",
		int(profile.get("level", 0)) == 8
			and int(profile.get("xp_per_level", 0)) == 3000
			and str(profile.get("pharmacist_name", "")) == "Pharmacist"
			and int(profile.get("shift_day", 0)) == 6
			and int(merged_save.get("save_version", 0)) == 1
			and int(manager.call("get_shift_history").size()) == 0)

	var identity_error: int = manager.call("update_profile_identity",
		"Dr. Ama Serwaa", "PPS_CHAR_PHARMACIST")
	profile = manager.call("get_profile")
	_check("profile identity strips a typed Dr. prefix and persists the selected character",
		identity_error == OK
			and str(profile.get("pharmacist_name", "")) == "Ama Serwaa"
			and str(profile.get("selected_character_id", "")) == "PPS_CHAR_PHARMACIST"
			and str(manager.call("get_display_pharmacist_name")) == "DR. AMA SERWAA")
	manager.call("update_profile_identity", "Pharmacist", "PPS_CHAR_PHARMACIST")

	var menu := (load(MAIN_MENU_SCENE) as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	var daily_goal_bar := menu.find_child("DailyGoalProgress", true, false) as ProgressBar
	var daily_goal_body := menu.get_node(
		"BentoRow/SecondaryBentoRow/Card_DailyChallenge/Body") as VBoxContainer
	var saved_profile_title := menu.find_child("ProfileTitle", true, false) as Label
	var saved_profile_subtitle := menu.find_child("ProfileSubtitle", true, false) as Label
	var saved_career_day := menu.find_child("CareerShiftDayLabel", true, false) as Label
	var saved_profile_metrics := menu.find_child("ProfileCareerMetrics", true, false) as Label
	var daily_goal_xp := menu.find_child("DailyGoalXpLabel", true, false) as Label
	_check("menu profile, career day and daily clinical objective reflect persisted values",
		saved_profile_title != null and saved_profile_title.text == "DR. PHARMACIST"
			and saved_profile_subtitle != null and "PHARMACY STUDENT" in saved_profile_subtitle.text
			and saved_profile_metrics != null and "XP" in saved_profile_metrics.text
			and saved_career_day != null and "DAY 06" in saved_career_day.text
			and (daily_goal_body.get_node("Title") as Label).text == "Verify 5 prescriptions"
			and (daily_goal_body.get_node("Subtitle") as Label).text == "0 / 5 verified today"
			and daily_goal_bar != null and int(daily_goal_bar.value) == 0
			and int(daily_goal_bar.max_value) == 5
			and daily_goal_xp != null and daily_goal_xp.text == "+250 XP")

	var settings_screen := (load(SETTINGS_SCENE) as PackedScene).instantiate()
	root.add_child(settings_screen)
	await process_frame
	var master_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider") as HSlider
	var sfx_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider") as HSlider
	var music_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow/MusicSlider") as HSlider
	var ambience_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceSlider") as HSlider
	var window_option := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption") as OptionButton
	_check("settings controls initialize from the saved preferences",
		is_equal_approx(master_slider.value, 63.0)
			and is_equal_approx(sfx_slider.value, 27.0)
			and is_equal_approx(music_slider.value, 70.0)
			and is_equal_approx(ambience_slider.value, 45.0)
			and window_option.selected == 0)
	master_slider.value = 61.0
	sfx_slider.value = 34.0
	music_slider.value = 55.0
	ambience_slider.value = 25.0
	window_option.select(1)
	window_option.emit_signal("item_selected", 1)
	settings = manager.call("get_settings")
	_check("settings controls save preference changes immediately",
		is_equal_approx(float(settings.get("master_volume", 0.0)), 0.61)
			and is_equal_approx(float(settings.get("sfx_volume", 0.0)), 0.34)
			and is_equal_approx(float(settings.get("music_volume", 0.0)), 0.55)
			and is_equal_approx(float(settings.get("ambience_volume", 0.0)), 0.25)
			and bool(settings.get("fullscreen", false))
			and str(settings.get("display_mode", "")) == "fullscreen")

	var fov_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/FovRow/FovSlider") as HSlider
	var typewriter_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TypewriterRow/TypewriterSlider") as HSlider
	var text_scale_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/TextScaleRow/TextScaleSlider") as HSlider
	fov_slider.value = 76.0
	typewriter_slider.value = 62.0
	text_scale_slider.value = 1.25
	var guidance_toggle := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/CameraCard/VBox/GuidanceRow/ClinicalGuidance") as CheckButton
	guidance_toggle.button_pressed = false
	guidance_toggle.toggled.emit(false)
	var contrast_toggle := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/ControlsCard/VBox/HighContrastRow/HighContrastAlerts") as CheckButton
	contrast_toggle.button_pressed = true
	contrast_toggle.toggled.emit(true)
	settings = manager.call("get_settings")
	_check("camera and accessibility controls persist values with live consumers wired",
		is_equal_approx(float(settings.get("camera_fov", 0.0)), 76.0)
			and is_equal_approx(float(settings.get("typewriter_speed", 0.0)), 62.0)
			and is_equal_approx(float(settings.get("text_scale", 0.0)), 1.25)
			and not bool(settings.get("clinical_guidance", true))
			and bool(settings.get("high_contrast_alerts", false)))

	manager.call("update_settings", {
		"render_scale": 0.72,
		"fps_cap": 90,
		"shadow_quality": "low",
		"vsync": false,
		"brightness": 1.10,
		"gamma": 0.90,
	})
	settings = manager.call("get_settings")
	var graphics := root.get_node("GraphicsQuality")
	_check("graphics preferences update the active render scale, frame cap, shadows, VSync, brightness, and gamma",
		is_equal_approx(float(settings.get("render_scale", 0.0)), 0.72)
			and is_equal_approx(float(graphics.get("render_scale_override")), 0.72)
			and is_equal_approx(root.get_viewport().scaling_3d_scale, 0.72)
			and int(graphics.get("fps_cap_override")) == 90
			and Engine.max_fps == 90
			and str(graphics.get("shadow_quality_override")) == "low"
			and not bool(graphics.get("vsync_enabled"))
			and is_equal_approx(float(graphics.get("_brightness_adjustment")), 1.10)
			and is_equal_approx(float(graphics.get("_gamma_adjustment")), 0.90))

	settings_screen.call("_on_rebind_button_pressed", "interact")
	var key_event := InputEventKey.new()
	key_event.keycode = KEY_G
	key_event.physical_keycode = KEY_G
	settings_screen.call("_capture_rebind", key_event)
	settings = manager.call("get_settings")
	var custom_interact := false
	for event_value in InputMap.action_get_events("interact"):
		if event_value is InputEventKey and int((event_value as InputEventKey).physical_keycode) == KEY_G:
			custom_interact = true
	_check("rebound keyboard actions update InputMap and persist their physical key",
		int((settings.get("input_bindings", {}) as Dictionary).get("interact", 0)) == KEY_G
			and custom_interact)
	settings_screen.call("_on_rebind_button_pressed", "carry")
	settings_screen.call("_capture_rebind", key_event)
	settings = manager.call("get_settings")
	_check("rebinding rejects a duplicate key already assigned to another action",
		int((settings.get("input_bindings", {}) as Dictionary).get("interact", 0)) == KEY_G
			and not (settings.get("input_bindings", {}) as Dictionary).has("carry"))
	settings_screen.call("_cancel_rebind")
	manager.call("load_game")
	custom_interact = false
	for event_value in InputMap.action_get_events("interact"):
		if event_value is InputEventKey and int((event_value as InputEventKey).physical_keycode) == KEY_G:
			custom_interact = true
	settings = manager.call("get_settings")
	_check("camera, accessibility, and input settings survive a reload",
		is_equal_approx(float(settings.get("camera_fov", 0.0)), 76.0)
			and bool(settings.get("high_contrast_alerts", false))
			and custom_interact)

	var reset_button := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/ResetSave") as Button
	reset_button.pressed.emit()
	_check("first reset click only arms the two-click confirmation",
		int((manager.call("get_profile") as Dictionary).get("level", 0)) == 8
			and "CLICK AGAIN" in reset_button.text)
	reset_button.pressed.emit()
	profile = manager.call("get_profile")
	settings = manager.call("get_settings")
	_check("second reset click clears progress and restores default settings",
		int(profile.get("level", 0)) == 14
			and int(profile.get("shift_day", 0)) == 1
			and int(profile.get("shifts_completed", -1)) == 0
			and int(settings.get("master_volume", 0.0) * 100.0) == 100
			and int(settings.get("sfx_volume", 0.0) * 100.0) == 80
			and bool(settings.get("fullscreen", false))
			and int(graphics.get("tier")) == int(graphics.call(
				"_auto_tier", str(graphics.get("gpu_name"))))
			and int(graphics.call("_load_saved")) == -1
			and is_equal_approx(float(graphics.get("render_scale_override")), -1.0)
			and int(graphics.get("fps_cap_override")) == 0
			and str(graphics.get("shadow_quality_override")) == "auto"
			and bool(graphics.get("vsync_enabled"))
			and is_equal_approx(float(graphics.get("_brightness_adjustment")), 1.0)
			and is_equal_approx(float(graphics.get("_gamma_adjustment")), 1.0)
			and reset_button.text == "CAREER SAVE RESET")

	var scaled_summary: Dictionary = manager.call("record_shift_completion", {
		"completion_id": "save-manager-test-multiple-levels",
		"shift_title": "MULTI-LEVEL XP TEST",
		"accuracy": 100.0,
		"completed": 0,
		"total": 0,
		"catches": 0,
		"total_traps": 0,
		"xp_earned": 10000,
		"credits_earned": 0,
	})
	var scaled_profile: Dictionary = manager.call("get_profile")
	var scaled_thresholds: Array = scaled_summary.get("xp_thresholds", [])
	_check("XP threshold scales by 250 each successive level",
		int(scaled_profile.get("level", 0)) == 17
			and int(scaled_profile.get("current_xp", -1)) == 2700
			and int(scaled_profile.get("xp_per_level", 0)) == 3750
			and scaled_thresholds == [3000, 3250, 3500]
			and _leveled_up_count == 4)
	manager.call("reset_save")

	menu.queue_free()
	settings_screen.queue_free()
	await process_frame
	_report_and_quit()


func _on_level_up(_new_level: int, _rank_title: String) -> void:
	_leveled_up_count += 1


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("SAVE MANAGER TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
