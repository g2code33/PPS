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
			var patients := world.get_node_or_null("Patients")
			_check(patients != null, "patient subsystem exists in playable scene")
			if patients != null:
				var queue: Dictionary = patients.call("queue_status")
				_check(queue.get("registered", 0) == 1,
					"selected case replaces the default patient queue")
				_check(queue.get("order", []).has("scn_headache_adult"),
					"patient queue contains the selected real dialogue scenario")
				_check(str(patients.get("encounter_context").dispensing_request_id)
					== "req_otc_headache_paracetamol",
					"patient runtime retains the linked dispensing request")
			world.queue_free()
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
