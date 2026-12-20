extends Control
## Shared cinematic pharmacy artwork for the opening screens.
##
## The image covers the viewport at every aspect ratio. Motion is deliberately
## limited to a very small scale breathe and grade change: moving a full-rect
## TextureRect's position would expose an edge after a resize and make the menu
## layout fight the backdrop. Reduced-motion users get a static image.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _pharmacy: TextureRect = $Pharmacy
@onready var _grade: ColorRect = $Grade

var _drift: Tween
var _grade_drift: Tween
var _motion_started := false


func _ready() -> void:
	_pharmacy.resized.connect(_update_pivot)
	visibility_changed.connect(_on_visibility_changed)
	_update_pivot()
	if UiSettings.reduced_motion():
		_pharmacy.scale = Vector2.ONE
		return
	_motion_started = true
	_pharmacy.scale = Vector2(1.035, 1.035)
	_drift = create_tween().set_loops()
	_drift.tween_property(_pharmacy, "scale", Vector2(1.05, 1.05), 10.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_drift.tween_property(_pharmacy, "scale", Vector2(1.035, 1.035), 10.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_grade_drift = create_tween().set_loops()
	_grade_drift.tween_property(_grade, "modulate:a", 0.94, 4.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_grade_drift.tween_property(_grade, "modulate:a", 1.0, 4.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _update_pivot() -> void:
	# A full-rect control changes size with the window. Re-centre the pivot so the
	# subtle breathe never drifts towards one corner on a different display.
	_pharmacy.pivot_offset = _pharmacy.size * 0.5
	if not _motion_started:
		_pharmacy.scale = Vector2.ONE


func _on_visibility_changed() -> void:
	# Hidden menu scenes must not keep rendering work alive while another screen
	# is active. Tween pause/play preserves the current animation phase.
	for tween in [_drift, _grade_drift]:
		if tween == null or not tween.is_valid():
			continue
		if is_visible_in_tree():
			tween.play()
		else:
			tween.pause()
