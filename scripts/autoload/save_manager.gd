extends Node
## Persistent career profile, shift history, and player settings.
## Writes are staged to a temporary file, flushed, and renamed into place; the
## previous primary save is retained as a backup before each normal write.

signal profile_updated(profile: Dictionary)
signal leveled_up(new_level: int, rank_title: String)
signal settings_updated(settings: Dictionary)

const SAVE_PATH := "user://pps_save.json"
const BACKUP_PATH := "user://pps_save.bak.json"
const LEGACY_SETTINGS_PATH := "user://pps_ui_settings.cfg"
const SAVE_VERSION := 1
const MAX_HISTORY_ENTRIES := 20
const INITIAL_LEVEL := 14
const INITIAL_XP_PROGRESS := 2450
const INITIAL_XP_THRESHOLD := 3000
const LEVEL_XP_INCREMENT := 250
const AUDIO_BUS_SFX := "SFX"
const AUDIO_BUS_SFX_UI := "SFX_UI"
const AUDIO_BUS_SFX_WORLD := "SFX_World"
const MIN_VOLUME_DB := -80.0

var _data: Dictionary = {}
var _future_save_detected := false


func _ready() -> void:
	load_game()


func get_default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"profile": {
			"pharmacist_name": "DR. MENSAH",
			"level": INITIAL_LEVEL,
			"current_xp": INITIAL_XP_PROGRESS,
			"xp_per_level": INITIAL_XP_THRESHOLD,
			"credits": 0,
			"shift_day": 1,
			"shifts_completed": 0,
			"total_prescriptions_verified": 0,
			"total_clinical_catches": 0,
			"best_accuracy": 0.0,
			"accuracy_streak": 0,
			"daily_challenge_progress": 0,
			"daily_challenge_goal": 15,
			"daily_challenge_date": Time.get_date_string_from_system(),
			"unlocked_modes": ["career", "quick", "formulary"],
			"unlocked_scenarios": [],
		},
		"shift_history": [],
		"settings": {
			"master_volume": 1.0,
			"sfx_volume": 0.80,
			"typewriter_speed": 45.0,
			"fullscreen": true,
		},
	}


func load_game() -> void:
	_future_save_detected = false
	var defaults := get_default_data()
	var primary := _read_save(SAVE_PATH)
	if bool(primary.get("ok", false)):
		var loaded: Dictionary = primary.get("data", {}) as Dictionary
		var needs_migration := _has_default_gaps(defaults, loaded) \
			or int(loaded.get("save_version", 0)) != SAVE_VERSION
		_data = _merge_defaults(defaults, loaded) as Dictionary
		_data["save_version"] = SAVE_VERSION
		if needs_migration:
			var migration_error := save_game()
			if migration_error != OK:
				push_warning("SaveManager: merged old save in memory but migration write failed (%d)."
					% migration_error)
	elif str(primary.get("reason", "")) == "future_version":
		_future_save_detected = true
		_data = defaults
		push_warning("SaveManager: save was written by a newer game version; preserving it without writes.")
	elif FileAccess.file_exists(BACKUP_PATH):
		var backup := _read_save(BACKUP_PATH)
		if bool(backup.get("ok", false)):
			_data = _merge_defaults(defaults, backup.get("data", {}) as Dictionary) as Dictionary
			_data["save_version"] = SAVE_VERSION
			push_warning("SaveManager: primary save was missing or invalid; restored the backup.")
			var restore_error := _write_json_atomic(SAVE_PATH, JSON.stringify(_data, "\t"))
			if restore_error != OK:
				push_warning("SaveManager: recovered profile in memory but could not restore primary (%d)."
					% restore_error)
		else:
			_data = defaults
			_import_legacy_settings()
			push_warning("SaveManager: both save files were invalid; starting with defaults.")
			var reset_error := _write_json_atomic(SAVE_PATH, JSON.stringify(_data, "\t"))
			if reset_error != OK:
				push_warning("SaveManager: could not create a fresh save (%d)." % reset_error)
	else:
		_data = defaults
		_import_legacy_settings()
		var first_save_error := _write_json_atomic(SAVE_PATH, JSON.stringify(_data, "\t"))
		if first_save_error != OK:
			push_warning("SaveManager: could not create the initial save (%d)." % first_save_error)

	_reset_daily_challenge_if_new_day()
	_apply_settings(_data.get("settings", {}) as Dictionary)
	profile_updated.emit(get_profile())
	settings_updated.emit(get_settings())


func _reset_daily_challenge_if_new_day() -> void:
	var profile := _data.get("profile", {}) as Dictionary
	var today := Time.get_date_string_from_system()
	if str(profile.get("daily_challenge_date", "")) == today:
		return
	profile["daily_challenge_date"] = today
	profile["daily_challenge_progress"] = 0
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: daily challenge reset was not persisted (%d)." % save_error)


func save_game() -> Error:
	if _future_save_detected:
		return ERR_UNAVAILABLE
	if _data.is_empty():
		_data = get_default_data()
	_data["save_version"] = SAVE_VERSION
	if FileAccess.file_exists(SAVE_PATH):
		var backup_error := _copy_file_atomic(SAVE_PATH, BACKUP_PATH)
		if backup_error != OK:
			push_warning("SaveManager: could not preserve the previous save (%d)." % backup_error)
			return backup_error
	return _write_json_atomic(SAVE_PATH, JSON.stringify(_data, "\t"))


func get_profile() -> Dictionary:
	return (_data.get("profile", {}) as Dictionary).duplicate(true)


func get_settings() -> Dictionary:
	return (_data.get("settings", {}) as Dictionary).duplicate(true)


func get_shift_history() -> Array[Dictionary]:
	var history: Array[Dictionary] = []
	for entry in _data.get("shift_history", []) as Array:
		if entry is Dictionary:
			history.append((entry as Dictionary).duplicate(true))
	return history


func get_rank_title(level: int) -> String:
	if level <= 2:
		return "INTERN PHARMACIST"
	if level <= 5:
		return "JUNIOR PHARMACIST"
	if level <= 9:
		return "CLINICAL PHARMACIST"
	return "SENIOR PHARMACIST"


func record_shift_completion(result: Dictionary) -> Dictionary:
	var profile := _data.get("profile", {}) as Dictionary
	var history := _data.get("shift_history", []) as Array
	var completion_id := str(result.get("completion_id", "")).strip_edges()
	if not completion_id.is_empty():
		for previous_entry in history:
			if previous_entry is Dictionary \
					and str((previous_entry as Dictionary).get("completion_id", "")) == completion_id:
				return _summary_from_history(result, previous_entry as Dictionary)

	var xp_before := maxi(0, int(profile.get("current_xp", 0)))
	var level_before := maxi(1, int(profile.get("level", INITIAL_LEVEL)))
	var xp_per_level_before := maxi(1,
		int(profile.get("xp_per_level", INITIAL_XP_THRESHOLD)))
	var xp_earned := int(result.get("xp_earned", 0))
	var new_level := level_before
	var new_xp_per_level := xp_per_level_before
	var xp_after := maxi(0, xp_before + xp_earned)
	var levels_reached: Array[int] = []
	var xp_thresholds: Array[int] = []
	while xp_after >= new_xp_per_level:
		xp_thresholds.append(new_xp_per_level)
		xp_after -= new_xp_per_level
		new_level += 1
		new_xp_per_level += LEVEL_XP_INCREMENT
		levels_reached.append(new_level)

	var accuracy := _normalize_accuracy(float(result.get("accuracy", 0.0)))
	var completed_orders := maxi(0, int(result.get("completed", 0)))
	var catches := maxi(0, int(result.get("catches", 0)))
	var credits_earned := maxi(0, int(result.get("credits_earned", 0)))
	var career_shift := _is_career_shift(result)
	var shift_day := maxi(1, int(profile.get("shift_day", 1)))
	var credits_before := maxi(0, int(profile.get("credits", 0)))
	var challenge_goal := maxi(1, int(profile.get("daily_challenge_goal", 15)))
	var today := Time.get_date_string_from_system()
	var challenge_progress_before := maxi(0,
		int(profile.get("daily_challenge_progress", 0)))
	if str(profile.get("daily_challenge_date", "")) != today:
		challenge_progress_before = 0
	profile["daily_challenge_date"] = today
	var challenge_progress_after := mini(challenge_goal,
		challenge_progress_before + completed_orders)

	profile["current_xp"] = xp_after
	profile["level"] = new_level
	profile["xp_per_level"] = new_xp_per_level
	profile["credits"] = credits_before + credits_earned
	profile["shifts_completed"] = maxi(0, int(profile.get("shifts_completed", 0))) + 1
	profile["total_prescriptions_verified"] = maxi(0,
		int(profile.get("total_prescriptions_verified", 0))) + completed_orders
	profile["total_clinical_catches"] = maxi(0,
		int(profile.get("total_clinical_catches", 0))) + catches
	profile["best_accuracy"] = maxf(float(profile.get("best_accuracy", 0.0)), accuracy)
	profile["accuracy_streak"] = maxi(0, int(profile.get("accuracy_streak", 0))) + 1 \
		if accuracy >= 80.0 else 0
	profile["daily_challenge_progress"] = challenge_progress_after
	# A completed result is committed immediately, but the career day advances
	# only when the player chooses START NEXT SHIFT. Retry therefore stays on the
	# same day and cannot accidentally skip a shift.
	profile["shift_day"] = shift_day
	_data["profile"] = profile

	var entry := _compact_history_entry(result, profile, shift_day, accuracy,
		completed_orders, catches, xp_earned, credits_earned, level_before, new_level)
	entry["completion_id"] = completion_id
	entry["xp_before"] = xp_before
	entry["xp_after"] = xp_after
	entry["xp_per_level_before"] = xp_per_level_before
	entry["xp_per_level_after"] = new_xp_per_level
	entry["credits_before"] = credits_before
	entry["credits_after"] = int(profile["credits"])
	entry["challenge_progress_before"] = challenge_progress_before
	entry["challenge_progress_after"] = challenge_progress_after
	entry["xp_thresholds"] = xp_thresholds.duplicate()
	history.append(entry)
	while history.size() > MAX_HISTORY_ENTRIES:
		history.pop_front()
	_data["shift_history"] = history

	var summary := result.duplicate(true)
	summary["xp_before"] = xp_before
	summary["xp_after"] = xp_after
	summary["xp_earned"] = xp_earned
	summary["xp_per_level"] = xp_per_level_before
	summary["xp_per_level_before"] = xp_per_level_before
	summary["xp_per_level_after"] = new_xp_per_level
	summary["xp_thresholds"] = xp_thresholds
	summary["level_before"] = level_before
	summary["level_after"] = new_level
	summary["current_level"] = level_before
	summary["credits_before"] = credits_before
	summary["credits_after"] = int(profile["credits"])
	summary["credits_earned"] = credits_earned
	summary["shift_day"] = shift_day
	summary["next_shift_day"] = shift_day
	summary["shifts_completed"] = int(profile["shifts_completed"])
	summary["career_shift"] = career_shift
	summary["pharmacist_name"] = str(profile.get("pharmacist_name", "DR. MENSAH"))
	summary["rank_title"] = get_rank_title(new_level)
	summary["accuracy_streak"] = int(profile["accuracy_streak"])
	summary["challenge_progress_before"] = challenge_progress_before
	summary["challenge_progress_after"] = challenge_progress_after
	summary["challenge_goal"] = challenge_goal

	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: shift results are live but could not be saved (%d)." % save_error)
	for level in levels_reached:
		leveled_up.emit(level, get_rank_title(level))
	profile_updated.emit(get_profile())
	return summary


func advance_career_day() -> Error:
	var profile := _data.get("profile", {}) as Dictionary
	profile["shift_day"] = maxi(1, int(profile.get("shift_day", 1))) + 1
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: career day advanced in memory but could not be saved (%d)."
			% save_error)
	profile_updated.emit(get_profile())
	return save_error


func _summary_from_history(result: Dictionary, entry: Dictionary) -> Dictionary:
	var summary := result.duplicate(true)
	for key in ["xp_before", "xp_after", "xp_per_level_before", "xp_per_level_after",
			"xp_thresholds", "level_before", "level_after", "credits_before",
			"credits_after", "challenge_progress_before", "challenge_progress_after",
			"shift_day", "xp_earned", "credits_earned"]:
		if entry.has(key):
			summary[key] = entry[key]
	summary["xp_per_level"] = int(entry.get("xp_per_level_before", INITIAL_XP_THRESHOLD))
	summary["current_level"] = int(entry.get("level_before", INITIAL_LEVEL))
	summary["shifts_completed"] = int((_data.get("profile", {}) as Dictionary)
		.get("shifts_completed", 0))
	summary["already_recorded"] = true
	return summary


func update_settings(settings_patch: Dictionary) -> Error:
	var settings := _data.get("settings", {}) as Dictionary
	for key_value in settings_patch.keys():
		var key := str(key_value)
		if not settings.has(key):
			continue
		match key:
			"master_volume", "sfx_volume":
				settings[key] = clampf(float(settings_patch[key_value]), 0.0, 1.0)
			"typewriter_speed":
				settings[key] = clampf(float(settings_patch[key_value]), 10.0, 100.0)
			"fullscreen":
				settings[key] = bool(settings_patch[key_value])
	_data["settings"] = settings
	_apply_settings(settings)
	var save_error := save_game()
	settings_updated.emit(get_settings())
	return save_error


func reset_save() -> void:
	_future_save_detected = false
	_data = get_default_data()
	# Reset is the one intentional exception to backup-before-replace: after a
	# successful reset, the backup must contain the new defaults, not the profile
	# the player explicitly asked to erase.
	var save_error := _write_json_atomic(SAVE_PATH, JSON.stringify(_data, "\t"))
	if save_error == OK:
		var backup_error := _copy_file_atomic(SAVE_PATH, BACKUP_PATH)
		if backup_error != OK:
			push_warning("SaveManager: reset succeeded but its default backup failed (%d)."
				% backup_error)
	else:
		push_warning("SaveManager: reset applied in memory but could not be written (%d)." % save_error)
	_apply_settings(get_settings())
	profile_updated.emit(get_profile())
	settings_updated.emit(get_settings())


func unlock_scenario(scenario_id: String) -> bool:
	var scenario := scenario_id.strip_edges()
	if scenario.is_empty():
		return false
	var profile := _data.get("profile", {}) as Dictionary
	var unlocked := profile.get("unlocked_scenarios", []) as Array
	if scenario in unlocked:
		return false
	unlocked.append(scenario)
	profile["unlocked_scenarios"] = unlocked
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: scenario unlock was not persisted (%d)." % save_error)
	profile_updated.emit(get_profile())
	return true


func is_scenario_unlocked(scenario_id: String) -> bool:
	var profile := _data.get("profile", {}) as Dictionary
	return scenario_id in (profile.get("unlocked_scenarios", []) as Array)


func unlock_mode(mode_id: String) -> bool:
	var mode := mode_id.strip_edges().to_lower()
	if mode.is_empty():
		return false
	var profile := _data.get("profile", {}) as Dictionary
	var unlocked := profile.get("unlocked_modes", []) as Array
	if mode in unlocked:
		return false
	unlocked.append(mode)
	profile["unlocked_modes"] = unlocked
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: mode unlock was not persisted (%d)." % save_error)
	profile_updated.emit(get_profile())
	return true


func _compact_history_entry(result: Dictionary, profile: Dictionary, shift_day: int,
		accuracy: float, completed: int, catches: int, xp_earned: int,
		credits_earned: int, level_before: int, level_after: int) -> Dictionary:
	return {
		"timestamp": Time.get_datetime_string_from_system(true),
		"shift_day": shift_day,
		"shift_title": str(result.get("shift_title", "SHIFT COMPLETE")),
		"accuracy": accuracy,
		"completed": completed,
		"total": maxi(0, int(result.get("total", 0))),
		"catches": catches,
		"total_traps": maxi(0, int(result.get("total_traps", 0))),
		"elapsed_seconds": maxi(0, int(result.get("elapsed_seconds", 0))),
		"xp_earned": xp_earned,
		"credits_earned": credits_earned,
		"level_before": level_before,
		"level_after": level_after,
		"case_log": _compact_case_log(result.get("case_log", [])),
	}


func _compact_case_log(raw_log: Variant) -> Array[Dictionary]:
	var compact: Array[Dictionary] = []
	if raw_log is Array:
		for value in raw_log as Array:
			if not value is Dictionary:
				continue
			var row := value as Dictionary
			compact.append({
				"status": str(row.get("status", "")),
				"title": str(row.get("title", "")),
				"xp_delta": int(row.get("xp_delta", 0)),
			})
	return compact


func _is_career_shift(result: Dictionary) -> bool:
	if result.has("career_shift"):
		return bool(result.get("career_shift", true))
	if result.has("is_career_shift"):
		return bool(result.get("is_career_shift", true))
	if result.has("mode"):
		return str(result.get("mode", "")).to_lower() == "career"
	return true


func _normalize_accuracy(value: float) -> float:
	var percentage := value * 100.0 if value <= 1.0 else value
	return clampf(percentage, 0.0, 100.0)


func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "reason": "open_error"}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not parser.data is Dictionary:
		return {"ok": false, "reason": "invalid_json"}
	var parsed := parser.data as Dictionary
	var save_version := int(parsed.get("save_version", 0))
	if save_version > SAVE_VERSION:
		return {"ok": false, "reason": "future_version"}
	return {"ok": true, "data": parsed as Dictionary}


func _merge_defaults(defaults: Variant, loaded: Variant) -> Variant:
	if _is_numeric_variant(defaults) and _is_numeric_variant(loaded):
		return int(loaded) if typeof(defaults) == TYPE_INT else float(loaded)
	if typeof(defaults) != typeof(loaded):
		return _deep_copy(defaults)
	if defaults is Dictionary:
		var merged: Dictionary = {}
		var source := loaded as Dictionary
		for key in (defaults as Dictionary).keys():
			if source.has(key):
				merged[key] = _merge_defaults((defaults as Dictionary)[key], source[key])
			else:
				merged[key] = _deep_copy((defaults as Dictionary)[key])
		for key in source.keys():
			if not merged.has(key):
				merged[key] = _deep_copy(source[key])
		return merged
	if loaded is Array:
		return (loaded as Array).duplicate(true)
	return loaded


func _is_numeric_variant(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _has_default_gaps(defaults: Variant, loaded: Variant) -> bool:
	if not _is_numeric_variant(defaults) or not _is_numeric_variant(loaded):
		if typeof(defaults) != typeof(loaded):
			return true
	if defaults is Dictionary:
		var source := loaded as Dictionary
		for key in (defaults as Dictionary).keys():
			if not source.has(key) or _has_default_gaps((defaults as Dictionary)[key], source.get(key)):
				return true
	return false


func _deep_copy(value: Variant) -> Variant:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	if value is Array:
		return (value as Array).duplicate(true)
	return value


func _import_legacy_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LEGACY_SETTINGS_PATH) != OK:
		return
	var settings := _data.get("settings", {}) as Dictionary
	if cfg.has_section_key("audio", "master_percent"):
		settings["master_volume"] = clampf(float(cfg.get_value("audio", "master_percent", 100.0)) / 100.0, 0.0, 1.0)
	if cfg.has_section_key("audio", "sfx_percent"):
		settings["sfx_volume"] = clampf(float(cfg.get_value("audio", "sfx_percent", 80.0)) / 100.0, 0.0, 1.0)
	if cfg.has_section_key("display", "fullscreen"):
		settings["fullscreen"] = bool(cfg.get_value("display", "fullscreen", true))
	_data["settings"] = settings


func _apply_settings(settings: Dictionary) -> void:
	_ensure_audio_bus("Master")
	var sfx_volume := float(settings.get("sfx_volume", 0.80))
	for bus_name in [AUDIO_BUS_SFX, AUDIO_BUS_SFX_UI, AUDIO_BUS_SFX_WORLD]:
		_ensure_audio_bus(bus_name)
		_set_audio_volume(bus_name, sfx_volume)
	_set_audio_volume("Master", float(settings.get("master_volume", 1.0)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings.get("fullscreen", true)) \
			else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


func _ensure_audio_bus(bus_name: String) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	if bus_name != "Master":
		AudioServer.set_bus_send(index, "Master")


func _set_audio_volume(bus_name: String, linear_value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var volume := clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index,
		MIN_VOLUME_DB if volume <= 0.0 else linear_to_db(volume))


func _write_json_atomic(path: String, text: String) -> Error:
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return write_error
	return _replace_file(temp_path, path)


func _copy_file_atomic(source_path: String, destination_path: String) -> Error:
	var source := FileAccess.open(source_path, FileAccess.READ)
	if source == null:
		return ERR_CANT_OPEN
	var bytes := source.get_buffer(source.get_length())
	source.close()
	var temp_path := destination_path + ".tmp"
	var destination := FileAccess.open(temp_path, FileAccess.WRITE)
	if destination == null:
		return ERR_CANT_OPEN
	destination.store_buffer(bytes)
	destination.flush()
	var write_error := destination.get_error()
	destination.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return write_error
	return _replace_file(temp_path, destination_path)


func _replace_file(temp_path: String, destination_path: String) -> Error:
	var temp_absolute := ProjectSettings.globalize_path(temp_path)
	var destination_absolute := ProjectSettings.globalize_path(destination_path)
	var rename_error := DirAccess.rename_absolute(temp_absolute, destination_absolute)
	if rename_error == OK:
		return OK
	if not FileAccess.file_exists(destination_path):
		DirAccess.remove_absolute(temp_absolute)
		return rename_error

	# Some platforms do not replace an existing target with rename(). Keep a
	# rollback copy while promoting the fully flushed temporary file.
	var rollback_path := destination_path + ".old"
	var rollback_absolute := ProjectSettings.globalize_path(rollback_path)
	if FileAccess.file_exists(rollback_path):
		DirAccess.remove_absolute(rollback_absolute)
	var move_old_error := DirAccess.rename_absolute(destination_absolute, rollback_absolute)
	if move_old_error != OK:
		DirAccess.remove_absolute(temp_absolute)
		return rename_error
	var promote_error := DirAccess.rename_absolute(temp_absolute, destination_absolute)
	if promote_error != OK:
		DirAccess.rename_absolute(rollback_absolute, destination_absolute)
		DirAccess.remove_absolute(temp_absolute)
		return promote_error
	DirAccess.remove_absolute(rollback_absolute)
	return OK
