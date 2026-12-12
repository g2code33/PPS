extends Node3D
## CharacterVisual — plays the approved PPS animation clips from locomotion state.
##
## Imported glTF clips may use PPS canonical names or source names such as `idle`.
## This controller resolves either form, and forces the three locomotion clips to
## loop because glTF imports do not reliably preserve loop flags.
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

signal posture_transition_finished(seated: bool)

## Which animation names to bind. Overridable so a different character (whose
## clip naming might differ) can be dropped in without touching this script.
@export var idle_clip: String = "PPS_CHAR_ANIM_IDLE"
@export var walk_clip: String = "PPS_CHAR_ANIM_WALK"
@export var run_clip: String = "PPS_CHAR_ANIM_RUN"
@export var turn_clip: String = "PPS_CHAR_ANIM_TURN"
@export var sitting_clip: String = "PPS_CHAR_ANIM_SITTING"
@export var stand_up_clip: String = "PPS_CHAR_ANIM_STAND_UP"

## Reference speeds match the stride length of the authored walk and run cycles.
@export var walk_reference_speed: float = 1.45
@export var run_reference_speed: float = 2.8
@export var walk_clip_min_rate: float = 0.75
@export var walk_clip_max_rate: float = 2.2
@export var run_clip_min_rate: float = 0.8
@export var run_clip_max_rate: float = 1.3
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
var _posture_mode: String = ""


func _ready() -> void:
	_anim = _find_animation_player(self)
	if _anim == null:
		push_warning("CharacterVisual: no AnimationPlayer under the character model")
		return
	_bind_clip(idle_clip, true)
	_bind_clip(walk_clip, true)
	_bind_clip(run_clip, true)
	_bind_clip(turn_clip, false, false)
	_bind_clip(sitting_clip, false, false)
	_bind_clip(stand_up_clip, false, false)
	_anim.animation_finished.connect(_on_animation_finished)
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
func _bind_clip(clip_name: String, loop: bool = false, required: bool = true) -> bool:
	var resolved := _resolve(clip_name)
	if resolved != "":
		if loop:
			var animation := _anim.get_animation(resolved)
			animation.loop_mode = Animation.LOOP_LINEAR
		return true
	if required:
		push_warning("CharacterVisual: clip '%s' not found in %s"
			% [clip_name, _anim.get_animation_list()])
	return false


func _resolve(clip_name: String) -> String:
	if _anim != null and _anim.has_animation(clip_name):
		return clip_name
	var canonical := clip_name.to_lower()
	var wanted := clip_name.to_lower()
	if wanted.begins_with("pps_char_anim_"):
		wanted = wanted.trim_prefix("pps_char_anim_")
	for candidate in _anim.get_animation_list():
		var normalized := candidate.to_lower()
		if normalized == canonical or normalized.ends_with("::" + canonical) \
				or normalized == wanted or normalized.ends_with("::" + wanted) \
				or normalized.ends_with("/" + wanted):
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
	if _posture_mode != "":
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
	var run_enter_speed := run_reference_speed * 0.68
	var run_exit_speed := run_enter_speed * 0.82
	if speed < idle_threshold:
		want = "idle"
	elif _locomotion == "run":
		want = "run" if speed >= run_exit_speed else "walk"
	elif speed >= run_enter_speed:
		want = "run"
	elif speed > walk_threshold:
		want = "walk"
	else:
		want = "idle"

	if want != _locomotion:
		_locomotion = want
		var clip := run_clip if want == "run" else (walk_clip if want == "walk" else idle_clip)
		_play(clip, blend_time)

	if _locomotion == "walk":
		var rate: float = clampf(speed / maxf(walk_reference_speed, 0.01),
			walk_clip_min_rate, walk_clip_max_rate)
		_anim.speed_scale = rate
	elif _locomotion == "run":
		_anim.speed_scale = clampf(speed / maxf(run_reference_speed, 0.01),
			run_clip_min_rate, run_clip_max_rate)
	else:
		_anim.speed_scale = 1.0


func set_seated(seated: bool) -> void:
	if _anim == null:
		posture_transition_finished.emit(seated)
		return
	if seated:
		_posture_mode = "sitting"
		_locomotion = "sitting"
		_play(sitting_clip if _resolve(sitting_clip) != "" else idle_clip, blend_time)
	else:
		if _resolve(stand_up_clip) == "":
			_posture_mode = ""
			_locomotion = "idle"
			_play(idle_clip, blend_time)
			posture_transition_finished.emit(false)
			return
		_posture_mode = "standing_up"
		_play(stand_up_clip, blend_time)


func _on_animation_finished(animation_name: StringName) -> void:
	if _posture_mode != "standing_up" or str(animation_name) != _resolve(stand_up_clip):
		return
	_posture_mode = ""
	_locomotion = "idle"
	_play(idle_clip, blend_time)
	posture_transition_finished.emit(false)


func set_body_visible(is_visible: bool) -> void:
	body_visible = is_visible
	for child in get_children():
		if child is Node3D:
			child.visible = is_visible


## True when the model under this node actually carries a skinned mesh, so the
## player scene can warn at load time rather than at first switch to third person.
func has_model() -> bool:
	return _find_animation_player(self) != null
