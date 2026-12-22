class_name CutsceneSequence
extends Resource
## CutsceneSequence — an ordered list of CutsceneBeats plus playback policy.
##
## Data only, authored as `.tres` under `data/cinematics/` (ADR-003 pattern):
## no scene file, script or clinical record needs to change to add a shot.
## Playback is owned by the CutsceneManager autoload; see
## docs/technical/CINEMATICS_ARCHITECTURE.md for the full pipeline, the path
## resolution rules and the signal contracts.
##
## `total_duration()` is the sum of the beats only. The optional blend back
## to the player's camera (`return_duration`) is extra — that is why the
## shipped sequences quote their totals as beat time.

## Stable identifier carried by cutscene_started / cutscene_finished.
@export var sequence_id: String = ""
## Human-readable title, shown by tooling and tests. Not displayed in game.
@export var display_title: String = ""
## Provenance, following the §4.5 convention for typed records: who authored
## this sequence and against which scene/markers it was choreographed.
@export var source: String = ""
## When false the skip input is ignored and the overlay hides its hint.
@export var skippable: bool = true
## When true the manager snapshots and locks move/look/gameplay actions,
## interaction (E), perspective (V), shoulder (C) and the pause route (Esc,
## which becomes skip) for the duration. When false the shot plays over live
## gameplay — for ambient dressing only, never for story beats.
@export var lock_player_input: bool = true
## When true the gameplay HUD CanvasLayer is hidden while playing and its
## visibility is restored exactly as found.
@export var hide_gameplay_hud: bool = true
## True: the cutscene camera starts at the player's live camera transform and
## the first beat is a smooth move away from it. False: the cutscene camera
## starts already on the first beat (a hard cut masked by the letterbox
## animation) — for opening establishing shots.
@export var enter_from_player_camera: bool = true
## Seconds spent blending from the last beat back to the player's camera.
## 0 snaps (still restores every input flag).
@export var return_duration: float = 0.8
## The shots, in playback order. Must contain at least one beat.
@export var beats: Array[CutsceneBeat] = []


## Sum of beat durations, excluding the return blend.
func total_duration() -> float:
	var total := 0.0
	for beat in beats:
		if beat != null:
			total += beat.duration
	return total


## Returns "" when the sequence is playable, otherwise a reason. The manager
## refuses invalid sequences instead of failing halfway through one.
func validation_error() -> String:
	if sequence_id.strip_edges() == "":
		return "sequence_id is empty"
	if beats.is_empty():
		return "sequence '%s' has no beats" % sequence_id
	if return_duration < 0.0:
		return "sequence '%s' return_duration is negative" % sequence_id
	for index in beats.size():
		var beat := beats[index] as CutsceneBeat
		if beat == null:
			return "sequence '%s' beat %d is null" % [sequence_id, index]
		var beat_error := beat.validation_error()
		if beat_error != "":
			return "sequence '%s' beat %d: %s" % [sequence_id, index, beat_error]
	return ""
