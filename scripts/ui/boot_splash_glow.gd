extends Control
## A small, concentric-circle glow for the black boot card. No shader or
## screen sampling; one redraw is requested only when the Tween changes intensity.

var intensity: float = 0.0:
	set(value):
		intensity = clampf(value, 0.0, 1.0)
		queue_redraw()


func _draw() -> void:
	if intensity <= 0.0:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.43
	if radius <= 0.0:
		return
	for ring_index in range(28, 0, -1):
		var ring := float(ring_index) / 28.0
		var opacity := intensity * lerpf(0.004, 0.012, 1.0 - ring)
		draw_circle(center, radius * ring, Color(0.16, 0.52, 0.34, opacity), true, -1.0, true)
	draw_circle(center, radius * 0.24, Color(0.22, 0.62, 0.40, intensity * 0.035), true, -1.0, true)
