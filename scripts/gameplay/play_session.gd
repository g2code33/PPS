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

@export var default_spawn_id: String = "entrance"
## Set false to boot straight into a running scene with no spawn resolution, e.g.
## when this scene is instanced inside another one that places the player itself.
@export var resolve_spawn_on_ready: bool = true

@onready var _player: Node3D = $Player
@onready var _settings: CanvasLayer = $PlayerSettings
@onready var _hud: CanvasLayer = $Hud
@onready var _pause: CanvasLayer = $PauseMenu
@onready var _footsteps: Node = $Footsteps
@onready var _room_audio: Node = $RoomAudio


func _ready() -> void:
	# The overlay lives outside the player, so it is given the router explicitly
	# rather than reaching into another scene's internals by node path.
	var router: Node = _player.get_node_or_null("Body/InputRouter")
	if router != null:
		_settings.call("bind", router)
		_pause.call("bind", router)
	else:
		push_warning("PlaySession: player has no InputRouter; settings cannot bind")

	# HUD's Menu button opens the pause menu. One owner of that gesture:
	# the HUD never owns a screen of its own.
	if _hud.has_signal("menu_requested"):
		_hud.connect("menu_requested", Callable(_pause, "toggle"))
	if _hud.has_signal("perspective_requested"):
		_hud.connect("perspective_requested", Callable(self, "_on_perspective_requested"))
	var rig: Node = _player.get_node_or_null("Body/CameraRig")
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


func _unhandled_input(event: InputEvent) -> void:
	# A single owner for "reset the camera" keeps the rig free of global input.
	if event.is_action_pressed("camera_reset"):
		var rig: Node = _player.get_node_or_null("Body/CameraRig")
		if rig != null:
			rig.set("pitch", 0.0)
			rig.rotation.y = _player.get_node("Body").rotation.y
		get_viewport().set_input_as_handled()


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
