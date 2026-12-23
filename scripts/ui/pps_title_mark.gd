extends Control
class_name PPSTitleMark
## Small, resolution-independent PPS wordmark drawn entirely with CanvasItem
## vector primitives. It intentionally uses no external font or texture.

const MARK_SIZE := Vector2(540.0, 108.0)
const GOLD := Color("#E0BA42")
const EMERALD := Color("#1FA866")
const PAPER := Color("#FFFFFF")
const DARK_EMERALD := Color("#123E2D")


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
	var draw_scale := minf(size.x / MARK_SIZE.x, size.y / MARK_SIZE.y)
	var origin := (size - MARK_SIZE * draw_scale) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * draw_scale)

	# Three deliberately separated glyphs give the mark its wide-tracked PPS read.
	_draw_p(Vector2(18.0, 7.0), PAPER, true, PAPER)
	_draw_p(Vector2(207.0, 7.0), EMERALD, false, EMERALD)
	_draw_s(Vector2(401.0, 7.0))


func _draw_p(origin: Vector2, fill: Color, capsule: bool, outline: Color) -> void:
	var silhouette := PackedVector2Array([
		origin + Vector2(0.0, 1.0),
		origin + Vector2(59.0, 1.0),
		origin + Vector2(75.0, 3.0),
		origin + Vector2(88.0, 8.0),
		origin + Vector2(98.0, 17.0),
		origin + Vector2(103.0, 28.0),
		origin + Vector2(101.0, 39.0),
		origin + Vector2(95.0, 48.0),
		origin + Vector2(83.0, 54.0),
		origin + Vector2(68.0, 57.0),
		origin + Vector2(30.0, 57.0),
		origin + Vector2(30.0, 93.0),
		origin + Vector2(0.0, 93.0),
	])
	draw_colored_polygon(silhouette, fill)
	var closed_outline := silhouette.duplicate()
	closed_outline.append(silhouette[0])
	draw_polyline(closed_outline, DARK_EMERALD, 4.2, true)
	draw_polyline(closed_outline, outline, 2.2, true)

	var capsule_rect := Rect2(origin + Vector2(30.0, 16.0), Vector2(66.0, 25.0))
	if capsule:
		_draw_split_capsule(capsule_rect)
	else:
		var bowl := _pill_outline(capsule_rect)
		draw_colored_polygon(bowl, DARK_EMERALD)
		draw_polyline(_closed(bowl), GOLD, 1.15, true)
		_draw_medical_cross(capsule_rect.get_center())


func _draw_split_capsule(rect: Rect2) -> void:
	var outline := _pill_outline(rect)
	# White is the base half; the green half is clipped to a capsule-shaped polygon
	# whose split line runs at 45 degrees through the bowl.
	draw_colored_polygon(outline, PAPER)
	var radius := rect.size.y * 0.5
	var left_center := Vector2(rect.position.x + radius, rect.get_center().y)
	var green_half := PackedVector2Array()
	for i in range(7):
		var angle := deg_to_rad(180.0 - 90.0 * float(i) / 6.0)
		green_half.append(left_center + Vector2(cos(angle), sin(angle)) * radius)
	green_half.append(Vector2(rect.position.x + rect.size.x * 0.36, rect.end.y))
	green_half.append(Vector2(rect.position.x + rect.size.x * 0.64, rect.position.y))
	for i in range(7):
		var angle := deg_to_rad(-90.0 - 90.0 * float(i) / 6.0)
		green_half.append(left_center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(green_half, EMERALD)
	draw_polyline(_closed(outline), GOLD, 1.2, true)


func _pill_outline(rect: Rect2) -> PackedVector2Array:
	var radius := rect.size.y * 0.5
	var center_y := rect.position.y + radius
	var left_center := Vector2(rect.position.x + radius, center_y)
	var right_center := Vector2(rect.end.x - radius, center_y)
	var points := PackedVector2Array()
	for i in range(7):
		var angle := deg_to_rad(-90.0 - 180.0 * float(i) / 6.0)
		points.append(left_center + Vector2(cos(angle), sin(angle)) * radius)
	for i in range(7):
		var angle := deg_to_rad(90.0 - 180.0 * float(i) / 6.0)
		points.append(right_center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func _draw_medical_cross(center: Vector2) -> void:
	var vertical := Rect2(center + Vector2(-3.6, -9.0), Vector2(7.2, 18.0))
	var horizontal := Rect2(center + Vector2(-10.0, -3.6), Vector2(20.0, 7.2))
	draw_rect(vertical, PAPER, true, -1.0, true)
	draw_rect(horizontal, PAPER, true, -1.0, true)


func _draw_s(origin: Vector2) -> void:
	var centerline := PackedVector2Array()
	_append_cubic(centerline, origin + Vector2(101.0, 13.0),
		origin + Vector2(32.0, 13.0), origin + Vector2(89.0, 13.0),
		origin + Vector2(45.0, 13.0), 10)
	_append_cubic(centerline, origin + Vector2(32.0, 13.0),
		origin + Vector2(12.0, 31.0), origin + Vector2(8.0, 13.0),
		origin + Vector2(7.0, 25.0), 8)
	_append_cubic(centerline, origin + Vector2(12.0, 31.0),
		origin + Vector2(88.0, 61.0), origin + Vector2(17.0, 44.0),
		origin + Vector2(79.0, 48.0), 12)
	_append_cubic(centerline, origin + Vector2(88.0, 61.0),
		origin + Vector2(69.0, 81.0), origin + Vector2(106.0, 73.0),
		origin + Vector2(91.0, 81.0), 8)
	_append_cubic(centerline, origin + Vector2(69.0, 81.0),
		origin + Vector2(11.0, 81.0), origin + Vector2(48.0, 81.0),
		origin + Vector2(24.0, 81.0), 10)
	draw_polyline(centerline, DARK_EMERALD, 30.0, true)
	draw_polyline(centerline, PAPER, 26.0, true)
	# Round the line caps so the outlined white vector S stays polished at small UI scales.
	draw_circle(centerline[0], 15.0, DARK_EMERALD, true, -1.0, true)
	draw_circle(centerline[0], 13.0, PAPER, true, -1.0, true)
	draw_circle(centerline[-1], 15.0, DARK_EMERALD, true, -1.0, true)
	draw_circle(centerline[-1], 13.0, PAPER, true, -1.0, true)


func _append_cubic(points: PackedVector2Array, start: Vector2, finish: Vector2,
		control_a: Vector2, control_b: Vector2, segments: int) -> void:
	for i in range(segments + 1):
		if not points.is_empty() and i == 0:
			continue
		var t := float(i) / float(segments)
		var inverse := 1.0 - t
		var point := inverse * inverse * inverse * start \
			+ 3.0 * inverse * inverse * t * control_a \
			+ 3.0 * inverse * t * t * control_b \
			+ t * t * t * finish
		points.append(point)


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	if not result.is_empty():
		result.append(result[0])
	return result
