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
const PLAYER_SETTINGS_PATH := "user://player_settings.cfg"
const SAVE_VERSION := 1
const MAX_HISTORY_ENTRIES := 20
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const REBINDABLE_ACTIONS := [
	"move_forward", "move_back", "move_left", "move_right", "sprint", "interact",
	"carry", "patient_console", "toggle_perspective", "camera_shoulder", "camera_reset", "pause",
]
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const DAILY_GOALS := [
	{
		"goal_id": "verify_rx",
		"target": 5,
		"reward_xp": 250,
		"icon": "rx_check",
		"title": "Verify 5 prescriptions",
		"card_title": "Verify 5 prescriptions",
		"description": "Complete valid prescription verification.",
		"progress_label": "verified today",
	},
	{
		"goal_id": "catch_traps",
		"target": 2,
		"reward_xp": 300,
		"icon": "shield",
		"title": "Catch 2 allergy or interaction traps",
		"card_title": "Catch 2 clinical traps",
		"description": "Flag allergy or major interaction issues.",
		"progress_label": "traps caught",
	},
	{
		"goal_id": "high_safety_shift",
		"target": 1,
		"reward_xp": 200,
		"icon": "pulse",
		"title": "Complete 1 shift with ≥90% case safety",
		"card_title": "Complete a safe shift",
		"description": "Finish with at least 90% case-level safety.",
		"progress_label": "safe shifts",
	},
]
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
var _career_progression: RefCounted


func _ready() -> void:
	# Resolve a legacy CareerProgression document before loading the user profile:
	# older builds shared pps_save.json, while current progression writes its own file.
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	load_game()


func get_default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"profile": {
			"identity_schema_version": 1,
			"pharmacist_name": ProfileIdentity.DEFAULT_PHARMACIST_NAME,
			"selected_character_id": PharmacistCharacterCatalog.default_character_id(),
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
			"daily_goals": _new_daily_goal_state(Time.get_date_string_from_system()),
			"unlocked_modes": ["career", "quick", "formulary"],
			"unlocked_scenarios": [],
		},
		"shift_history": [],
		"settings": {
			"master_volume": 1.0,
			"sfx_volume": 0.80,
			"music_volume": 0.70,
			"ambience_volume": 0.45,
			"muted": false,
			"spatial_audio": true,
			"dialogue_mode": "cadence",
			"fullscreen": true,
			"display_mode": "fullscreen",
			"window_width": 1280,
			"window_height": 720,
			"render_scale": -1.0,
			"fps_cap": 0,
			"vsync": true,
			"shadow_quality": "auto",
			"brightness": 1.0,
			"gamma": 1.0,
			"ui_scale": 1.0,
			"reduced_motion": false,
			"camera_perspective": "third_person",
			"camera_shoulder": "right",
			"camera_fov": 65.0,
			"mouse_sensitivity": 1.0,
			"stick_sensitivity": 2.4,
			"invert_y": false,
			"camera_motion": false,
			"clinical_guidance": true,
			"typewriter_speed": 45.0,
			"text_scale": 1.0,
			"high_contrast_alerts": false,
			"input_bindings": {},
		},
	}


func load_game() -> void:
	_future_save_detected = false
	var defaults := get_default_data()
	var primary := _read_save(SAVE_PATH)
	if bool(primary.get("ok", false)):
		var loaded: Dictionary = primary.get("data", {}) as Dictionary
		var loaded_profile: Dictionary = loaded.get("profile", {}) as Dictionary
		var loaded_settings: Dictionary = loaded.get("settings", {}) as Dictionary
		var legacy_identity := int(loaded_profile.get("identity_schema_version", 0)) < 1
		var needs_migration := _has_default_gaps(defaults, loaded) \
			or int(loaded.get("save_version", 0)) != SAVE_VERSION or legacy_identity
		_data = _merge_defaults(defaults, loaded) as Dictionary
		_data["save_version"] = SAVE_VERSION
		_import_legacy_settings(loaded_settings)
		needs_migration = _normalize_profile_identity(legacy_identity) or needs_migration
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
			var backup_data: Dictionary = backup.get("data", {}) as Dictionary
			var backup_profile: Dictionary = backup_data.get("profile", {}) as Dictionary
			var backup_settings: Dictionary = backup_data.get("settings", {}) as Dictionary
			var legacy_identity := int(backup_profile.get("identity_schema_version", 0)) < 1
			_data = _merge_defaults(defaults, backup_data) as Dictionary
			_data["save_version"] = SAVE_VERSION
			_import_legacy_settings(backup_settings)
			_normalize_profile_identity(legacy_identity)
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
	_apply_settings(_data.get("settings", {}) as Dictionary, true)
	profile_updated.emit(get_profile())
	settings_updated.emit(get_settings())


func _normalize_profile_identity(legacy_identity: bool = false) -> bool:
	var profile := _data.get("profile", {}) as Dictionary
	var changed := false
	var saved_name := str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME))
	if legacy_identity and ProfileIdentity.normalize_pharmacist_name(saved_name).to_upper() == "MENSAH":
		saved_name = ProfileIdentity.DEFAULT_PHARMACIST_NAME
	var normalized_name := ProfileIdentity.normalize_pharmacist_name(saved_name)
	if str(profile.get("pharmacist_name", "")) != normalized_name:
		profile["pharmacist_name"] = normalized_name
		changed = true
	var selected_id := PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	if str(profile.get("selected_character_id", "")) != selected_id:
		profile["selected_character_id"] = selected_id
		changed = true
	if int(profile.get("identity_schema_version", 0)) != 1:
		profile["identity_schema_version"] = 1
		changed = true
	_data["profile"] = profile
	return changed


func _reset_daily_challenge_if_new_day() -> void:
	var profile := _data.get("profile", {}) as Dictionary
	var today := Time.get_date_string_from_system()
	var changed := false
	if str(profile.get("daily_challenge_date", "")) != today:
		profile["daily_challenge_date"] = today
		profile["daily_challenge_progress"] = 0
		changed = true

	var stored_goals: Variant = profile.get("daily_goals", {})
	var normalized_goals := _normalize_daily_goal_state(stored_goals, today)
	if not stored_goals is Dictionary or (stored_goals as Dictionary) != normalized_goals:
		profile["daily_goals"] = normalized_goals
		changed = true
	if not changed:
		return
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: daily progress reset was not persisted (%d)." % save_error)


func _new_daily_goal_state(date_key: String) -> Dictionary:
	var goals: Dictionary = {}
	for definition_value in DAILY_GOALS:
		var definition := definition_value as Dictionary
		goals[str(definition.get("goal_id", ""))] = {
			"progress": 0,
			"completed": false,
		}
	return {"date": date_key, "goals": goals}


func _normalize_daily_goal_state(value: Variant, today: String) -> Dictionary:
	if not value is Dictionary or str((value as Dictionary).get("date", "")) != today:
		return _new_daily_goal_state(today)
	var raw_goals: Variant = (value as Dictionary).get("goals", {})
	var normalized_goals := _new_daily_goal_state(today)
	var clean_goals: Dictionary = normalized_goals.get("goals", {}) as Dictionary
	var source_goals: Dictionary = raw_goals as Dictionary if raw_goals is Dictionary else {}
	for definition_value in DAILY_GOALS:
		var definition := definition_value as Dictionary
		var goal_id := str(definition.get("goal_id", ""))
		var target := maxi(1, int(definition.get("target", 1)))
		var stored: Variant = source_goals.get(goal_id, {})
		var progress := 0
		var completed := false
		if stored is Dictionary:
			progress = clampi(int((stored as Dictionary).get("progress", 0)), 0, target)
			completed = bool((stored as Dictionary).get("completed", false)) or progress >= target
		if completed:
			progress = target
		clean_goals[goal_id] = {"progress": progress, "completed": completed}
	normalized_goals["goals"] = clean_goals
	return normalized_goals


func configure_career_progression(career_progression: RefCounted) -> void:
	_career_progression = career_progression


func get_daily_goals() -> Array[Dictionary]:
	_ensure_daily_goals_for_today()
	var profile := _data.get("profile", {}) as Dictionary
	var daily_state: Dictionary = profile.get("daily_goals", {}) as Dictionary
	var progress_states: Dictionary = daily_state.get("goals", {}) as Dictionary
	var result: Array[Dictionary] = []
	for definition_value in DAILY_GOALS:
		var definition := (definition_value as Dictionary).duplicate(true)
		var goal_id := str(definition.get("goal_id", ""))
		var state: Dictionary = progress_states.get(goal_id, {}) as Dictionary
		definition["progress"] = clampi(int(state.get("progress", 0)), 0,
			maxi(1, int(definition.get("target", 1))))
		definition["completed"] = bool(state.get("completed", false))
		result.append(definition)
	return result


func increment_daily_goal(goal_id: String, amount: int = 1) -> Dictionary:
	var definition := _daily_goal_definition(goal_id)
	if definition.is_empty():
		return {"ok": false, "updated": false, "reason": "unknown_goal", "goal_id": goal_id}
	if amount <= 0:
		return {"ok": false, "updated": false, "reason": "invalid_amount", "goal_id": goal_id}
	_ensure_daily_goals_for_today()

	var profile := _data.get("profile", {}) as Dictionary
	var daily_state: Dictionary = profile.get("daily_goals", {}) as Dictionary
	var goal_states: Dictionary = daily_state.get("goals", {}) as Dictionary
	var state: Dictionary = goal_states.get(goal_id, {"progress": 0, "completed": false}) as Dictionary
	var target := maxi(1, int(definition.get("target", 1)))
	var current := clampi(int(state.get("progress", 0)), 0, target)
	if bool(state.get("completed", false)):
		return {
			"ok": true,
			"updated": false,
			"goal_id": goal_id,
			"progress": target,
			"target": target,
			"completed": true,
			"just_completed": false,
			"xp_awarded": 0,
		}

	var next_progress := mini(target, current + amount)
	var just_completed := next_progress >= target
	goal_states[goal_id] = {"progress": next_progress, "completed": just_completed}
	daily_state["goals"] = goal_states
	profile["daily_goals"] = daily_state
	_data["profile"] = profile

	var career_result: Dictionary = {}
	var xp_awarded := 0
	if just_completed:
		xp_awarded = maxi(0, int(definition.get("reward_xp", 0)))
		if _career_progression == null:
			_career_progression = CareerProgressionScript.new()
		career_result = _career_progression.call("award_bonus_xp", xp_awarded,
			"daily_goal", "%s:%s" % [str(daily_state.get("date", "")), goal_id])
		if not bool(career_result.get("ok", false)):
			push_warning("SaveManager: daily goal completed but Clinical XP could not be awarded.")
			xp_awarded = 0
		else:
			xp_awarded = maxi(0, int(career_result.get("xp_gained", xp_awarded)))

	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: daily goal progress changed in memory but could not be saved (%d)."
			% save_error)
	profile_updated.emit(get_profile())
	return {
		"ok": true,
		"updated": next_progress > current,
		"goal_id": goal_id,
		"progress": next_progress,
		"target": target,
		"completed": just_completed,
		"just_completed": just_completed,
		"xp_awarded": xp_awarded,
		"career_saved": bool(career_result.get("saved", true)),
		"saved": save_error == OK,
		"goal": definition.duplicate(true),
	}


func _daily_goal_definition(goal_id: String) -> Dictionary:
	for definition_value in DAILY_GOALS:
		var definition := definition_value as Dictionary
		if str(definition.get("goal_id", "")) == goal_id:
			return definition.duplicate(true)
	return {}


func _ensure_daily_goals_for_today() -> void:
	var today := Time.get_date_string_from_system()
	var profile := _data.get("profile", {}) as Dictionary
	var stored: Variant = profile.get("daily_goals", {})
	var normalized := _normalize_daily_goal_state(stored, today)
	if stored is Dictionary and (stored as Dictionary) == normalized:
		return
	profile["daily_goals"] = normalized
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: daily goals were reset in memory but could not be saved (%d)."
			% save_error)
	profile_updated.emit(get_profile())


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


func get_display_pharmacist_name() -> String:
	return ProfileIdentity.display_pharmacist_name(
		str((_data.get("profile", {}) as Dictionary).get(
			"pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))


func update_profile_identity(pharmacist_name: String, selected_character_id: String) -> Error:
	var profile := _data.get("profile", {}) as Dictionary
	profile["pharmacist_name"] = ProfileIdentity.normalize_pharmacist_name(pharmacist_name)
	profile["selected_character_id"] = PharmacistCharacterCatalog.resolve_character_id(
		selected_character_id)
	profile["identity_schema_version"] = 1
	_data["profile"] = profile
	var save_error := save_game()
	if save_error != OK:
		push_warning("SaveManager: profile identity changed in memory but could not be saved (%d)."
			% save_error)
	profile_updated.emit(get_profile())
	return save_error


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
	summary["pharmacist_name"] = get_display_pharmacist_name()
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
			"xp_thresholds", "level_before", "level_after", "credits_before", "safety_percent",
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
	var apply_bindings := settings_patch.has("input_bindings")
	for key_value in settings_patch.keys():
		var key := str(key_value)
		if not settings.has(key):
			continue
		match key:
			"master_volume", "sfx_volume", "music_volume", "ambience_volume":
				settings[key] = clampf(float(settings_patch[key_value]), 0.0, 1.0)
			"typewriter_speed":
				settings[key] = clampf(float(settings_patch[key_value]), 10.0, 100.0)
			"text_scale":
				settings[key] = clampf(float(settings_patch[key_value]), 0.80, 1.50)
			"camera_fov":
				settings[key] = clampf(float(settings_patch[key_value]), 55.0, 80.0)
			"mouse_sensitivity":
				settings[key] = clampf(float(settings_patch[key_value]), 0.20, 3.0)
			"stick_sensitivity":
				settings[key] = clampf(float(settings_patch[key_value]), 0.5, 6.0)
			"render_scale":
				var requested_scale := float(settings_patch[key_value])
				settings[key] = -1.0 if requested_scale <= 0.0 else clampf(requested_scale, 0.25, 1.0)
			"window_width":
				settings[key] = clampi(int(settings_patch[key_value]), 640, 7680)
			"window_height":
				settings[key] = clampi(int(settings_patch[key_value]), 480, 4320)
			"fps_cap":
				var requested_cap := int(settings_patch[key_value])
				settings[key] = requested_cap if requested_cap in [-1, 0, 30, 60, 90, 120] else 0
			"brightness":
				settings[key] = clampf(float(settings_patch[key_value]), 0.75, 1.25)
			"gamma":
				settings[key] = clampf(float(settings_patch[key_value]), 0.80, 1.20)
			"ui_scale":
				settings[key] = _normalize_ui_scale(float(settings_patch[key_value]))
			"fullscreen":
				settings[key] = bool(settings_patch[key_value])
				if not settings_patch.has("display_mode"):
					settings["display_mode"] = "fullscreen" if settings[key] else "windowed"
			"display_mode":
				var requested_mode := str(settings_patch[key_value]).to_lower()
				if requested_mode not in ["windowed", "fullscreen", "borderless"]:
					requested_mode = "fullscreen"
				settings[key] = requested_mode
				settings["fullscreen"] = requested_mode == "fullscreen"
			"shadow_quality":
				var requested_shadow := str(settings_patch[key_value]).to_lower()
				settings[key] = requested_shadow if requested_shadow in ["auto", "off", "low", "balanced", "high"] else "auto"
			"dialogue_mode":
				var requested_voice := str(settings_patch[key_value]).to_lower()
				settings[key] = requested_voice if requested_voice in ["cadence", "tts", "off"] else "cadence"
			"camera_perspective":
				settings[key] = "first_person" if str(settings_patch[key_value]) == "first_person" else "third_person"
			"camera_shoulder":
				settings[key] = "left" if str(settings_patch[key_value]) == "left" else "right"
			"input_bindings":
				settings[key] = _normalize_input_bindings(settings_patch[key_value])
			"muted", "spatial_audio", "vsync", "reduced_motion", "invert_y", \
			"camera_motion", "clinical_guidance", "high_contrast_alerts":
				settings[key] = bool(settings_patch[key_value])
	_data["settings"] = settings
	_apply_settings(settings, apply_bindings)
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
	var graphics := get_node_or_null("/root/GraphicsQuality")
	if graphics != null and graphics.has_method("reset_to_auto"):
		graphics.call("reset_to_auto")
	_apply_settings(get_settings(), true)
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
		"safety_percent": clampf(float(result.get("safety_percent", 0.0)), 0.0, 100.0),
		"completed": completed,
		"total": maxi(0, int(result.get("total", 0))),
		"catches": catches,
		"total_traps": maxi(0, int(result.get("total_traps", 0))),
		"elapsed_seconds": maxi(0, int(result.get("elapsed_seconds", 0))),
		"xp_earned": xp_earned,
		"credits_earned": credits_earned,
		"base_credits_earned": maxi(0, int(result.get("base_credits_earned", credits_earned))),
		"rotation_id": str(result.get("rotation_id", "")),
		"scenario_id": str(result.get("scenario_id", "")),
		"shift_modifier": str(result.get("shift_modifier", "standard")),
		"shift_multiplier": clampf(float(result.get("shift_multiplier", 1.0)), 1.0, 2.0),
		"sandbox_override": bool(result.get("sandbox_override", false)),
		"pre_duty_options": (result.get("pre_duty_options", {}) as Dictionary).duplicate(true) \
			if result.get("pre_duty_options", {}) is Dictionary else {},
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


func _import_legacy_settings(previously_saved: Dictionary = {}) -> void:
	var settings := _data.get("settings", {}) as Dictionary
	var cfg := ConfigFile.new()
	var has_ui_config := cfg.load(LEGACY_SETTINGS_PATH) == OK
	if has_ui_config:
		if _legacy_setting_missing(previously_saved, "master_volume") \
				and cfg.has_section_key("audio", "master_percent"):
			settings["master_volume"] = clampf(float(cfg.get_value("audio", "master_percent", 100.0)) / 100.0, 0.0, 1.0)
		if _legacy_setting_missing(previously_saved, "sfx_volume") \
				and cfg.has_section_key("audio", "sfx_percent"):
			settings["sfx_volume"] = clampf(float(cfg.get_value("audio", "sfx_percent", 80.0)) / 100.0, 0.0, 1.0)
		if _legacy_setting_missing(previously_saved, "music_volume") \
				and cfg.has_section_key("audio", "music_percent"):
			settings["music_volume"] = clampf(float(cfg.get_value("audio", "music_percent", 70.0)) / 100.0, 0.0, 1.0)
		if _legacy_setting_missing(previously_saved, "ambience_volume") \
				and cfg.has_section_key("audio", "ambience_percent"):
			settings["ambience_volume"] = clampf(float(cfg.get_value("audio", "ambience_percent", 45.0)) / 100.0, 0.0, 1.0)
		if _legacy_setting_missing(previously_saved, "muted") \
				and cfg.has_section_key("audio", "muted"):
			settings["muted"] = bool(cfg.get_value("audio", "muted", false))
		if _legacy_setting_missing(previously_saved, "dialogue_mode") \
				and cfg.has_section_key("audio", "voice_mode"):
			settings["dialogue_mode"] = str(cfg.get_value("audio", "voice_mode", "cadence"))
		if _legacy_setting_missing(previously_saved, "fullscreen") \
				and cfg.has_section_key("display", "fullscreen"):
			settings["fullscreen"] = bool(cfg.get_value("display", "fullscreen", true))
		if _legacy_setting_missing(previously_saved, "display_mode") \
				and cfg.has_section_key("display", "display_mode"):
			settings["display_mode"] = str(cfg.get_value("display", "display_mode", "fullscreen"))
		var legacy_resolution: Variant = cfg.get_value("display", "resolution", Vector2i(1280, 720))
		if legacy_resolution is Vector2i:
			if _legacy_setting_missing(previously_saved, "window_width"):
				settings["window_width"] = clampi((legacy_resolution as Vector2i).x, 640, 7680)
			if _legacy_setting_missing(previously_saved, "window_height"):
				settings["window_height"] = clampi((legacy_resolution as Vector2i).y, 480, 4320)
		if _legacy_setting_missing(previously_saved, "ui_scale"):
			settings["ui_scale"] = _normalize_ui_scale(float(cfg.get_value("display", "ui_scale", 1.0)))
		if _legacy_setting_missing(previously_saved, "reduced_motion"):
			settings["reduced_motion"] = bool(cfg.get_value("display", "reduced_motion", false))
	if _legacy_setting_missing(previously_saved, "display_mode") \
			and not (has_ui_config and cfg.has_section_key("display", "display_mode")):
		settings["display_mode"] = "fullscreen" if bool(settings.get("fullscreen", true)) else "windowed"

	var camera_cfg := ConfigFile.new()
	if camera_cfg.load(PLAYER_SETTINGS_PATH) == OK:
		if _legacy_setting_missing(previously_saved, "mouse_sensitivity"):
			settings["mouse_sensitivity"] = clampf(float(camera_cfg.get_value("camera", "mouse_sensitivity", 1.0)), 0.2, 3.0)
		if _legacy_setting_missing(previously_saved, "stick_sensitivity"):
			settings["stick_sensitivity"] = clampf(float(camera_cfg.get_value("camera", "stick_sensitivity", 2.4)), 0.5, 6.0)
		if _legacy_setting_missing(previously_saved, "invert_y"):
			settings["invert_y"] = bool(camera_cfg.get_value("camera", "invert_y", false))
		if _legacy_setting_missing(previously_saved, "camera_perspective"):
			settings["camera_perspective"] = "first_person" if bool(camera_cfg.get_value("camera", "first_person_default", false)) else "third_person"
		if _legacy_setting_missing(previously_saved, "camera_fov"):
			settings["camera_fov"] = clampf(float(camera_cfg.get_value("camera", "fov", 65.0)), 55.0, 80.0)
		if _legacy_setting_missing(previously_saved, "camera_shoulder"):
			settings["camera_shoulder"] = "left" if str(camera_cfg.get_value("camera", "camera_shoulder", "right")) == "left" else "right"
		if _legacy_setting_missing(previously_saved, "camera_motion"):
			settings["camera_motion"] = bool(camera_cfg.get_value("camera", "camera_motion", false))
	_data["settings"] = settings


func _legacy_setting_missing(previously_saved: Dictionary, key: String) -> bool:
	return previously_saved.is_empty() or not previously_saved.has(key)


func _normalize_ui_scale(scale_value: float) -> float:
	var closest := 1.0
	var closest_distance := INF
	for candidate_value in UiSettings.UI_SCALE_OPTIONS:
		var candidate := float(candidate_value)
		var distance := absf(candidate - scale_value)
		if distance < closest_distance:
			closest = candidate
			closest_distance = distance
	return closest


func _normalize_input_bindings(value: Variant) -> Dictionary:
	var normalized: Dictionary = {}
	var used_keys: Dictionary = {}
	if not value is Dictionary:
		return normalized
	for raw_action in (value as Dictionary).keys():
		var action := str(raw_action).strip_edges()
		if action not in REBINDABLE_ACTIONS:
			continue
		var key_code := int((value as Dictionary)[raw_action])
		if key_code > 0 and key_code < 16777216 and not used_keys.has(key_code):
			normalized[action] = key_code
			used_keys[key_code] = true
	return normalized


func _apply_settings(settings: Dictionary, apply_bindings: bool = false) -> void:
	_ensure_audio_bus("Master")
	var sfx_volume := clampf(float(settings.get("sfx_volume", 0.80)), 0.0, 1.0)
	for bus_name in [AUDIO_BUS_SFX, AUDIO_BUS_SFX_UI, AUDIO_BUS_SFX_WORLD, "UI", "SFX3D"]:
		_ensure_audio_bus(bus_name)
		_set_audio_volume(bus_name, sfx_volume)
	_ensure_audio_bus("Music")
	_ensure_audio_bus("Ambience")
	_set_audio_volume("Master", float(settings.get("master_volume", 1.0)))
	_set_audio_volume("Ambience", float(settings.get("ambience_volume", 0.45)))
	var master_index := AudioServer.get_bus_index("Master")
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, bool(settings.get("muted", false)))

	var music := get_node_or_null("/root/Music")
	if music != null and music.has_method("set_volume"):
		music.call("set_volume", clampf(float(settings.get("music_volume", 0.70)), 0.0, 1.0))
	var speech := get_node_or_null("/root/Speech")
	if speech != null and speech.has_method("set_voice_mode"):
		speech.call("set_voice_mode", str(settings.get("dialogue_mode", "cadence")))

	var graphics := get_node_or_null("/root/GraphicsQuality")
	if graphics != null and graphics.has_method("apply_preferences"):
		graphics.call("apply_preferences", settings)
	UiSettings.set_ui_scale(_normalize_ui_scale(float(settings.get("ui_scale", 1.0))))
	UiSettings.set_reduced_motion(bool(settings.get("reduced_motion", false)))
	if get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_factor = _normalize_ui_scale(float(settings.get("ui_scale", 1.0)))
	var spatial_audio := get_node_or_null("/root/AudioManager")
	if spatial_audio != null and spatial_audio.has_method("set_spatial_audio_enabled"):
		spatial_audio.call("set_spatial_audio_enabled", bool(settings.get("spatial_audio", true)))
	var pharmacy_audio := get_node_or_null("/root/PharmacyAudio")
	if pharmacy_audio != null and pharmacy_audio.has_method("set_spatial_audio_enabled"):
		pharmacy_audio.call("set_spatial_audio_enabled", bool(settings.get("spatial_audio", true)))

	if apply_bindings:
		_apply_input_bindings(settings)
	_apply_window_settings(settings)
	_apply_camera_settings(settings)
	_apply_accessibility_settings(settings)


func _apply_input_bindings(settings: Dictionary) -> void:
	InputMap.load_from_project_settings()
	var bindings: Dictionary = settings.get("input_bindings", {}) as Dictionary
	for action_value in bindings.keys():
		var action := str(action_value)
		if action not in REBINDABLE_ACTIONS or not InputMap.has_action(action):
			continue
		for event_value in InputMap.action_get_events(action).duplicate():
			if event_value is InputEventKey:
				InputMap.action_erase_event(action, event_value as InputEventKey)
		var key_code := int(bindings[action_value])
		var key_event := InputEventKey.new()
		key_event.keycode = key_code
		key_event.physical_keycode = key_code
		InputMap.action_add_event(action, key_event)


func _apply_window_settings(settings: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := str(settings.get("display_mode", "fullscreen" if bool(settings.get("fullscreen", true)) else "windowed"))
	var config := ConfigFile.new()
	var resolution := Vector2i(
		int(settings.get("window_width", 1280)), int(settings.get("window_height", 720)))
	if resolution.x <= 0 or resolution.y <= 0:
		if config.load(LEGACY_SETTINGS_PATH) == OK:
			var raw_resolution: Variant = config.get_value("display", "resolution", Vector2i.ZERO)
			if raw_resolution is Vector2i:
				resolution = raw_resolution
	match mode:
		"windowed":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if resolution.x > 0 and resolution.y > 0:
				DisplayServer.window_set_size(resolution)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var screen := DisplayServer.screen_get_size()
			DisplayServer.window_set_size(screen)
		"_":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func apply_player_preferences() -> void:
	var settings := get_settings()
	_apply_camera_settings(settings)
	_apply_accessibility_settings(settings)


func _apply_accessibility_settings(settings: Dictionary) -> void:
	if get_tree() == null or get_tree().root == null:
		return
	var hud := get_tree().root.find_child("Hud", true, false)
	if hud != null and hud.has_method("set_clinical_guidance_enabled"):
		hud.call("set_clinical_guidance_enabled", bool(settings.get("clinical_guidance", true)))
	for group_name in ["pps_accessibility_settings", "pps_accessibility_alert"]:
		for consumer in get_tree().get_nodes_in_group(group_name):
			if consumer.has_method("apply_accessibility_settings"):
				consumer.call("apply_accessibility_settings", settings)


func _apply_camera_settings(settings: Dictionary) -> void:
	var rig := get_tree().root.find_child("CameraRig", true, false) if get_tree() != null else null
	if rig != null and rig.is_node_ready():
		if rig.has_method("set_player_preferences"):
			rig.call("set_player_preferences",
				str(settings.get("camera_perspective", "third_person")) == "first_person",
				float(settings.get("camera_fov", 65.0)))
		if rig.has_method("set_shoulder_preference"):
			rig.call("set_shoulder_preference", str(settings.get("camera_shoulder", "right")))
		else:
			rig.set("shoulder_side", -1.0 if str(settings.get("camera_shoulder", "right")) == "left" else 1.0)
		if rig.has_method("set_camera_motion_enabled"):
			rig.call("set_camera_motion_enabled", bool(settings.get("camera_motion", false)))
	var input_router := get_tree().root.find_child("InputRouter", true, false) if get_tree() != null else null
	if input_router != null and input_router.has_method("apply_settings"):
		input_router.call("apply_settings", {
			"mouse_sensitivity": float(settings.get("mouse_sensitivity", 1.0)),
			"stick_sensitivity": float(settings.get("stick_sensitivity", 2.4)),
			"invert_y": bool(settings.get("invert_y", false)),
		})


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
