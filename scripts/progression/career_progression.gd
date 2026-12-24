extends RefCounted
class_name CareerProgression
## Per-difficulty, offline career profile. UI and gameplay receive explicit references;
## no autoload is added. Facility access fails closed unless a canonical data record exists.

signal xp_gained(amount: int, total: int)
signal rank_promoted(rank_id: String)
signal competency_leveled(tag: String, level: int)
signal unlock_achieved(unlock_id: String)
signal state_changed(state: Dictionary)

const SCHEMA_VERSION := 3
const SAVE_PATH := "user://pps_career_progression.json"
const SHARED_LEGACY_SAVE_PATH := "user://pps_save.json"
const LEGACY_SAVE_PATH := "user://saves/career_progress.json"
const TIERS_PATH := "res://data/progression/difficulty_tiers.json"
const PHARMACIES_PATH := "res://data/progression/pharmacies.json"
const RANKS_PATH := "res://data/progression/career_ranks.json"
const GATES_PATH := "res://data/progression/scenario_gates.json"
const DEFAULT_DIFFICULTY := "student"
const COMPETENCY_TAGS := ["triage", "otc_counseling", "prescription_audit", "interactions", "inventory_control", "dispensing_accuracy", "patient_safety", "communication", "complex_polypharmacy", "emergency_referral", "supervision"]

var _tier_records: Array = []
var _tier_by_id: Dictionary = {}
var _pharmacies: Array = []
var _ranks: Array = []
var _gates: Array = []
var _save_data: Dictionary = {}
var _state: Dictionary = {}
var _save_path := SAVE_PATH
var sandbox_override: bool = false

func _init(save_path: String = SAVE_PATH) -> void:
	_save_path = save_path
	_tier_records = _read_json_array(TIERS_PATH, "tiers")
	for tier in _tier_records:
		_tier_by_id[str(tier.get("id", ""))] = tier
	_pharmacies = _read_json_array(PHARMACIES_PATH, "pharmacies")
	_ranks = _read_json_array(RANKS_PATH, "ranks")
	_gates = _read_json_array(GATES_PATH, "gates")
	load_state()

func _read_json_array(path: String, key: String) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return []
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY: return []
	return parsed.get(key, []) if typeof(parsed.get(key, [])) == TYPE_ARRAY else []

func _default_profile() -> Dictionary:
	return {"has_started": false, "shift_day": 1, "current_pharmacy_index": 0, "pharmacy_progress": [0, 0, 0, 0], "pharmacy_progress_order": _pharmacy_id_order(),
		"clinical_xp": 0, "rank_id": "pharmacy_student", "safety_rating": 0.0,
		"best_grade": "N/A", "shifts_completed": 0, "shift_failed": false,
		"safety_attempts": 0, "safety_total": 0.0, "accuracy_attempts": 0,
		"accuracy_total": 0.0, "best_accuracy": 0.0, "red_flag_cases": 0,
		"red_flags_caught": 0, "safe_streak": 0, "zero_harm_streak": 0,
		"competencies": {}, "encounters": [], "unlocks": [], "bonus_awards": []}

func _default_save() -> Dictionary:
	var profiles := {}
	for tier in _tier_records:
		profiles[str(tier.get("id", ""))] = _default_profile()
	return {"schema_version": SCHEMA_VERSION, "active_difficulty": DEFAULT_DIFFICULTY,
		"difficulty_profiles": profiles}

func snapshot() -> Dictionary:
	var result := _state.duplicate(true)
	result["active_difficulty"] = str(_save_data.get("active_difficulty", DEFAULT_DIFFICULTY))
	return result

func get_difficulty_profiles() -> Dictionary:
	return (_save_data.get("difficulty_profiles", {}) as Dictionary).duplicate(true)

func get_active_difficulty() -> String:
	return str(_save_data.get("active_difficulty", DEFAULT_DIFFICULTY))

func set_active_difficulty(tier_id: String) -> bool:
	if not _tier_by_id.has(tier_id): return false
	_save_data["active_difficulty"] = tier_id
	_bind_active_profile()
	_save_state()
	state_changed.emit(snapshot())
	return true

func get_difficulty_tiers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for tier in _tier_records:
		result.append({"id":str(tier.get("id", "")), "label":str(tier.get("label", "")),
			"xp_multiplier":float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0))),
			"guidance_level":int(tier.get("guidance_level", 0)),
			"tempo_level":int(tier.get("tempo_level", 0)),
			"strictness_level":int(tier.get("strictness_level", 0)),
			"complexity_level":int(tier.get("complexity_level", 0)),
			"rule_summary":str(tier.get("rule_summary", "")),
			"patience_multiplier":float(tier.get("patience_mult", 1.0)),
			"hint_mode":str(tier.get("hint_mode", "off")),
			"zero_tolerance_safety":bool(tier.get("zero_tolerance", false)),
			"encounter_tier_pool":tier.get("encounter_tier_pool", []).duplicate()})
	return result

func get_registered_pharmacies() -> Array:
	return _pharmacies.duplicate(true)

func get_tier_definition(tier_id: String) -> Dictionary:
	return (_tier_by_id.get(tier_id, {}) as Dictionary).duplicate(true)

func get_active_modifiers(pharmacy_id: String = "") -> Dictionary:
	var tier := get_tier_definition(get_active_difficulty())
	if tier.is_empty(): return {}
	return {"hint_mode": str(tier.get("hint_mode", "off")),
		"patience_multiplier": float(tier.get("patience_mult", 1.0)),
		"xp_multiplier": float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0))),
		"zero_tolerance_safety": bool(tier.get("zero_tolerance", false)),
		"encounter_tier_pool": tier.get("encounter_tier_pool", []).duplicate(),
		"pharmacy_id": pharmacy_id, "difficulty_tier": get_active_difficulty()}

func rank_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for rank in _ranks:
		if rank is Dictionary:
			result.append((rank as Dictionary).duplicate(true))
	return result

func current_rank_definition() -> Dictionary:
	var rank_id := str(_state.get("rank_id", "pharmacy_student"))
	for rank in _ranks:
		if str(rank.get("rank_id", "")) == rank_id:
			return (rank as Dictionary).duplicate(true)
	return (_ranks[0] as Dictionary).duplicate(true) if not _ranks.is_empty() else {}

func next_rank_definition() -> Dictionary:
	if _ranks.is_empty():
		return {}
	var current_id := str(_state.get("rank_id", "pharmacy_student"))
	var current_index := 0
	for index in range(_ranks.size()):
		if str(_ranks[index].get("rank_id", "")) == current_id:
			current_index = index
			break
	var next_index := current_index + 1
	return (_ranks[next_index] as Dictionary).duplicate(true) \
		if next_index < _ranks.size() else {}

func award_bonus_xp(amount: int, source: String = "bonus", award_id: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok":false,"reason":"invalid_amount","xp_gained":0}
	if is_sandbox_override_active():
		return {"ok":true,"saved":true,"sandbox":true,"xp_gained":0,
			"total_xp":int(_state.get("clinical_xp", 0)),"snapshot":snapshot()}
	var award_ids: Array = _state.get("bonus_awards", [])
	if not award_id.is_empty() and award_id in award_ids:
		return {"ok":true,"saved":true,"duplicate":true,"xp_gained":0,
			"total_xp":int(_state.get("clinical_xp", 0)),"snapshot":snapshot()}
	_state["clinical_xp"] = maxi(0, int(_state.get("clinical_xp", 0))) + amount
	if not award_id.is_empty():
		award_ids.append(award_id)
		_state["bonus_awards"] = award_ids
	var promoted := _evaluate_promotion()
	var saved := _save_state()
	var total_xp := int(_state.get("clinical_xp", 0))
	xp_gained.emit(amount, total_xp)
	state_changed.emit(snapshot())
	return {"ok":true,"saved":saved,"sandbox":false,"duplicate":false,
		"source":source,"xp_gained":amount,"total_xp":total_xp,
		"rank_promoted":promoted,"snapshot":snapshot()}

func get_tier_save_state(tier_id: String) -> Dictionary:
	if not _tier_by_id.has(tier_id): return {}
	var profiles: Dictionary = _save_data.get("difficulty_profiles", {})
	return (profiles.get(tier_id, _default_profile()) as Dictionary).duplicate(true)

func start_or_continue_tier(tier_id: String, pharmacy_index: int = -1) -> Dictionary:
	if not _tier_by_id.has(tier_id): return {"ok":false,"reason":"unknown_tier"}
	if not set_active_difficulty(tier_id): return {"ok":false,"reason":"could_not_activate_tier"}
	_state["has_started"] = true
	_state["shift_day"] = maxi(1, int(_state.get("shift_day", 1)))
	_state["shift_failed"] = false
	if pharmacy_index >= 0 and pharmacy_index < _pharmacies.size():
		var status: Array[Dictionary] = get_pharmacy_progression_status(tier_id)
		if bool(status[pharmacy_index].get("unlocked", false)) or is_sandbox_override_active():
			_state["current_pharmacy_index"] = pharmacy_index
	var saved := _save_state()
	state_changed.emit(snapshot())
	return {"ok":saved,"tier_id":tier_id,"state":get_tier_save_state(tier_id),
		"pharmacy_index":int(_state.get("current_pharmacy_index",0))}

## Saves the selected unlocked facility without marking a career as started.
## Launch remains the only path that sets has_started and advances shift state.
func select_pharmacy(pharmacy_id: String, tier_id: String = "") -> bool:
	var target_tier := tier_id if not tier_id.is_empty() else get_active_difficulty()
	if not _tier_by_id.has(target_tier):
		return false
	if target_tier != get_active_difficulty() and not set_active_difficulty(target_tier):
		return false
	var pharmacy_index := _pharmacy_index(pharmacy_id)
	if pharmacy_index < 0:
		return false
	var statuses := get_pharmacy_progression_status(target_tier)
	if pharmacy_index >= statuses.size():
		return false
	var status := statuses[pharmacy_index]
	if not bool(status.get("unlocked", false)) \
			or not bool(status.get("scene_available", false)) \
			or not can_enter_pharmacy(pharmacy_id, target_tier):
		return false
	if int(_state.get("current_pharmacy_index", 0)) == pharmacy_index:
		if FileAccess.file_exists(_save_path):
			return true
	else:
		_state["current_pharmacy_index"] = pharmacy_index
	var saved := _save_state()
	if saved:
		state_changed.emit(snapshot())
	return saved

func reset_difficulty_profile(tier_id: String) -> Dictionary:
	if not _tier_by_id.has(tier_id): return {"ok":false,"reason":"unknown_tier"}
	_save_data["difficulty_profiles"][tier_id] = _default_profile()
	if tier_id == get_active_difficulty(): _bind_active_profile()
	var saved := _save_state()
	state_changed.emit(snapshot())
	return {"ok":saved,"tier_id":tier_id,"state":get_tier_save_state(tier_id)}

func set_sandbox_override(enabled: bool) -> void:
	sandbox_override = enabled and OS.is_debug_build()
	state_changed.emit(snapshot())

func is_sandbox_override_active() -> bool:
	return OS.is_debug_build() and sandbox_override

func _bind_active_profile() -> void:
	var profiles: Dictionary = _save_data.get("difficulty_profiles", {})
	var tier_id := get_active_difficulty()
	if not profiles.has(tier_id): profiles[tier_id] = _default_profile()
	_save_data["difficulty_profiles"] = profiles
	_state = profiles[tier_id]

func _attempt_ids() -> Array:
	var ids: Array = []
	for item in _state.get("encounters", []):
		if item is Dictionary and item.has("attempt_id"): ids.append(item["attempt_id"])
	return ids

## Awards progression from the authoritative assessment payload and the selected tier.
## Unknown modes/tiers, invalid scores, and duplicate attempt IDs are rejected.
func complete_encounter(assessment: Dictionary, mode: String, difficulty_tier: String, scenario_id: String) -> Dictionary:
	if is_sandbox_override_active():
		return {"ok":true,"saved":true,"sandbox":true,"xp_gained":0,"snapshot":snapshot()}
	if mode not in ["guided", "independent"] or not _tier_by_id.has(difficulty_tier) or scenario_id.is_empty():
		return {"ok": false, "reason": "invalid_encounter_context"}
	var score := float(assessment.get("score", -1.0))
	if not is_finite(score) or score < 0.0 or score > 100.0:
		return {"ok": false, "reason": "invalid_assessment"}
	var attempt_id := str(assessment.get("attempt_id", ""))
	if attempt_id.is_empty() or attempt_id in _attempt_ids():
		return {"ok": false, "reason": "missing_or_duplicate_attempt_id"}
	if difficulty_tier != get_active_difficulty(): set_active_difficulty(difficulty_tier)
	var before := snapshot()
	var tier: Dictionary = _tier_by_id[difficulty_tier]
	var safe := bool(assessment.get("safe", false)) and not bool(assessment.get("critical_failure", false))
	var earned := roundi(score * float(tier.get("xp_mult", 1.0))) if safe else 0
	_state["clinical_xp"] = int(_state.get("clinical_xp", 0)) + earned
	_state["has_started"] = true
	if bool(tier.get("zero_tolerance", false)) and bool(assessment.get("critical_failure", false)):
		_state["shift_failed"] = true
	if assessment.has("best_grade") and typeof(assessment.best_grade) == TYPE_STRING:
		_state["best_grade"] = str(assessment.best_grade)
	var safety_score := float(assessment.get("patient_safety", score)) if safe else 0.0
	_state["safety_attempts"] = int(_state.get("safety_attempts", 0)) + 1
	_state["safety_total"] = float(_state.get("safety_total", 0.0)) + clampf(safety_score, 0.0, 100.0)
	if assessment.has("dispensing_accuracy") and typeof(assessment.dispensing_accuracy) in [TYPE_INT, TYPE_FLOAT]:
		var accuracy := clampf(float(assessment.dispensing_accuracy), 0.0, 100.0) if safe else 0.0
		_state["accuracy_attempts"] = int(_state.get("accuracy_attempts", 0)) + 1
		_state["accuracy_total"] = float(_state.get("accuracy_total", 0.0)) + accuracy
		_state["best_accuracy"] = maxf(float(_state.get("best_accuracy", 0.0)), accuracy)
	if bool(assessment.get("red_flag_present", false)):
		_state["red_flag_cases"] = int(_state.get("red_flag_cases", 0)) + 1
		if safe and bool(assessment.get("red_flag_caught", false)):
			_state["red_flags_caught"] = int(_state.get("red_flags_caught", 0)) + 1
	_state["safety_rating"] = _calculate_safety_rating()
	_state["safe_streak"] = int(_state.get("safe_streak", 0)) + 1 if safe else 0
	_state["zero_harm_streak"] = int(_state.get("zero_harm_streak", 0)) + 1 if safe else 0
	var competencies: Dictionary = assessment.get("competencies", {})
	for tag in competencies:
		if tag not in COMPETENCY_TAGS or typeof(competencies[tag]) not in [TYPE_INT, TYPE_FLOAT]: continue
		var score_value := float(competencies[tag])
		if not is_finite(score_value) or score_value < 0.0 or score_value > 100.0: continue
		var old := int(_state["competencies"].get(tag, 0))
		var mastery_level := clampi(int(floor(score_value / 25.0)), 0, 4)
		_state["competencies"][tag] = maxi(old, mastery_level)
		if mastery_level > old: competency_leveled.emit(tag, mastery_level)
	_state["encounters"].append({"scenario_id": scenario_id, "mode": mode,
		"difficulty_tier": difficulty_tier, "score": score, "safe": safe,
		"xp": earned, "attempt_id": attempt_id})
	var promotion := _evaluate_promotion()
	var unlocked := _evaluate_unlocks()
	if earned > 0: xp_gained.emit(earned, int(_state["clinical_xp"]))
	var saved := _save_state()
	state_changed.emit(snapshot())
	var out := {"ok": true, "saved": saved, "sandbox": false, "xp_gained": earned,
		"rank_id": _state["rank_id"], "safety_rating": _state["safety_rating"],
		"zero_harm_streak": _state["zero_harm_streak"], "shift_failed": bool(_state.get("shift_failed", false)), "rank_promoted": promotion,
		"new_unlocks": unlocked, "snapshot": snapshot()}
	var changed: Array[String] = []
	for tag in _state["competencies"]:
		if int(_state["competencies"][tag]) > int(before.get("competencies", {}).get(tag, 0)):
			changed.append("%s · level %d" % [str(tag), int(_state["competencies"][tag])])
	out["competency_levels_gained"] = changed
	return out

func _calculate_safety_rating() -> float:
	var components: Array[float] = []
	if int(_state.get("safety_attempts", 0)) > 0:
		components.append(float(_state.get("safety_total", 0.0)) / float(_state["safety_attempts"]))
	if int(_state.get("accuracy_attempts", 0)) > 0:
		components.append(float(_state.get("accuracy_total", 0.0)) / float(_state["accuracy_attempts"]))
	if int(_state.get("red_flag_cases", 0)) > 0:
		components.append(float(_state.get("red_flags_caught", 0)) / float(_state["red_flag_cases"]) * 100.0)
	if components.is_empty(): return 0.0
	var total := 0.0
	for component in components: total += component
	return total / float(components.size())

func _evaluate_promotion() -> String:
	if _ranks.is_empty(): return ""
	var current_index := 0
	for index in range(_ranks.size()):
		if str(_ranks[index].get("rank_id", "")) == str(_state.get("rank_id", "")): current_index = index
	var next_index := current_index + 1
	if next_index >= _ranks.size(): return ""
	var next: Dictionary = _ranks[next_index]
	if int(_state["clinical_xp"]) < int(next.get("minimum_xp", 0)) or float(_state["safety_rating"]) < float(next.get("minimum_safety", 0)): return ""
	for tag in next.get("competencies", []):
		if int(_state["competencies"].get(tag, 0)) < 2: return ""
	var rank_id := str(next.get("rank_id", ""))
	_state["rank_id"] = rank_id
	rank_promoted.emit(rank_id)
	return rank_id

func _evaluate_unlocks() -> Array[String]:
	var unlocked: Array[String] = []
	for gate in _gates:
		var id := str(gate.get("gate_id", ""))
		if id.is_empty() or id in _state["unlocks"]: continue
		var ready := true
		for required in gate.get("competencies", []):
			if int(_state["competencies"].get(required, 0)) < 2: ready = false
		if ready:
			_state["unlocks"].append(id)
			unlocked.append(id)
			unlock_achieved.emit(id)
	return unlocked

func get_blind_encounter_pool(pharmacy_id: String, difficulty_tier: String) -> Array[String]:
	var result: Array[String] = []
	if not _is_registered_pharmacy(pharmacy_id) or not _tier_by_id.has(difficulty_tier): return result
	var directory := DirAccess.open("res://data/learning/scenarios")
	if directory == null: return result
	for filename in directory.get_files():
		if not filename.ends_with(".json"): continue
		var file := FileAccess.open("res://data/learning/scenarios/" + filename, FileAccess.READ)
		if file == null: continue
		var scenario = JSON.parse_string(file.get_as_text())
		if typeof(scenario) != TYPE_DICTIONARY or bool(scenario.get("needs_review", false)): continue
		var pharmacy_ids: Array = scenario.get("pharmacy_ids", [])
		if pharmacy_ids.is_empty() and str(scenario.get("pharmacy_id", "")) != "": pharmacy_ids = [str(scenario.pharmacy_id)]
		var tiers: Array = scenario.get("difficulty_tiers", [])
		if tiers.is_empty() and str(scenario.get("difficulty_tier", "")) != "": tiers = [str(scenario.difficulty_tier)]
		var encounter_tier := str(scenario.get("encounter_tier", ""))
		var allowed_encounter_tiers: Array = _tier_by_id[difficulty_tier].get("encounter_tier_pool", [])
		var id := str(scenario.get("scenario_id", ""))
		if pharmacy_id in pharmacy_ids and difficulty_tier in tiers and encounter_tier in allowed_encounter_tiers and not id.is_empty(): result.append(id)
	return result

func can_access(scenario_id: String, sandbox_override: bool = false) -> bool:
	if not _scenario_exists(scenario_id): return false
	if sandbox_override and OS.is_debug_build(): return true
	if is_sandbox_override_active(): return true
	for pharmacy in _pharmacies:
		if scenario_id in get_blind_encounter_pool(str(pharmacy.get("id", "")), get_active_difficulty()): return true
	return false

func access_requirement(scenario_id: String) -> String:
	if not _scenario_exists(scenario_id):
		return "LOCKED · the scenario record is unavailable"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(
		"res://data/learning/scenarios/%s.json" % scenario_id))
	if parsed is Dictionary and bool((parsed as Dictionary).get("needs_review", false)):
		return "LOCKED · clinical review and progression assignment are pending"
	return "LOCKED · no canonical pharmacy/scenario assignment metadata is registered"

func _scenario_exists(scenario_id: String) -> bool:
	if scenario_id.is_empty(): return false
	var path := "res://data/learning/scenarios/" + scenario_id + ".json"
	return FileAccess.file_exists(path)

func _is_registered_pharmacy(pharmacy_id: String) -> bool:
	for pharmacy in _pharmacies:
		if str(pharmacy.get("id", "")) == pharmacy_id: return true
	return false

func _pharmacy_index(pharmacy_id: String) -> int:
	for index in range(_pharmacies.size()):
		if str(_pharmacies[index].get("id", "")) == pharmacy_id: return index
	return -1

func _pharmacy_id_order() -> Array[String]:
	var ids: Array[String] = []
	for pharmacy in _pharmacies: ids.append(str(pharmacy.get("id", "")))
	return ids

func _normalize_pharmacy_progress(value: Variant, source_order: Array = []) -> Array:
	var result: Array = [0, 0, 0, 0]
	if value is Array:
		var order := source_order if not source_order.is_empty() else _pharmacy_id_order()
		for source_index in range(mini(value.size(), order.size())):
			var target_index := _pharmacy_index(str(order[source_index]))
			if target_index >= 0 and target_index < result.size():
				result[target_index] = maxi(0, int(value[source_index]))
	elif value is Dictionary:
		for index in range(_pharmacies.size()):
			var id := str(_pharmacies[index].get("id", ""))
			var old: Variant = value.get(id, {})
			result[index] = maxi(0, int(old.get("shifts", 0))) if old is Dictionary else maxi(0, int(old))
	return result

func can_enter_pharmacy(pharmacy_id: String, tier_id: String = "") -> bool:
	var target_tier := tier_id if not tier_id.is_empty() else get_active_difficulty()
	var status: Array[Dictionary] = get_pharmacy_progression_status(target_tier)
	for entry in status:
		if str(entry.get("id", "")) == pharmacy_id: return bool(entry.get("unlocked", false)) or is_sandbox_override_active()
	return false

func complete_shift(pharmacy_id: String, tier_id: String = "") -> bool:
	var target_tier := tier_id if not tier_id.is_empty() else get_active_difficulty()
	if target_tier != get_active_difficulty() and not set_active_difficulty(target_tier): return false
	if is_sandbox_override_active() or bool(_state.get("shift_failed", false)): return false
	var index := _pharmacy_index(pharmacy_id)
	if index < 0 or not can_enter_pharmacy(pharmacy_id, target_tier): return false
	var progress: Array = _normalize_pharmacy_progress(_state.get("pharmacy_progress", []))
	progress[index] = int(progress[index]) + 1
	_state["pharmacy_progress"] = progress
	_state["shift_day"] = maxi(1, int(_state.get("shift_day", 1))) + 1
	_state["has_started"] = true
	_state["shifts_completed"] = int(_state.get("shifts_completed", 0)) + 1
	_state["current_pharmacy_index"] = index
	var saved := _save_state()
	state_changed.emit(snapshot())
	return saved

func get_pharmacy_progression_status(tier_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var valid_tier := _tier_by_id.has(tier_id)
	var profile: Dictionary = _save_data.get("difficulty_profiles", {}).get(tier_id, _default_profile())
	var progress: Array = _normalize_pharmacy_progress(profile.get("pharmacy_progress", []), profile.get("pharmacy_progress_order", []))
	for index in range(_pharmacies.size()):
		var pharmacy: Dictionary = _pharmacies[index]
		var gate: Dictionary = pharmacy.get("unlock_gate", {})
		var required_tier := str(gate.get("required_difficulty", "observer"))
		var required_shifts := int(gate.get("required_shifts", 0))
		var previous_index := _pharmacy_index(str(gate.get("previous_pharmacy_id", "")))
		var previous_count := int(progress[previous_index]) if previous_index >= 0 else 0
		var tier_qualifies := _tier_at_or_above(tier_id, required_tier)
		var unlocked := valid_tier and (bool(gate.get("always_open", false)) or (tier_qualifies and previous_count >= required_shifts))
		if is_sandbox_override_active(): unlocked = valid_tier
		var scene_path := str(pharmacy.get("scene_path", ""))
		var gate_completed := mini(previous_count, required_shifts) if required_shifts > 0 else 0
		var label := str(gate.get("required_difficulty_label", "OPEN"))
		var subtitle := "Starter facility · always open" if bool(gate.get("always_open", false)) else "%d / %d shifts · %s required" % [gate_completed, required_shifts, label]
		if is_sandbox_override_active(): subtitle = "DEBUG SANDBOX · UNLOCKED"
		result.append({"id":str(pharmacy.get("id", "")), "name":str(pharmacy.get("display_name", "")),
			"subtitle":subtitle, "scene_path":scene_path,
			"scene_available":not scene_path.is_empty() and ResourceLoader.exists(scene_path),
			"unlocked":unlocked, "shifts_completed":gate_completed,
			"facility_shifts_completed":int(progress[index]), "shifts_required":required_shifts,
			"required_difficulty_label":label, "required_difficulty":required_tier,
			"tier_qualifies":tier_qualifies})
	return result

func _tier_at_or_above(tier_id: String, minimum_tier: String) -> bool:
	var current := -1
	var minimum := -1
	for i in range(_tier_records.size()):
		if str(_tier_records[i].get("id", "")) == tier_id: current = i
		if str(_tier_records[i].get("id", "")) == minimum_tier: minimum = i
	return current >= 0 and minimum >= 0 and current >= minimum

func record_encounter(assessment: Dictionary, mode: String, difficulty_tier: String, scenario_id: String, pharmacy_id: String = "", sandbox_override: bool = false) -> Dictionary:
	if not _is_registered_pharmacy(pharmacy_id):
		return {"ok": false, "reason": "unregistered_pharmacy_id"}
	if is_sandbox_override_active():
		return {"ok": true,"saved": true,"sandbox": true,"xp_gained": 0,
			"rank_id": str(_state.get("rank_id", "pharmacy_student")),"snapshot": snapshot()}
	if not can_enter_pharmacy(pharmacy_id, difficulty_tier):
		return {"ok": false, "reason": "pharmacy_locked_for_difficulty"}
	return complete_encounter(assessment, mode, difficulty_tier, scenario_id)

func _save_state() -> bool:
	_save_data["schema_version"] = SCHEMA_VERSION
	_state["pharmacy_progress"] = _normalize_pharmacy_progress(_state.get("pharmacy_progress", []), _state.get("pharmacy_progress_order", []))
	_state["pharmacy_progress_order"] = _pharmacy_id_order()
	_save_data["difficulty_profiles"][get_active_difficulty()] = _state
	_save_data["active_difficulty"] = get_active_difficulty()
	var absolute := ProjectSettings.globalize_path(_save_path)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir()) != OK: return false
	var temporary := absolute + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(_save_data))
	file.close()
	if FileAccess.file_exists(absolute): DirAccess.remove_absolute(absolute)
	return DirAccess.rename_absolute(temporary, absolute) == OK

func _is_nonnegative_integer(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and number >= 0.0 and is_equal_approx(number, roundf(number))


func load_state() -> bool:
	_save_data = _default_save()
	if FileAccess.file_exists(_save_path):
		var file := FileAccess.open(_save_path, FileAccess.READ)
		if file != null and _load_new_schema(JSON.parse_string(file.get_as_text())):
			_bind_active_profile()
			return true
	# Earlier builds stored CareerProgression's root document at the same path
	# as SaveManager's profile. Migrate only a recognizable career schema and
	# never overwrite the unrelated profile document when writing this service.
	if _save_path == SAVE_PATH and FileAccess.file_exists(SHARED_LEGACY_SAVE_PATH):
		var shared_file := FileAccess.open(SHARED_LEGACY_SAVE_PATH, FileAccess.READ)
		if shared_file != null:
			var shared_value: Variant = JSON.parse_string(shared_file.get_as_text())
			shared_file.close()
			if _load_new_schema(shared_value):
				_bind_active_profile()
				_save_state()
				return true
	# One-way compatibility migration from the prior v1 career profile.
	if _save_path == SAVE_PATH and FileAccess.file_exists(LEGACY_SAVE_PATH):
		var legacy_file := FileAccess.open(LEGACY_SAVE_PATH, FileAccess.READ)
		if legacy_file != null:
			var legacy = JSON.parse_string(legacy_file.get_as_text())
			if typeof(legacy) == TYPE_DICTIONARY and int(legacy.get("schema_version", -1)) == 1:
				var migrated: Dictionary = _save_data["difficulty_profiles"][DEFAULT_DIFFICULTY]
				for key in ["clinical_xp", "rank_id", "safety_rating", "safety_attempts", "safe_streak", "zero_harm_streak", "competencies", "encounters", "unlocks"]:
					if legacy.has(key): migrated[key] = legacy[key]
				_save_data["difficulty_profiles"][DEFAULT_DIFFICULTY] = migrated
				_bind_active_profile()
				_save_state()
				return true
	_bind_active_profile()
	return false

func _is_profile_valid(profile: Dictionary) -> bool:
	for key in ["shift_day", "current_pharmacy_index", "clinical_xp", "shifts_completed", "safety_attempts", "accuracy_attempts", "red_flag_cases", "red_flags_caught", "safe_streak", "zero_harm_streak"]:
		if not _is_nonnegative_integer(profile.get(key, null)): return false
	for key in ["safety_rating", "safety_total", "accuracy_total", "best_accuracy"]:
		if typeof(profile.get(key, null)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(profile[key])): return false
	if float(profile.safety_rating) < 0.0 or float(profile.safety_rating) > 100.0 or float(profile.best_accuracy) < 0.0 or float(profile.best_accuracy) > 100.0: return false
	if typeof(profile.get("has_started", null)) != TYPE_BOOL or typeof(profile.get("best_grade", null)) != TYPE_STRING or typeof(profile.get("shift_failed", null)) != TYPE_BOOL: return false
	if typeof(profile.get("pharmacy_progress", null)) not in [TYPE_ARRAY, TYPE_DICTIONARY] or typeof(profile.get("competencies", null)) != TYPE_DICTIONARY or typeof(profile.get("encounters", null)) != TYPE_ARRAY or typeof(profile.get("unlocks", null)) != TYPE_ARRAY or typeof(profile.get("bonus_awards", [])) != TYPE_ARRAY: return false
	for award_id in profile.get("bonus_awards", []):
		if typeof(award_id) != TYPE_STRING or str(award_id).is_empty(): return false
	var known_rank := false
	for rank in _ranks:
		if str(rank.get("rank_id", "")) == str(profile.get("rank_id", "")): known_rank = true
	if not known_rank: return false
	for tag in profile.competencies:
		if tag not in COMPETENCY_TAGS or not _is_nonnegative_integer(profile.competencies[tag]) \
				or int(profile.competencies[tag]) > 4: return false
	for unlock_id in profile.unlocks:
		if typeof(unlock_id) != TYPE_STRING: return false
	return true

func _load_new_schema(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY or int(value.get("schema_version", -1)) not in [2, 3]: return false
	var tier_id := str(value.get("active_difficulty", ""))
	if not _tier_by_id.has(tier_id) or typeof(value.get("difficulty_profiles", null)) != TYPE_DICTIONARY: return false
	var profiles: Dictionary = value["difficulty_profiles"]
	for tier in _tier_records:
		var id := str(tier.get("id", ""))
		var clean := _default_profile()
		var source_order: Array = []
		if profiles.has(id) and typeof(profiles[id]) == TYPE_DICTIONARY:
			var stored: Dictionary = profiles[id]
			var stored_order: Variant = stored.get("pharmacy_progress_order", [])
			if stored_order is Array: source_order = stored_order
			if source_order.is_empty() and int(value.get("schema_version", 0)) == 2:
				source_order = ["dadmum_pharmacy", "kronum_pharmacy", "adom_pharmacy", "jj_pharmacy"]
			for key in clean:
				if stored.has(key): clean[key] = stored[key]
		if not _is_profile_valid(clean): clean = _default_profile()
		for key in ["shift_day", "current_pharmacy_index", "clinical_xp", "shifts_completed",
				"safety_attempts", "accuracy_attempts", "red_flag_cases", "red_flags_caught",
				"safe_streak", "zero_harm_streak"]:
			clean[key] = int(clean.get(key, 0))
		var normalized_competencies: Dictionary = {}
		for tag in clean.get("competencies", {}):
			normalized_competencies[str(tag)] = int(clean["competencies"][tag])
		clean["competencies"] = normalized_competencies
		clean["pharmacy_progress"] = _normalize_pharmacy_progress(clean.get("pharmacy_progress", []), source_order)
		clean["pharmacy_progress_order"] = _pharmacy_id_order()
		clean["shift_day"] = maxi(1, int(clean.get("shift_day", 1)))
		profiles[id] = clean
	_save_data = {"schema_version": SCHEMA_VERSION,"active_difficulty": tier_id,"difficulty_profiles": profiles}
	return true
