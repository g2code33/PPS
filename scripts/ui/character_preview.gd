extends Node3D
## Live preview for the one approved PPS pharmacist character.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _model: Node3D = $Model
@onready var _camera: Camera3D = $Camera3D

func _ready() -> void:
	_camera.look_at_from_position(_camera.position, Vector3(0.0, 1.05, 0.0))
	_play_idle()
	if UiSettings.reduced_motion():
		return
	var tween := create_tween().set_loops()
	tween.tween_property(_model, "rotation:y", 0.10, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_model, "rotation:y", -0.10, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _play_idle() -> void:
	var animation_player := _find_animation_player(_model)
	if animation_player == null:
		return
	for candidate in ["PPS_CHAR_ANIM_IDLE", "idle", "Idle"]:
		if animation_player.has_animation(candidate):
			var animation := animation_player.get_animation(candidate)
			animation.loop_mode = Animation.LOOP_LINEAR
			animation_player.play(candidate)
			return

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
