class_name EncounterContext
extends RefCounted
## Data-only handoff between menu selection and the playable encounter.
## It loads repository records but owns no UI, scoring, or clinical decisions.

const CONFIG_PATH := "user://pps_encounter.cfg"
const LEARNING_DIR := "res://data/learning/scenarios"
const DIALOGUE_DIR := "res://data/scenarios/records"
const DISPENSING_DIR := "res://data/dispensing/records"

var scenario_id := ""
var mode := ""
var level := ""
var difficulty_tier := ""
var pharmacy_id := "dadmum_pharmacy"
var pharmacy_scene_path := ""
var career_shift := false
var title := ""
var dialogue_scenario_id := ""
var dispensing_request_id := ""
var learning_scenario: Dictionary = {}
var dialogue_record: Dictionary = {}
var dispensing_request: Dictionary = {}

static func load_selected() -> EncounterContext:
	var context := EncounterContext.new()
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return context
	context.scenario_id = str(cfg.get_value("encounter", "scenario_id", ""))
	context.mode = str(cfg.get_value("encounter", "mode", ""))
	context.level = str(cfg.get_value("encounter", "level", ""))
	context.difficulty_tier = str(cfg.get_value("encounter", "difficulty_tier", ""))
	context.pharmacy_id = str(cfg.get_value("encounter", "pharmacy_id", "dadmum_pharmacy"))
	context.pharmacy_scene_path = str(cfg.get_value("encounter", "pharmacy_scene_path", ""))
	context.career_shift = bool(cfg.get_value("encounter", "career_shift", false))
	if context.scenario_id == "":
		return context
	context.learning_scenario = _read_json(LEARNING_DIR + "/" + context.scenario_id + ".json")
	if context.learning_scenario.is_empty():
		return context
	context.title = str(context.learning_scenario.get("title", context.scenario_id))
	if context.mode == "":
		context.mode = str(context.learning_scenario.get("mode", ""))
	if context.level == "":
		context.level = str(context.learning_scenario.get("student_level", ""))
	var refs: Dictionary = context.learning_scenario.get("clinical_reference_data", {})
	context.dialogue_scenario_id = str(refs.get("dialogue_scenario_id", ""))
	context.dispensing_request_id = str(refs.get("dispensing_request_id", ""))
	if context.dialogue_scenario_id != "":
		context.dialogue_record = _read_json(DIALOGUE_DIR + "/" + context.dialogue_scenario_id + ".json")
	if context.dispensing_request_id != "":
		context.dispensing_request = _read_json(DISPENSING_DIR + "/" + context.dispensing_request_id + ".json")
	return context

func is_valid() -> bool:
	return scenario_id != "" and not learning_scenario.is_empty()

func has_dialogue() -> bool:
	return not dialogue_record.is_empty() and dialogue_scenario_id != ""

func has_dispensing() -> bool:
	return not dispensing_request.is_empty() and dispensing_request_id != ""

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}
