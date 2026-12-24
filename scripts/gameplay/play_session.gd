extends Node3D
## PlaySession — the thin glue for the playable pharmacy scene.
##
## Gameplay remains owned by the player, interaction and patient systems. This
## script only connects those systems to the UI: selected encounter data feeds
## the HUD, queue events feed shift progress, and patient readiness feeds the
## explicit speak action. It does not own movement, camera behaviour, clinical
## rules or dialogue decisions.

const MedicineShelfPanelScript := preload("res://scripts/ui/medicine_shelf_panel.gd")
const EncounterContextScript := preload("res://scripts/gameplay/encounter_context.gd")
const PrescriptionPresentationScript := preload("res://scripts/ui/prescription_presentation.gd")
const PrescriptionDocumentScene := preload("res://scenes/interaction/prescription_document.tscn")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ProgressStoreScript := preload("res://scripts/learning/progress_store.gd")

enum ReceptionState {
	PATIENT_APPROACHING,
	WAITING_FOR_PLAYER,
	INTERACTION_STARTED,
	DIALOGUE_ACTIVE,
	PRESCRIPTION_HANDOVER,
	PRESCRIPTION_RECEIVED,
	PRESCRIPTION_INSPECTION,
	READY_FOR_NEXT_STEP,
}

const RECEPTION_STATE_NAMES := {
	ReceptionState.PATIENT_APPROACHING: "PATIENT_APPROACHING",
	ReceptionState.WAITING_FOR_PLAYER: "WAITING_FOR_PLAYER",
	ReceptionState.INTERACTION_STARTED: "INTERACTION_STARTED",
	ReceptionState.DIALOGUE_ACTIVE: "DIALOGUE_ACTIVE",
	ReceptionState.PRESCRIPTION_HANDOVER: "PRESCRIPTION_HANDOVER",
	ReceptionState.PRESCRIPTION_RECEIVED: "PRESCRIPTION_RECEIVED",
	ReceptionState.PRESCRIPTION_INSPECTION: "PRESCRIPTION_INSPECTION",
	ReceptionState.READY_FOR_NEXT_STEP: "READY_FOR_NEXT_STEP",
}

const RECEPTION_TRANSITIONS := {
	ReceptionState.PATIENT_APPROACHING: [ReceptionState.WAITING_FOR_PLAYER],
	ReceptionState.WAITING_FOR_PLAYER: [ReceptionState.INTERACTION_STARTED],
	ReceptionState.INTERACTION_STARTED: [ReceptionState.DIALOGUE_ACTIVE],
	ReceptionState.DIALOGUE_ACTIVE: [ReceptionState.PRESCRIPTION_HANDOVER],
	ReceptionState.PRESCRIPTION_HANDOVER: [ReceptionState.PRESCRIPTION_RECEIVED],
	ReceptionState.PRESCRIPTION_RECEIVED: [ReceptionState.PRESCRIPTION_INSPECTION],
	ReceptionState.PRESCRIPTION_INSPECTION: [ReceptionState.READY_FOR_NEXT_STEP],
	ReceptionState.READY_FOR_NEXT_STEP: [ReceptionState.PRESCRIPTION_INSPECTION],
}

signal encounter_context_loaded(context: RefCounted)
signal reception_state_changed(state_name: String)

@export var default_spawn_id: String = "entrance"
## Set false to boot straight into a running scene with no spawn resolution, e.g.
## when this scene is instanced inside another one that places the player itself.
@export var resolve_spawn_on_ready: bool = true

var _shelf_panel: CanvasLayer
var encounter_context: RefCounted
var _career_progression = null
var _career_sandbox_override := false
var hint_mode := "light_prompts"
var patience_multiplier := 1.0
var xp_multiplier := 1.0
var zero_tolerance_safety := false
var encounter_tier_pool: Array[String] = []
var _career_submission_done := false
var _input_router: Node = null
var _interaction_system: Node = null
var _patient_session: Node = null
var _patient_ready := false
var _station_walkup_enabled := false
var _reception_state: ReceptionState = ReceptionState.PATIENT_APPROACHING
var _encounter_title := "Community pharmacy practice"
var _prescription_presentation: CanvasLayer
var _prescription_document: Node3D
var _prescription_attachment: BoneAttachment3D
var _camera_rig: Node
var _inspection_open := false
var _inspection_closing := false
var _handover_busy := false
var _inspection_restore_move := true
var _inspection_restore_look := true
var _inspection_restore_gameplay := true
var _inspection_restore_mouse := false
var _inspection_original_scale := Vector3.ONE
var _inspection_original_parent: Node
var _inspection_original_transform := Transform3D.IDENTITY
var _inspection_tween: Tween
var _handover_tween: Tween
var _greeting_started := false
var _document_created := false
var _inspection_dragging := false

@onready var _player: Node3D = $Player
@onready var _settings: CanvasLayer = $PlayerSettings
@onready var _hud: CanvasLayer = $Hud
@onready var _pause: CanvasLayer = $PauseMenu
@onready var _footsteps: Node = $Footsteps
@onready var _room_audio: Node = $RoomAudio
@onready var _patients: CanvasLayer = $PatientConsole
@onready var _interaction_prompt: CanvasLayer = $InteractionPrompt
@onready var _spawner: Node3D = $Patients
@onready var _medicine_database: Node = $MedicineDatabase
@onready var _inventory: Node = $InventoryService


func _ready() -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("start_pharmacy_ambience"):
		audio_manager.call("start_pharmacy_ambience")
	encounter_context = EncounterContextScript.load_selected()
	_career_progression = CareerProgressionScript.new()
	var encounter_config := ConfigFile.new()
	if encounter_config.load("user://pps_encounter.cfg") == OK:
		_career_sandbox_override = bool(encounter_config.get_value("encounter", "sandbox_override", false)) \
			and OS.is_debug_build()
	_career_progression.call("set_sandbox_override", _career_sandbox_override)
	var context_tier := _progression_tier_for_context()
	if encounter_context != null and (not encounter_context.difficulty_tier.is_empty()
			or (encounter_context.is_valid() and not encounter_context.level.is_empty())):
		if not bool(_career_progression.call("set_active_difficulty", context_tier)):
			push_warning("PlaySession: selected difficulty tier could not be activated")
	var active_pharmacy_id := str(encounter_context.pharmacy_id) if encounter_context != null else "dadmum_pharmacy"
	var runtime_modifiers: Dictionary = _career_progression.call("get_active_modifiers", active_pharmacy_id)
	hint_mode = str(runtime_modifiers.get("hint_mode", hint_mode))
	patience_multiplier = float(runtime_modifiers.get("patience_multiplier", patience_multiplier))
	xp_multiplier = float(runtime_modifiers.get("xp_multiplier", xp_multiplier))
	zero_tolerance_safety = bool(runtime_modifiers.get("zero_tolerance_safety", zero_tolerance_safety))
	encounter_tier_pool.assign(runtime_modifiers.get("encounter_tier_pool", []))
	set_meta("runtime_modifiers", runtime_modifiers)
	set_meta("encounter_tier_pool", encounter_tier_pool)
	if encounter_context != null:
		set_meta("career_shift", encounter_context.career_shift)
		set_meta("active_pharmacy_scene_path", encounter_context.pharmacy_scene_path)
	if encounter_context != null and encounter_context.is_valid():
		set_meta("encounter_scenario_id", encounter_context.scenario_id)
		set_meta("encounter_mode", encounter_context.mode)
		set_meta("encounter_level", encounter_context.level)
		set_meta("encounter_dialogue_id", encounter_context.dialogue_scenario_id)
		set_meta("encounter_dispensing_request_id", encounter_context.dispensing_request_id)
		encounter_context_loaded.emit(encounter_context)
	elif encounter_context == null or not encounter_context.career_shift:
		push_warning("PlaySession: no valid selected learning scenario; using room defaults")
	var station := get_node_or_null("PrescriptionStation")
	if station != null and station.has_method("configure_career_progression"):
		station.call("configure_career_progression", _career_progression)
	_station_walkup_enabled = station != null \
		and station.has_method("is_patient_walkup_enabled") \
		and bool(station.call("is_patient_walkup_enabled"))
	if _station_walkup_enabled:
		if _spawner != null and _spawner.has_method("suppress_for_station_walkup"):
			_spawner.call("suppress_for_station_walkup")
		if _patients != null:
			_patients.visible = false

	# The overlay lives outside the player, so it is given the router explicitly
	# rather than reaching into another scene's internals by node path.
	_input_router = _player.get_node_or_null("Body/InputRouter")
	var rig: Node = _player.get_node_or_null("Body/CameraRig")
	_camera_rig = rig
	if _input_router != null:
		_settings.call("bind", _input_router, rig)
		if _settings.has_signal("closed"):
			_settings.connect("closed", Callable(self, "_on_settings_closed"))
		_pause.call("bind", _input_router)
		_patients.call("bind_input_router", _input_router)
	else:
		push_warning("PlaySession: player has no InputRouter; settings cannot bind")
	_pause.call("bind_context", self, _hud, _career_progression, encounter_context)

	var interaction: Node = _player.get_node_or_null("Body/InteractionSystem")
	_interaction_system = interaction
	if _interaction_prompt != null and interaction != null:
		_interaction_prompt.call("set_system", interaction)
	if interaction != null and _input_router != null:
		_shelf_panel = MedicineShelfPanelScript.new()
		add_child(_shelf_panel)
		_shelf_panel.call("bind", _medicine_database, _inventory, interaction, _input_router)
		if interaction.has_signal("action_completed"):
			interaction.action_completed.connect(_on_interaction_action_completed)
		if _input_router.has_signal("zoom_requested"):
			var zoom_callback := Callable(self, "_on_zoom_requested")
			if not _input_router.is_connected("zoom_requested", zoom_callback):
				_input_router.connect("zoom_requested", zoom_callback)

	# Milestone 1A owns only the opening reception, independent of draft clinical
	# case objectives. The physical encounter remains the primary interface.
	_encounter_title = "Community pharmacy practice"
	if encounter_context != null and encounter_context.is_valid():
		_encounter_title = encounter_context.title
	_hud.call("set_encounter", 1, _encounter_title,
		"Wait for the patient to approach the dispensing counter")
	_hud.call("set_shift", 1, 0.0)

	# HUD's Menu button opens the pause menu. One owner of that gesture: the HUD
	# never owns a screen of its own.
	if _hud.has_signal("menu_requested"):
		_hud.connect("menu_requested", Callable(self, "_on_menu_requested"))
	if _pause.has_signal("settings_requested"):
		_pause.connect("settings_requested",
			Callable(self, "_on_pause_settings_requested"))
	if _pause.has_signal("formulary_requested"):
		_pause.connect("formulary_requested",
			Callable(self, "_on_pause_formulary_requested"))
	if _hud.has_signal("perspective_requested"):
		_hud.connect("perspective_requested", Callable(self, "_on_perspective_requested"))
	if _hud.has_signal("patient_prompt_requested"):
		_hud.connect("patient_prompt_requested", Callable(self, "_on_patient_prompt_requested"))
	if rig != null and rig.has_signal("perspective_changed"):
		rig.connect("perspective_changed", Callable(_hud, "set_perspective"))
		_hud.call("set_perspective", bool(rig.get("is_first_person")))

	# Footsteps are observed, never commanded: the tracker reads the body's
	# public speed and asks the room's audio kit to play the next step.
	var body: Node3D = _player.get_node_or_null("Body")
	if body != null and _footsteps != null and _room_audio != null:
		_footsteps.call("bind", body, get_node_or_null("/root/AudioManager"))

	_prescription_presentation = PrescriptionPresentationScript.new()
	add_child(_prescription_presentation)
	_wire_patient_ui()

	if resolve_spawn_on_ready:
		if not _player.call("spawn_at_marker", self, default_spawn_id):
			# Silent failure here means the player stands at the world origin,
			# which in this room is inside the waiting bench. Say so.
			push_error("PlaySession: spawn point '%s' not found; player left in place"
				% default_spawn_id)


func _exit_tree() -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("stop_pharmacy_ambience"):
		audio_manager.call("stop_pharmacy_ambience")


func _objective_from_context(context: RefCounted) -> String:
	var learning: Dictionary = context.get("learning_scenario") as Dictionary
	var objectives: Array = learning.get("learning_objectives", [])
	if not objectives.is_empty():
		return str(objectives[0])
	return "Take the patient's history"


func _wire_patient_ui() -> void:
	if not _station_walkup_enabled and _spawner != null:
		if _spawner.has_signal("ready_to_serve"):
			_spawner.connect("ready_to_serve", Callable(self, "_on_patient_ready_to_serve"))
		if _spawner.has_signal("patient_arrived"):
			_spawner.connect("patient_arrived", Callable(self, "_on_patient_arrived"))
		if _spawner.has_signal("queue_finished"):
			_spawner.connect("queue_finished", Callable(self, "_on_queue_finished"))
		if _spawner.has_signal("patient_interaction_requested"):
			_spawner.connect("patient_interaction_requested",
				Callable(self, "_on_patient_interaction_requested"))
	if not _station_walkup_enabled \
			and (_patients.has_signal("opened") or _patients.has_signal("closed")):
		if _patients.has_signal("opened"):
			_patients.connect("opened", Callable(self, "_on_patient_ui_visibility_changed"))
		if _patients.has_signal("closed"):
			_patients.connect("closed", Callable(self, "_on_patient_ui_visibility_changed"))
	if _interaction_system != null and _interaction_system.has_signal("target_changed"):
		_interaction_system.connect("target_changed",
			Callable(self, "_on_interaction_target_changed"))
	if _spawner != null and _spawner.has_method("current_session"):
		var current := _spawner.call("current_session") as Node
		if current != null and current.has_method("is_live") \
				and bool(current.call("is_live")):
			_on_patient_ready_to_serve(current)
	_refresh_patient_state()


## Evaluator seam: call once the clinical assessment has completed. The live patient
## dialogue flow produces no scored assessment, so this is never inferred; the
## P16 learning-encounter lane in PrescriptionStationController calls it with a
## station-observable assessment when the launched encounter is a learning run.
func submit_authoritative_assessment(assessment: Dictionary) -> Dictionary:
	if _career_submission_done or _career_progression == null or encounter_context == null or not encounter_context.is_valid():
		return {"ok": false, "reason": "no_assessment_context_or_already_submitted"}
	if not assessment.has("score"):
		return {"ok": false, "reason": "assessment_missing_score"}
	var score_data: Variant = assessment.get("score", {})
	var score := float(score_data.get("score", -1.0)) if typeof(score_data) == TYPE_DICTIONARY else float(score_data)
	var competency: Dictionary = assessment.get("competency", assessment.get("competencies", {}))
	var critical_failures: Array = assessment.get("critical_failures", [])
	if typeof(score_data) == TYPE_DICTIONARY:
		critical_failures = score_data.get("critical_failures", critical_failures)
	var capped := bool(score_data.get("safety_capped", false)) if typeof(score_data) == TYPE_DICTIONARY else bool(assessment.get("safety_capped", false))
	var has_safety_evidence: bool = assessment.has("safe") or assessment.has("critical_failures") or (typeof(score_data) == TYPE_DICTIONARY and (score_data.has("critical_failures") or score_data.has("safety_capped")))
	var safe_result := bool(assessment.get("safe", critical_failures.is_empty() and not capped))
	var normalized := {
		"score": score,
		"safe": has_safety_evidence and safe_result and critical_failures.is_empty() and not capped,
		"critical_failure": not critical_failures.is_empty() or capped,
		"competencies": competency,
		"patient_safety": float(competency.get("patient_safety", score)) if competency.get("patient_safety", null) != null else score,
		"attempt_id": "%d_%d" % [int(Time.get_unix_time_from_system()), randi()],
	}
	for key in ["dispensing_accuracy", "red_flag_present", "red_flag_caught"]:
		if assessment.has(key): normalized[key] = assessment[key]
	if not normalized.has("dispensing_accuracy") and competency.get("dispensing_accuracy", null) != null:
		normalized["dispensing_accuracy"] = competency.dispensing_accuracy
	var progression_tier := _progression_tier_for_context()
	var result: Dictionary = _career_progression.call("record_encounter", normalized,
		str(encounter_context.mode), progression_tier,
		str(encounter_context.scenario_id), str(encounter_context.pharmacy_id), _career_sandbox_override)
	if not bool(result.get("ok", false)): return result
	_career_submission_done = true
	# P16 progress record: schema_version 1, pseudonymous, atomic write. The
	# attempt keeps ONLY schema-known keys; a learning-mode launch with a real
	# lern_ scenario persists here, everything else skips the write.
	var progress_outcome := _record_learning_progress(assessment, score, capped,
		critical_failures, competency)
	result["progress_saved"] = bool(progress_outcome.get("saved", false))
	if not bool(progress_outcome.get("ok", false)) \
			and not bool(progress_outcome.get("skipped", false)):
		push_warning("PlaySession: P16 progress was not persisted: %s" % str(progress_outcome.get("error", "unknown error")))
	var results := get_node_or_null("ResultsScreen")
	if results != null:
		results.call("set_context", encounter_context.scenario_id, encounter_context.mode, encounter_context.level)
		results.call("set_assessment", assessment)
		results.call("set_progression_result", result, result.get("snapshot", {}))
		results.call("open")
	return result

## Build and persist the P16 progress attempt for this encounter. Returns the
## ProgressStore result; skips cleanly for encounters that are not learning-mode
## runs (ok=false + skipped=true), which is not an error condition.
func _record_learning_progress(assessment: Dictionary, score: float, capped: bool,
		critical_failures: Array, competency: Dictionary) -> Dictionary:
	var scenario_id := str(encounter_context.scenario_id).strip_edges().to_lower()
	var mode := str(encounter_context.mode).strip_edges().to_lower()
	var level := str(encounter_context.level).strip_edges().to_lower()
	if not _is_lern_scenario_id(scenario_id) or mode not in ProgressStoreScript.MODES \
			or level not in ProgressStoreScript.LEVELS:
		return {"ok": false, "error": "not a learning-mode encounter; progress skipped", "saved": false, "skipped": true}
	var clean_score := clampf(score, 0.0, 100.0)
	var crits := _crit_ids(critical_failures)
	var weak := crits.duplicate()
	# The station's failed non-trap cases carry no rubric id; name them only if
	# the caller tagged them explicitly so weak_criteria stays meaningful.
	for item in assessment.get("weak_criteria", []):
		var wid := str(item).strip_edges().to_lower()
		if wid.begins_with("crit_") and _is_id_charset(wid) and wid not in weak:
			weak.append(wid)
	var competency_clean: Dictionary = {}
	for area in ProgressStoreScript.COMPETENCY_AREAS:
		var value: Variant = competency.get(area, null)
		if value == null:
			competency_clean[area] = null
			continue
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
			competency_clean[area] = null
			continue
		competency_clean[area] = clampf(float(value), 0.0, 100.0)
	var attempt := {
		"attempt_id": "att_%s" % _hex12(),
		"scenario_id": scenario_id,
		"mode": mode,
		"level": level,
		"dispensing_completed": bool(assessment.get("dispensing_completed", false)),
		"score": clean_score,
		"safety_capped": capped,
		"critical_failure": crits[0] if not crits.is_empty() else null,
		"competency": competency_clean,
		"weak_criteria": weak,
		"timestamp": "%sZ" % Time.get_datetime_string_from_system(true),
	}
	return ProgressStoreScript.record_attempt(attempt, level)


static func _is_lern_scenario_id(value: String) -> bool:
	if not value.begins_with("lern_"):
		return false
	return _is_id_charset(value)


static func _is_id_charset(value: String) -> bool:
	if value.is_empty():
		return false
	for index in range(value.length()):
		var code := value.unicode_at(index)
		var lower_ok := code >= 97 and code <= 122
		var digit_ok := code >= 48 and code <= 57
		if not (lower_ok or digit_ok or code == 95):
			return false
	return true


static func _crit_ids(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		var cid := str(value).strip_edges().to_lower()
		if _is_id_charset(cid) and cid.begins_with("crit_") and cid not in out:
			out.append(cid)
	return out


static func _hex12() -> String:
	return "%04x%04x%04x" % [randi() % 65536, randi() % 65536, randi() % 65536]

func _unhandled_input(event: InputEvent) -> void:
	if _inspection_open:
		if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
			_close_inspection()
			get_viewport().set_input_as_handled()
			return
		_handle_inspection_input(event)
		if event is InputEventMouseMotion or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			return
	# Escape is the menu key. It closes the settings overlay first, because that
	# panel sits on top of the pause menu: one Escape per layer, never two menus.
	if event.is_action_pressed("pause"):
		_route_escape()
		get_viewport().set_input_as_handled()
		_refresh_patient_state()
		return
	if event.is_action_pressed("patient_console"):
		_toggle_patient_console()
		get_viewport().set_input_as_handled()
		_refresh_patient_state()
		return


func _toggle_patient_console() -> void:
	if _station_walkup_enabled:
		return
	if _patients.visible:
		# A consultation closes back to the room. Reception instead tries the
		# ready patient first; with nobody ready, P closes the reception card.
		if bool(_patients.call("is_open")):
			_patients.call("dismiss")
		elif not bool(_patients.call("open_current")):
			_patients.call("dismiss")
		return
	if _modal_blocks_patient():
		return
	# P remains the explicit reception/patient-menu route. The world E/HUD action
	# below is separate and always goes through the interaction arbiter.
	_patients.call("open_current")


func _modal_blocks_patient() -> bool:
	if not get_tree().get_nodes_in_group("results_screen_open").is_empty():
		return true
	if _settings.visible:
		return true
	if _pause.has_method("is_open") and bool(_pause.call("is_open")):
		return true
	return _input_router != null \
		and not bool(_input_router.get("gameplay_actions_enabled"))


func _on_patient_ready_to_serve(session: Node) -> void:
	_patient_session = session
	_patient_ready = true
	if session.has_signal("phase_changed"):
		var callback := Callable(self, "_on_patient_phase_changed").bind(session)
		if not session.is_connected("phase_changed", callback):
			session.connect("phase_changed", callback)
	if _reception_state == ReceptionState.PATIENT_APPROACHING:
		_set_reception_state(ReceptionState.WAITING_FOR_PLAYER)
		_hud.call("set_objective", "Speak with the patient and receive the prescription.")
		_prescription_presentation.call("show_status",
			"The patient is ready at the counter.", "E  Speak to patient", 3.0)
	_refresh_patient_state()


func _on_patient_arrived(view_name: String, _character_id: String) -> void:
	_update_queue_hud()
	var patient := get_node_or_null("Patients/" + view_name) as Node3D
	var audio := get_node_or_null("/root/AudioManager")
	# Staged queue members are silent; the visible first arrival gets a chime.
	if patient != null and patient.visible and audio != null:
		audio.call("play_world", "door_chime", patient.global_position)


func _on_patient_phase_changed(phase: String, session: Node) -> void:
	if session != _patient_session:
		return
	if phase == "ARRIVING" and _reception_state == ReceptionState.PATIENT_APPROACHING:
		return
	if phase == "CONSULTING" and _reception_state == ReceptionState.PATIENT_APPROACHING:
		_on_patient_ready_to_serve(session)
	if phase in ["CLOSING", "LEAVING", "DONE"]:
		_patient_ready = false
		_cancel_unfinished_handover()
		if phase == "DONE":
			_patient_session = null
	_refresh_patient_state()


func _on_queue_finished() -> void:
	_patient_ready = false
	_patient_session = null
	_refresh_patient_state()


func _on_patient_ui_visibility_changed() -> void:
	_refresh_patient_state()


func _on_interaction_target_changed(target: Node3D) -> void:
	_refresh_patient_state()
	if not _hud.has_method("set_context_hint"):
		return
	var hint := "Ready — Inspect prescription or select medication from shelf"
	if is_instance_valid(target) and _interaction_system != null \
			and _interaction_system.has_method("prompt_for_target"):
		hint = "%s  ·  E interact" % str(_interaction_system.call("prompt_for_target"))
	_hud.call("set_context_hint", hint)


func _on_patient_interaction_requested(session: Node) -> void:
	if session != _patient_session or not _current_patient_live() \
			or _patients.visible or _modal_blocks_patient() \
			or _reception_state != ReceptionState.WAITING_FOR_PLAYER \
			or _greeting_started:
		return
	_greeting_started = true
	_set_reception_state(ReceptionState.INTERACTION_STARTED)
	var actor := _patient_actor()
	var patient_probe := actor.get_node_or_null("PatientInteraction") as Node \
		if actor != null else null
	if patient_probe != null and patient_probe.has_method("set_active"):
		patient_probe.call("set_active", false)
	if actor != null and actor.has_method("begin_consultation"):
		actor.call("begin_consultation", _player)
	_hud.call("set_objective", "Listen to the patient and receive the presented prescription.")
	if _camera_rig != null and _camera_rig.has_method("focus_presentation_on"):
		_camera_rig.call("focus_presentation_on", actor, 0.25)
	_run_opening_reception()


func _on_patient_prompt_requested() -> void:
	if _patients.visible or _modal_blocks_patient() \
			or not _patient_ready or not _current_patient_live() \
			or not _patient_is_targeted() or _interaction_system == null:
		return
	# The button is another input device for the same verb, not a second way to
	# bypass the sensor's range, aim, occlusion and arbitration checks.
	_interaction_system.call("activate", "")
	_refresh_patient_state()


func _current_patient_live() -> bool:
	return is_instance_valid(_patient_session) and _patient_session.has_method("is_live") \
		and bool(_patient_session.call("is_live"))


func _refresh_patient_state() -> void:
	var patient_target := _patient_is_targeted()
	var available := _patient_ready and _current_patient_live() and patient_target \
		and not _patients.visible and not _modal_blocks_patient()
	_hud.call("set_patient_prompt", available, _patient_display_name())
	_update_queue_hud()


func _patient_is_targeted() -> bool:
	if not is_instance_valid(_interaction_system):
		return false
	var target_value: Variant = _interaction_system.get("target")
	if not is_instance_valid(target_value):
		return false
	var target := target_value as Node
	if target == null or not target.has_method("is_patient_interaction") \
			or not bool(target.call("is_patient_interaction")):
		return false
	return target.get("session") == _patient_session


func _patient_display_name() -> String:
	if not is_instance_valid(_patient_session):
		return ""
	var engine := _patient_session.get("engine") as Node
	if engine == null:
		return ""
	var doc: Dictionary = engine.get("scenario") as Dictionary
	var patient: Dictionary = doc.get("patient", {}) as Dictionary
	return str(patient.get("display_name", ""))


func _update_queue_hud() -> void:
	var station := get_node_or_null("PrescriptionStation")
	if station != null and station.has_method("is_patient_walkup_enabled") \
			and bool(station.call("is_patient_walkup_enabled")) \
			and station.has_method("get_patient_queue_records"):
		if _hud.has_method("set_shift") and station.has_method("get_shift_number") \
				and station.has_method("get_shift_progress"):
			_hud.call("set_shift", int(station.call("get_shift_number")),
				float(station.call("get_shift_progress")))
		if _hud.has_method("update_patient_queue"):
			_hud.call("update_patient_queue", station.call("get_patient_queue_records"))
		return
	if _spawner == null or not _spawner.has_method("queue_status"):
		return
	var queue: Dictionary = _spawner.call("queue_status")
	var registered := int(queue.get("registered", 0))
	var index := int(queue.get("index", -1))
	var encounter_index := clampi(index + 1, 1, maxi(1, registered))
	var progress := 0.0
	if registered > 0:
		progress = clampf(float(index + 1) / float(registered), 0.0, 1.0)
	_hud.call("set_shift", encounter_index, progress)
	if _hud.has_method("update_patient_queue"):
		_hud.call("update_patient_queue", _patient_queue_records(queue))


func _patient_queue_records(queue: Dictionary) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if _spawner == null:
		return records
	var sessions_value: Variant = _spawner.get("sessions")
	if not sessions_value is Array:
		return records
	var sessions := sessions_value as Array
	var current: Node = _spawner.call("current_session") as Node \
		if _spawner.has_method("current_session") else null
	var first_index := int(queue.get("index", -1)) if current != null \
		else int(queue.get("index", -1)) + 1
	first_index = clampi(first_index, 0, sessions.size())
	for index in range(first_index, sessions.size()):
		var session := sessions[index] as Node
		if not is_instance_valid(session):
			continue
		var engine := session.get("engine") as Node
		if engine == null:
			continue
		var scenario: Dictionary = engine.get("scenario") as Dictionary
		var patient: Dictionary = scenario.get("patient", {}) as Dictionary
		var display_name := str(patient.get("display_name", "Patient %02d" % (index + 1)))
		var urgency := str(patient.get("urgency", patient.get("priority", "routine")))
		records.append({
			"id": "%02d" % (index + 1),
			"name": display_name,
			"urgency": urgency,
			"patience": 100.0,
			"active": session == current,
		})
		if records.size() >= 4:
			break
	return records


func _on_menu_requested() -> void:
	if _patients.visible:
		_patients.call("dismiss")
	else:
		_pause.call("toggle")
	_refresh_patient_state()


func _on_pause_settings_requested() -> void:
	if not _patients.visible:
		_settings.call("open")


func _on_pause_formulary_requested() -> void:
	if _hud != null and _hud.has_method("open_formulary_from_pause"):
		_hud.call("open_formulary_from_pause")


## Settings has its own Resume button, which closes the overlay without
## involving Escape. Leaving the player with no layer and no cursor capture is
## not acceptable, so both routes land on the pause menu.
func _on_settings_closed() -> void:
	if not _patients.visible:
		_pause.call("open")


func _route_escape() -> void:
	var results := get_node_or_null("ResultsScreen")
	if results != null and results.has_method("is_open") and bool(results.call("is_open")):
		if results.has_method("escape_pressed"):
			results.call("escape_pressed")
		return
	if _settings.visible:
		_settings.call("close")
		# close() emits "closed", which reopens the pause menu; see
		# _on_settings_closed.
	elif _pause.has_method("is_open") and bool(_pause.call("is_open")):
		_pause.call("close")
	elif _patients.visible:
		_patients.call("dismiss")
	else:
		_pause.call("open")


func _progression_tier_for_context() -> String:
	if encounter_context == null:
		return str(_career_progression.call("get_active_difficulty"))
	var configured_tier: String = str(encounter_context.get("difficulty_tier")).strip_edges()
	if not configured_tier.is_empty() and _career_progression.has_method("get_tier_definition"):
		var definition: Variant = _career_progression.call("get_tier_definition", configured_tier)
		if definition is Dictionary and not (definition as Dictionary).is_empty():
			return configured_tier
	if not encounter_context.level.is_empty():
		return _progression_tier_for_level(encounter_context.level)
	return str(_career_progression.call("get_active_difficulty"))


func _progression_tier_for_level(level: String) -> String:
	match level:
		"foundation": return "student"
		"intermediate": return "intern"
		"advanced": return "specialist"
		_: return level if level in ["observer", "student", "intern", "pharmacist", "specialist", "consultant"] else "student"


func _on_interaction_action_completed(target: Node3D, action_id: String,
		result: Dictionary) -> void:
	if not bool(result.get("ok", false)):
		return
	var audio := get_node_or_null("/root/AudioManager")
	if str(target.get("interaction_id")) == "IX_DOOR_ENTRANCE" \
			and action_id in ["open", "close"] and audio != null:
		audio.call("play_world", "door_chime", target.global_position)
	if action_id != "browse":
		return
	if not target.has_method("batch_for") or _shelf_panel == null:
		return
	_shelf_panel.call("open", target, result.get("items", []))


func _set_reception_state(next: ReceptionState) -> bool:
	if next == _reception_state:
		return true
	var allowed: Array = RECEPTION_TRANSITIONS.get(_reception_state, [])
	if next not in allowed:
		push_warning("PlaySession: refused reception transition %s -> %s" % [
			RECEPTION_STATE_NAMES.get(_reception_state, "?"),
			RECEPTION_STATE_NAMES.get(next, "?"),
		])
		return false
	_reception_state = next
	reception_state_changed.emit(str(RECEPTION_STATE_NAMES[next]))
	return true


func reception_state_name() -> String:
	return str(RECEPTION_STATE_NAMES.get(_reception_state, "UNKNOWN"))


func _patient_actor() -> Node3D:
	if not is_instance_valid(_patient_session):
		return null
	return _patient_session.get("actor") as Node3D


func _run_opening_reception() -> void:
	_set_reception_state(ReceptionState.DIALOGUE_ACTIVE)
	var line := "Good morning. Please, I would like to have this prescription dispensed."
	_prescription_presentation.call("show_line", "PATIENT", line, "", 6.0)
	var actor := _patient_actor()
	if actor != null and actor.has_method("on_patient_speaking"):
		actor.call("on_patient_speaking", line)
	var speech := get_node_or_null("/root/Speech")
	if speech != null and speech.has_method("patient_says"):
		speech.call("patient_says", line, true)
	var waited := 0.0
	while waited < 8.0 and speech != null and speech.has_method("is_speaking") \
			and bool(speech.call("is_speaking")):
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	if not is_inside_tree() or _reception_state != ReceptionState.DIALOGUE_ACTIVE:
		return
	_spawn_prescription_for_patient()
	if not is_instance_valid(_prescription_document):
		_prescription_presentation.call("show_status",
			"Prescription handover is unavailable.", "Please return to the encounter start.", 0.0)
		return
	_set_reception_state(ReceptionState.PRESCRIPTION_HANDOVER)
	_prescription_document.call("set_handover_in_progress", true)
	_prescription_presentation.call("show_status", "The patient is presenting a prescription.",
		"Receive the document", 0.0)
	var handover_animated: bool = await _play_patient_handover_sequence()
	if not is_inside_tree() or _reception_state != ReceptionState.PRESCRIPTION_HANDOVER \
			or _handover_busy:
		return
	if not handover_animated:
		_prescription_presentation.call("show_status",
			"Handover paused: the approved patient animation is unavailable.",
			"The document remains with the patient; no floating-hand fallback was used.", 0.0)
		return
	_handover_busy = true
	_transfer_document_to_player()


func _spawn_prescription_for_patient() -> void:
	if _document_created or not is_instance_valid(_patient_session):
		return
	var actor := _patient_actor()
	if actor == null:
		return
	var view := actor.get_parent() as Node
	var model := view.get("model") as Node3D if view != null else null
	if model == null:
		return
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		push_warning("PlaySession: patient model has no skeleton; refusing floating-hand fallback")
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone("RightHand") < 0:
		push_warning("PlaySession: patient skeleton has no RightHand bone; refusing floating-hand fallback")
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "PrescriptionRightHand"
	attachment.bone_name = "RightHand"
	skeleton.add_child(attachment)
	_prescription_attachment = attachment
	_prescription_document = PrescriptionDocumentScene.instantiate() as Node3D
	if _prescription_document == null:
		attachment.queue_free()
		_prescription_attachment = null
		return
	_prescription_document.name = "OpeningPrescription"
	attachment.add_child(_prescription_document)
	_prescription_document.position = Vector3(0.015, 0.015, 0.025)
	_prescription_document.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_prescription_document.visible = true
	_prescription_document.connect("inspect_requested", Callable(self, "_begin_inspection"))
	_prescription_document.connect("accept_requested", Callable(self, "_on_accept_requested"))
	_document_created = true


func _play_patient_handover_sequence() -> bool:
	var actor := _patient_actor()
	if actor == null or not actor.has_method("play_reception_animation"):
		return false
	for clip in ["PPS_CHAR_ANIM_EXAMINE", "PPS_CHAR_ANIM_HAND_OVER"]:
		if not is_instance_valid(_prescription_document):
			return false
		var started: bool = actor.call("play_reception_animation", clip)
		if not started:
			if clip.ends_with("HAND_OVER"):
				push_warning("PlaySession: approved patient handover animation is unavailable")
				return false
			continue
		var length := float(actor.call("reception_animation_length", clip)) \
			if actor.has_method("reception_animation_length") else 0.0
		await get_tree().create_timer(clampf(length * 0.75, 0.35, 1.3)).timeout
	if actor.has_method("on_turn_end"):
		actor.call("on_turn_end")
	return true


func _on_accept_requested(_document: Node3D) -> void:
	if _reception_state != ReceptionState.PRESCRIPTION_HANDOVER or _handover_busy:
		return
	# The prop action only requests the sequence. It cannot start a second handover.
	_prescription_presentation.call("show_status", "The patient is handing over the prescription.",
		"Please wait", 0.0)


func _transfer_document_to_player() -> void:
	if not is_instance_valid(_prescription_document) or _interaction_system == null:
		_handover_busy = false
		return
	var anchor := _interaction_system.get("carry_anchor") as Node3D
	if anchor == null:
		_handover_busy = false
		push_warning("PlaySession: carry anchor unavailable; keeping document with patient")
		return
	if _prescription_attachment != null and is_instance_valid(_prescription_attachment):
		_prescription_document.reparent(self, true)
		_prescription_attachment.queue_free()
		_prescription_attachment = null
	_prescription_document.set_meta("carry_origin", self)
	_handover_tween = create_tween()
	_handover_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_handover_tween.tween_property(_prescription_document, "global_position",
		anchor.global_position, 0.48)
	_handover_tween.parallel().tween_property(_prescription_document, "global_rotation",
		anchor.global_rotation, 0.48)
	_handover_tween.finished.connect(func() -> void:
		if not is_instance_valid(_prescription_document) or not is_instance_valid(anchor):
			_handover_busy = false
			return
		_prescription_document.call("set_handover_in_progress", false)
		_prescription_document.call("set_handover_ready", true)
		var result: Dictionary = _interaction_system.call("pick_up_specific", _prescription_document)
		_handover_busy = false
		if not bool(result.get("ok", false)):
			push_warning("PlaySession: physical prescription transfer failed: %s" % str(result.get("reason", "unknown")))
			return
		_set_reception_state(ReceptionState.PRESCRIPTION_RECEIVED)
		_hud.call("set_objective", "Prescription received. Inspect the document.")
		if _camera_rig != null and _camera_rig.has_method("release_presentation_focus"):
			_camera_rig.call("release_presentation_focus")
		_prescription_presentation.call("show_status", "Prescription received.",
			"E  Inspect prescription", 0.0)
	)


func _begin_inspection(document: Node3D) -> void:
	if _inspection_open or document != _prescription_document \
			or _reception_state not in [ReceptionState.PRESCRIPTION_RECEIVED,
			ReceptionState.READY_FOR_NEXT_STEP]:
		return
	var camera: Camera3D = _camera_rig.call("camera") if _camera_rig != null \
			and _camera_rig.has_method("camera") else null
	if camera == null or not _set_reception_state(ReceptionState.PRESCRIPTION_INSPECTION):
		return
	if _input_router != null:
		_inspection_restore_move = bool(_input_router.get("move_enabled"))
		_inspection_restore_look = bool(_input_router.get("look_enabled"))
		_inspection_restore_gameplay = bool(_input_router.get("gameplay_actions_enabled"))
		_inspection_restore_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		_input_router.set("move_enabled", false)
		_input_router.set("look_enabled", false)
		_input_router.call("set_gameplay_actions_enabled", false)
		if _inspection_restore_mouse:
			_input_router.call("release_mouse")
	_inspection_original_parent = document.get_parent()
	_inspection_original_transform = document.global_transform
	_inspection_original_scale = document.scale
	document.reparent(camera, false)
	document.position = Vector3(0.0, 0.05, -0.82)
	document.rotation = Vector3.ZERO
	document.scale = _inspection_original_scale * 1.6
	document.call("set_inspection_open", true)
	_inspection_open = true
	_prescription_presentation.call("show_inspection")


func _close_inspection() -> void:
	if not _inspection_open or _inspection_closing:
		return
	_inspection_closing = true
	_inspection_dragging = false
	if _inspection_tween != null and _inspection_tween.is_running():
		_inspection_tween.kill()
	if is_instance_valid(_prescription_document):
		_prescription_document.call("set_inspection_open", false)
		var anchor := _interaction_system.get("carry_anchor") as Node3D \
			if is_instance_valid(_interaction_system) else null
		if anchor != null:
			_prescription_document.reparent(anchor, false)
			_prescription_document.transform = Transform3D.IDENTITY
			_prescription_document.scale = _inspection_original_scale
		else:
			_prescription_document.global_transform = _inspection_original_transform
			if is_instance_valid(_inspection_original_parent):
				_prescription_document.reparent(_inspection_original_parent, true)
	_inspection_open = false
	_restore_inspection_controls()
	if _reception_state == ReceptionState.PRESCRIPTION_INSPECTION:
		_set_reception_state(ReceptionState.READY_FOR_NEXT_STEP)
		_hud.call("set_objective", "Prescription inspected — ready for assessment.")
	_prescription_presentation.call("show_status", "Ready for prescription assessment.",
		"Assessment content requires clinical approval and is not included in this milestone.", 6.0)
	_inspection_closing = false


func _restore_inspection_controls() -> void:
	if _input_router == null or not is_instance_valid(_input_router):
		return
	_input_router.set("move_enabled", _inspection_restore_move)
	_input_router.set("look_enabled", _inspection_restore_look)
	_input_router.call("set_gameplay_actions_enabled", _inspection_restore_gameplay)
	# The inspection borrowed the cursor; it hands it back. Restoring capture is
	# keyed on what the capture actually was — not on the gameplay flag — so a
	# player who had gameplay actions parked before inspecting still gets a
	# captured mouse back instead of a live cursor and a dead look.
	if _inspection_restore_mouse:
		_input_router.call("capture_mouse")


func _handle_inspection_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			_inspection_dragging = mouse_button.pressed
		elif mouse_button.pressed and mouse_button.button_index in [MOUSE_BUTTON_WHEEL_UP,
			MOUSE_BUTTON_WHEEL_DOWN]:
			var factor := 1.08 if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP else 0.92
			_prescription_document.scale *= factor
			_prescription_document.scale = _prescription_document.scale.clamp(
				_inspection_original_scale * 1.4, _inspection_original_scale * 3.2)
	elif event is InputEventMouseMotion and _inspection_dragging \
			and is_instance_valid(_prescription_document):
		var motion := (event as InputEventMouseMotion).relative
		_prescription_document.rotation_degrees.y -= motion.x * 0.35
		_prescription_document.rotation_degrees.x += motion.y * 0.35


func _cancel_unfinished_handover() -> void:
	if _handover_tween != null and _handover_tween.is_running():
		_handover_tween.kill()
	_handover_busy = false
	if _inspection_open:
		_close_inspection()
	if _reception_state == ReceptionState.PRESCRIPTION_HANDOVER:
		if is_instance_valid(_prescription_document):
			_prescription_document.queue_free()
		_prescription_document = null
		_document_created = false
		if is_instance_valid(_prescription_attachment):
			_prescription_attachment.queue_free()
		_prescription_attachment = null
		if _camera_rig != null and _camera_rig.has_method("release_presentation_focus"):
			_camera_rig.call("release_presentation_focus")


func _on_zoom_requested(delta: float) -> void:
	if _inspection_open and is_instance_valid(_prescription_document):
		_prescription_document.scale *= 1.0 + clampf(delta, -0.2, 0.2)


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
