class_name ProgressStore
extends RefCounted
## P16 student progress record — privacy-conscious, reliability-first persistence.
##
## Mirror of tools/learning/progress_store.py, kept deliberately small and
## auditable. Guarantees:
##   * No PII: only a pseudonymous student_id (generated locally, stored in
##     user://pps_student_id.cfg), the chosen level and structured attempt
##     results are stored. Unknown keys at any level reject the record.
##   * Reliability: writes go to <path>.tmp first, an existing good file is
##     copied to <path>.bak before replacement, and loading a corrupt
##     file NEVER overwrites it — it raises/returns an error instead. A
##     corrupt or missing live file is repaired from the backup on load.
##   * Bounded: attempts are capped at 200 (newest kept).
##
## Nothing here computes clinical content — it validates shape and moves bytes.

const PATH := "user://progress.json"
const BACKUP_PATH := "user://progress.json.bak"
const TMP_PATH := "user://progress.json.tmp"
const STUDENT_ID_PATH := "user://pps_student_id.cfg"

const SCHEMA_VERSION := 1
const MAX_ATTEMPTS := 200
const LEVELS := ["foundation", "intermediate", "advanced"]
const MODES := ["guided", "independent"]
const COMPETENCY_AREAS := [
	"information_gathering", "communication", "clinical_reasoning",
	"medicine_knowledge", "prescription_assessment", "dispensing_accuracy",
	"counselling", "referral_decisions", "professional_behaviour",
	"patient_safety",
]
const TOP_KEYS := ["schema_version", "student_id", "current_level", "attempts"]
const ATTEMPT_KEYS := ["attempt_id", "scenario_id", "mode", "level", "score",
	"safety_capped", "critical_failure", "competency", "weak_criteria", "timestamp",
	"dispensing_completed"]
const ATTEMPT_REQUIRED := ["attempt_id", "scenario_id", "mode", "level", "score",
	"safety_capped", "critical_failure", "competency", "weak_criteria", "timestamp"]


## Appends one attempt to the persisted record. Returns a result dictionary:
##   {"ok": bool, "error": String, "saved": bool, "student_id": String}
## `saved` is false when the record could not be validated or written; the live
## file is left untouched in every failure path.
static func record_attempt(attempt: Dictionary, level: String) -> Dictionary:
	var clean_level := level.strip_edges().to_lower()
	if clean_level not in LEVELS:
		return _result(false, "level '%s' is not a configured P16 level" % level)
	var clean := _validate_attempt(attempt)
	if clean.is_empty():
		return _result(false, "attempt failed schema validation; nothing was written")
	var student_id := _student_id()
	if student_id.is_empty():
		return _result(false, "could not read or create the local pseudonymous student id")
	var load_outcome := _load_record()
	if not bool(load_outcome.get("ok", false)):
		return _result(false, str(load_outcome.get("error", "progress record unreadable")))
	var record: Dictionary = load_outcome.get("record", _default_record(student_id, clean_level))
	record["current_level"] = clean_level
	var attempts: Array = record.get("attempts", [])
	attempts.append(clean)
	while attempts.size() > MAX_ATTEMPTS:
		attempts.pop_front()
	record["attempts"] = attempts
	var write_outcome := _write_record(record)
	if not bool(write_outcome.get("ok", false)):
		return {"ok": false,
			"error": str(write_outcome.get("error", "progress record could not be written")),
			"saved": false, "student_id": student_id}
	return {"ok": true, "error": "", "saved": true, "student_id": student_id}


static func _result(ok: bool, error: String) -> Dictionary:
	return {"ok": ok, "error": error, "saved": false, "student_id": ""}


static func _default_record(student_id: String, level: String) -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"student_id": student_id,
		"current_level": level,
		"attempts": [],
	}


## Loads and validates the record. Missing file -> a fresh default record.
## Corrupt live file -> the backup is used; if the backup also fails, the
## record is REFUSED (never overwritten) and ok=false is returned.
static func _load_record() -> Dictionary:
	var raw := _read_text(PATH)
	if raw.is_empty() and not FileAccess.file_exists(PATH):
		var student_id := _student_id()
		if student_id.is_empty():
			return {"ok": false,
			"error": "could not read or create the local pseudonymous student id",
			"record": {}}
		return {"ok": true, "error": "", "record": _default_record(student_id, "foundation")}
	var record := _parse_and_validate(raw)
	if not record.is_empty():
		return {"ok": true, "error": "", "record": record}
	var backup := _read_text(BACKUP_PATH)
	if not backup.is_empty():
		var restored := _parse_and_validate(backup)
		if not restored.is_empty():
			return {"ok": true,
			"error": "live progress.json was corrupt; restored from progress.json.bak",
			"record": restored}
	return {"ok": false,
			"error": "progress.json is corrupt and no valid backup exists; refusing to overwrite it",
			"record": {}}


static func _parse_and_validate(raw: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var record := parsed as Dictionary
	for key in record.keys():
		if str(key) not in TOP_KEYS:
			return {}
	for required in ["schema_version", "student_id", "current_level", "attempts"]:
		if not record.has(required):
			return {}
	if int(record.get("schema_version", 0)) != SCHEMA_VERSION:
		return {}
	if not _valid_id(str(record.get("student_id", "")), "stu_", 3, 32):
		return {}
	if str(record.get("current_level", "")) not in LEVELS:
		return {}
	var attempts_value: Variant = record.get("attempts", [])
	if not attempts_value is Array:
		return {}
	var clean_attempts: Array = []
	for entry in attempts_value as Array:
		if not entry is Dictionary:
			return {}
		var clean_attempt := _validate_attempt(entry as Dictionary)
		if clean_attempt.is_empty():
			return {}
		clean_attempts.append(clean_attempt)
	return {
		"schema_version": SCHEMA_VERSION,
		"student_id": str(record.get("student_id", "")),
		"current_level": str(record.get("current_level", "")),
		"attempts": clean_attempts,
	}


## Validates one attempt and returns a copy containing only schema-known keys.
## Unknown keys anywhere reject the attempt.
static func _validate_attempt(attempt: Dictionary) -> Dictionary:
	for key in attempt.keys():
		if str(key) not in ATTEMPT_KEYS:
			return {}
	for required in ATTEMPT_REQUIRED:
		if not attempt.has(required):
			return {}
	var attempt_id := str(attempt.get("attempt_id", ""))
	if not _valid_id(attempt_id, "att_", 6, 32):
		return {}
	var scenario_id := str(attempt.get("scenario_id", ""))
	if not _valid_id(scenario_id, "lern_", 1, 128):
		return {}
	var mode := str(attempt.get("mode", ""))
	if mode not in MODES:
		return {}
	var level := str(attempt.get("level", ""))
	if level not in LEVELS:
		return {}
	var score_value: Variant = attempt.get("score", null)
	if typeof(score_value) not in [TYPE_FLOAT, TYPE_INT]:
		return {}
	var score := clampf(float(score_value), 0.0, 100.0)
	var safety_capped := bool(attempt.get("safety_capped", false))
	var critical_failure_value: Variant = attempt.get("critical_failure", null)
	var critical_failure: Variant = null
	if critical_failure_value != null:
		var cid := str(critical_failure_value)
		if not _valid_id(cid, "crit_", 1, 128):
			return {}
		critical_failure = cid
	var weak_value: Variant = attempt.get("weak_criteria", [])
	if not weak_value is Array:
		return {}
	var weak: Array[String] = []
	for item in weak_value as Array:
		var wid := str(item)
		if not _valid_id(wid, "crit_", 1, 128):
			return {}
		if wid not in weak:
			weak.append(wid)
	var competency_value: Variant = attempt.get("competency", {})
	if not competency_value is Dictionary:
		return {}
	var competency := _validate_competency(competency_value as Dictionary)
	if competency.is_empty():
		return {}
	var timestamp := str(attempt.get("timestamp", ""))
	if not _valid_timestamp(timestamp):
		return {}
	var clean := {
		"attempt_id": attempt_id,
		"scenario_id": scenario_id,
		"mode": mode,
		"level": level,
		"score": score,
		"safety_capped": safety_capped,
		"critical_failure": critical_failure,
		"competency": competency,
		"weak_criteria": weak,
		"timestamp": timestamp,
	}
	if attempt.has("dispensing_completed"):
		clean["dispensing_completed"] = bool(attempt.get("dispensing_completed"))
	return clean


static func _validate_competency(competency: Dictionary) -> Dictionary:
	for key in competency.keys():
		if str(key) not in COMPETENCY_AREAS:
			return {}
	var clean: Dictionary = {}
	for area in COMPETENCY_AREAS:
		var value: Variant = competency.get(area, null)
		if value == null:
			clean[area] = null
			continue
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
			return {}
		clean[area] = clampf(float(value), 0.0, 100.0)
	return clean


static func _valid_id(value: String, prefix: String,
		min_remainder: int, max_remainder: int) -> bool:
	if not value.begins_with(prefix):
		return false
	var remainder := value.substr(prefix.length())
	if remainder.length() < min_remainder or remainder.length() > max_remainder:
		return false
	for index in range(remainder.length()):
		var code := remainder.unicode_at(index)
		var lower_ok := code >= 97 and code <= 122 # a-z
		var digit_ok := code >= 48 and code <= 57 # 0-9
		if not (lower_ok or digit_ok or code == 95):
			return false
	return true


static func _valid_timestamp(value: String) -> bool:
	# YYYY-MM-DDTHH:MM:SSZ — zero-padded, as produced by
	# Time.get_datetime_string_from_system(true) + "Z".
	if value.length() != 20 or not value.ends_with("Z"):
		return false
	if value[4] != "-" or value[7] != "-" or value[10] != "T" \
			or value[13] != ":" or value[16] != ":":
		return false
	for index in [0, 1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18]:
		var code := value.unicode_at(index)
		if code < 48 or code > 57:
			return false
	return true


static func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


## Backs up the live file, writes the temp file, then replaces. Any failure
## leaves the live file (and the backup) in place.
static func _write_record(record: Dictionary) -> Dictionary:
	var json := JSON.stringify(record, "\t")
	var tmp := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if tmp == null:
		return {"ok": false, "error": "could not open %s for writing" % TMP_PATH}
	tmp.store_string(json)
	tmp.close()
	# DirAccess remove/rename are most reliable on globalized absolute paths.
	var abs_path := ProjectSettings.globalize_path(PATH)
	var abs_tmp := ProjectSettings.globalize_path(TMP_PATH)
	var backup_ok := true
	if FileAccess.file_exists(PATH):
		backup_ok = _copy_file(PATH, BACKUP_PATH)
		if not backup_ok:
			DirAccess.remove_absolute(abs_tmp)
			return {"ok": false,
			"error": "could not back up the existing progress.json; refusing to replace it"}
	var remove_err := OK
	if FileAccess.file_exists(PATH):
		remove_err = DirAccess.remove_absolute(abs_path)
	if remove_err != OK:
		DirAccess.remove_absolute(abs_tmp)
		return {"ok": false, "error": "could not replace progress.json (error %d)" % remove_err}
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if rename_err != OK:
		# The live file is missing at this point; restore from the backup so the
		# store is never left absent because of a failed rename.
		_copy_file(BACKUP_PATH, PATH)
		DirAccess.remove_absolute(abs_tmp)
		return {"ok": false,
			"error": "could not move temp progress file into place (error %d); restored from backup" % rename_err}
	return {"ok": true, "error": ""}


static func _copy_file(from_path: String, to_path: String) -> bool:
	var source := FileAccess.open(from_path, FileAccess.READ)
	if source == null:
		return false
	var target := FileAccess.open(to_path, FileAccess.WRITE)
	if target == null:
		source.close()
		return false
	target.store_string(source.get_as_text())
	target.close()
	source.close()
	return true


## The local pseudonymous student id. Created once, stored in a one-key
## ConfigFile sidecar, never derived from anything identifiable.
static func _student_id() -> String:
	var cfg := ConfigFile.new()
	var load_err := cfg.load(STUDENT_ID_PATH)
	if load_err == OK:
		var existing := str(cfg.get_value("identity", "student_id", "")).strip_edges()
		if _valid_id(existing, "stu_", 3, 32):
			return existing
	var raw := "%08x%08x%08x" % [randi(), randi(), randi()]
	var candidate := "stu_" + raw.substr(0, 16)
	cfg.set_value("identity", "student_id", candidate)
	if cfg.save(STUDENT_ID_PATH) != OK:
		return ""
	return candidate
