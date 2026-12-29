class_name PPSUITheme
extends RefCounted
## Small, reusable style factories for the PPS glass-and-emerald menu language.
## Each call returns a new StyleBoxFlat so state overrides never mutate one another.

const PHARMACY_TOKENS := preload("res://theme/tokens.tres")
const COL_BG_GLASS := Color(0.016, 0.038, 0.029, 0.95)
const COL_BG_HOVER := Color(0.035, 0.12, 0.076, 0.98)
const COL_BORDER_SUBTLE := Color(0.129412, 0.721569, 0.45098, 0.40)
const COL_EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0) # #21B873
const COL_GOLD := Color(0.878431, 0.729412, 0.258824, 1.0) # #E0BA42
const COL_CORAL := Color(0.96, 0.43, 0.34, 1.0)
const COL_TEXT_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const COL_TEXT_MUTED := Color(0.72, 0.78, 0.75, 1.0)
const COL_INK := Color(0.02, 0.035, 0.03, 1.0)
const COL_OBSIDIAN := Color(0.009, 0.024, 0.019, 0.98)
const COL_OBSIDIAN_RAISED := Color(0.022, 0.061, 0.044, 0.98)
const COL_EMERALD_DARK := Color(0.035, 0.17, 0.105, 0.98)
const FFXVI_OBSIDIAN := Color("#0B0D0C")
const FFXVI_EMERALD := Color("#21B873")
const FFXVI_GOLD := Color("#E0BA42")
const FFXVI_IVORY := Color("#F2EFE9")


## Screen-wide ornament drawn with a few antialiased arcs. It is transparent by
## default so photographic key art remains visible beneath the restrained lines.
class FFXVIArcBackdrop extends Control:
	var overlay_color := Color(0.0, 0.0, 0.0, 0.0)
	var curve_color := Color(1.0, 1.0, 1.0, 0.06)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		if overlay_color.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), overlay_color, true)
		var center := Vector2(size.x * 0.5, size.y * 1.48)
		var radius_scale := minf(size.x, size.y)
		for arc_index in range(3):
			var radius := radius_scale * (0.76 + float(arc_index) * 0.17)
			draw_arc(center, radius, deg_to_rad(218.0), deg_to_rad(322.0),
				96, curve_color, 1.0, true)
		# A shallow second family gives the interface a quiet orbital frame.
		var side_center := Vector2(size.x * 1.12, size.y * 0.43)
		draw_arc(side_center, radius_scale * 0.58, deg_to_rad(112.0), deg_to_rad(238.0),
			72, curve_color, 1.0, true)


## Reusable interaction-state ornament. Attach this transparent Control as the
## first child of a Button or row; the original control retains all input and
## accessibility semantics while this draws the FFXVI selection treatment.
class FFXVISelectableRow extends Control:
	var selected := false
	var hovered := false
	# Keep selection chrome quiet; row focus uses the gold keyline/underline, not
	# a floating cursor glyph that can be mistaken for a stray blue diamond.
	var cursor_visible := false
	var flare_visible := true
	var underline_only := false
	var frame_only := false
	var _target: Control
	var _flare: TextureRect

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		resized.connect(queue_redraw)
		if flare_visible and not underline_only:
			_flare = TextureRect.new()
			_flare.name = "SelectionFlare"
			_flare.texture = PPSUITheme.create_selection_flare_texture()
			_flare.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_flare.stretch_mode = TextureRect.STRETCH_SCALE
			_flare.anchor_left = 0.055
			_flare.anchor_right = 0.945
			_flare.anchor_top = 0.31
			_flare.anchor_bottom = 0.69
			_flare.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_flare.visible = false
			add_child(_flare)
		_sync_state()

	func bind_to(target: Control) -> void:
		_target = target
		if target == null:
			return
		if not target.focus_entered.is_connected(_sync_state):
			target.focus_entered.connect(_sync_state)
		if not target.focus_exited.is_connected(_sync_state):
			target.focus_exited.connect(_sync_state)
		if not target.mouse_entered.is_connected(_on_target_mouse_entered):
			target.mouse_entered.connect(_on_target_mouse_entered)
		if not target.mouse_exited.is_connected(_on_target_mouse_exited):
			target.mouse_exited.connect(_on_target_mouse_exited)
		_sync_state()

	func set_selected(value: bool) -> void:
		selected = value
		_sync_state()

	func set_hovered(value: bool) -> void:
		hovered = value
		_sync_state()

	func _on_target_mouse_entered() -> void:
		hovered = true
		_sync_state()

	func _on_target_mouse_exited() -> void:
		hovered = false
		_sync_state()

	func _sync_state() -> void:
		var target_active := is_instance_valid(_target) and _target.has_focus()
		var active := selected or hovered or target_active
		if is_instance_valid(_flare):
			_flare.visible = active and flare_visible and not underline_only
			_flare.modulate.a = 0.34 if selected or target_active else 0.22
		queue_redraw()

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var active := selected or hovered or (is_instance_valid(_target) and _target.has_focus())
		if underline_only:
			if active:
				draw_line(Vector2(11.0, size.y - 1.0),
					Vector2(size.x - 11.0, size.y - 1.0), FFXVI_GOLD, 1.0, true)
			return
		if frame_only:
			if not active:
				return
			var frame := _rounded_outline(Rect2(Vector2(0.75, 0.75),
				size - Vector2(1.5, 1.5)), 5.0)
			if frame.size() > 1:
				draw_polyline(frame, FFXVI_GOLD, 1.0, true)
			if cursor_visible:
				var center_y := size.y * 0.5
				var diamond := PackedVector2Array([
					Vector2(12.0, center_y), Vector2(18.0, center_y - 6.0),
					Vector2(24.0, center_y), Vector2(18.0, center_y + 6.0),
				])
				draw_colored_polygon(diamond, FFXVI_GOLD)
			return
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(FFXVI_OBSIDIAN.r, FFXVI_OBSIDIAN.g, FFXVI_OBSIDIAN.b, 0.62)
		plate.border_color = Color(1.0, 1.0, 1.0, 0.06)
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(5)
		plate.content_margin_left = 0.0
		plate.content_margin_right = 0.0
		plate.content_margin_top = 0.0
		plate.content_margin_bottom = 0.0
		draw_style_box(plate, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)))
		if active:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.10)
			glow.border_color = Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.26)
			glow.set_border_width_all(1)
			glow.set_corner_radius_all(4)
			glow.content_margin_left = 0.0
			glow.content_margin_right = 0.0
			glow.content_margin_top = 0.0
			glow.content_margin_bottom = 0.0
			draw_style_box(glow, Rect2(Vector2(4.0, 4.0), size - Vector2(8.0, 8.0)))
			var outline := _rounded_outline(Rect2(Vector2(1.25, 1.25),
				size - Vector2(2.5, 2.5)), 5.0)
			if outline.size() > 1:
				draw_polyline(outline, FFXVI_GOLD, 1.5, true)
			if cursor_visible:
				var center_y := size.y * 0.5
				draw_colored_polygon(PackedVector2Array([
					Vector2(11.0, center_y), Vector2(18.0, center_y - 6.0),
					Vector2(16.0, center_y), Vector2(18.0, center_y + 6.0),
				]), FFXVI_GOLD)
				draw_colored_polygon(PackedVector2Array([
					Vector2(19.0, center_y), Vector2(22.0, center_y - 3.0),
					Vector2(22.0, center_y + 3.0),
				]), FFXVI_IVORY)

	func _rounded_outline(rect: Rect2, radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var corners := [
			[Vector2(rect.position.x + r, rect.position.y + r), 180.0],
			[Vector2(rect.end.x - r, rect.position.y + r), 270.0],
			[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
			[Vector2(rect.position.x + r, rect.end.y - r), 90.0],
		]
		for corner in corners:
			var corner_center: Vector2 = corner[0]
			var start_angle := float(corner[1])
			for index in range(7):
				var angle := deg_to_rad(start_angle + 90.0 * float(index) / 6.0)
				points.append(corner_center + Vector2(cos(angle), sin(angle)) * r)
		points.append(points[0])
		return points


## Small non-Control draw layer: Container parents ignore it, so the gradient can
## sit between a PanelContainer's fill and its content without changing layout.
class LuminousSheen extends Node2D:
	var accent := COL_EMERALD
	var sheen_height := 18.0
	var _texture: GradientTexture2D

	func configure(tint: Color, height: float) -> void:
		accent = tint
		sheen_height = maxf(4.0, height)
		_texture = PPSUITheme.create_luminous_sheen_texture(accent)
		queue_redraw()

	func _ready() -> void:
		var target := get_parent() as Control
		if target != null and not target.resized.is_connected(queue_redraw):
			target.resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var target := get_parent() as Control
		if target == null or target.size.x <= 2.0 or target.size.y <= 1.0:
			return
		if _texture == null:
			_texture = PPSUITheme.create_luminous_sheen_texture(accent)
		var height := minf(sheen_height, target.size.y)
		draw_texture_rect(_texture, Rect2(Vector2(1.0, 1.0),
			Vector2(target.size.x - 2.0, height)), false)


## Tiny, script-drawn pharmaceutical forms used by both the formulary and stock
## inspector. This intentionally avoids imported textures and shader effects.
class DosageFormIllustration extends Control:
	var dosage_form := "tablet"
	var accent := COL_EMERALD
	var _plate_style: StyleBoxFlat
	var _sheen_texture: GradientTexture2D

	func configure(form: String, tint: Color = COL_EMERALD) -> void:
		dosage_form = form.to_lower().strip_edges()
		if not accent.is_equal_approx(tint):
			_sheen_texture = null
		accent = tint
		queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		queue_redraw()

	func _draw() -> void:
		if size.x <= 8.0 or size.y <= 8.0:
			return
		var plate := Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0)
		if _plate_style == null:
			_plate_style = PPSUITheme.create_luminous_inner_panel("subtle", 8)
		draw_style_box(_plate_style, plate)
		if _sheen_texture == null:
			_sheen_texture = PPSUITheme.create_luminous_sheen_texture(accent)
		var sheen := Rect2(2.0, 2.0, size.x - 4.0, maxf(3.0, size.y * 0.10))
		draw_texture_rect(_sheen_texture, sheen, false)
		if dosage_form.contains("inhaler") or dosage_form.contains("puffer") \
				or dosage_form.contains("aerosol"):
			_draw_inhaler()
		elif dosage_form.contains("capsule"):
			_draw_capsule()
		elif dosage_form.contains("tablet") or dosage_form.contains("caplet"):
			_draw_tablet()
		elif dosage_form.contains("sachet") or dosage_form.contains("oral rehydration"):
			_draw_sachet()
		elif dosage_form.contains("suspension") or dosage_form.contains("syrup") \
				or dosage_form.contains("liquid") or dosage_form.contains("solution") \
				or dosage_form.contains("drops"):
			_draw_bottle()
		else:
			_draw_blister()

	func _draw_capsule() -> void:
		var width := minf(size.x * 0.72, 56.0)
		var height := minf(size.y * 0.31, 21.0)
		var capsule := Rect2((size.x - width) * 0.5, (size.y - height) * 0.5,
			width, height)
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0.0, 0.0, 0.0, 0.42)
		shadow.set_corner_radius_all(roundi(height * 0.5))
		shadow.set_border_width_all(0)
		var shadow_rect := Rect2(capsule.position + Vector2(1.0, 2.0), capsule.size)
		draw_style_box(shadow, shadow_rect)
		var body := StyleBoxFlat.new()
		body.bg_color = Color(accent.r, accent.g, accent.b, 0.90)
		body.border_color = Color(0.91, 0.96, 0.92, 0.88)
		body.set_border_width_all(1)
		body.set_corner_radius_all(roundi(height * 0.5))
		draw_style_box(body, capsule)
		var seam_x := capsule.position.x + capsule.size.x * 0.51
		draw_line(Vector2(seam_x, capsule.position.y + 2.0),
			Vector2(seam_x, capsule.end.y - 2.0), Color(0.02, 0.07, 0.045, 0.86), 1.2, true)
		draw_line(Vector2(capsule.position.x + height * 0.55, capsule.position.y + 3.0),
			Vector2(capsule.end.x - height * 0.55, capsule.position.y + 3.0),
			Color(1.0, 1.0, 1.0, 0.36), 1.0, true)

	func _draw_tablet() -> void:
		var radius := minf(size.x, size.y) * 0.20
		var center := Vector2(size.x * 0.5, size.y * 0.51)
		draw_circle(center + Vector2(1.0, 2.0), radius + 1.0, Color(0.0, 0.0, 0.0, 0.38))
		draw_circle(center, radius, Color(accent.r, accent.g, accent.b, 0.92))
		draw_circle(center, radius - 3.0, Color(0.84, 0.91, 0.86, 0.12))
		draw_arc(center, radius - 1.0, 0.0, TAU, 32,
			Color(0.93, 0.98, 0.94, 0.82), 1.1, true)
		draw_line(Vector2(center.x - radius * 0.48, center.y),
			Vector2(center.x + radius * 0.48, center.y),
			Color(0.018, 0.09, 0.055, 0.88), 1.5, true)
		draw_circle(center + Vector2(-radius * 0.34, -radius * 0.40), 1.2,
			Color(1.0, 1.0, 1.0, 0.74))

	func _draw_bottle() -> void:
		var center_x := size.x * 0.5
		var body_width := minf(size.x * 0.48, 39.0)
		var body_height := size.y * 0.58
		var body := Rect2(center_x - body_width * 0.5, size.y * 0.30,
			body_width, body_height)
		var bottle := StyleBoxFlat.new()
		bottle.bg_color = Color(accent.r, accent.g, accent.b, 0.37)
		bottle.border_color = Color(0.91, 0.96, 0.92, 0.90)
		bottle.set_border_width_all(1)
		bottle.set_corner_radius_all(5)
		draw_style_box(bottle, body)
		var neck_width := body_width * 0.46
		var cap := Rect2(center_x - neck_width * 0.5, size.y * 0.19,
			neck_width, size.y * 0.13)
		draw_rect(cap, COL_GOLD, true)
		draw_rect(cap, Color(1.0, 0.94, 0.70, 0.90), false, 1.0, true)
		var label_rect := Rect2(center_x - body_width * 0.37, size.y * 0.48,
			body_width * 0.74, size.y * 0.23)
		draw_rect(label_rect, Color(0.91, 0.95, 0.90, 0.92), true)
		draw_line(Vector2(center_x - body_width * 0.24, size.y * 0.56),
			Vector2(center_x + body_width * 0.24, size.y * 0.56), accent, 1.3, true)
		draw_line(Vector2(center_x - body_width * 0.17, size.y * 0.63),
			Vector2(center_x + body_width * 0.17, size.y * 0.63),
			Color(accent.r, accent.g, accent.b, 0.55), 1.0, true)

	func _draw_inhaler() -> void:
		var center_x := size.x * 0.54
		var canister := Rect2(center_x - size.x * 0.17, size.y * 0.19,
			size.x * 0.34, size.y * 0.59)
		var metal := StyleBoxFlat.new()
		metal.bg_color = Color(0.79, 0.88, 0.82, 0.20)
		metal.border_color = Color(0.93, 0.97, 0.94, 0.88)
		metal.set_border_width_all(1)
		metal.set_corner_radius_all(roundi(size.x * 0.13))
		draw_style_box(metal, canister)
		draw_rect(Rect2(center_x - size.x * 0.19, size.y * 0.17,
			size.x * 0.38, size.y * 0.08), COL_GOLD, true)
		var mouthpiece := Rect2(center_x - size.x * 0.36, size.y * 0.68,
			size.x * 0.49, size.y * 0.17)
		var mouthpiece_style := StyleBoxFlat.new()
		mouthpiece_style.bg_color = Color(accent.r, accent.g, accent.b, 0.92)
		mouthpiece_style.border_color = Color(0.91, 0.96, 0.92, 0.74)
		mouthpiece_style.set_border_width_all(1)
		mouthpiece_style.set_corner_radius_all(4)
		draw_style_box(mouthpiece_style, mouthpiece)
		draw_line(Vector2(center_x, size.y * 0.28),
			Vector2(center_x, size.y * 0.60), Color(1.0, 1.0, 1.0, 0.56), 1.0, true)

	func _draw_sachet() -> void:
		var points := PackedVector2Array([
			Vector2(size.x * 0.27, size.y * 0.14), Vector2(size.x * 0.73, size.y * 0.14),
			Vector2(size.x * 0.80, size.y * 0.86), Vector2(size.x * 0.20, size.y * 0.86),
		])
		draw_colored_polygon(points, Color(accent.r, accent.g, accent.b, 0.27))
		draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]),
			Color(0.92, 0.97, 0.94, 0.88), 1.2, true)
		draw_line(Vector2(size.x * 0.31, size.y * 0.28), Vector2(size.x * 0.69, size.y * 0.28),
			COL_GOLD, 1.2, true)
		draw_line(Vector2(size.x * 0.33, size.y * 0.67), Vector2(size.x * 0.67, size.y * 0.67),
			Color(0.92, 0.97, 0.94, 0.62), 1.0, true)

	func _draw_blister() -> void:
		var pack := Rect2(size.x * 0.18, size.y * 0.17, size.x * 0.64, size.y * 0.66)
		draw_rect(pack, Color(0.79, 0.88, 0.82, 0.10), true)
		draw_rect(pack, Color(0.84, 0.94, 0.88, 0.66), false, 1.0, true)
		for row in 3:
			for column in 2:
				var center := Vector2(size.x * 0.37 + float(column) * size.x * 0.25,
					size.y * 0.31 + float(row) * size.y * 0.21)
				draw_circle(center, maxf(3.0, minf(size.x, size.y) * 0.07),
					Color(accent.r, accent.g, accent.b, 0.54))
				draw_circle(center, maxf(1.6, minf(size.x, size.y) * 0.035), COL_GOLD)


static func create_selection_flare_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.34, 0.50, 0.68, 0.84, 1.0])
	gradient.colors = PackedColorArray([
		Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.0),
		Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.035),
		Color(FFXVI_GOLD.r, FFXVI_GOLD.g, FFXVI_GOLD.b, 0.10),
		Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.25),
		Color(FFXVI_GOLD.r, FFXVI_GOLD.g, FFXVI_GOLD.b, 0.10),
		Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.035),
		Color(FFXVI_EMERALD.r, FFXVI_EMERALD.g, FFXVI_EMERALD.b, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 1
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func create_selectable_row_style(active: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(FFXVI_OBSIDIAN.r, FFXVI_OBSIDIAN.g, FFXVI_OBSIDIAN.b,
		0.82 if active else 0.62)
	style.border_color = FFXVI_GOLD if active else Color(1.0, 1.0, 1.0, 0.06)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.anti_aliasing = true
	return style


static func create_glass_panel(radius: int = 8, accent_top: bool = false) -> StyleBoxFlat:
	return create_pharmacy_glass_panel("emerald" if accent_top else "subtle", radius)


## Opaque enough for legible text over key art; all states stay on flat GL-safe
## StyleBoxFlat surfaces with crisp semantic borders.
static func create_luminous_panel(accent: String = "emerald", radius: int = 10) -> StyleBoxFlat:
	return _create_luminous_style(accent, radius, false)


## Recessed bento/card surface for content nested inside a luminous frame.
static func create_luminous_inner_panel(
		accent: String = "subtle",
		radius: int = 8
) -> StyleBoxFlat:
	return _create_luminous_style(accent, radius, true)


static func _create_luminous_style(accent: String, radius: int, inner: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_OBSIDIAN_RAISED if inner else COL_OBSIDIAN
	style.border_color = _luminous_accent(accent)
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0 if not inner else 10.0
	style.content_margin_right = 14.0 if not inner else 10.0
	style.content_margin_top = 11.0 if not inner else 8.0
	style.content_margin_bottom = 11.0 if not inner else 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	style.anti_aliasing = true
	return style


static func _luminous_accent(accent: String) -> Color:
	match accent.to_lower():
		"gold":
			return Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.86)
		"coral", "alert":
			return Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.84)
		"subtle", "muted":
			return Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.44)
		_:
			return Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.84)


static func create_luminous_sheen_texture(accent: Color = COL_EMERALD) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.34, 1.0])
	gradient.colors = PackedColorArray([
		Color(accent.r, accent.g, accent.b, 0.13),
		Color(accent.r, accent.g, accent.b, 0.035),
		Color(accent.r, accent.g, accent.b, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 24
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	return texture


static func add_luminous_sheen(
		target: Control,
		accent: Color = COL_EMERALD,
		height: float = 18.0
) -> Node2D:
	if target == null:
		return null
	var existing := target.get_node_or_null("PPSLuminousSheen") as LuminousSheen
	if existing != null:
		existing.configure(accent, height)
		return existing
	var sheen := LuminousSheen.new()
	sheen.name = "PPSLuminousSheen"
	target.add_child(sheen)
	target.move_child(sheen, 0)
	sheen.configure(accent, height)
	return sheen


static func create_dosage_form_illustration(
		form: String,
		accent: Color = COL_EMERALD
) -> Control:
	var illustration := DosageFormIllustration.new()
	illustration.configure(form, accent)
	return illustration


## Kept as a compatible alias for screens that already use the glass factory.
static func create_pharmacy_glass_panel(
		accent: String = "emerald",
		radius: int = 10
) -> StyleBoxFlat:
	var style := create_luminous_panel(accent, radius)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	return style


static func create_nav_button_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_BG_HOVER if active else Color(0.0, 0.0, 0.0, 0.0)
	style.set_corner_radius_all(6)
	style.set_border_width_all(1 if active else 0)
	style.border_width_left = 1 if active else 0
	style.border_color = COL_GOLD if active else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


static func create_tab_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.set_corner_radius_all(0)
	style.set_border_width_all(0)
	style.border_width_bottom = 1 if active else 0
	style.border_color = FFXVI_GOLD
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


static func create_keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.16, 0.15, 0.90)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


## Focusable difficulty tiles stay as a small, flat GL-friendly surface. The
## active variant uses a restrained gold keyline and soft StyleBox shadow rather
## than a screen-reading blur shader.
static func create_difficulty_card_style(selected: bool, hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_OBSIDIAN_RAISED if hovered else COL_OBSIDIAN
	style.border_color = COL_GOLD if selected else Color(COL_EMERALD, 0.48)
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.anti_aliasing = true
	style.shadow_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.18) \
		if selected else Color(0, 0, 0, 0)
	style.shadow_size = 7 if selected else 0
	style.shadow_offset = Vector2.ZERO
	return style


static func create_difficulty_modal_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.038, 0.031, 0.99)
	style.border_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.70)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.anti_aliasing = true
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 5)
	return style


static func create_difficulty_pill_style(accent: String = "emerald") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(6)
	style.set_border_width_all(1)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	match accent:
		"gold":
			style.bg_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.09)
			style.border_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.76)
		"muted":
			style.bg_color = Color(0.045, 0.075, 0.061, 0.92)
			style.border_color = Color(COL_TEXT_MUTED.r, COL_TEXT_MUTED.g, COL_TEXT_MUTED.b, 0.32)
		_:
			style.bg_color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.12)
			style.border_color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.75)
	return style


static func create_difficulty_cta_style(hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_EMERALD_DARK if not hovered else Color(0.04, 0.25, 0.14, 1.0)
	style.border_color = COL_GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	style.anti_aliasing = true
	return style
