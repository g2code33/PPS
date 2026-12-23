extends Control
class_name CareerVectorIcon
## Small hand-drawn medical, lock and council-mark glyphs for career cards.

@export var icon_kind := "rx":
	set(value):
		icon_kind = value
		queue_redraw()
@export var accent_color := Color("#E0BA42"):
	set(value):
		accent_color = value
		queue_redraw()

const PAPER := Color("#F2F4ED")
const EMERALD := Color("#21B873")
const DARK := Color("#06231A")


func _ready() -> void:
	custom_minimum_size = Vector2(42.0, 42.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 1.0
	draw_circle(center, radius, Color(DARK.r, DARK.g, DARK.b, 0.96))
	draw_arc(center, radius, 0.0, TAU, 36,
		Color(accent_color.r, accent_color.g, accent_color.b, 0.72), 1.4, true)
	match icon_kind:
		"council":
			_draw_council_crest(center, radius)
		"lock":
			_draw_lock(center, radius)
		"shield":
			_draw_molecular_shield(center, radius)
		"book":
			_draw_guideline_book(center, radius)
		"counsel":
			_draw_counseling_cross(center, radius)
		_:
			_draw_prescription_scroll(center, radius)


func _draw_council_crest(center: Vector2, radius: float) -> void:
	var shield := PackedVector2Array([
		center + Vector2(-radius * 0.52, -radius * 0.55),
		center + Vector2(radius * 0.52, -radius * 0.55),
		center + Vector2(radius * 0.48, radius * 0.12),
		center + Vector2(0.0, radius * 0.62),
		center + Vector2(-radius * 0.48, radius * 0.12),
	])
	draw_colored_polygon(shield, Color(0.38, 0.25, 0.07, 0.88))
	draw_polyline(_closed(shield), accent_color, 1.8, true)
	var stem_x := center.x
	draw_line(Vector2(stem_x, center.y + radius * 0.30),
		Vector2(stem_x, center.y - radius * 0.18), PAPER, 1.8, true)
	draw_line(Vector2(stem_x - radius * 0.25, center.y - radius * 0.10),
		Vector2(stem_x + radius * 0.25, center.y - radius * 0.10), EMERALD, 2.0, true)
	draw_arc(Vector2(stem_x, center.y - radius * 0.20), radius * 0.32,
		PI * 0.12, PI * 0.88, 16, accent_color, 1.0, true)
	draw_circle(Vector2(stem_x, center.y - radius * 0.34), radius * 0.10, PAPER)


func _draw_lock(center: Vector2, radius: float) -> void:
	var body := Rect2(center + Vector2(-radius * 0.38, -radius * 0.04),
		Vector2(radius * 0.76, radius * 0.54))
	draw_rect(body, Color(accent_color.r, accent_color.g, accent_color.b, 0.18), true)
	draw_rect(body, accent_color, false, 1.5, true)
	draw_arc(center + Vector2(0.0, -radius * 0.05), radius * 0.28,
		PI, TAU, 18, PAPER, 1.7, true)
	draw_circle(center + Vector2(0.0, radius * 0.13), radius * 0.06, PAPER)


func _draw_prescription_scroll(center: Vector2, radius: float) -> void:
	var page := Rect2(center + Vector2(-radius * 0.39, -radius * 0.46),
		Vector2(radius * 0.70, radius * 0.90))
	draw_rect(page, Color(0.94, 0.95, 0.88, 0.10), true)
	draw_rect(page, accent_color, false, 1.5, true)
	draw_string(ThemeDB.fallback_font, center + Vector2(-radius * 0.27, -radius * 0.10),
		"Rx", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, PAPER)
	for row in range(3):
		var y := center.y + radius * (0.10 + float(row) * 0.17)
		draw_line(Vector2(center.x - radius * 0.25, y),
			Vector2(center.x + radius * 0.21, y),
			Color(PAPER.r, PAPER.g, PAPER.b, 0.60), 1.0, true)


func _draw_molecular_shield(center: Vector2, radius: float) -> void:
	var shield := PackedVector2Array([
		center + Vector2(0.0, -radius * 0.58),
		center + Vector2(radius * 0.48, -radius * 0.34),
		center + Vector2(radius * 0.40, radius * 0.20),
		center + Vector2(0.0, radius * 0.60),
		center + Vector2(-radius * 0.40, radius * 0.20),
		center + Vector2(-radius * 0.48, -radius * 0.34),
	])
	draw_polyline(_closed(shield), EMERALD, 1.8, true)
	var points := [
		center + Vector2(-radius * 0.22, -radius * 0.13),
		center + Vector2(radius * 0.20, -radius * 0.04),
		center + Vector2(-radius * 0.02, radius * 0.28),
	]
	draw_line(points[0], points[1], PAPER, 1.1, true)
	draw_line(points[1], points[2], PAPER, 1.1, true)
	draw_line(points[2], points[0], PAPER, 1.1, true)
	for point in points:
		draw_circle(point, radius * 0.09, accent_color)


func _draw_guideline_book(center: Vector2, radius: float) -> void:
	var left := PackedVector2Array([
		center + Vector2(-radius * 0.52, -radius * 0.39),
		center + Vector2(-radius * 0.08, -radius * 0.27),
		center + Vector2(-radius * 0.08, radius * 0.42),
		center + Vector2(-radius * 0.52, radius * 0.27),
	])
	var right := PackedVector2Array([
		center + Vector2(radius * 0.52, -radius * 0.39),
		center + Vector2(radius * 0.08, -radius * 0.27),
		center + Vector2(radius * 0.08, radius * 0.42),
		center + Vector2(radius * 0.52, radius * 0.27),
	])
	draw_polyline(_closed(left), PAPER, 1.7, true)
	draw_polyline(_closed(right), PAPER, 1.7, true)
	draw_line(center + Vector2(0.0, -radius * 0.30),
		center + Vector2(0.0, radius * 0.46), accent_color, 1.4, true)
	draw_line(center + Vector2(-radius * 0.36, -radius * 0.12),
		center + Vector2(-radius * 0.18, -radius * 0.07), EMERALD, 1.1, true)
	draw_line(center + Vector2(radius * 0.36, -radius * 0.12),
		center + Vector2(radius * 0.18, -radius * 0.07), EMERALD, 1.1, true)
	draw_circle(center + Vector2(0.0, -radius * 0.44), radius * 0.09, accent_color)


func _draw_counseling_cross(center: Vector2, radius: float) -> void:
	var bubble := Rect2(center + Vector2(-radius * 0.52, -radius * 0.43),
		Vector2(radius * 0.95, radius * 0.67))
	draw_rect(bubble, Color(0.08, 0.22, 0.16, 0.72), true)
	draw_rect(bubble, EMERALD, false, 1.4, true)
	var tail := PackedVector2Array([
		center + Vector2(-radius * 0.18, radius * 0.23),
		center + Vector2(-radius * 0.34, radius * 0.52),
		center + Vector2(radius * 0.05, radius * 0.24),
	])
	draw_colored_polygon(tail, Color(0.08, 0.22, 0.16, 0.9))
	draw_polyline(_closed(tail), EMERALD, 1.2, true)
	draw_rect(Rect2(center + Vector2(-radius * 0.08, -radius * 0.29),
		Vector2(radius * 0.16, radius * 0.46)), accent_color, true)
	draw_rect(Rect2(center + Vector2(-radius * 0.23, -radius * 0.14),
		Vector2(radius * 0.46, radius * 0.16)), accent_color, true)


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	if not result.is_empty():
		result.append(result[0])
	return result
