extends Node
## Offline-first dialogue voice service. Supports warm cadence, optional system TTS,
## and text-only modes. Clinical words remain sourced from approved scenario data.

signal speaking_changed(active: bool)
signal speech_started(speaker: String, identity: String)
signal speech_finished(speaker: String, identity: String)

const CONFIG_PATH := "user://pps_ui_settings.cfg"
const VOICE_KEYS := [
	"voice_cadence_01", "voice_cadence_02", "voice_cadence_03",
	"voice_cadence_04", "voice_cadence_05", "voice_cadence_06",
]
const VOICE_PATHS := [
	"res://assets/audio/original/voice_cadence_01.wav",
	"res://assets/audio/original/voice_cadence_02.wav",
	"res://assets/audio/original/voice_cadence_03.wav",
	"res://assets/audio/original/voice_cadence_04.wav",
	"res://assets/audio/original/voice_cadence_05.wav",
	"res://assets/audio/original/voice_cadence_06.wav",
]
const SPEAKER_PHARMACIST := "pharmacist"
const SPEAKER_PATIENT := "patient"
# Stable baseline values also make the speaker contract auditable in tests.
const PITCH := {SPEAKER_PHARMACIST: 0.94, SPEAKER_PATIENT: 1.04}
const VOICE_LANGUAGE := "en"
const TTS_VOLUME := 80
const TTS_RATE := 0.95
const CADENCE_BUS := "Voice"
const CADENCE_BASE_INTERVAL := 0.105
const PUNCTUATION_PAUSE := 0.20
const SENTENCE_PAUSE := 0.34
const WATCHDOG_FLOOR_SECONDS := 3.0
const WATCHDOG_MAX_REARMS := 3

var _voice_mode := "cadence"
var _checked := false
var _voices: Array = []
var _queue: Array[Dictionary] = []
var _busy := false
var _current_id := 0
var _next_id := 1
var _warned := false
var _watchdog_rearms := 0
var _cadence_player: AudioStreamPlayer
var _cadence_streams: Array[AudioStream] = []
var _last_speaker := ""
var _last_identity := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_voice_mode = _load_voice_mode()
	_cadence_player = AudioStreamPlayer.new()
	_cadence_player.bus = CADENCE_BUS if AudioServer.get_bus_index(CADENCE_BUS) >= 0 else "SFX_UI"
	add_child(_cadence_player)
	for path in VOICE_PATHS:
		var stream := load(path) as AudioStream if ResourceLoader.exists(path) else null
		_cadence_streams.append(stream)
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.has_method("tts_set_utterance_callback"):
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_ended)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_ended)

func voice_mode() -> String:
	return _voice_mode

func set_voice_mode(mode: String) -> bool:
	var normalized := mode.to_lower()
	if normalized not in ["cadence", "tts", "off"]:
		return false
	if normalized != _voice_mode and _busy:
		stop()
	_voice_mode = normalized
	_save_voice_mode(normalized)
	return true

func _load_voice_mode() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var value := str(cfg.get_value("audio", "voice_mode", "cadence"))
		if value in ["cadence", "tts", "off"]:
			return value
	return "cadence"

func _save_voice_mode(mode: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("meta", "schema_version", 1)
	cfg.set_value("audio", "voice_mode", mode)
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("Speech: could not persist voice mode (err %d)" % err)

func speak(speaker: String, text: String, interrupt: bool = false, identity: String = "", gender: String = "") -> void:
	var line := _clean(text)
	if line.is_empty() or _voice_mode == "off":
		return
	if _voice_mode == "tts" and not _available() and DisplayServer.get_name() != "headless":
		return
	if _volume() <= 0:
		stop()
		return
	if interrupt:
		if _busy:
			_finish_signals()
		_queue.clear()
		_busy = false
		_current_id = 0
		if _cadence_player != null:
			_cadence_player.stop()
			if _voice_mode == "tts" and DisplayServer.get_name() != "headless":
			DisplayServer.tts_stop()
	_queue.append({"speaker": speaker, "text": line,
		"identity": identity if identity != "" else speaker, "gender": gender})
	_pump()

func pharmacist_says(text: String, interrupt: bool = true) -> void:
	speak(SPEAKER_PHARMACIST, text, interrupt, "pharmacist")

func patient_says(text: String, interrupt: bool = false, identity: String = "patient", gender: String = "") -> void:
	speak(SPEAKER_PATIENT, text, interrupt, identity, gender)

func stop() -> void:
	_queue.clear()
	if _busy:
		_finish_signals()
	_busy = false
	_watchdog_rearms = 0
	_current_id = 0
	if _cadence_player != null:
		_cadence_player.stop()
	if DisplayServer.get_name() != "headless" and DisplayServer.has_method("tts_stop"):
		DisplayServer.tts_stop()

func is_speaking() -> bool:
	return _busy or not _queue.is_empty()

func queued_lines() -> int:
	return _queue.size()

func has_voices() -> bool:
	return _voice_mode == "cadence" or (_voice_mode == "tts" and _available())

func voice_for(speaker: String) -> String:
	if not _available():
		return ""
	var index := 0 if speaker == SPEAKER_PHARMACIST else 1
	return str(_voices[clampi(index, 0, _voices.size() - 1)].get("id", ""))

func sanitize_tts_text(text: String) -> String:
	var line := text
	for pattern in ["\\[[^\\]]*\\]", "\\([^\\)]*\\)"]:
		var regex := RegEx.new()
		if regex.compile(pattern) == OK:
			line = regex.sub(line, " ", true)
	line = line.replace("*", " ").replace("#", " ").replace("_", " ")
	return _clean(line)

func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	if _volume() <= 0:
		_queue.clear()
		return
	var item: Dictionary = _queue.pop_front()
	var speaker := str(item.get("speaker", SPEAKER_PATIENT))
	var identity := str(item.get("identity", speaker))
	var gender := str(item.get("gender", ""))
	var line := str(item.get("text", ""))
	_busy = true
	_last_speaker = speaker
	_last_identity = identity
	_current_id = _next_id
	_next_id += 1
	_watchdog_rearms = 0
	speaking_changed.emit(true)
	speech_started.emit(speaker, identity)
	if DisplayServer.get_name() == "headless":
		_finish_current(_current_id)
		return
	if _voice_mode == "cadence":
		_play_cadence(line, speaker, identity, gender, _current_id)
	else:
		# Explicitly stop first: some Linux TTS backends retain prior utterances.
		DisplayServer.tts_stop()
		var clean_line := sanitize_tts_text(line)
		DisplayServer.tts_speak(clean_line, voice_for(speaker), mini(TTS_VOLUME, _volume()),
			_tts_pitch(speaker, identity, gender), TTS_RATE, _current_id, true)
		_arm_watchdog(clean_line)

func _play_cadence(line: String, speaker: String, identity: String, gender: String, token: int) -> void:
	_run_cadence(line, speaker, identity, gender, token)

func _run_cadence(line: String, speaker: String, identity: String, gender: String, token: int) -> void:
	var words := line.split(" ", false)
	var syllable_index := 0
	for word in words:
		if token != _current_id or not _busy:
			return
		var stream_index := posmod(_stable_hash(identity) + syllable_index, maxi(1, _cadence_streams.size()))
		if not _cadence_streams.is_empty() and _cadence_streams[stream_index] != null:
			_cadence_player.stream = _cadence_streams[stream_index]
			_cadence_player.pitch_scale = _cadence_pitch(speaker, identity, gender)
			_cadence_player.volume_db = -13.0
			_cadence_player.play()
		syllable_index += 1
		var pause := CADENCE_BASE_INTERVAL
		if word.ends_with(",") or word.ends_with(";") or word.ends_with(":"):
			pause += PUNCTUATION_PAUSE
		elif word.ends_with(".") or word.ends_with("?") or word.ends_with("!"):
			pause += SENTENCE_PAUSE
		await get_tree().create_timer(pause, true).timeout
	_finish_current(token)

func _finish_current(token: int) -> void:
	if token != _current_id or not _busy:
		return
	_busy = false
	_finish_signals()
	_pump()

func _finish_signals() -> void:
	speaking_changed.emit(false)
	speech_finished.emit(_last_speaker, _last_identity)

func _arm_watchdog(line: String) -> void:
	var token := _current_id
	var seconds := maxf(WATCHDOG_FLOOR_SECONDS,
		WATCHDOG_FLOOR_SECONDS + float(line.length()) * 0.11)
	var timer := get_tree().create_timer(seconds, true)
	timer.timeout.connect(func() -> void:
		if token != _current_id or not _busy:
			return
		if DisplayServer.tts_is_speaking() and _watchdog_rearms < WATCHDOG_MAX_REARMS:
			_watchdog_rearms += 1
			_arm_watchdog(line)
			return
		_finish_current(token))

func _on_utterance_ended(utterance_id: int) -> void:
	_finish_current(utterance_id)

func _available() -> bool:
	if _checked:
		return not _voices.is_empty()
	_checked = true
	_voices = _collect_voices()
	if _voices.is_empty() and not _warned and DisplayServer.get_name() != "headless":
		_warned = true
		push_warning("Speech: no speech synthesiser available; choose cadence or off in Settings.")
	return not _voices.is_empty()

func _collect_voices() -> Array:
	if DisplayServer.get_name() == "headless" or not DisplayServer.has_method("tts_get_voices"):
		return []
	var all_voices: Array = DisplayServer.tts_get_voices()
	var english: Array = []
	for entry in all_voices:
		var voice: Dictionary = entry
		if str(voice.get("language", "")).begins_with(VOICE_LANGUAGE):
			english.append(voice)
	return english if not english.is_empty() else all_voices

func _volume() -> int:
	var master := AudioServer.get_bus_index("Master")
	if master < 0 or AudioServer.is_bus_mute(master):
		return 0 if master >= 0 else 100
	return clampi(int(round(db_to_linear(AudioServer.get_bus_volume_db(master)) * 100.0)), 0, 100)

func _tts_pitch(speaker: String, identity: String, gender: String) -> float:
	if speaker == SPEAKER_PHARMACIST:
		return 0.94
	var gender_offset := 0.025 if gender.to_lower() in ["female", "f", "woman"] else (-0.015 if gender.to_lower() in ["male", "m", "man"] else 0.0)
	return clampf(0.90 + float(_stable_hash(identity) % 2200) / 10000.0 + gender_offset, 0.90, 1.12)

func _cadence_pitch(speaker: String, identity: String, gender: String) -> float:
	if speaker == SPEAKER_PHARMACIST:
		return 0.92
	var gender_offset := 0.04 if gender.to_lower() in ["female", "f", "woman"] else (-0.025 if gender.to_lower() in ["male", "m", "man"] else 0.0)
	return clampf(0.88 + float(_stable_hash(identity) % 3000) / 10000.0 + gender_offset, 0.88, 1.18)

func _stable_hash(value: String) -> int:
	var result := 7
	for code in value.to_lower().to_utf32_buffer():
		result = int((result * 31 + code) % 2147483647)
	return result

func _clean(text: String) -> String:
	var line := text.strip_edges().replace("\r", " ").replace("\n", ". ")
	while line.contains("  "):
		line = line.replace("  ", " ")
	return line.strip_edges()
