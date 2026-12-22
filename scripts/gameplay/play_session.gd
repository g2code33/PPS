extends Node3D
## PlaySession — the thin glue for the playable pharmacy scene.
##
## Responsibilities, and nothing beyond them:
##   * put the player on the requested spawn point, and fail loudly if it is absent;
##   * hand the input router to the settings overlay;
##   * switch perspective on request from anywhere (a UI button later, a test now).
##
## It does not own movement, camera behaviour or animation. Those live in the
## player rig, which is a reusable scene; this script is the only place that knows
## the rig exists inside a room.

const MedicineShelfPanelScript := preload("res://scripts/ui/medicine_shelf_panel.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ENCOUNTER_CFG := "user://pps_encounter.cfg"

@export var default_spawn_id: String = "entrance"
## Set false to boot straight into a running scene with no spawn resolution, e.g.
## when this scene is instanced inside another one that places the player itself.
@export var resolve_spawn_on_ready: bool = true

var _shelf_panel: CanvasLayer
var _career_progression = null
var _encounter_context: Dictionary = {}
var _career_submission_done := false

@onready var _player: Node3D = $Player
@onready var _settings: CanvasLayer = $PlayerSettings
@onready var _hud: CanvasLayer = $Hud
@onready var _pause: CanvasLayer = $PauseMenu
@onready var _footsteps: Node = $Footsteps
@onready var _room_audio: Node = $RoomAudio
@onready var _patients: CanvasLayer = $PatientConsole
@onready var _medicine_database: Node = $MedicineDatabase
@onready var _inventory: Node = $InventoryService


func _ready() -> void:
	# A fresh, lightweight domain instance loads the same versioned user:// record;
	# no autoload or global mutable service is introduced.
	_career_progression = CareerProgressionScript.new()
	_load_encounter_context()
	# The overlay lives outside the player, so it is given the router explicitly
	# rather than reaching into another scene's internals by node path.
	var router: Node = _player.get_node_or_null("Body/InputRouter")
	var rig: Node = _player.get_node_or_null("Body/CameraRig")
	if router != null:
		_settings.call("bind", router, rig)
		_pause.call("bind", router)
		_patients.call("bind_input_router", router)
	else:
		push_warning("PlaySession: player has no InputRouter; settings cannot bind")

	var interaction: Node = _player.get_node_or_null("Body/InteractionSystem")
	if interaction != null and router != null:
		_shelf_panel = MedicineShelfPanelScript.new()
		add_child(_shelf_panel)
		_shelf_panel.call("bind", _medicine_database, _inventory, interaction, router)
		interaction.action_completed.connect(_on_interaction_action_completed)

	# HUD's Menu button opens the pause menu. One owner of that gesture:
	# the HUD never owns a screen of its own.
	if _hud.has_signal("menu_requested"):
		_hud.connect("menu_requested", Callable(_pause, "toggle"))
	if _hud.has_signal("perspective_requested"):
		_hud.connect("perspective_requested", Callable(self, "_on_perspective_requested"))
	if rig != null and rig.has_signal("perspective_changed"):
		rig.connect("perspective_changed", Callable(_hud, "set_perspective"))
		_hud.call("set_perspective", bool(rig.get("is_first_person")))

	# Footsteps are observed, never commanded: the tracker reads the body's
	# public speed and asks the room's audio kit to play the next step.
	var body: Node3D = _player.get_node_or_null("Body")
	if body != null and _footsteps != null and _room_audio != null:
		_footsteps.call("bind", body, _room_audio)

	if resolve_spawn_on_ready:
		if not _player.call("spawn_at_marker", self, default_spawn_id):
			# Silent failure here means the player stands at the world origin,
			# which in this room is inside the waiting bench. Say so.
			push_error("PlaySession: spawn point '%s' not found; player left in place"
				% default_spawn_id)


func _load_encounter_context() -> void:
	var config := ConfigFile.new()
	if config.load(ENCOUNTER_CFG) == OK:
		_encounter_context = {
			"scenario_id": str(config.get_value("encounter", "scenario_id", "")),
			"mode": str(config.get_value("encounter", "mode", "guided")),
			"difficulty": str(config.get_value("encounter", "level", "foundation")),
			"sandbox_override": bool(config.get_value("encounter", "sandbox_override", false)),
		}

## Assessment integration seam. Call only after the authoritative evaluator has completed.
## Current patient/dialogue gameplay does not yet produce an assessed result, so this is not
## invoked speculatively or from the Results UI.
func submit_authoritative_assessment(assessment: Dictionary) -> Dictionary:
	if _career_submission_done or _career_progression == null or _encounter_context.is_empty():
		return {"ok": false, "reason": "no_assessment_context_or_already_submitted"}
	if str(assessment.get("rubric_id", "")) == "" and not assessment.has("score"):
		return {"ok": false, "reason": "assessment_not_authoritative"}
	var score_data: Variant = assessment.get("score", {})
	var normalized_score := float(score_data.get("score", -1.0)) if typeof(score_data) == TYPE_DICTIONARY else float(score_data)
	var competencies: Dictionary = assessment.get("competency", assessment.get("competencies", {}))
	var critical: Array = assessment.get("critical_failures", [])
	var capped := bool(score_data.get("safety_capped", false)) if typeof(score_data) == TYPE_DICTIONARY else bool(assessment.get("critical_failure", false))
	var normalized := {
		"score": normalized_score,
		"safe": critical.is_empty() and not capped and bool(assessment.get("safe", true)),
		"critical_failure": not critical.is_empty() or capped,
		"competencies": competencies,
		"patient_safety": float(competencies.get("patient_safety", normalized_score)) if competencies.get("patient_safety", null) != null else normalized_score,
		"attempt_id": "%d_%d" % [int(Time.get_unix_time_from_system()), randi()],
	}
	for key in ["dispensing_accuracy", "red_flag_present", "red_flag_caught"]:
		if assessment.has(key): normalized[key] = assessment[key]
	if competencies.get("dispensing_accuracy", null) != null and not normalized.has("dispensing_accuracy"):
		normalized["dispensing_accuracy"] = competencies.dispensing_accuracy
	var result: Dictionary = _career_progression.call("record_encounter", normalized,
		str(_encounter_context.mode), str(_encounter_context.difficulty),
		str(_encounter_context.scenario_id), bool(_encounter_context.sandbox_override))
	if not bool(result.get("ok", false)): return result
	_career_submission_done = true
	var results_screen := get_node_or_null("ResultsScreen")
	if results_screen != null:
		results_screen.call("set_assessment", assessment)
		results_screen.call("set_progression_result", result, result.get("snapshot", {}))
		results_screen.call("open")
	return result

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("patient_console"):
		if _patients.visible:
			_patients.call("dismiss")
		else:
			_patients.call("open_reception")
		get_viewport().set_input_as_handled()
		return
	# A single owner for "reset the camera" keeps the rig free of global input.
	if event.is_action_pressed("camera_reset"):
		var rig: Node = _player.get_node_or_null("Body/CameraRig")
		if rig != null:
			rig.set("pitch", 0.0)
			rig.rotation.y = _player.get_node("Body").rotation.y
		get_viewport().set_input_as_handled()


func _on_interaction_action_completed(target: Node3D, action_id: String,
		result: Dictionary) -> void:
	if action_id != "browse" or not bool(result.get("ok", false)):
		return
	if not target.has_method("batch_for") or _shelf_panel == null:
		return
	_shelf_panel.call("open", target, result.get("items", []))


## Change perspective from UI or a test. Delegates to the rig, which owns it.
func set_perspective(first_person: bool) -> void:
	var rig: Node = _player.get_node_or_null("Body/CameraRig")
	if rig == null:
		return
	if bool(rig.get("is_first_person")) != first_person:
		rig.call("toggle_perspective")


func _on_perspective_requested() -> void:
	var rig: Node = _player.get_node_or_null("Body/CameraRig")
	if rig != null:
		rig.call("toggle_perspective")


func teleport_to_spawn(spawn_id: String) -> bool:
	return bool(_player.call("spawn_at_marker", self, spawn_id))
