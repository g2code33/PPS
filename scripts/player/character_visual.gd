extends Node3D
## CharacterVisual — plays the approved PPS animation clips from locomotion state.
##
## The clips are authored in `tools/characters/rig_spec.py` and exported as glTF
## animations named `PPS_CHAR_ANIM_<CLIP>`. The cast shares one skeleton, so the
## same clip set drives every character; this script only ever needs the subset a
## *player* needs — idle, walk, turn — plus a fallback for the rest.
##
## Clip choice is by speed band with hysteresis, not by a single threshold. A
## single threshold at exactly walk speed makes the cycle chatter between idle
## and walk when the player is nudging the stick, which looks worse than a wrong
## clip chosen once.
##
## The walk clip is authored as a 32-frame cycle at 24 fps covering one full
## stride pair. Its playback rate is tied to actual speed / reference speed so
## the feet do not skate when the player walks slower than the reference. That
## is the cheapest honest substitute for proper root-motion foot IK.

## Which animation names to bind. Overridable so a different character (whose
## clip naming might differ) can be dropped in without touching this script.
@export var idle_clip: String = "PPS_CHAR_ANIM_IDLE"
@export var walk_clip: String = "PPS_CHAR_ANIM_WALK"
@export var turn_clip: String = "PPS_CHAR_ANIM_TURN"

## Speed at which the walk clip plays at its authored rate. The clip is a 32-frame
## cycle at 24 fps; matching it to 1.15 m/s keeps the stride plausible.
@export var walk_reference_speed: float = 1.15
@export var walk_clip_min_rate: float = 0.75
@export var walk_clip_max_rate: float = 1.6
## Below this speed the character is standing.
@export var idle_threshold: float = 0.08
## Above this speed the walk cycle is engaged (hysteresis pairs with the above).
@export var walk_threshold: float = 0.14
@export var blend_time: float = 0.22

## In first person the body is hidden but still animated, so that switching to
## third person does not snap a T-pose into view for a frame. Named body_visible
## because Node3D already owns a property called visible — redefining it is a
## hard parse error.
@export var body_visible: bool = true

var _anim: AnimationPlayer
var _current: String = ""
var _locomotion: String = "idle"


func _ready() -> void:
	_anim = _find_animation_player(self)
	if _anim == null:
		push_warning("CharacterVisual: no AnimationPlayer under the character model")
		return
	_bind_clip(idle_clip)
	_bind_clip(walk_clip)
	_bind_clip(turn_clip)
	set_body_visible(body_visible)
	_play(idle_clip, 0.0)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


## Imported glTF animations arrive either under their authored name or with the
## resource's prefix. Accept both rather than guessing, and say so loudly if a
## clip is genuinely absent — a silently missing walk cycle is a T-pose slide.
func _bind_clip(clip_name: String) -> bool:
	if _anim.has_animation(clip_name):
		return true
	for candidate in _anim.get_animation_list():
		if clip_name in candidate:
			return true
	push_warning("CharacterVisual: clip '%s' not found in %s"
		% [clip_name, _anim.get_animation_list()])
	return false


func _resolve(clip_name: String) -> String:
	if _anim != null and _anim.has_animation(clip_name):
		return clip_name
	for candidate in _anim.get_animation_list():
		if clip_name in candidate:
			return candidate
	return ""


func _play(clip_name: String, blend: float) -> void:
	var resolved := _resolve(clip_name)
	if resolved == "" or resolved == _current:
		return
	_current = resolved
	_anim.play(resolved, blend)


## Called every physics tick by the PlayerController.
func set_locomotion(speed: float, grounded: bool, _delta: float) -> void:
	if _anim == null:
		return
	if not grounded:
		# There is no jump or fall clip in the approved set, and inventing one
		# would be fabricated animation. Idle is the least wrong pose and this
		# path is unreachable while jump_velocity is 0.
		_play(idle_clip, blend_time)
		_locomotion = "idle"
		return

	# Hysteresis: leave idle only above walk_threshold, return below idle_threshold.
	var want: String = _locomotion
	if _locomotion == "idle" and speed > walk_threshold:
		want = "walk"
	elif _locomotion == "walk" and speed < idle_threshold:
		want = "idle"

	if want != _locomotion:
		_locomotion = want
		_play(walk_clip if want == "walk" else idle_clip, blend_time)

	if _locomotion == "walk":
		var rate: float = clampf(speed / maxf(walk_reference_speed, 0.01),
			walk_clip_min_rate, walk_clip_max_rate)
		_anim.speed_scale = rate
	else:
		_anim.speed_scale = 1.0


func set_body_visible(is_visible: bool) -> void:
	body_visible = is_visible
	for child in get_children():
		if child is Node3D:
			child.visible = is_visible


## True when the model under this node actually carries a skinned mesh, so the
## player scene can warn at load time rather than at first switch to third person.
func has_model() -> bool:
	return _find_animation_player(self) != null
