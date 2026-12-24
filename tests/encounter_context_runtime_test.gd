extends SceneTree
## Task 3 handoff regression test.
## Proves menu selection -> learning record -> linked dialogue/dispensing records ->
## actual DADMUM runtime composition. It does not claim full interactive completion.

const CONFIG_PATH := "user://pps_encounter.cfg"
const SCENARIO_ID := "lern_headache_guided_foundation"
const PLAY_SCENE := "res://scenes/gameplay/pharmacy_play.tscn"

var _checks := 0
var _failures: Array[String] = []
var _previous_config := PackedByteArray()
var _had_previous_config := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_save_previous_config()
	var cfg := ConfigFile.new()
	cfg.set_value("encounter", "scenario_id", SCENARIO_ID)
	cfg.set_value("encounter", "mode", "guided")
	cfg.set_value("encounter", "level", "foundation")
	_check(cfg.save(CONFIG_PATH) == OK, "real learning selection persists")

	var packed := load(PLAY_SCENE) as PackedScene
	_check(packed != null, "playable pharmacy scene loads")
	if packed != null:
		var world := packed.instantiate() as Node3D
		_check(world != null, "playable pharmacy scene instantiates")
		if world != null:
			root.add_child(world)
			current_scene = world
			await process_frame
			await physics_frame
			_check(str(world.get_meta("encounter_scenario_id", "")) == SCENARIO_ID,
				"PlaySession receives selected learning scenario")
			_check(str(world.get_meta("encounter_mode", "")) == "guided",
				"PlaySession receives Career/practice mode metadata")
			_check(str(world.get_meta("encounter_level", "")) == "foundation",
				"PlaySession receives learner level metadata")
			_check(str(world.get_meta("encounter_dialogue_id", "")) == "scn_headache_adult",
				"selected case resolves its real dialogue record")
			_check(str(world.get_meta("encounter_dispensing_request_id", "")) == "req_otc_headache_paracetamol",
				"selected case resolves its real dispensing request")
			var encounter_context := world.get("encounter_context") as RefCounted
			_check(encounter_context != null
				and bool(encounter_context.call("has_dialogue"))
				and str(encounter_context.get("dialogue_scenario_id")) == "scn_headache_adult"
				and bool(encounter_context.call("has_dispensing"))
				and str(encounter_context.get("dispensing_request_id"))
					== "req_otc_headache_paracetamol",
				"runtime context retains the selected case's linked dialogue and dispensing records")
			var patients := world.get_node_or_null("Patients")
			_check(patients != null, "patient subsystem exists in playable scene")
			if patients != null:
				var queue: Dictionary = patients.call("queue_status")
				var station := world.get_node_or_null("PrescriptionStation")
				var station_owns_walkup := (
					station != null
					and station.has_method("is_patient_walkup_enabled")
					and bool(station.call("is_patient_walkup_enabled"))
				)
				if station_owns_walkup:
					_check(bool(patients.call("is_suppressed_for_station_walkup"))
						and int(queue.get("registered", 0)) == 0,
						"station-owned patient walk-up suppresses the legacy dialogue queue")
				else:
					_check(queue.get("registered", 0) == 1,
						"selected case replaces the default patient queue")
					_check(queue.get("order", []).has("scn_headache_adult"),
						"patient queue contains the selected real dialogue scenario")
			world.queue_free()
			await process_frame

	# Career setup deliberately leaves scenario_id empty: the dispatch screen
	# reveals no learning-case dropdown and starts the blind five-patient queue.
	var career_cfg := ConfigFile.new()
	career_cfg.set_value("encounter", "scenario_id", "")
	career_cfg.set_value("encounter", "mode", "")
	career_cfg.set_value("encounter", "level", "")
	career_cfg.set_value("encounter", "difficulty_tier", "intern")
	career_cfg.set_value("encounter", "pharmacy_id", "kronum_pharmacy")
	career_cfg.set_value("encounter", "pharmacy_scene_path",
		"res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn")
	career_cfg.set_value("encounter", "career_shift", true)
	career_cfg.set_value("encounter", "blind_shift", true)
	career_cfg.set_value("encounter", "patient_queue_count", 5)
	career_cfg.set_value("encounter", "sandbox_override", OS.is_debug_build())
	_check(career_cfg.save(CONFIG_PATH) == OK,
		"career launch persists the selected tier, pharmacy scene and blind-queue mode")
	var career_world := packed.instantiate() as Node3D if packed != null else null
	if career_world != null:
		root.add_child(career_world)
		current_scene = career_world
		await process_frame
		await process_frame
		await physics_frame
		var career_context := career_world.get("encounter_context") as RefCounted
		var career_station := career_world.get_node_or_null("PrescriptionStation")
		_check(career_context != null and str(career_context.get("difficulty_tier")) == "intern"
			and str(career_context.get("pharmacy_id")) == "kronum_pharmacy"
			and str(career_context.get("pharmacy_scene_path"))
				== "res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn"
			and bool(career_context.get("career_shift")),
			"scenario-free EncounterContext carries the selected tier, pharmacy scene and career mode")
		_check(bool(career_world.get_meta("career_shift", false))
			and str(career_world.get_meta("active_pharmacy_scene_path", ""))
				== "res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn"
			and career_station != null
			and int(career_station.call("get_case_count")) == 5
			and str(career_station.get("_career_difficulty_tier")) == "intern"
			and str(career_station.get("_career_pharmacy_id")) == "kronum_pharmacy",
			"PlaySession and PrescriptionStation start the five-patient career queue for the selected facility")
		career_world.queue_free()
		await process_frame

	_restore_previous_config()
	_report()

func _save_previous_config() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		_had_previous_config = true
		_previous_config = FileAccess.get_file_as_bytes(CONFIG_PATH)

func _restore_previous_config() -> void:
	if _had_previous_config:
		var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_previous_config)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures.append(label)
		push_error("FAIL " + label)

func _report() -> void:
	print("ENCOUNTER CONTEXT RUNTIME: %d checks, %d failures" % [_checks, _failures.size()])
	for failure in _failures:
		print("FAILED ", failure)
	quit(1 if not _failures.is_empty() else 0)
