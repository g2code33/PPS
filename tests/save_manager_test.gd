extends SceneTree
## Persistence, migration, backup recovery, settings, and menu-binding checks.
## Run in an isolated Godot user-data directory, for example:
## HOME=/tmp/pps-save-tests godot --headless --path . --script res://tests/save_manager_test.gd

const SAVE_PATH := "user://pps_save.json"
const BACKUP_PATH := "user://pps_save.bak.json"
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

	var result := {
		"completion_id": "save-manager-test-first-shift",
		"shift_title": "SHIFT 01 COMPLETE • ACUTE CARE",
		"accuracy": 92.0,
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
		"fullscreen": false,
	})
	var settings: Dictionary = manager.call("get_settings")
	_check("settings update immediately persists master, SFX and fullscreen",
		save_error == OK
			and is_equal_approx(float(settings.get("master_volume", 0.0)), 0.63)
			and is_equal_approx(float(settings.get("sfx_volume", 0.0)), 0.27)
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
			and str(profile.get("pharmacist_name", "")) == "DR. MENSAH"
			and int(profile.get("shift_day", 0)) == 6
			and int(merged_save.get("save_version", 0)) == 1
			and int(manager.call("get_shift_history").size()) == 0)

	var menu := (load(MAIN_MENU_SCENE) as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	var challenge_bar := menu.find_child("DailyChallengeProgress", true, false) as ProgressBar
	var challenge_body := menu.get_node("BentoRow/Card_DailyChallenge/Body") as VBoxContainer
	var saved_profile_title := menu.find_child("ProfileTitle", true, false) as Label
	var saved_profile_subtitle := menu.find_child("ProfileSubtitle", true, false) as Label
	var saved_career_day := menu.find_child("CareerDayLabel", true, false) as Label
	_check("menu profile, career day and daily challenge reflect persisted values",
		saved_profile_title != null and saved_profile_title.text == "DR. MENSAH"
			and saved_profile_subtitle != null and "LVL 08" in saved_profile_subtitle.text
			and "CLINICAL PHARMACIST" in saved_profile_subtitle.text
			and saved_career_day != null and "CAREER DAY 06" in saved_career_day.text
			and (challenge_body.get_node("Title") as Label).text == "Verify 8 prescriptions"
			and (challenge_body.get_node("Subtitle") as Label).text == "4 / 8 verified today"
			and challenge_bar != null and int(challenge_bar.value) == 4
			and int(challenge_bar.max_value) == 8)

	var settings_screen := (load(SETTINGS_SCENE) as PackedScene).instantiate()
	root.add_child(settings_screen)
	await process_frame
	var master_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider") as HSlider
	var sfx_slider := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider") as HSlider
	var window_option := settings_screen.get_node(
		"SafeArea/Column/Scroll/Body/DisplayCard/VBox/WindowRow/WindowOption") as OptionButton
	_check("settings controls initialize from the saved preferences",
		is_equal_approx(master_slider.value, 63.0)
			and is_equal_approx(sfx_slider.value, 27.0)
			and window_option.selected == 0)
	master_slider.value = 61.0
	sfx_slider.value = 34.0
	window_option.select(1)
	window_option.emit_signal("item_selected", 1)
	settings = manager.call("get_settings")
	_check("settings controls save preference changes immediately",
		is_equal_approx(float(settings.get("master_volume", 0.0)), 0.61)
			and is_equal_approx(float(settings.get("sfx_volume", 0.0)), 0.34)
			and bool(settings.get("fullscreen", false)))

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
