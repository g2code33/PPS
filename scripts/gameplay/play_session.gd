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
const EncounterContextScript := preload("res://scripts/gameplay/encounter_context.gd")

signal encounter_context_loaded(context: RefCounted)

@export var default_spawn_id: String = "entrance"
## Set false to boot straight into a running scene with no spawn resolution, e.g.
## when this scene is instanced inside another one that places the player itself.
@export var resolve_spawn_on_ready: bool = true

var _shelf_panel: CanvasLayer
var encounter_context: RefCounted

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

	var patients: Node = get_node_or_null("Patients")
	if patients != null and patients.has_signal("patient_arrived"):
		patients.connect("patient_arrived", _on_patient_arrived)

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
	# The pause menu hosts the settings row; it asks for the overlay by signal so
	# it never needs to know where that node lives.
	if _pause.has_signal("settings_requested"):
		_pause.connect("settings_requested",
			Callable(self, "_on_pause_settings_requested"))
	if _hud.has_signal("perspective_requested"):
		_hud.connect("perspective_requested", Callable(self, "_on_perspective_requested"))
	if rig != null and rig.has_signal("perspective_changed"):
		rig.connect("perspective_changed", Callable(_hud, "set_perspective"))
		_hud.call("set_perspective", bool(rig.get("is_first_person")))

	# Footsteps are observed, never commanded: the tracker reads the body's
	# public speed and asks the room's audio kit to play the next step.
	var body: Node3D = _player.get_node_or_null("Body")
	if body != null and _footsteps != null and _room_audio != null:
		_footsteps.call("bind", body, get_node_or_null("/root/AudioManager"))

	if resolve_spawn_on_ready:
		if not _player.call("spawn_at_marker", self, default_spawn_id):
			# Silent failure here means the player stands at the world origin,
			# which in this room is inside the waiting bench. Say so.
			push_error("PlaySession: spawn point '%s' not found; player left in place"
				% default_spawn_id)


func _unhandled_input(event: InputEvent) -> void:
	# Escape is the menu key. It closes the settings overlay first, because that
	# panel sits on top of the pause menu: one Escape per layer, never two menus.
	if event.is_action_pressed("pause"):
		_route_escape()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("patient_console"):
		if _patients.visible:
			_patients.call("dismiss")
		else:
			_patients.call("open_reception")
		get_viewport().set_input_as_handled()
		return


func _on_pause_settings_requested() -> void:
	_settings.call("open")


func _route_escape() -> void:
	if _settings.visible:
		_settings.call("close")
		# The overlay is opened from the pause menu, so Escape steps back to that
		# menu instead of dropping straight into the game.
		_pause.call("open")
	elif _pause.has_method("is_open") and bool(_pause.call("is_open")):
		_pause.call("close")
	else:
		_pause.call("open")


func _on_patient_arrived(view_name: String, _character_id: String) -> void:
	var patient := get_node_or_null("Patients/" + view_name) as Node3D
	var audio := get_node_or_null("/root/AudioManager")
	# PatientSpawner emits this while staging its queue; only the visible first
	# patient represents an audible arrival in the room.
	if patient != null and patient.visible and audio != null:
		audio.call("play_world", "door_chime", patient.global_position)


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
