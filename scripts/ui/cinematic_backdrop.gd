extends Control
## Shared live motion: a slow camera drift and breathing grade, kept subtle for readability.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _pharmacy: TextureRect = $Pharmacy
@onready var _grade: ColorRect = $Grade

func _ready() -> void:
	if UiSettings.reduced_motion():
		return
	_pharmacy.pivot_offset = get_viewport_rect().size * 0.5
	_pharmacy.scale = Vector2(1.035, 1.035)
	var drift := create_tween().set_loops()
	drift.set_parallel(true)
	drift.tween_property(_pharmacy, "position", Vector2(-7.0, -4.0), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(_grade, "modulate:a", 0.94, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.chain().set_parallel(true)
	drift.tween_property(_pharmacy, "position", Vector2(5.0, 3.0), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(_grade, "modulate:a", 1.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
