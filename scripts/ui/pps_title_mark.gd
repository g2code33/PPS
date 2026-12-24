extends Control
class_name PPSTitleMark
## Lightweight, resolution-independent PPS wordmark. The wide-tracked lettering
## uses Godot's theme font so it remains crisp on GL Compatibility hardware.

const MARK_SIZE := Vector2(540.0, 108.0)
const IVORY := Color("#F2EFE9")
const WORDMARK := "P   P   S"
const WORDMARK_SIZE := 88
const BASELINE := 84.0


func _ready() -> void:
	if custom_minimum_size.x <= 0.0 or custom_minimum_size.y <= 0.0:
		custom_minimum_size = MARK_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var font := get_theme_default_font()
	if font == null:
		return
	var draw_scale := minf(size.x / MARK_SIZE.x, size.y / MARK_SIZE.y)
	var origin := (size - MARK_SIZE * draw_scale) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * draw_scale)
	draw_string(font, Vector2(0.0, BASELINE), WORDMARK,
		HORIZONTAL_ALIGNMENT_CENTER, MARK_SIZE.x, WORDMARK_SIZE, IVORY)
