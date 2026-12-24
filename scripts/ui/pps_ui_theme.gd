class_name PPSUITheme
extends RefCounted
## Small, reusable style factories for the PPS glass-and-emerald menu language.
## Each call returns a new StyleBoxFlat so state overrides never mutate one another.

const PHARMACY_TOKENS := preload("res://theme/tokens.tres")
const COL_BG_GLASS := Color(0.05, 0.08, 0.07, 0.82)
const COL_BG_HOVER := Color(0.08, 0.16, 0.12, 0.92)
const COL_BORDER_SUBTLE := Color(1.0, 1.0, 1.0, 0.22)
const COL_EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0) # #21B873
const COL_GOLD := Color(0.878431, 0.729412, 0.258824, 1.0) # #E0BA42
const COL_TEXT_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const COL_TEXT_MUTED := Color(0.66, 0.72, 0.70, 1.0)
const COL_INK := Color(0.02, 0.035, 0.03, 1.0)
const COL_OBSIDIAN := Color(0.012, 0.027, 0.023, 0.98)
const COL_OBSIDIAN_RAISED := Color(0.025, 0.064, 0.048, 0.98)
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
	var cursor_visible := true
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


## Duplicate the authored Theme resource so per-control state changes never
## mutate the shared token. The fill and 1 px border stay lightweight on GL.
static func create_pharmacy_glass_panel(
		accent: String = "emerald",
		radius: int = 10
) -> StyleBoxFlat:
	var style_name := "pharmacy_glass_gold" if accent == "gold" else "pharmacy_glass"
	var resource := PHARMACY_TOKENS.get_stylebox(style_name, "PanelContainer")
	var style: StyleBoxFlat
	if resource is StyleBoxFlat:
		style = (resource as StyleBoxFlat).duplicate(true) as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
	style.bg_color = COL_BG_GLASS
	style.set_border_width_all(1)
	match accent:
		"emerald":
			style.border_color = COL_EMERALD
		"gold":
			style.border_color = COL_GOLD
		_:
			style.border_color = COL_BORDER_SUBTLE
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	style.anti_aliasing = true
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
	style.shadow_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.18) if selected else Color(0, 0, 0, 0)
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
