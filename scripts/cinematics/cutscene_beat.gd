class_name CutsceneBeat
extends Resource
## CutsceneBeat — one shot of a CutsceneSequence.
##
## Data only (TECHNICAL_ARCHITECTURE §4.5, ADR-003): a beat says where the
## camera goes, how long it stays there, and what subtitle/audio it carries.
## It contains no behaviour and no node references — paths are strings so the
## same sequence can be authored once and resolved against whichever pharmacy
## scene is current at playback time.
##
## Path resolution (performed by CutsceneManager, documented in
## CINEMATICS_ARCHITECTURE.md): an absolute NodePath, then a path relative to
## the current scene root, then a path relative to the tree root, and finally
## a unique-node-name search. An empty marker path means "stay at the current
## camera pose and only change what the overlay shows".
##
## `fov <= 0` means "keep the camera's current field of view".
## `duration` is the whole beat: the camera move and the subtitle share it,
## so a long subtitle line needs a long beat.

enum EaseType {
	LINEAR,
	IN_OUT,
	OUT,
	IN,
}

## Seconds this beat stays on screen. The camera tween fills the beat.
@export var duration: float = 2.0
## Node3D whose global transform is the camera destination. Godot markers sit
## on the floor (y = 0), so combine with `position_offset` to raise the shot.
@export var camera_marker_path: String = ""
## Extra offset added to the resolved marker position, in world space.
## This is how an authored glide is expressed against floor markers:
## e.g. Vector3(0, 1.6, 0.4) is eye height just inside the entrance.
@export var position_offset: Vector3 = Vector3.ZERO
## Optional Node3D the camera looks at for the whole move. When empty the
## marker's own orientation is used (markers face -Z like every Node3D).
@export var target_look_at_path: String = ""
## Extra offset added to the look target, in world space.
@export var target_offset: Vector3 = Vector3.ZERO
## Vertical field of view for the end of this beat. 0 keeps the current value.
@export var fov: float = 0.0
## Tween curve applied to the camera move into this beat.
@export var ease_type: EaseType = EaseType.IN_OUT
## Speaker label shown above the subtitle, e.g. "DADMUM PHARMACY" or a name.
@export var speaker_name: String = ""
## Subtitle line for this beat. Empty hides the subtitle panel.
@export var subtitle_text: String = ""
## AudioKit sound key played once when the beat starts (see
## scripts/audio/audio_kit.gd STREAMS). Empty plays nothing. An unknown key
## warns once and never blocks the cutscene.
@export var audio_cue_id: String = ""


## Returns "" when the beat is playable, otherwise a human-readable reason.
## CutsceneManager refuses a sequence containing an invalid beat rather than
## pointing the camera at the world origin and hoping.
func validation_error() -> String:
	if duration <= 0.0:
		return "beat duration must be positive (got %s)" % duration
	if fov < 0.0 or fov > 170.0:
		return "beat fov must be 0 (keep current) or within 1..170 (got %s)" % fov
	return ""
