extends Node
## Speech — the spoken half of a consultation.
##
## The pharmacist and the patient must be heard as two different people, in that
## order, and both stop when the card is closed. Reviewed scenario lines have
## deterministic local PCM clips so a browser without speechSynthesis voices (or
## a machine without an OS synthesiser) does not turn dialogue into silence.
## Free-text questions still use DisplayServer's platform synthesiser.
##
## The queue is deliberately shared by both backends. A question is finished
## before its answer begins; a new question interrupts the old exchange; the
## patient's answer never interrupts its own question. Playback tokens make a
## late `finished`/`canceled` callback from an interrupted line harmless.
##
## Speech follows the game's Master bus. Local AudioStreamPlayers use that bus
## directly, while OS speech bypasses Godot's buses and is therefore gated by the
## same bus reading. AudioManager listens for activity and ducks Music/Ambience.

signal speaking_changed(active: bool)
signal speech_started(speaker: String, identity: String)
signal speech_finished(speaker: String, identity: String)

const CONFIG_PATH := "user://pps_ui_settings.cfg"
const CADENCE_BUS := "Voice"
const CADENCE_BASE_INTERVAL := 0.105
const PUNCTUATION_PAUSE := 0.20
const SENTENCE_PAUSE := 0.34
const TTS_RATE := 0.95
const TTS_VOLUME := 80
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
const VOICE_LANGUAGE := "en"

const DialogueClipManifest := preload("res://scripts/audio/dialogue_clip_manifest.gd")

## The pharmacist is the calm one: lower and a touch slower. The patient is higher
## and marginally quicker. The generated clips already use distinct voices; these
## values remain for platform-synthesized free text and for one-voice systems.
const PITCH := {
	SPEAKER_PHARMACIST: 0.88,
	SPEAKER_PATIENT: 1.18,
}
const RATE := {
	SPEAKER_PHARMACIST: 0.98,
	SPEAKER_PATIENT: 1.04,
}

## Seconds of speech allowed per character when timing out a line, plus a floor.
const SECONDS_PER_CHARACTER := 0.11
const WATCHDOG_FLOOR_SECONDS := 3.0
const WATCHDOG_MAX_REARMS := 3

var _checked := false
var _voices: Array = []
var _queue: Array[Dictionary] = []
var _busy := false
var _current_id := 0
var _next_id := 1
var _warned := false
var _watchdog_rearms := 0
var _active_backend := ""
var _active_speaker := ""
var _active_text := ""
var _clip_player: AudioStreamPlayer = null
var _voice_mode := "cadence"
var _cadence_player: AudioStreamPlayer
var _cadence_streams: Array[AudioStream] = []
var _active_identity := ""
var _active_gender := ""


func _ready() -> void:
	# Speech must survive a pause: the consultation card is opened while the world
	# is paused, and a paused node would never pump its own queue.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_voice_mode = _load_voice_mode()
	_cadence_player = AudioStreamPlayer.new()
	_cadence_player.bus = CADENCE_BUS if AudioServer.get_bus_index(CADENCE_BUS) >= 0 else "SFX_UI"
	add_child(_cadence_player)
	for path in VOICE_PATHS:
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		_cadence_streams.append(stream)
	# Headless has no audio device and no synthesiser. Keeping it silent also
	# avoids engine errors in CI; native and Web builds use the paths below.
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.has_method("tts_set_utterance_callback"):
		DisplayServer.tts_set_utterance_callback(
			DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_ended)
		DisplayServer.tts_set_utterance_callback(
			DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_ended)


func voice_mode() -> String:
	return _voice_mode

func set_voice_mode(mode: String) -> bool:
	var normalized := mode.to_lower()
	if normalized not in ["cadence", "tts", "off"]:
		return false
	if normalized != _voice_mode and _busy:
		stop()
	_voice_mode = normalized
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("meta", "schema_version", 1)
	cfg.set_value("audio", "voice_mode", normalized)
	if cfg.save(CONFIG_PATH) != OK:
		push_warning("Speech: unable to save dialogue voice mode")
	return true

func _load_voice_mode() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var saved := str(cfg.get_value("audio", "voice_mode", "cadence"))
		if saved in ["cadence", "tts", "off"]:
			return saved
	return "cadence"

func _process(_delta: float) -> void:
	# A player on Master follows volume changes automatically. Stop the queue as
	# well when Master is muted/zero so unmuting cannot resume an old answer.
	if _busy and _volume() <= 0:
		stop()


# --- public API -------------------------------------------------------------

## Speak one line as one of the two speakers.
##
## `interrupt` starts a new exchange: whatever is in the queue and whatever is
## being said is dropped. The pharmacist's question passes `true` (a student who
## takes a different question is not still waiting for the old answer), the
## patient's reply passes `false` (it must follow the question it belongs to).
func speak(speaker: String, text: String, interrupt: bool = false,
		identity: String = "", gender: String = "") -> void:
	var line := _clean(text)
	if line == "" or _voice_mode == "off":
		return
	if _volume() <= 0:
		# Muted or Master at zero: speech is part of the game's sound.
		stop()
		return
	if interrupt:
		_queue.clear()
		_cancel_playback()
	if _voice_mode == "tts" and not _available() and DisplayServer.get_name() != "headless":
		_warn_unavailable()
		return
	_queue.append({"speaker": speaker, "text": line,
		"identity": identity if identity != "" else speaker, "gender": gender})
	_pump()


## The pharmacist asks. Starts a new exchange, so a queued old answer goes.
func pharmacist_says(text: String, interrupt: bool = true) -> void:
	speak(SPEAKER_PHARMACIST, text, interrupt, "pharmacist")


## The patient answers, after whatever the pharmacist just asked.
func patient_says(text: String, interrupt: bool = false, identity: String = "patient",
		gender: String = "") -> void:
	speak(SPEAKER_PATIENT, text, interrupt, identity, gender)


## Drop the queue and stop talking. Called when the card closes, when the scene
## changes, and when the student leaves the consultation.
func stop() -> void:
	_queue.clear()
	_watchdog_rearms = 0
	_cancel_playback()


## True while a line is being said or waiting to be said.
func is_speaking() -> bool:
	return _busy or not _queue.is_empty()


## How many lines are waiting. Exposed for the UI test, which needs to prove the
## question and the answer are queued in that order rather than together.
func queued_lines() -> int:
	return _queue.size()


## True when either local dialogue audio or the platform synthesiser is available.
func has_voices() -> bool:
	if _voice_mode == "off":
		return false
	if _voice_mode == "cadence":
		return not _cadence_streams.is_empty()
	return _available()


## Which installed voice id each speaker uses for synthesized text. Empty means
## the platform default, or a local clip (which has its own recorded voice).
func voice_for(speaker: String) -> String:
	if not _tts_available() or _voices.is_empty():
		return ""
	var index := 0 if speaker == SPEAKER_PHARMACIST else 1
	return str(_voices[clampi(index, 0, _voices.size() - 1)].get("id", ""))


## Remove stage directions and markdown before handing text to OS voices.
func sanitize_tts_text(text: String) -> String:
	var line := text
	for pattern in ["\\[[^\\]]*\\]", "\\([^\\)]*\\)"]:
		var regex := RegEx.new()
		if regex.compile(pattern) == OK:
			line = regex.sub(line, " ", true)
	line = line.replace("*", " ").replace("#", " ").replace("_", " ")
	return _clean(line)


## Diagnostics for the console and browser smoke tests. These describe the line
## currently being played, not a queued line that has not started yet.
func active_speaker() -> String:
	return _active_speaker if _busy else ""


func active_backend() -> String:
	return _active_backend if _busy else ""


func active_text() -> String:
	return _active_text if _busy else ""


# --- queue ------------------------------------------------------------------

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
	_watchdog_rearms = 0
	_current_id = _next_id
	_next_id += 1
	_active_speaker = speaker
	_active_identity = identity
	_active_gender = gender
	_active_text = line
	_active_backend = ""
	speaking_changed.emit(true)
	speech_started.emit(speaker, identity)
	if DisplayServer.get_name() == "headless":
		_complete_line(_current_id)
		return
	if _voice_mode == "cadence":
		_active_backend = "cadence"
		_run_cadence(line, speaker, identity, gender, _current_id)
		return
	# Prefer reviewed line-specific clips in TTS mode, then the optional OS voice.
	var clip_path := _clip_for(speaker, line)
	if clip_path != "" and _play_clip(clip_path):
		_arm_watchdog(line, true)
		return
	if _tts_available():
		_active_backend = "tts"
		DisplayServer.tts_stop()
		var clean_line := sanitize_tts_text(line)
		DisplayServer.tts_speak(clean_line, voice_for(speaker), mini(TTS_VOLUME, _volume()),
			_tts_pitch(speaker, identity, gender), TTS_RATE, _current_id, true)
		_arm_watchdog(clean_line, false)
		return
	_queue.clear()
	_complete_line(_current_id)
	_warn_unavailable()

func _run_cadence(line: String, speaker: String, identity: String, gender: String, token: int) -> void:
	var syllable := 0
	for word in line.split(" ", false):
		if token != _current_id or not _busy:
			return
		if not _cadence_streams.is_empty():
			var pick := posmod(_stable_hash(identity) + syllable, _cadence_streams.size())
			if _cadence_streams[pick] != null:
				_cadence_player.stream = _cadence_streams[pick]
				_cadence_player.pitch_scale = _speaker_pitch(speaker, identity, gender)
				_cadence_player.volume_db = -13.0
				_cadence_player.play()
		syllable += 1
		var pause := 0.105
		if word.ends_with(",") or word.ends_with(";") or word.ends_with(":"):
			pause += 0.20
		elif word.ends_with(".") or word.ends_with("?") or word.ends_with("!"):
			pause += 0.34
		await get_tree().create_timer(pause, true).timeout
	_complete_line(token)

func _complete_line(token: int) -> void:
	if token != _current_id or not _busy:
		return
	var speaker := _active_speaker
	var identity := _active_identity
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_identity = ""
	_active_gender = ""
	_active_text = ""
	speaking_changed.emit(false)
	speech_finished.emit(speaker, identity)
	_pump()

func _speaker_pitch(speaker: String, identity: String, gender: String) -> float:
	if speaker == SPEAKER_PHARMACIST:
		return 0.92
	var offset := 0.04 if gender.to_lower() in ["female", "f", "woman"] else (-0.025 if gender.to_lower() in ["male", "m", "man"] else 0.0)
	return clampf(0.88 + float(_stable_hash(identity) % 3000) / 10000.0 + offset, 0.88, 1.18)

func _tts_pitch(speaker: String, identity: String, gender: String) -> float:
	if speaker == SPEAKER_PHARMACIST:
		return 0.94
	var offset := 0.025 if gender.to_lower() in ["female", "f", "woman"] else (-0.015 if gender.to_lower() in ["male", "m", "man"] else 0.0)
	return clampf(0.90 + float(_stable_hash(identity) % 2200) / 10000.0 + offset, 0.90, 1.12)

func _stable_hash(value: String) -> int:
	var result := 7
	for code in value.to_lower().to_utf32_buffer():
		result = int((result * 31 + code) % 2147483647)
	return result


func _play_clip(path: String) -> bool:
	var stream := load(path) as AudioStream
	if stream == null:
		return false
	var player := AudioStreamPlayer.new()
	player.stream = stream
	# Local dialogue shares the dedicated Voice bus; TTS still reads Master because
	# the OS backend bypasses Godot's mixer.
	player.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
	player.volume_db = 0.0
	add_child(player)
	_clip_player = player
	_active_backend = "clip"
	var token := _current_id
	player.finished.connect(_on_clip_finished.bind(token))
	print("Speech: %s says \"%s\" (local clip, Master volume %d)" % [
		_active_speaker, _active_text, _volume()])
	player.play()
	return true


func _on_clip_finished(token: int) -> void:
	# A stopped player can emit after its replacement has started. The token, not
	# merely `_busy`, decides whether this callback belongs to the current line.
	if token != _current_id or not _busy or _active_backend != "clip":
		return
	if _clip_player != null and is_instance_valid(_clip_player):
		_clip_player.queue_free()
	_clip_player = null
	_complete_line(token)


## A backend that never reports completion must not wedge the queue: the queue is
## how the patient is heard at all. Local clips additionally use their stream
## length so a long sentence gets enough time to finish.
func _arm_watchdog(line: String, clip: bool) -> void:
	var token := _current_id
	var seconds := maxf(WATCHDOG_FLOOR_SECONDS,
		WATCHDOG_FLOOR_SECONDS + float(line.length()) * SECONDS_PER_CHARACTER)
	if clip and _clip_player != null and _clip_player.stream != null:
		seconds = maxf(seconds, _clip_player.stream.get_length() + 2.0)
	var timer := get_tree().create_timer(seconds, true)
	timer.timeout.connect(func() -> void:
		if token != _current_id or not _busy:
			return
		if _active_backend == "clip":
			if _clip_player != null and _clip_player.is_playing() \
					and _watchdog_rearms < WATCHDOG_MAX_REARMS:
				_watchdog_rearms += 1
				_arm_watchdog(line, true)
				return
		elif DisplayServer.tts_is_speaking() and _watchdog_rearms < WATCHDOG_MAX_REARMS:
			_watchdog_rearms += 1
			_arm_watchdog(line, false)
			return
		# The backend stalled or was cancelled without a useful callback. Stop it
		# before advancing so two speakers cannot overlap.
		_cancel_playback()
		_pump())


func _on_utterance_ended(utterance_id: int) -> void:
	# An id we no longer own is an utterance we stopped on purpose. A local clip
	# has its own finished callback and must not be advanced by a stale TTS event.
	if utterance_id != _current_id or not _busy or _active_backend != "tts":
		return
	_complete_line(utterance_id)


func _cancel_playback() -> void:
	var was_busy := _busy
	var speaker := _active_speaker
	var identity := _active_identity
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_identity = ""
	_active_gender = ""
	_active_text = ""
	if was_busy:
		speaking_changed.emit(false)
		speech_finished.emit(speaker, identity)
	var player := _clip_player
	_clip_player = null
	if player != null and is_instance_valid(player):
		player.stop()
		player.queue_free()
	if _cadence_player != null:
		_cadence_player.stop()
	if DisplayServer.get_name() != "headless" \
			and DisplayServer.has_method("tts_stop"):
		DisplayServer.tts_stop()


# --- backends and voices ----------------------------------------------------

func _available() -> bool:
	if _voice_mode == "off":
		return false
	if _voice_mode == "cadence":
		return not _cadence_streams.is_empty()
	if DisplayServer.get_name() == "headless":
		return false
	# The manifest is compiled into the script, so its presence does not depend on
	# a loose JSON file surviving an export. Clips are tried per exact line.
	if not DialogueClipManifest.CLIPS.is_empty():
		return true
	return _tts_available()


func _tts_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.has_method("tts_speak") \
			or not DisplayServer.has_method("tts_get_voices"):
		return false
	# A negative native result is stable. Web voices arrive asynchronously, so an
	# initially empty list is not a permanent negative result.
	if _checked and not _voices.is_empty():
		return true
	if _checked and not _web_tts_available():
		return false
	_checked = true
	var collected := _collect_voices()
	if not collected.is_empty():
		_voices = collected
	return not _voices.is_empty() or _web_tts_available()


func _web_tts_available() -> bool:
	return OS.has_feature("web") and DisplayServer.has_method("tts_speak")


## Installed voices, English first. `tts_get_voices` reports `id`, `name` and
## `language`; the id is what `tts_speak` takes.
func _collect_voices() -> Array:
	if DisplayServer.get_name() == "headless":
		return []
	if not DisplayServer.has_method("tts_get_voices"):
		return []
	var all_voices: Array = DisplayServer.tts_get_voices()
	var english: Array = []
	for entry in all_voices:
		var voice: Dictionary = entry
		if str(voice.get("language", "")).begins_with(VOICE_LANGUAGE):
			english.append(voice)
	return english if not english.is_empty() else all_voices


func _clip_for(speaker: String, line: String) -> String:
	return str(DialogueClipManifest.CLIPS.get(speaker + "\n" + line, ""))


func _warn_unavailable() -> void:
	if _warned:
		return
	_warned = true
	push_warning("Speech: no audio backend for this line; the transcript remains available. "
		+ "Install an OS speech synthesiser or use a reviewed local dialogue clip.")


## The Master bus is the one mixer the player actually controls. Reading it here
## means Mute and the Master slider reach speech with no extra wiring and no second
## copy of the settings file to drift out of step.
func _volume() -> int:
	var master := AudioServer.get_bus_index("Master")
	if master < 0:
		return 100
	if AudioServer.is_bus_mute(master):
		return 0
	return clampi(int(round(db_to_linear(AudioServer.get_bus_volume_db(master))
		* 100.0)), 0, 100)


## Synthesisers read punctuation, so a line break becomes a full stop rather than
## being swallowed, and runs of spaces collapse so the pacing stays even.
func _clean(text: String) -> String:
	var line := text.strip_edges()
	if line == "":
		return ""
	line = line.replace("\r", " ").replace("\n", ". ")
	while line.contains("  "):
		line = line.replace("  ", " ")
	return line.strip_edges()
