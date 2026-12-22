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

signal encounter_context_loaded(context: RefCounted)

@export var default_spawn_id: String = "entrance"
## Set false to boot straight into a running scene with no spawn resolution, e.g.
## when this scene is instanced inside another one that places the player itself.
@export var resolve_spawn_on_ready: bool = true

var _shelf_panel: CanvasLayer
var encounter_context: RefCounted
var _input_router: Node = null
var _interaction_system: Node = null
var _patient_session: Node = null
var _patient_ready := false
var _station_walkup_enabled := false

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
	if encounter_context != null and encounter_context.is_valid():
		set_meta("encounter_scenario_id", encounter_context.scenario_id)
		set_meta("encounter_mode", encounter_context.mode)
		set_meta("encounter_level", encounter_context.level)
		set_meta("encounter_dialogue_id", encounter_context.dialogue_scenario_id)
		set_meta("encounter_dispensing_request_id", encounter_context.dispensing_request_id)
		encounter_context_loaded.emit(encounter_context)
	else:
		push_warning("PlaySession: no valid selected learning scenario; using room defaults")
	var station := get_node_or_null("PrescriptionStation")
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
	if _input_router != null:
		_settings.call("bind", _input_router, rig)
		_pause.call("bind", _input_router)
		_patients.call("bind_input_router", _input_router)
	else:
		push_warning("PlaySession: player has no InputRouter; settings cannot bind")

	var interaction: Node = _player.get_node_or_null("Body/InteractionSystem")
	_interaction_system = interaction
	if _interaction_prompt != null and interaction != null:
		_interaction_prompt.call("set_system", interaction)
	if interaction != null and _input_router != null:
		_shelf_panel = MedicineShelfPanelScript.new()
		add_child(_shelf_panel)
		_shelf_panel.call("bind", _medicine_database, _inventory, interaction, _input_router)
		interaction.action_completed.connect(_on_interaction_action_completed)

	# Initial presentation is honest even when no scenario was selected: the room
	# has a general history-taking objective and no fabricated queue progress.
	var encounter_title := "Community pharmacy practice"
	var objective := "Take the patient's history"
	if encounter_context != null and encounter_context.is_valid():
		encounter_title = encounter_context.title
		objective = _objective_from_context(encounter_context)
	_hud.call("set_encounter", 1, encounter_title, objective)
	_hud.call("set_shift", 1, 0.0)

	# HUD's Menu button opens the pause menu. One owner of that gesture: the HUD
	# never owns a screen of its own.
	if _hud.has_signal("menu_requested"):
		_hud.connect("menu_requested", Callable(self, "_on_menu_requested"))
	if _pause.has_signal("settings_requested"):
		_pause.connect("settings_requested",
			Callable(self, "_on_pause_settings_requested"))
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
		_footsteps.call("bind", body, _room_audio)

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


func _unhandled_input(event: InputEvent) -> void:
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
	_refresh_patient_state()


func _on_patient_arrived(_slot: String, _character_id: String) -> void:
	_update_queue_hud()


func _on_patient_phase_changed(phase: String, session: Node) -> void:
	if session != _patient_session:
		return
	if phase in ["CLOSING", "LEAVING", "DONE"]:
		_patient_ready = false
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
			or _patients.visible or _modal_blocks_patient():
		return
	_patients.call("open", session)
	_refresh_patient_state()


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


func _route_escape() -> void:
	if _settings.visible:
		_settings.call("close")
		# The overlay is opened from the pause menu, so Escape steps back to that
		# menu instead of dropping straight into the game.
		_pause.call("open")
	elif _pause.has_method("is_open") and bool(_pause.call("is_open")):
		_pause.call("close")
	elif _patients.visible:
		_patients.call("dismiss")
	else:
		_pause.call("open")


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
