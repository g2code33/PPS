extends Control
class_name CareerRadialRing
## Crisp lightweight radial meter drawn with CanvasItem arcs.

@export_range(0.0, 1.0, 0.001) var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
@export var center_text := "0":
	set(value):
		center_text = value
		queue_redraw()
@export var ring_color := Color("#E0BA42"):
	set(value):
		ring_color = value
		queue_redraw()
@export var center_text_color := Color("#F2F4ED"):
	set(value):
		center_text_color = value
		queue_redraw()

const TRACK_COLOR := Color(1.0, 1.0, 1.0, 0.14)


func _ready() -> void:
	custom_minimum_size = Vector2(66.0, 66.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := maxf(3.0, minf(size.x, size.y) * 0.5 - 5.0)
	var stroke := maxf(3.0, minf(size.x, size.y) * 0.075)
	draw_arc(center, radius, 0.0, TAU, 48, TRACK_COLOR, stroke, true)
	if progress > 0.0:
		draw_arc(center, radius, -PI * 0.5,
			-PI * 0.5 + TAU * progress, 48, ring_color, stroke, true)
	var font := ThemeDB.fallback_font
	if font != null:
		var font_size := 11
		var text_size := font.get_string_size(center_text, HORIZONTAL_ALIGNMENT_CENTER,
				-1, font_size)
		draw_string(font, Vector2(center.x - text_size.x * 0.5,
			center.y + font_size * 0.36), center_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, center_text_color)
