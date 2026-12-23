extends SceneTree

const MODE_SCENE := "res://scenes/ui/new_game_mode.tscn"
const SLOT_SCENE := "res://scenes/ui/save_slot_create.tscn"
const SETUP_SCENE := "res://scenes/ui/character_select.tscn"
const GAMEPLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"
const UI_SETTINGS := preload("res://scripts/ui/ui_settings.gd")
const USER_FILES := [
	"user://pps_encounter.cfg",
	"user://pps_career_slots.json",
	"user://pps_career_progression.json",
	"user://pps_save.json",
	"user://pps_save.bak.json",
	"user://pps_ui_settings.cfg",
]
var _backups: Dictionary = {}
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_save_files()
	root.size = Vector2i(1280, 720)
	var wizard := root.get_node("CareerWizard")
	var mode := (load(MODE_SCENE) as PackedScene).instantiate() as Control
	root.add_child(mode)
	current_scene = mode
	await process_frame
	mode.call("_on_career_pressed")
	_check(await _wait_for_scene(SLOT_SCENE, 180), "step 01 routes Career Mode into step 02")
	if _current_path() == SLOT_SCENE:
		var slot := current_scene as Control
		var name_field := slot.get_node("Column/CareerName") as LineEdit
		name_field.text = "Wizard Smoke Career"
		slot.call("_on_create_pressed")
		_check(await _wait_for_scene(SETUP_SCENE, 180), "step 02 saves a named slot and opens step 03")
	if _current_path() == SETUP_SCENE:
		var setup := current_scene as Control
		_check(int(setup.get("_wizard_step")) == 3 and bool(wizard.get("active")),
			"new career stays active while steps 03–06 are built")
		setup.call("_set_wizard_step", 4, false)
		setup.call("_on_tier_pressed", "student")
		setup.call("_set_wizard_step", 5, false)
		setup.call("_on_wizard_facility_selected", "dadmum_pharmacy")
		setup.call("_set_wizard_step", 6, false)
		var launch := setup.find_child("WizardStartShift", true, false) as Button
		_check(launch != null and not launch.disabled,
			"step 06 enables launch for the unlocked starter pharmacy")
		_set_reduced_motion(false)
		setup.call("_on_start_shift_pressed")
		var launch_config := ConfigFile.new()
		var config_ok := launch_config.load("user://pps_encounter.cfg") == OK
		var launch_config_ok := config_ok
		if config_ok:
			launch_config_ok = (
				launch_config.get_value("encounter", "pharmacy_scene_path", "") == GAMEPLAY_SCENE
				and bool(launch_config.get_value("encounter", "career_shift", false))
				and str(launch_config.get_value("encounter", "scenario_id", "")) == ""
				and not launch_config.has_section_key("encounter", "rotation_id")
				and not launch_config.has_section_key("encounter", "rotation_patient_scenario_ids")
			)
		_check(launch_config_ok,
			"launch selects production gameplay and clears stale case/rotation setup for the new career")
		_check(await _wait_for_scene(GAMEPLAY_SCENE, 240),
			"step 06 enters the production Dadmum pharmacy gameplay scene")
		var patient_spawner: Node = current_scene.get_node_or_null("Patients") \
			if is_instance_valid(current_scene) else null
		var staged_patients: Array = patient_spawner.get("sessions") if patient_spawner != null else []
		_check(patient_spawner != null and staged_patients.is_empty(),
			"station-owned career gameplay skips the hidden legacy dialogue queue")
		var slots := _load_slots()
		var slot_index := _find_slot(slots, str(wizard.get("slot_id")))
		var slot_data: Dictionary = slots[slot_index] as Dictionary if slot_index >= 0 else {}
		_check(bool(wizard.get("active")) and config_ok
			and str(slot_data.get("name", "")) == "Wizard Smoke Career"
			and str(slot_data.get("pharmacy_id", "")) == "dadmum_pharmacy"
			and str(slot_data.get("pharmacy_scene_path", "")) == GAMEPLAY_SCENE,
			"production handoff keeps the new career active and persists its starter facility")
		await _wait_for_transition_to_finish(240)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	var pharmacy_audio := root.get_node_or_null("PharmacyAudio")
	if pharmacy_audio != null and pharmacy_audio.has_method("stop_pharmacy_ambience"):
		pharmacy_audio.call("stop_pharmacy_ambience")
		await create_timer(0.75).timeout
		var ambience_player := pharmacy_audio.get("_ambience_player") as AudioStreamPlayer
		if ambience_player != null:
			ambience_player.stream = null
		pharmacy_audio.set("_ambience_stream", null)
	await process_frame
	await process_frame
	_restore_files()
	print("CAREER WIZARD LAUNCH TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _wait_for_scene(path: String, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if _current_path() == path:
			return true
		await process_frame
	return _current_path() == path


func _wait_for_transition_to_finish(max_frames: int) -> void:
	for _frame in range(max_frames):
		if root.get_node_or_null("PPS Scene Transition") == null:
			return
		await process_frame


func _set_reduced_motion(enabled: bool) -> void:
	UI_SETTINGS.set_reduced_motion(enabled)


func _current_path() -> String:
	return current_scene.scene_file_path if is_instance_valid(current_scene) else ""


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error("FAIL " + message)


func _save_files() -> void:
	for path in USER_FILES:
		_backups[path] = {
			"existed": FileAccess.file_exists(path),
			"bytes": FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray(),
		}


func _restore_files() -> void:
	for path in USER_FILES:
		var backup: Dictionary = _backups[path]
		if bool(backup.get("existed", false)):
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_buffer(backup.get("bytes", PackedByteArray()))
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _load_slots() -> Array:
	if not FileAccess.file_exists("user://pps_career_slots.json"):
		return []
	var file := FileAccess.open("user://pps_career_slots.json", FileAccess.READ)
	if file == null:
		return []
	var value: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return value as Array if value is Array else []


func _find_slot(slots: Array, slot_id: String) -> int:
	for index in range(slots.size()):
		if slots[index] is Dictionary and str((slots[index] as Dictionary).get("id", "")) == slot_id:
			return index
	return -1
