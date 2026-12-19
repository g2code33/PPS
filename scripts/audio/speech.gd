extends Node
## Speech — the spoken half of a consultation.
##
## Why the operating system's synthesiser instead of recorded lines: the patient's
## answers are generated from data (`data/scenarios/records/*.json`), so there is
## no fixed script that could be recorded once; every platform Godot targets ships
## a synthesiser; and a voice corpus is not something this repository can carry
## (size, licence, and a delivery that would go stale the first time a scenario
## word changes). ADR-015 records the trade-off.
##
## The requirement that shapes this file is not "make a noise". It is that the
## **pharmacist and the patient must be heard as two different people**, in that
## order, and that both stop when the card is closed.
##
## What it does
##   * two installed voices when the machine has two, and one voice with a
##     pitch/rate difference when it has one — so the two speakers never sound
##     alike, even on a bare Linux install with a single espeak voice;
##   * one line at a time. A question is finished before the answer begins, because
##     a student hearing both at once learns nothing;
##   * follows the game's own mixer: Master at 0 % or Mute means the game is
##     silent, and speech is part of the game, not beside it. OS speech bypasses
##     Godot's buses entirely, so this has to be read from the bus, not assumed;
##   * fails to *silence*, not to a crash, on a machine with no synthesiser
##     (headless CI, a Linux box without speech-dispatcher): one warning, then every
##     call returns.
##
## What it deliberately does not do: no lipsync (the patient models have no mouth
## rig), no ducking of Music/Ambience (that bus volume is tweened by
## music_director.gd; a second writer is how a bus ends up stuck loud or stuck
## silent), no recording of speech into the project.

## The two speakers in a consultation. Named rather than indexed: the console asks
## for "pharmacist" or "patient" and this file decides who sounds like what.
const SPEAKER_PHARMACIST := "pharmacist"
const SPEAKER_PATIENT := "patient"

## Voice languages preferred when the machine offers a choice. The scenario text is
## English, so an English voice reading English is the only combination that does
## not mangle the words; any voice still beats silence when no English one exists.
const VOICE_LANGUAGE := "en"

## The pharmacist is the calm one: lower and a touch slower. The patient is higher
## and marginally quicker. These carry the difference when only one voice is
## installed, and are applied *as well as* the voice choice when two are.
const PITCH := {
	SPEAKER_PHARMACIST: 0.88,
	SPEAKER_PATIENT: 1.18,
}
const RATE := {
	SPEAKER_PHARMACIST: 0.98,
	SPEAKER_PATIENT: 1.04,
}

## Seconds of speech allowed per character when timing out a line, plus a floor.
## A backend that stops reporting completion must not wedge the queue: the queue
## is how the patient is heard at all.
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


func _ready() -> void:
	# Speech must survive a pause: the consultation card is opened while the world
	# is paused, and a paused node would never pump its own queue.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Headless has no audio device and no synthesiser; registering callbacks there
	# only produces engine errors in CI logs that nobody can act on.
	if DisplayServer.get_name() == "headless":
		return
	if not DisplayServer.has_method("tts_set_utterance_callback"):
		return
	DisplayServer.tts_set_utterance_callback(
		DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_ended)
	DisplayServer.tts_set_utterance_callback(
		DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_ended)


# --- public API -------------------------------------------------------------

## Speak one line as one of the two speakers.
##
## `interrupt` starts a new exchange: whatever is in the queue and whatever is
## being said is dropped. The pharmacist's question passes `true` (a student who
## takes a different question is not still waiting for the old answer), the
## patient's reply passes `false` (it must follow the question it belongs to).
func speak(speaker: String, text: String, interrupt: bool = false) -> void:
	var line := _clean(text)
	if line == "" or not _available():
		return
	if _volume() <= 0:
		# Muted or Master at zero: speech is part of the game's sound, so it is
		# silent with it rather than talking over a silenced game.
		stop()
		return
	if interrupt:
		_queue.clear()
		_busy = false
		DisplayServer.tts_stop()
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
	_busy = false
	_watchdog_rearms = 0
	# Any in-flight callback is now stale: ignoring it by id keeps a cancelled
	# utterance from advancing a queue that has already been cleared.
	_current_id = 0
	if _available():
		DisplayServer.tts_stop()


## True while a line is being said or waiting to be said.
func is_speaking() -> bool:
	return _busy or not _queue.is_empty()


## How many lines are waiting. Exposed for the UI test, which needs to prove the
## question and the answer are queued in that order rather than together.
func queued_lines() -> int:
	return _queue.size()


## False on a machine with no synthesiser. Public so a screen *can* say why nothing
## is heard, and so the UI test can exercise the silent path deliberately.
func has_voices() -> bool:
	return _available()


## Which installed voice id each speaker uses. Empty when there is none.
func voice_for(speaker: String) -> String:
	if not _available():
		return ""
	var index := 0 if speaker == SPEAKER_PHARMACIST else 1
	return str(_voices[clampi(index, 0, _voices.size() - 1)].get("id", ""))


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
	# `interrupt` is true on every utterance we start: the queue above is the only
	# schedule, so the engine must not also keep one we cannot see.
	# One line in the Output panel per spoken line. "No voice" and "no synthesiser"
	# produce the same silence for a player, and this is the only place the game can
	# tell them apart without a debugger.
	print("Speech: %s says \"%s\" (voice %s, volume %d)" % [speaker, line,
		voice_for(speaker), _volume()])
	DisplayServer.tts_speak(line, voice_for(speaker), _volume(),
		float(PITCH.get(speaker, 1.0)), float(RATE.get(speaker, 1.0)),
		_current_id, true)
	_arm_watchdog(line)


## A backend that never reports completion would leave `_busy` true for the rest
## of the session and the second speaker would never be heard. The watchdog is the
## difference between "a queued line ran late" and "the patient is mute again".
func _arm_watchdog(line: String) -> void:
	var token := _current_id
	var seconds := maxf(WATCHDOG_FLOOR_SECONDS,
		WATCHDOG_FLOOR_SECONDS + float(line.length()) * SECONDS_PER_CHARACTER)
	var timer := get_tree().create_timer(seconds, true)
	timer.timeout.connect(func() -> void:
		if token != _current_id or not _busy:
			return
		if DisplayServer.tts_is_speaking() and _watchdog_rearms < WATCHDOG_MAX_REARMS:
			_watchdog_rearms += 1
			_arm_watchdog(line)
			return
		_busy = false
		_pump())


func _on_utterance_ended(utterance_id: int) -> void:
	# An id we no longer own is an utterance we stopped on purpose.
	if utterance_id != _current_id:
		return
	_busy = false
	_pump()


# --- voices and volume ------------------------------------------------------

func _available() -> bool:
	if _checked:
		return not _voices.is_empty()
	_checked = true
	_voices = _collect_voices()
	# Headless is silent by definition, so the warning there would be noise on
	# every CI run rather than information anyone can act on.
	if _voices.is_empty() and not _warned and DisplayServer.get_name() != "headless":
		_warned = true
		push_warning("Speech: no speech synthesiser available; the consultation is "
			+ "silent. On Linux install speech-dispatcher (or espeak-ng).")
	return not _voices.is_empty()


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
