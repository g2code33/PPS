extends Node
## Lightweight global event router. Existing AudioKit/Music/Speech remain authoritative
## for their current UI settings, playlist and TTS responsibilities.

const EVENTS := {
	"ui_click": ["res://assets/audio/original/ui_click.wav", "SFX_UI"],
	"ui_confirm": ["res://assets/audio/original/ui_confirm.wav", "SFX_UI"],
	"ui_error": ["res://assets/audio/original/ui_error.wav", "SFX_UI"],
	"ui_hover": ["res://assets/audio/original/ui_hover.wav", "SFX_UI"],
	"ui_back": ["res://assets/audio/original/ui_back.wav", "SFX_UI"],
	"ui_panel_open": ["res://assets/audio/original/ui_panel_open.wav", "SFX_UI"],
	"ui_panel_close": ["res://assets/audio/original/ui_panel_close.wav", "SFX_UI"],
	"ui_toggle_on": ["res://assets/audio/original/ui_toggle_on.wav", "SFX_UI"],
	"ui_toggle_off": ["res://assets/audio/original/ui_toggle_off.wav", "SFX_UI"],
	"ui_notice": ["res://assets/audio/original/ui_notice.wav", "SFX_UI"],
	"ui_safety": ["res://assets/audio/original/ui_safety.wav", "SFX_UI"],
	"prescription_stamp": ["res://assets/audio/original/prescription_stamp.wav", "SFX_World"],
	"barcode_scan": ["res://assets/audio/original/barcode_scan.wav", "SFX_World"],
	"pill_bottle_clink": ["res://assets/audio/original/pill_bottle_clink.wav", "SFX_World"],
	"dispense_bag": ["res://assets/audio/original/dispense_bag.wav", "SFX_World"],
	"door_chime": ["res://assets/audio/original/door_chime.wav", "SFX_World"],
	"ambience_hvac": ["res://assets/audio/original/ambience_hvac.wav", "Ambience"],
}
const MAX_POLYPHONY := 3
const MAX_WORLD_POLYPHONY := 2
const FOOTSTEP_KEYS := ["footstep_hard_01", "footstep_hard_02", "footstep_hard_03", "footstep_hard_04"]
var _footstep_index := 0
var _speech_tween: Tween
var _ducked_buses: Dictionary = {}
const BUS_NAMES := ["Master", "Music", "SFX_World", "SFX_UI", "Ambience", "Voice"]
const CONFIG_PATH := "user://pps_ui_settings.cfg"

var _ui_players: Array[AudioStreamPlayer] = []
var _world_players: Array[AudioStreamPlayer3D] = []
var _ambience_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var spatial_audio_enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) < 0:
			push_warning("AudioManager: expected bus '%s' is missing" % bus_name)
	for _i in MAX_POLYPHONY:
		var ui := AudioStreamPlayer.new()
		ui.bus = "SFX_UI"
		add_child(ui)
		_ui_players.append(ui)
	for _i in MAX_WORLD_POLYPHONY:
		var world := AudioStreamPlayer3D.new()
		world.bus = "SFX_World"
		world.max_distance = 24.0
		add_child(world)
		_world_players.append(world)
	# Autoloads enter the tree in project.godot declaration order. Defer this
	# lookup so Speech is available even when it is declared after AudioManager.
	call_deferred("_connect_speech_signal")

func _connect_speech_signal() -> void:
	var speech := get_node_or_null("/root/Speech")
	if speech != null and speech.has_signal("speaking_changed"):
		var callback := Callable(self, "_on_speech_changed")
		if not speech.is_connected("speaking_changed", callback):
			speech.connect("speaking_changed", callback)

func play_ui(event_id: String) -> void:
	_play_pooled(event_id, false, Vector3.ZERO)

func play_world(event_id: String, position: Vector3, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not spatial_audio_enabled:
		return
	_play_pooled(event_id, true, position, pitch, volume_db)


func set_spatial_audio_enabled(enabled: bool) -> void:
	spatial_audio_enabled = enabled
	if not enabled:
		for player in _world_players:
			if is_instance_valid(player):
				player.stop()

func play_footstep(position: Vector3) -> void:
	var key: String = FOOTSTEP_KEYS[_footstep_index % FOOTSTEP_KEYS.size()]
	_footstep_index += 1
	play_world(key, position, randf_range(0.94, 1.06), -3.0)

func _play_pooled(event_id: String, spatial: bool, position: Vector3, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if spatial and not spatial_audio_enabled:
		return
	if DisplayServer.get_name() == "headless":
		return
	if not EVENTS.has(event_id):
		return
	var record: Array = EVENTS[event_id]
	if str(record[1]) == "Ambience":
		return
	var stream: AudioStream = _stream(event_id)
	if stream == null:
		return
	var players: Array = _world_players if spatial else _ui_players
	for player in players:
		if not player.playing:
			player.stream = stream
			player.pitch_scale = clampf(pitch, 0.5, 2.0)
			player.volume_db = volume_db
			if spatial:
				(player as AudioStreamPlayer3D).global_position = position
			player.play()
			return
	# Bounded deterministic voice stealing: oldest pool slot is reused.
	var first = players[0]
	first.stop()
	first.stream = stream
	first.pitch_scale = clampf(pitch, 0.5, 2.0)
	first.volume_db = volume_db
	if spatial:
		(first as AudioStreamPlayer3D).global_position = position
	first.play()

func set_ambience(track_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if track_id.is_empty():
		if _ambience_player != null:
			_ambience_player.stop()
			_ambience_player.queue_free()
			_ambience_player = null
		return
	if not EVENTS.has(track_id) or str(EVENTS[track_id][1]) != "Ambience":
		return
	var stream := _stream(track_id)
	if stream == null:
		return
	if _ambience_player != null and _ambience_player.stream == stream and _ambience_player.playing:
		return
	if _ambience_player == null:
		_ambience_player = AudioStreamPlayer.new()
		_ambience_player.bus = "Ambience"
		add_child(_ambience_player)
	_ambience_player.stream = stream
	_ambience_player.play()

func set_music_state(state: String) -> void:
	# Delegate to existing MusicDirector; do not add a second playlist owner.
	var music := get_node_or_null("/root/Music")
	if music == null:
		return
	music.set("enabled", state.to_lower() not in ["off", "stopped", "disabled", "mute"])

func set_bus_volume(bus_name: String, linear_volume: float) -> void:
	if not BUS_NAMES.has(bus_name):
		return
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var value := clampf(linear_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(value) if value > 0.0 else -80.0)

func _on_speech_changed(active: bool) -> void:
	var targets: Array[Dictionary] = []
	for bus_name in ["Music", "Ambience"]:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			continue
		if active:
			if not _ducked_buses.has(bus_name):
				_ducked_buses[bus_name] = AudioServer.get_bus_volume_db(index)
			targets.append({"index": index, "volume_db": float(_ducked_buses[bus_name]) - 5.0})
		elif _ducked_buses.has(bus_name):
			targets.append({"index": index, "volume_db": float(_ducked_buses[bus_name])})
			_ducked_buses.erase(bus_name)
	if targets.is_empty():
		return
	if _speech_tween != null and _speech_tween.is_running():
		_speech_tween.kill()
	_speech_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for target in targets:
		var index := int(target["index"])
		_speech_tween.tween_method(_set_bus_db.bind(index),
			AudioServer.get_bus_volume_db(index), float(target["volume_db"]),
			0.22 if active else 0.3)

func _set_bus_db(value: float, index: int) -> void:
	if index >= 0:
		AudioServer.set_bus_volume_db(index, value)

func _stream(event_id: String) -> AudioStream:
	if _streams.has(event_id):
		return _streams[event_id] as AudioStream
	var path := str(EVENTS[event_id][0])
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if event_id == "ambience_hvac" and stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	if stream != null:
		_streams[event_id] = stream
	return stream
