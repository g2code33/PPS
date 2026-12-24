extends Node
## Global UI and spatial SFX manager. Existing project WAVs and optional user-added
## audio files take priority; every cue also has a cached procedural PCM fallback.

const SAMPLE_RATE := 22050
const BUS_MASTER := "Master"
const BUS_UI := "UI"
const BUS_SFX_3D := "SFX3D"
const BUS_AMBIENCE := "Ambience"
const UI_PLAYER_COUNT := 6
const SPATIAL_PLAYER_COUNT := 8
const AMBIENCE_TARGET_DB := -18.0
const AMBIENCE_SILENCE_DB := -60.0
const AMBIENCE_FADE_IN_SECONDS := 1.4
const AMBIENCE_FADE_OUT_SECONDS := 0.65
const DIALOGUE_BLIP_PITCH_MIN := 0.94
const DIALOGUE_BLIP_PITCH_MAX := 1.08

## `folder` and `stem` resolve to optional .ogg/.wav overrides. Legacy paths let
## this manager reuse the project's existing recorded audio without moving it.
const SFX_CATALOG := {
	"ui_hover": {
		"folder": "ui", "stem": "ui_hover", "volume_db": -20.0,
		"legacy_paths": ["res://assets/audio/original/ui_hover.wav"],
		"recipe": {"duration": 0.032, "tones": [
			{"start": 0.0, "duration": 0.028, "from_hz": 520.0, "to_hz": 520.0,
				"gain": 0.28, "envelope": "soft"},
		]},
	},
	"ui_click": {
		"folder": "ui", "stem": "ui_click", "volume_db": -8.0,
		"legacy_paths": ["res://assets/audio/original/ui_click.wav"],
		"recipe": {"duration": 0.055, "tones": [
			{"start": 0.0, "duration": 0.045, "from_hz": 780.0, "to_hz": 1120.0,
				"gain": 0.42, "harmonic_ratio": 2.0, "harmonic_gain": 0.10,
				"envelope": "pluck"},
		]},
	},
	"ui_confirm": {
		"folder": "ui", "stem": "ui_confirm", "volume_db": -7.0,
		"legacy_paths": ["res://assets/audio/original/ui_confirm.wav"],
		"recipe": {"duration": 0.095, "tones": [
			{"start": 0.0, "duration": 0.082, "from_hz": 690.0, "to_hz": 980.0,
				"gain": 0.40, "harmonic_ratio": 2.0, "harmonic_gain": 0.09,
				"envelope": "soft"},
		]},
	},
	"ui_tab": {
		"folder": "ui", "stem": "ui_tab", "volume_db": -10.0,
		"recipe": {"duration": 0.085, "tones": [
			{"start": 0.0, "duration": 0.070, "from_hz": 440.0, "to_hz": 660.0,
				"gain": 0.32, "harmonic_ratio": 2.0, "harmonic_gain": 0.08,
				"envelope": "soft"},
		]},
	},
	"ui_open": {
		"folder": "ui", "stem": "ui_open", "volume_db": -10.0,
		"legacy_paths": ["res://assets/audio/original/ui_panel_open.wav"],
		"recipe": {"duration": 0.105, "tones": [
			{"start": 0.0, "duration": 0.090, "from_hz": 380.0, "to_hz": 620.0,
				"gain": 0.34, "harmonic_ratio": 2.0, "harmonic_gain": 0.07,
				"envelope": "soft"},
		]},
	},
	"ui_close": {
		"folder": "ui", "stem": "ui_close", "volume_db": -10.0,
		"legacy_paths": ["res://assets/audio/original/ui_panel_close.wav"],
		"recipe": {"duration": 0.105, "tones": [
			{"start": 0.0, "duration": 0.090, "from_hz": 620.0, "to_hz": 360.0,
				"gain": 0.32, "harmonic_ratio": 2.0, "harmonic_gain": 0.07,
				"envelope": "soft"},
		]},
	},
	"ui_back": {
		"folder": "ui", "stem": "ui_back", "volume_db": -10.0,
		"legacy_paths": ["res://assets/audio/original/ui_back.wav"],
		"recipe": {"duration": 0.105, "tones": [
			{"start": 0.0, "duration": 0.090, "from_hz": 620.0, "to_hz": 360.0,
				"gain": 0.32, "harmonic_ratio": 2.0, "harmonic_gain": 0.07,
				"envelope": "soft"},
		]},
	},
	"rx_stamp": {
		"folder": "ui", "stem": "rx_stamp", "volume_db": -5.0,
		"recipe": {"duration": 0.230, "tones": [
			{"start": 0.0, "duration": 0.135, "from_hz": 180.0, "to_hz": 145.0,
				"gain": 0.62, "envelope": "thud"},
			{"start": 0.028, "duration": 0.170, "from_hz": 880.0, "to_hz": 880.0,
				"gain": 0.30, "harmonic_ratio": 2.0, "harmonic_gain": 0.06,
				"envelope": "bell"},
		], "noise": {"start": 0.0, "duration": 0.035, "gain": 0.10,
			"lowpass": 0.38, "envelope": "thud"}},
	},
	"clinical_success": {
		"folder": "ui", "stem": "clinical_success", "volume_db": -7.0,
		"legacy_paths": ["res://assets/audio/original/ui_safety.wav"],
		"recipe": {"duration": 0.445, "tones": [
			{"start": 0.000, "duration": 0.205, "from_hz": 523.25, "to_hz": 523.25,
				"gain": 0.25, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
			{"start": 0.095, "duration": 0.220, "from_hz": 659.25, "to_hz": 659.25,
				"gain": 0.27, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
			{"start": 0.195, "duration": 0.240, "from_hz": 783.99, "to_hz": 783.99,
				"gain": 0.29, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
		]},
	},
	"clinical_error": {
		"folder": "ui", "stem": "clinical_error", "volume_db": -9.0,
		"legacy_paths": ["res://assets/audio/original/ui_error.wav"],
		"recipe": {"duration": 0.315, "tones": [
			{"start": 0.000, "duration": 0.125, "from_hz": 220.0, "to_hz": 210.0,
				"gain": 0.34, "envelope": "thud"},
			{"start": 0.160, "duration": 0.135, "from_hz": 185.0, "to_hz": 172.0,
				"gain": 0.32, "envelope": "thud"},
		]},
	},
	"level_up": {
		"folder": "ui", "stem": "level_up", "volume_db": -6.0,
		"recipe": {"duration": 0.570, "tones": [
			{"start": 0.000, "duration": 0.235, "from_hz": 523.25, "to_hz": 523.25,
				"gain": 0.27, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
			{"start": 0.105, "duration": 0.235, "from_hz": 659.25, "to_hz": 659.25,
				"gain": 0.29, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
			{"start": 0.210, "duration": 0.250, "from_hz": 783.99, "to_hz": 783.99,
				"gain": 0.31, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
			{"start": 0.315, "duration": 0.255, "from_hz": 1046.50, "to_hz": 1046.50,
				"gain": 0.34, "harmonic_ratio": 2.0, "harmonic_gain": 0.05,
				"envelope": "bell"},
		]},
	},
	"dialogue_blip": {
		"folder": "ui", "stem": "dialogue_blip", "volume_db": -24.0,
		"recipe": {"duration": 0.022, "tones": [
			{"start": 0.0, "duration": 0.018, "from_hz": 640.0, "to_hz": 640.0,
				"gain": 0.20, "envelope": "soft"},
		]},
	},
	"bottle_pickup": {
		"folder": "sfx", "stem": "bottle_pickup", "volume_db": -8.0,
		"recipe": {"duration": 0.170, "tones": [
			{"start": 0.0, "duration": 0.040, "from_hz": 950.0, "to_hz": 760.0,
				"gain": 0.38, "envelope": "pluck"},
		], "noise": {"start": 0.010, "duration": 0.145, "gain": 0.20,
			"lowpass": 0.24, "envelope": "pluck"}},
	},
	"bottle_place": {
		"folder": "sfx", "stem": "bottle_place", "volume_db": -7.0,
		"recipe": {"duration": 0.220, "tones": [
			{"start": 0.0, "duration": 0.180, "from_hz": 240.0, "to_hz": 175.0,
				"gain": 0.50, "envelope": "thud"},
		], "noise": {"start": 0.0, "duration": 0.045, "gain": 0.09,
			"lowpass": 0.30, "envelope": "thud"}},
	},
	"footstep": {
		"folder": "sfx", "stem": "footstep", "volume_db": -10.0,
		"legacy_paths": ["res://assets/audio/original/footstep_hard_01.wav"],
		"recipe": {"duration": 0.190, "tones": [
			{"start": 0.0, "duration": 0.160, "from_hz": 140.0, "to_hz": 105.0,
				"gain": 0.40, "envelope": "thud"},
			{"start": 0.0, "duration": 0.090, "from_hz": 280.0, "to_hz": 190.0,
				"gain": 0.10, "envelope": "thud"},
		], "noise": {"start": 0.0, "duration": 0.030, "gain": 0.055,
			"lowpass": 0.35, "envelope": "thud"}},
	},
	"counter_bell": {
		"folder": "sfx", "stem": "counter_bell", "volume_db": -7.0,
		"legacy_paths": ["res://assets/audio/original/counter_bell.wav"],
		"recipe": {"duration": 0.680, "tones": [
			{"start": 0.0, "duration": 0.610, "from_hz": 1320.0, "to_hz": 1320.0,
				"gain": 0.28, "harmonic_ratio": 2.0, "harmonic_gain": 0.12,
				"envelope": "bell"},
			{"start": 0.0, "duration": 0.520, "from_hz": 1987.0, "to_hz": 1987.0,
				"gain": 0.10, "envelope": "bell"},
		]},
	},
}

const AMBIENCE_DEFINITION := {
	"folder": "ambience",
	"stem": "pharmacy_room",
	"legacy_paths": ["res://assets/audio/original/ambience_pharmacy_room.wav"],
}

var _ui_players: Array[AudioStreamPlayer] = []
var _spatial_players: Array[AudioStreamPlayer3D] = []
var _ui_cursor := 0
var _spatial_cursor := 0
var _stream_cache: Dictionary = {}
var _fallback_cache: Dictionary = {}
var _warned_cues: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _ambience_player: AudioStreamPlayer
var _ambience_stream: AudioStream
var _ambience_tween: Tween
var _ambience_requested := false
var spatial_audio_enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	_cache_all_streams()
	_create_player_pools()
	_create_ambience_player()
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_signal("settings_updated"):
		var callback := Callable(self, "_on_settings_updated")
		if not save_manager.is_connected("settings_updated", callback):
			save_manager.connect("settings_updated", callback)
		_apply_saved_settings()


func _setup_buses() -> void:
	for bus_name in [BUS_UI, BUS_SFX_3D, BUS_AMBIENCE]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			AudioServer.add_bus(AudioServer.bus_count)
			bus_index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus_index, bus_name)
		AudioServer.set_bus_send(bus_index, BUS_MASTER)


func _cache_all_streams() -> void:
	for cue_value in SFX_CATALOG.keys():
		var cue_id := str(cue_value)
		var definition: Dictionary = SFX_CATALOG[cue_value] as Dictionary
		var fallback := _synthesize_recipe(definition.get("recipe", {}) as Dictionary, cue_id)
		_fallback_cache[cue_id] = fallback
		var custom_stream := _load_optional_stream(cue_id, definition)
		_stream_cache[cue_id] = custom_stream if custom_stream != null else fallback

	var ambience_fallback := _synthesize_ambience()
	_fallback_cache["pharmacy_ambience"] = ambience_fallback
	var custom_ambience := _load_optional_stream("pharmacy_ambience", AMBIENCE_DEFINITION)
	_ambience_stream = custom_ambience if custom_ambience != null else ambience_fallback
	_prepare_ambience_loop(_ambience_stream)


func _load_optional_stream(cue_id: String, definition: Dictionary) -> AudioStream:
	var folder := str(definition.get("folder", "sfx"))
	var stem := str(definition.get("stem", cue_id))
	var base_path := "res://assets/audio/%s/%s" % [folder, stem]
	var candidate_paths: Array[String] = [base_path + ".ogg", base_path + ".wav"]
	for legacy_value in definition.get("legacy_paths", []) as Array:
		var legacy_path := str(legacy_value)
		if not legacy_path.is_empty() and legacy_path not in candidate_paths:
			candidate_paths.append(legacy_path)

	for custom_path in candidate_paths:
		# Never ask the loader to open a missing optional asset: the procedural
		# stream below is the intended fallback, not an error condition.
		if not ResourceLoader.exists(custom_path):
			continue
		var resource := ResourceLoader.load(custom_path)
		if resource is AudioStream:
			return resource as AudioStream
		push_warning("AudioManager: found but could not load %s; using its synthesized fallback."
			% custom_path)
	return null


func _create_player_pools() -> void:
	for index in UI_PLAYER_COUNT:
		var player := AudioStreamPlayer.new()
		player.name = "UIPlayer%02d" % (index + 1)
		player.bus = BUS_UI
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_ui_players.append(player)

	for index in SPATIAL_PLAYER_COUNT:
		var player := AudioStreamPlayer3D.new()
		player.name = "SpatialSFXPlayer%02d" % (index + 1)
		player.bus = BUS_SFX_3D
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size = 2.0
		player.max_distance = 14.0
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_spatial_players.append(player)


func _create_ambience_player() -> void:
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "PharmacyAmbiencePlayer"
	_ambience_player.bus = BUS_AMBIENCE
	_ambience_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambience_player.volume_db = AMBIENCE_SILENCE_DB
	_ambience_player.stream = _ambience_stream
	add_child(_ambience_player)


func _apply_saved_settings() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not save_manager.has_method("get_settings"):
		return
	var settings: Dictionary = save_manager.call("get_settings")
	_apply_settings(settings)


func _on_settings_updated(settings: Dictionary) -> void:
	_apply_settings(settings)


func _apply_settings(settings: Dictionary) -> void:
	var master_volume := clampf(float(settings.get("master_volume", 1.0)), 0.0, 1.0)
	var sfx_volume := clampf(float(settings.get("sfx_volume", 0.80)), 0.0, 1.0)
	var ambience_volume := clampf(float(settings.get("ambience_volume", 0.45)), 0.0, 1.0)
	_set_bus_linear(BUS_MASTER, master_volume)
	_set_bus_linear(BUS_UI, sfx_volume)
	_set_bus_linear(BUS_SFX_3D, sfx_volume)
	_set_bus_linear(BUS_AMBIENCE, ambience_volume)
	set_spatial_audio_enabled(bool(settings.get("spatial_audio", true)))


func set_spatial_audio_enabled(enabled: bool) -> void:
	spatial_audio_enabled = enabled
	if not enabled:
		for player in _spatial_players:
			if is_instance_valid(player):
				player.stop()


func _set_bus_linear(bus_name: String, linear_volume: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var bus_db := -80.0 if linear_volume <= 0.0 else linear_to_db(linear_volume)
	AudioServer.set_bus_volume_db(bus_index, bus_db)


func play_ui(cue_id: String, pitch_variance: float = 0.0) -> void:
	var stream := _stream_cache.get(cue_id) as AudioStream
	if stream == null:
		_warn_unknown_cue(cue_id)
		return
	var player := _next_ui_player()
	if player == null:
		return
	player.stop()
	player.stream = stream
	player.bus = BUS_UI
	player.volume_db = float((SFX_CATALOG[cue_id] as Dictionary).get("volume_db", 0.0))
	var pitch := _pitch_scale(pitch_variance)
	if cue_id == "dialogue_blip" and pitch_variance > 0.0:
		pitch = _rng.randf_range(DIALOGUE_BLIP_PITCH_MIN, DIALOGUE_BLIP_PITCH_MAX)
	player.pitch_scale = pitch
	player.play()


func play_sfx_3d(cue_id: String, world_pos: Vector3, pitch_variance: float = 0.06,
		max_distance: float = 14.0) -> void:
	var stream := _stream_cache.get(cue_id) as AudioStream
	if stream == null:
		_warn_unknown_cue(cue_id)
		return
	var player := _next_spatial_player()
	if player == null:
		return
	player.stop()
	player.stream = stream
	player.bus = BUS_SFX_3D
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.unit_size = 2.0
	player.max_distance = maxf(1.0, max_distance)
	player.global_position = world_pos
	player.volume_db = float((SFX_CATALOG[cue_id] as Dictionary).get("volume_db", 0.0))
	player.pitch_scale = _pitch_scale(pitch_variance)
	player.play()


func _pitch_scale(pitch_variance: float) -> float:
	var variance := clampf(absf(pitch_variance), 0.0, 0.5)
	return _rng.randf_range(1.0 - variance, 1.0 + variance) if variance > 0.0 else 1.0


func _next_ui_player() -> AudioStreamPlayer:
	if _ui_players.is_empty():
		return null
	for offset in _ui_players.size():
		var index := (_ui_cursor + offset) % _ui_players.size()
		if not _ui_players[index].is_playing():
			_ui_cursor = (index + 1) % _ui_players.size()
			return _ui_players[index]
	var fallback_index := _ui_cursor
	_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
	return _ui_players[fallback_index]


func _next_spatial_player() -> AudioStreamPlayer3D:
	if _spatial_players.is_empty():
		return null
	for offset in _spatial_players.size():
		var index := (_spatial_cursor + offset) % _spatial_players.size()
		if not _spatial_players[index].is_playing():
			_spatial_cursor = (index + 1) % _spatial_players.size()
			return _spatial_players[index]
	var fallback_index := _spatial_cursor
	_spatial_cursor = (_spatial_cursor + 1) % _spatial_players.size()
	return _spatial_players[fallback_index]


func _warn_unknown_cue(cue_id: String) -> void:
	if _warned_cues.has(cue_id):
		return
	_warned_cues[cue_id] = true
	push_warning("AudioManager: unknown or unavailable sound cue '%s'." % cue_id)


func start_pharmacy_ambience() -> void:
	_ambience_requested = true
	if _ambience_tween != null and _ambience_tween.is_running():
		_ambience_tween.kill()
	if not is_instance_valid(_ambience_player):
		_create_ambience_player()
	if not _ambience_player.is_playing():
		_ambience_player.stream = _ambience_stream
		_ambience_player.volume_db = AMBIENCE_SILENCE_DB
		_ambience_player.play()
	_ambience_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_ambience_tween.tween_property(_ambience_player, "volume_db",
		AMBIENCE_TARGET_DB, AMBIENCE_FADE_IN_SECONDS)


func stop_pharmacy_ambience() -> void:
	_ambience_requested = false
	if not is_instance_valid(_ambience_player) or not _ambience_player.is_playing():
		return
	if _ambience_tween != null and _ambience_tween.is_running():
		_ambience_tween.kill()
	var player := _ambience_player
	_ambience_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_ambience_tween.tween_property(player, "volume_db",
		AMBIENCE_SILENCE_DB, AMBIENCE_FADE_OUT_SECONDS)
	_ambience_tween.tween_callback(func() -> void:
		if not _ambience_requested and is_instance_valid(player):
			player.stop()
	)


func _synthesize_recipe(recipe: Dictionary, cue_id: String) -> AudioStreamWAV:
	var duration := clampf(float(recipe.get("duration", 0.10)), 0.01, 3.0)
	var frame_count := maxi(1, ceili(duration * SAMPLE_RATE))
	var pcm := PackedByteArray()
	pcm.resize(frame_count * 2)
	var tone_events: Array = recipe.get("tones", []) as Array
	var noise_value: Variant = recipe.get("noise", {})
	var noise_recipe: Dictionary = noise_value as Dictionary if noise_value is Dictionary else {}
	var rng := RandomNumberGenerator.new()
	var seed_value := hash(cue_id)
	rng.seed = seed_value if seed_value > 0 else -seed_value + 1
	var noise_state := 0.0

	for frame_index in frame_count:
		var time := float(frame_index) / SAMPLE_RATE
		var sample := 0.0
		for event_value in tone_events:
			if not event_value is Dictionary:
				continue
			var event: Dictionary = event_value as Dictionary
			var event_start := float(event.get("start", 0.0))
			var event_duration := maxf(0.001, float(event.get("duration", duration)))
			var local_time := time - event_start
			if local_time < 0.0 or local_time >= event_duration:
				continue
			var start_hz := maxf(1.0, float(event.get("from_hz", 440.0)))
			var end_hz := maxf(1.0, float(event.get("to_hz", start_hz)))
			var phase := TAU * (start_hz * local_time
				+ (end_hz - start_hz) * local_time * local_time / (2.0 * event_duration))
			var tone := sin(phase)
			var harmonic_ratio := float(event.get("harmonic_ratio", 0.0))
			if harmonic_ratio > 0.0:
				tone += sin(phase * harmonic_ratio) * float(event.get("harmonic_gain", 0.0))
			var envelope := _tone_envelope(event, local_time, event_duration)
			sample += tone * float(event.get("gain", 0.25)) * envelope

		if not noise_recipe.is_empty():
			var noise_start := float(noise_recipe.get("start", 0.0))
			var noise_duration := maxf(0.001, float(noise_recipe.get("duration", duration)))
			var noise_local_time := time - noise_start
			if noise_local_time >= 0.0 and noise_local_time < noise_duration:
				var white_noise := rng.randf_range(-1.0, 1.0)
				noise_state = lerpf(noise_state, white_noise,
					clampf(float(noise_recipe.get("lowpass", 0.25)), 0.01, 1.0))
				sample += noise_state * float(noise_recipe.get("gain", 0.08)) \
					* _tone_envelope(noise_recipe, noise_local_time, noise_duration)

		pcm.encode_s16(frame_index * 2, roundi(clampf(sample, -0.98, 0.98) * 32767.0))

	return _make_wav_stream(pcm)


func _synthesize_ambience() -> AudioStreamWAV:
	# A deterministic, periodic low-frequency mix keeps both ends of the loop
	# continuous without allocating or drawing random values during playback.
	const LOOP_SECONDS := 4.0
	const MODES := [37.5, 53.75, 61.25, 79.0, 93.5, 106.25, 121.75,
		149.5, 177.25, 221.5, 249.75, 281.25, 319.5, 357.75]
	var frame_count := int(LOOP_SECONDS * SAMPLE_RATE)
	var pcm := PackedByteArray()
	pcm.resize(frame_count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var phases: Array[float] = []
	var gains: Array[float] = []
	for _mode in MODES:
		phases.append(rng.randf_range(0.0, TAU))
		gains.append(rng.randf_range(0.0015, 0.0050))
	for frame_index in frame_count:
		var time := float(frame_index) / SAMPLE_RATE
		var sample := 0.035 * sin(TAU * 60.0 * time) + 0.018 * sin(TAU * 120.0 * time)
		for mode_index in MODES.size():
			sample += sin(TAU * float(MODES[mode_index]) * time + phases[mode_index]) \
				* gains[mode_index]
		var slow_modulation := 0.94 + 0.06 * sin(TAU * 0.5 * time)
		pcm.encode_s16(frame_index * 2,
			roundi(clampf(sample * slow_modulation, -0.98, 0.98) * 32767.0))
	var stream := _make_wav_stream(pcm)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frame_count
	return stream


func _make_wav_stream(pcm: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func _prepare_ambience_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var channels := 2 if wav.stereo else 1
			wav.loop_end = int(wav.data.size() / 2 / channels)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


func _tone_envelope(event: Dictionary, local_time: float, duration: float) -> float:
	var attack_seconds := clampf(float(event.get("attack", 0.002)), 0.0, duration)
	var attack := 1.0 if attack_seconds <= 0.0 else clampf(local_time / attack_seconds, 0.0, 1.0)
	var progress := clampf(local_time / duration, 0.0, 1.0)
	match str(event.get("envelope", "fade")):
		"soft":
			return attack * pow(maxf(0.0, sin(PI * progress)), 0.8)
		"bell":
			return attack * exp(-float(event.get("decay", 4.2)) * progress)
		"thud":
			return attack * exp(-float(event.get("decay", 6.5)) * progress)
		"pluck":
			return attack * exp(-float(event.get("decay", 4.0)) * progress)
		_:
			return attack * clampf((1.0 - progress) / 0.22, 0.0, 1.0)
