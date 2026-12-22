extends RefCounted
class_name CareerProgression
## Career-domain model. Construct per player/session and pass references to consumers;
## no global singleton, UI, or clinical decision logic belongs here.

signal xp_gained(amount: int, total: int)
signal rank_promoted(rank_id: String)
signal competency_leveled(tag: String, level: int)
signal unlock_achieved(unlock_id: String)
signal state_changed(state: Dictionary)

const SCHEMA_VERSION := 1
const DEFAULT_SAVE := "user://saves/career_progress.json"
const XP_MODE := {"guided": 1.0, "independent": 1.5}
const XP_DIFFICULTY := {"foundation": 1.0, "intermediate": 1.5, "advanced": 2.0}
const COMPETENCY_TAGS := ["triage", "otc_counseling", "prescription_audit", "interactions", "inventory_control", "dispensing_accuracy", "patient_safety", "communication", "complex_polypharmacy", "emergency_referral", "supervision"]

var _save_path: String
var _ranks: Array = []
var _gates: Array = []
var _state: Dictionary = {}
var _scenario_difficulty: Dictionary = {}

func _init(save_path: String = DEFAULT_SAVE) -> void:
	_save_path = save_path
	_ranks = _load_definition("res://data/progression/career_ranks.json", "ranks")
	_gates = _load_definition("res://data/progression/scenario_gates.json", "gates")
	_index_scenarios()
	_state = _defaults()
	load_state()

func _load_definition(path: String, key: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return []
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed.get(key, []) if typeof(parsed) == TYPE_DICTIONARY and int(parsed.get("schema_version", 0)) == 1 else []

func _index_scenarios() -> void:
	var directory := DirAccess.open("res://data/learning/scenarios")
	if directory == null: return
	for filename in directory.get_files():
		if not filename.ends_with(".json"): continue
		var file := FileAccess.open("res://data/learning/scenarios/" + filename, FileAccess.READ)
		if file == null: continue
		var parsed = JSON.parse_string(file.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			var id := str(parsed.get("scenario_id", ""))
			if not id.is_empty(): _scenario_difficulty[id] = str(parsed.get("student_level", "foundation"))

func _defaults() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "clinical_xp": 0, "rank_id": "pharmacy_student",
		"safety_rating": 0.0, "safety_attempts": 0, "safety_total": 0.0,
		"accuracy_attempts": 0, "accuracy_total": 0.0, "red_flag_cases": 0, "red_flags_caught": 0,
		"safe_streak": 0, "zero_harm_streak": 0,
		"competencies": {}, "encounters": [], "unlocks": []}

func snapshot() -> Dictionary:
	return _state.duplicate(true)

## assessment is the authoritative result payload supplied by assessment/session services.
## Expected: score 0..100, safe bool, competencies[tag]=score 0..100, dispensing_accuracy optional.
func complete_encounter(assessment: Dictionary, mode: String, difficulty: String, scenario_id: String) -> Dictionary:
	if not XP_MODE.has(mode) or not XP_DIFFICULTY.has(difficulty) or scenario_id.is_empty():
		return {"ok": false, "reason": "invalid_encounter_context"}
	var score := float(assessment.get("score", -1.0))
	if not is_finite(score) or score < 0.0 or score > 100.0:
		return {"ok": false, "reason": "invalid_assessment"}
	var safe := bool(assessment.get("safe", false)) and not bool(assessment.get("critical_failure", false))
	var dedupe_id := str(assessment.get("attempt_id", ""))
	if not dedupe_id.is_empty() and dedupe_id in _attempt_ids():
		return {"ok": false, "reason": "duplicate_attempt"}
	var raw := roundi(score * float(XP_MODE[mode]) * float(XP_DIFFICULTY[difficulty]) / 10.0)
	var amount := maxi(0, raw) if safe else 0
	_state.clinical_xp += amount
	var rating_value := float(assessment.get("patient_safety", score)) if safe else 0.0
	_state.safety_attempts += 1
	_state.safety_total += clampf(rating_value, 0.0, 100.0)
	if assessment.has("dispensing_accuracy"):
		var accuracy := float(assessment.dispensing_accuracy)
		if is_finite(accuracy) and accuracy >= 0.0 and accuracy <= 100.0:
			_state.accuracy_total += accuracy if safe else 0.0
			_state.accuracy_attempts += 1
	if bool(assessment.get("red_flag_present", false)):
		_state.red_flag_cases += 1
		if safe and bool(assessment.get("red_flag_caught", false)):
			_state.red_flags_caught += 1
	var rating_components: Array[float] = [_state.safety_total / float(_state.safety_attempts)]
	if int(_state.accuracy_attempts) > 0:
		rating_components.append(_state.accuracy_total / float(_state.accuracy_attempts))
	if int(_state.red_flag_cases) > 0:
		rating_components.append(float(_state.red_flags_caught) / float(_state.red_flag_cases) * 100.0)
	var rating_sum := 0.0
	for component in rating_components: rating_sum += component
	_state.safety_rating = rating_sum / float(rating_components.size())
	_state.safe_streak = int(_state.safe_streak) + 1 if safe else 0
	_state.zero_harm_streak = int(_state.zero_harm_streak) + 1 if safe else 0
	var competencies: Dictionary = assessment.get("competencies", {})
	for tag in competencies:
		if tag not in COMPETENCY_TAGS or typeof(competencies[tag]) not in [TYPE_INT, TYPE_FLOAT]: continue
		var mastery := float(competencies[tag])
		if not is_finite(mastery) or mastery < 0.0 or mastery > 100.0: continue
		var old := int(_state.competencies.get(tag, 0))
		var level := clampi(int(floor(mastery / 25.0)), 0, 4)
		_state.competencies[tag] = maxi(old, level)
		if level > old: competency_leveled.emit(tag, level)
	var encounter := {"scenario_id":scenario_id,"mode":mode,"difficulty":difficulty,"score":score,"safe":safe,"xp":amount}
	if not dedupe_id.is_empty(): encounter["attempt_id"] = dedupe_id
	_state.encounters.append(encounter)
	if amount > 0: xp_gained.emit(amount, int(_state.clinical_xp))
	_evaluate_unlocks()
	_evaluate_promotion()
	var saved := _save_state()
	if not saved: push_warning("CareerProgression: encounter is in memory but could not be saved")
	state_changed.emit(snapshot())
	return {"ok": true, "saved": saved, "xp_gained":amount, "rank_id":_state.rank_id,"safety_rating":_state.safety_rating,"safe":safe}

func _attempt_ids() -> Array:
	var ids: Array = []
	for encounter in _state.encounters:
		if encounter.has("attempt_id"): ids.append(encounter.attempt_id)
	return ids

func _rank_index(rank_id: String) -> int:
	for i in range(_ranks.size()):
		if str(_ranks[i].get("rank_id", "")) == rank_id: return i
	return 0

func _evaluate_promotion() -> void:
	var next_index := _rank_index(str(_state.rank_id)) + 1
	if next_index >= _ranks.size(): return
	var next: Dictionary = _ranks[next_index]
	if int(_state.clinical_xp) < int(next.minimum_xp) or float(_state.safety_rating) < float(next.minimum_safety): return
	for tag in next.get("competencies", []):
		if int(_state.competencies.get(tag, 0)) < 2: return
	_state.rank_id = str(next.rank_id)
	rank_promoted.emit(str(next.rank_id))
	_evaluate_unlocks()

func _evaluate_unlocks() -> void:
	for gate in _gates:
		var unlock_id := str(gate.get("gate_id", ""))
		if unlock_id.is_empty() or unlock_id in _state.unlocks: continue
		if _rank_index(str(_state.rank_id)) < _rank_index(str(gate.get("minimum_rank", "pharmacy_student"))): continue
		var ready := true
		for tag in gate.get("competencies", []):
			if int(_state.competencies.get(tag, 0)) < 2: ready = false
		if ready:
			_state.unlocks.append(unlock_id)
			unlock_achieved.emit(unlock_id)

func is_unlocked(unlock_id: String) -> bool:
	return unlock_id in _state.unlocks

## Accepts either a difficulty ID or stable learning scenario ID. Sandbox is access-only.
func can_access(scenario_or_difficulty: String, sandbox_override: bool = false) -> bool:
	if sandbox_override: return true
	var difficulty: String = str(_scenario_difficulty.get(scenario_or_difficulty, scenario_or_difficulty))
	if difficulty not in XP_DIFFICULTY: return false
	var available: Array = _ranks[_rank_index(str(_state.rank_id))].get("difficulty_access", [])
	return difficulty in available

func access_requirement(scenario_or_difficulty: String) -> String:
	if can_access(scenario_or_difficulty): return "AVAILABLE"
	var difficulty := str(_scenario_difficulty.get(scenario_or_difficulty, scenario_or_difficulty))
	for rank in _ranks:
		if difficulty in rank.get("difficulty_access", []) and _rank_index(str(rank.rank_id)) > _rank_index(str(_state.rank_id)):
			var unmet: Array[String] = []
			if int(_state.clinical_xp) < int(rank.minimum_xp): unmet.append("%d/%d Clinical XP" % [int(_state.clinical_xp), int(rank.minimum_xp)])
			if float(_state.safety_rating) < float(rank.minimum_safety): unmet.append("Safety %.0f%% / %.0f%%" % [float(_state.safety_rating), float(rank.minimum_safety)])
			for tag in rank.get("competencies", []):
				if int(_state.competencies.get(tag, 0)) < 2: unmet.append("%s mastery level 2" % str(tag).replace("_", " "))
			return "LOCKED · requires %s (%s)" % [rank.label, ", ".join(unmet)]
	return "LOCKED · unavailable at this rank"

## Career-facing entry point. Sandbox attempts never write records or emit progression events.
func record_encounter(assessment: Dictionary, mode: String, difficulty: String, scenario_id: String, sandbox_override: bool = false) -> Dictionary:
	if sandbox_override:
		return {"ok": true, "sandbox": true, "xp_gained": 0, "rank_id": str(_state.rank_id), "snapshot": snapshot()}
	var before := snapshot()
	var outcome := complete_encounter(assessment, mode, difficulty, scenario_id)
	if not bool(outcome.get("ok", false)): return outcome
	var after := snapshot()
	var unlocked_now: Array[String] = []
	for id in after.unlocks:
		if id not in before.unlocks: unlocked_now.append(str(id))
	outcome["rank_promoted"] = str(after.rank_id) if after.rank_id != before.rank_id else ""
	outcome["new_unlocks"] = unlocked_now
	var mastery_gains: Array[String] = []
	for tag in after.competencies:
		if int(after.competencies[tag]) > int(before.competencies.get(tag, 0)):
			mastery_gains.append("%s · level %d" % [str(tag).replace("_", " ").capitalize(), int(after.competencies[tag])])
	outcome["competency_levels_gained"] = mastery_gains
	outcome["snapshot"] = after
	return outcome

func _save_state() -> bool:
	var absolute := ProjectSettings.globalize_path(_save_path)
	var dir := absolute.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(dir) != OK: return false
	var temp := absolute + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(_state))
	f.close()
	if FileAccess.file_exists(absolute): DirAccess.remove_absolute(absolute)
	return DirAccess.rename_absolute(temp, absolute) == OK

func _is_nonnegative_integer(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and number >= 0.0 and is_equal_approx(number, roundf(number))


func load_state() -> bool:
	if not FileAccess.file_exists(_save_path):
		_state = _defaults()
		return false
	var f := FileAccess.open(_save_path, FileAccess.READ)
	if f == null:
		_state = _defaults()
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary or int(parsed.get("schema_version", -1)) != SCHEMA_VERSION:
		_state = _defaults()
		return false
	var clean := _defaults()
	for key in clean:
		if parsed.has(key):
			clean[key] = parsed[key]
	if typeof(clean.get("competencies")) != TYPE_DICTIONARY \
			or typeof(clean.get("encounters")) != TYPE_ARRAY \
			or typeof(clean.get("unlocks")) != TYPE_ARRAY:
		_state = _defaults()
		return false
	if _ranks.is_empty() or str(clean.get("rank_id", "")) != str(
			_ranks[_rank_index(str(clean.get("rank_id", "")))].get("rank_id", "")):
		_state = _defaults()
		return false

	# JSON has a single numeric representation; integral values may be parsed as
	# floats even though the runtime writes counters as integers. Validate the
	# values, then normalize them before the model uses them as counters.
	for key in ["clinical_xp", "safety_attempts", "accuracy_attempts",
			"red_flag_cases", "red_flags_caught", "safe_streak", "zero_harm_streak"]:
		var counter: Variant = clean.get(key, -1)
		if not _is_nonnegative_integer(counter):
			_state = _defaults()
			return false
		clean[key] = int(counter)
	for key in ["safety_rating", "safety_total", "accuracy_total"]:
		var total: Variant = clean.get(key, -1.0)
		if typeof(total) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(total)) or float(total) < 0.0:
			_state = _defaults()
			return false
		clean[key] = float(total)

	var competencies: Dictionary = clean["competencies"] as Dictionary
	for tag in competencies.keys():
		var level: Variant = competencies[tag]
		if str(tag) not in COMPETENCY_TAGS or not _is_nonnegative_integer(level) or int(level) > 4:
			_state = _defaults()
			return false
		competencies[tag] = int(level)
	clean["competencies"] = competencies
	_state = clean
	return true
