extends SceneTree
## End-to-end menu/setup -> selected facility -> shift progression persistence check.
## Run: godot --headless --path . --script res://tests/career_launch_persistence_test.gd

const CareerScript := preload("res://scripts/progression/career_progression.gd")
const MenuScene := preload("res://scenes/ui/main_menu.tscn")
const CHARACTER_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const KRONUM_SCENE := "res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn"
const ENCOUNTER_CONFIG := "user://pps_encounter.cfg"
const CAREER_SAVE := "user://pps_career_progression.json"
const PROFILE_SAVE := "user://pps_save.json"
const PROFILE_BACKUP := "user://pps_save.bak.json"
const CAREER_SLOTS := "user://pps_career_slots.json"
const SCENARIO_ID := "lern_headache_guided_foundation"

var _checks := 0
var _failures := 0
var _previous_config := PackedByteArray()
var _previous_career_save := PackedByteArray()
var _previous_profile_save := PackedByteArray()
var _previous_profile_backup := PackedByteArray()
var _previous_career_slots := PackedByteArray()
var _had_previous_config := false
var _had_previous_career_save := false
var _had_previous_profile_save := false
var _had_previous_profile_backup := false
var _had_previous_career_slots := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("CAREER LAUNCH PERSISTENCE TESTS")
	_save_previous_files()
	root.size = Vector2i(1280, 720)
	_configure_three_unlocked_intern_shifts()
	_configure_existing_case_context()

	var menu := MenuScene.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame
	_check(menu.get_node_or_null("ShiftSceneButton") is Button,
		"main menu scene keeps the existing shift action available")
	menu.call("_on_tutorial_pressed")
	await process_frame
	var panel := menu.get_node("DifficultyCareerPanel") as Control
	_check(bool(panel.call("is_open")),
		"main menu opens the difficulty selector")
	panel.call("_on_tier_pressed", "intern")
	panel.call("_on_pharmacy_pressed", 1)
	var continue_button := panel.find_child("ContinueTier", true, false) as Button
	_check(continue_button != null and not continue_button.disabled,
		"unlocked Kronum can be selected for the intern profile")
	if continue_button != null:
		continue_button.pressed.emit()

	var waited_frames := 0
	while _current_scene_path() != KRONUM_SCENE and waited_frames < 240:
		await process_frame
		waited_frames += 1
	_check(_current_scene_path() == KRONUM_SCENE,
		"main-menu career launch dispatches directly to the selected Kronum facility")
	if _current_scene_path() == KRONUM_SCENE:
		var transition_frames := 0
		while root.get_node_or_null("PPS Scene Transition") != null and transition_frames < 60:
			await process_frame
			transition_frames += 1
		var world := current_scene as Node3D
		await process_frame
		await process_frame
		var station := world.get_node_or_null("PrescriptionStation")
		_check(world.get_node_or_null("Environment") != null
			and world.get_node_or_null("Player/Body") is CharacterBody3D
			and station != null and station.has_method("get_case_count")
			and int(station.call("get_case_count")) == 5,
			"selected Kronum entrypoint provides the live pharmacist, station and blind five-patient queue")
		var launch_config := ConfigFile.new()
		var config_loaded := launch_config.load(ENCOUNTER_CONFIG) == OK
		_check(config_loaded
			and not bool(launch_config.get_value("encounter", "sandbox_override", true))
			and launch_config.get_value("encounter", "pharmacy_id", "") == "kronum_pharmacy"
			and launch_config.get_value("encounter", "pharmacy_scene_path", "") == KRONUM_SCENE
			and launch_config.get_value("encounter", "difficulty_tier", "") == "intern"
			and bool(launch_config.get_value("encounter", "career_shift", false))
			and bool(launch_config.get_value("encounter", "blind_shift", false))
			and int(launch_config.get_value("encounter", "patient_queue_count", 0)) == 5,
			"main-menu launch persists the selected facility, tier and career queue before scene handoff")
		var persisted := CareerScript.new()
		var intern_state: Dictionary = persisted.call("get_tier_save_state", "intern")
		_check(str(persisted.call("get_active_difficulty")) == "intern"
			and int(intern_state.get("current_pharmacy_index", -1)) == 1
			and int(intern_state.get("shifts_completed", 0)) == 3,
			"launch records the chosen facility without losing the tier's previous progress")
		if station != null and station.has_method("_record_career_shift_progress"):
			var station_career = station.get("_career_progression")
			_check(station_career != null
				and str(station_career.call("get_active_difficulty")) == "intern"
				and station.get("_career_pharmacy_id") == "kronum_pharmacy"
				and bool(station.get("_career_shift")),
				"the Kronum station binds completion to the selected tier, facility and ranked shift mode")
			station.set("_case_index", int(station.call("get_case_count")))
			station.call("_finish_case_queue")
			var after_shift = CareerScript.new()
			var after_shift_state: Dictionary = after_shift.call("get_tier_save_state", "intern")
			var pharmacy_progress: Array = after_shift_state.get("pharmacy_progress", [])
			_check(bool(station.get("_career_shift_completed")) and pharmacy_progress.size() == 4
				and int(pharmacy_progress[1]) == 1
				and int(after_shift_state.get("shifts_completed", 0)) == 4,
				"finishing the selected Kronum shift advances its pharmacy progression gate")
			station.call("_finish_case_queue")
			var after_duplicate = CareerScript.new()
			var duplicate_state: Dictionary = after_duplicate.call("get_tier_save_state", "intern")
			_check(int(duplicate_state.get("shifts_completed", 0)) == 4,
				"a shift summary cannot award the same pharmacy completion twice")
			if OS.is_debug_build():
				station_career.call("set_sandbox_override", true)
				station.set("_career_shift_completion_attempted", false)
				var sandbox_completion := bool(station.call("_record_career_shift_progress"))
				var after_sandbox = CareerScript.new()
				var sandbox_state: Dictionary = after_sandbox.call("get_tier_save_state", "intern")
				_check(not sandbox_completion and int(sandbox_state.get("shifts_completed", 0)) == 4,
					"sandbox practice cannot award pharmacy shift progress")
				station_career.call("set_sandbox_override", false)

	if is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await process_frame
	root.get_tree().paused = false

	# Exercise the new flagship setup with an unlocked, non-default facility. The
	# selected entry scene must be the actual destination, not merely metadata
	# attached to the Dadmum gameplay scene.
	var selector := (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	root.add_child(selector)
	current_scene = selector
	await process_frame
	selector.call("_on_tier_pressed", "intern")
	selector.call("_on_pharmacy_pressed", 1)
	_check(str(selector.get("_selected_facility_id")) == "kronum_pharmacy",
		"the flagship setup retains the explicitly selected, unlocked Kronum facility")
	selector.call("_on_start_shift_pressed")
	var route_wait := 0
	while _current_scene_path() != KRONUM_SCENE and route_wait < 240:
		await process_frame
		route_wait += 1
	_check(_current_scene_path() == KRONUM_SCENE,
		"ranked start dispatches directly to the selected Kronum pharmacy entry scene")
	if _current_scene_path() == KRONUM_SCENE:
		var target := current_scene as Node3D
		await process_frame
		await process_frame
		var selected_station := target.get_node_or_null("PrescriptionStation")
		_check(target != null and target.get_node_or_null("Environment") != null
			and target.get_node_or_null("Player/Body") is CharacterBody3D
			and selected_station != null and selected_station.has_method("get_case_count")
			and int(selected_station.call("get_case_count")) == 5,
			"selected pharmacy loads its playable pharmacist, live station and blind five-patient shift")
		var selected_config := ConfigFile.new()
		var config_loaded := selected_config.load(ENCOUNTER_CONFIG) == OK
		_check(config_loaded
			and selected_config.get_value("encounter", "pharmacy_id", "") == "kronum_pharmacy"
			and selected_config.get_value("encounter", "pharmacy_scene_path", "") == KRONUM_SCENE
			and selected_config.get_value("encounter", "difficulty_tier", "") == "intern"
			and bool(selected_config.get_value("encounter", "career_shift", false))
			and bool(selected_config.get_value("encounter", "blind_shift", false)),
			"selected tier, facility, blind-queue and career-shift flags persist before scene handoff")
		_check(selected_station != null
			and bool(selected_station.get("_career_shift"))
			and str(selected_station.get("_career_difficulty_tier")) == "intern"
			and str(selected_station.get("_career_pharmacy_id")) == "kronum_pharmacy",
			"Kronum's live station binds shift completion to the persisted career tier and facility")
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await process_frame
	_restore_previous_files()
	_report_and_quit()


func _configure_three_unlocked_intern_shifts() -> void:
	var career = CareerScript.new()
	career.call("reset_difficulty_profile", "intern")
	career.call("set_active_difficulty", "intern")
	for _i in range(3):
		career.call("complete_shift", "dadmum_pharmacy", "intern")


func _configure_existing_case_context() -> void:
	var config := ConfigFile.new()
	config.set_value("encounter", "scenario_id", SCENARIO_ID)
	config.set_value("encounter", "mode", "guided")
	config.set_value("encounter", "level", "foundation")
	config.set_value("encounter", "difficulty_tier", "")
	config.set_value("encounter", "pharmacy_id", "dadmum_pharmacy")
	config.set_value("encounter", "sandbox_override", true)
	_check(config.save(ENCOUNTER_CONFIG) == OK,
		"test preserves a valid case learner level before selector launch")


func _save_previous_files() -> void:
	if FileAccess.file_exists(ENCOUNTER_CONFIG):
		_had_previous_config = true
		_previous_config = FileAccess.get_file_as_bytes(ENCOUNTER_CONFIG)
	if FileAccess.file_exists(CAREER_SAVE):
		_had_previous_career_save = true
		_previous_career_save = FileAccess.get_file_as_bytes(CAREER_SAVE)
	if FileAccess.file_exists(PROFILE_SAVE):
		_had_previous_profile_save = true
		_previous_profile_save = FileAccess.get_file_as_bytes(PROFILE_SAVE)
	if FileAccess.file_exists(PROFILE_BACKUP):
		_had_previous_profile_backup = true
		_previous_profile_backup = FileAccess.get_file_as_bytes(PROFILE_BACKUP)
	if FileAccess.file_exists(CAREER_SLOTS):
		_had_previous_career_slots = true
		_previous_career_slots = FileAccess.get_file_as_bytes(CAREER_SLOTS)


func _restore_previous_files() -> void:
	_restore_file(ENCOUNTER_CONFIG, _had_previous_config, _previous_config)
	_restore_file(CAREER_SAVE, _had_previous_career_save, _previous_career_save)
	_restore_file(PROFILE_SAVE, _had_previous_profile_save, _previous_profile_save)
	_restore_file(PROFILE_BACKUP, _had_previous_profile_backup, _previous_profile_backup)
	_restore_file(CAREER_SLOTS, _had_previous_career_slots, _previous_career_slots)


func _restore_file(path: String, existed_before: bool, original_bytes: PackedByteArray) -> void:
	if existed_before:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(original_bytes)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _current_scene_path() -> String:
	if not is_instance_valid(current_scene):
		return ""
	return current_scene.scene_file_path


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("CAREER LAUNCH PERSISTENCE TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
