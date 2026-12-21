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
## same bus reading. Music and Ambience are not ducked or otherwise modified.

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


func _ready() -> void:
	# Speech must survive a pause: the consultation card is opened while the world
	# is paused, and a paused node would never pump its own queue.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Headless has no audio device and no synthesiser. Keeping it silent also
	# avoids engine errors in CI; native and Web builds use the paths below.
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.has_method("tts_set_utterance_callback"):
		DisplayServer.tts_set_utterance_callback(
			DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_ended)
		DisplayServer.tts_set_utterance_callback(
			DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_ended)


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
func speak(speaker: String, text: String, interrupt: bool = false) -> void:
	var line := _clean(text)
	if line == "":
		return
	if _volume() <= 0:
		# Muted or Master at zero: speech is part of the game's sound.
		stop()
		return
	if interrupt:
		_queue.clear()
		_cancel_playback()
	if not _available():
		_warn_unavailable()
		return
	_queue.append({"speaker": speaker, "text": line})
	_pump()


## The pharmacist asks. Starts a new exchange, so a queued old answer goes.
func pharmacist_says(text: String, interrupt: bool = true) -> void:
	speak(SPEAKER_PHARMACIST, text, interrupt)


## The patient answers, after whatever the pharmacist just asked.
func patient_says(text: String, interrupt: bool = false) -> void:
	speak(SPEAKER_PATIENT, text, interrupt)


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
	return _available()


## Which installed voice id each speaker uses for synthesized text. Empty means
## the platform default, or a local clip (which has its own recorded voice).
func voice_for(speaker: String) -> String:
	if not _tts_available() or _voices.is_empty():
		return ""
	var index := 0 if speaker == SPEAKER_PHARMACIST else 1
	return str(_voices[clampi(index, 0, _voices.size() - 1)].get("id", ""))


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
	var line := str(item.get("text", ""))
	_busy = true
	_watchdog_rearms = 0
	_current_id = _next_id
	_next_id += 1
	_active_speaker = speaker
	_active_text = line
	_active_backend = ""

	# Exact scenario lines are the reliable Web path. If an imported clip is
	# missing, try the platform synthesiser before declaring this line silent.
	var clip_path := _clip_for(speaker, line)
	if clip_path != "" and _play_clip(clip_path):
		_arm_watchdog(line, true)
		return
	if _tts_available():
		_active_backend = "tts"
		print("Speech: %s says \"%s\" (voice %s, volume %d)" % [speaker, line,
			voice_for(speaker), _volume()])
		DisplayServer.tts_speak(line, voice_for(speaker), _volume(),
			float(PITCH.get(speaker, 1.0)), float(RATE.get(speaker, 1.0)),
			_current_id, true)
		_arm_watchdog(line, false)
		return

	# Never let an unplayable question release its answer out of order. Keep the
	# transcript intact, drop this exchange, and make the failure visible once.
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_text = ""
	_queue.clear()
	_warn_unavailable()


func _play_clip(path: String) -> bool:
	var stream := load(path) as AudioStream
	if stream == null:
		return false
	var player := AudioStreamPlayer.new()
	player.stream = stream
	# Master is the single mixer source of truth. Do not add another SFX/Music
	# volume multiplier to speech.
	player.bus = "Master"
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
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_text = ""
	_pump()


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
		_busy = false
		_current_id = 0
		_active_backend = ""
		_active_speaker = ""
		_active_text = ""
		_pump())


func _on_utterance_ended(utterance_id: int) -> void:
	# An id we no longer own is an utterance we stopped on purpose. A local clip
	# has its own finished callback and must not be advanced by a stale TTS event.
	if utterance_id != _current_id or not _busy or _active_backend != "tts":
		return
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_text = ""
	_pump()


func _cancel_playback() -> void:
	_busy = false
	_current_id = 0
	_active_backend = ""
	_active_speaker = ""
	_active_text = ""
	var player := _clip_player
	_clip_player = null
	if player != null and is_instance_valid(player):
		player.stop()
		player.queue_free()
	if DisplayServer.get_name() != "headless" \
			and DisplayServer.has_method("tts_stop"):
		DisplayServer.tts_stop()


# --- backends and voices ----------------------------------------------------

func _available() -> bool:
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
