extends Button
class_name CareerHeroCard
## Standalone career launch card. The outer button preserves the dashboard's
## card-click contract; the embedded CTA is independently keyboard/clickable.

signal card_clicked(card_id: String)

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

const HERO_FILL := Color(0.04, 0.09, 0.07, 0.94)
const HERO_BORDER := Color(0.88, 0.73, 0.26, 0.75)
const HERO_GOLD := Color("#E0BA42")
const HERO_EMERALD := Color("#21B873")
const HERO_TEXT := Color("#F3F6F1")
const HERO_MUTED := Color("#A9B8AF")
const CTA_FILL := Color(0.11, 0.58, 0.37, 0.95)


class HeroArtwork extends Control:
	var _sheen: GradientTexture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([
			Color(0.13, 0.72, 0.45, 0.14),
			Color(0.13, 0.72, 0.45, 0.0),
		])
		gradient.offsets = PackedFloat32Array([0.0, 1.0])
		_sheen = GradientTexture2D.new()
		_sheen.gradient = gradient
		_sheen.width = 256
		_sheen.height = 160
		_sheen.fill_from = Vector2(0.0, 1.0)
		_sheen.fill_to = Vector2(1.0, 0.0)
		queue_redraw()

	func _draw() -> void:
		if _sheen != null:
			draw_texture_rect(_sheen, Rect2(Vector2.ZERO, size), false)
		_draw_pharmacy_watermark()

	func _draw_pharmacy_watermark() -> void:
		var mark_color := Color(0.13, 0.72, 0.45, 0.08)
		var center := Vector2(size.x - 78.0, size.y * 0.47)
		draw_rect(Rect2(center - Vector2(7.0, 39.0), Vector2(14.0, 78.0)), mark_color)
		draw_rect(Rect2(center - Vector2(39.0, 7.0), Vector2(78.0, 14.0)), mark_color)

		# A restrained geometric Rx mark sits beneath the cross, on the card's
		# right side, and stays independent of fonts and external image assets.
		var rx_color := mark_color
		var origin := Vector2(size.x - 112.0, size.y * 0.64)
		var stroke := 3.0
		draw_line(origin, origin + Vector2(0.0, 24.0), rx_color, stroke, true)
		draw_line(origin, origin + Vector2(13.0, 0.0), rx_color, stroke, true)
		draw_line(origin + Vector2(13.0, 0.0), origin + Vector2(18.0, 4.0),
			rx_color, stroke, true)
		draw_line(origin + Vector2(18.0, 4.0), origin + Vector2(18.0, 8.0),
			rx_color, stroke, true)
		draw_line(origin + Vector2(18.0, 8.0), origin + Vector2(13.0, 12.0),
			rx_color, stroke, true)
		draw_line(origin + Vector2(13.0, 12.0), origin, rx_color, stroke, true)
		draw_line(origin + Vector2(8.0, 12.0), origin + Vector2(19.0, 24.0),
			rx_color, stroke, true)
		var x_origin := origin + Vector2(25.0, 12.0)
		draw_line(x_origin, x_origin + Vector2(12.0, 12.0), rx_color, stroke, true)
		draw_line(x_origin + Vector2(12.0, 0.0), x_origin + Vector2(0.0, 12.0),
			rx_color, stroke, true)


class PlayTriangle extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(14.0, 14.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center_y := size.y * 0.5
		var points := PackedVector2Array([
			Vector2(3.0, center_y - 6.0),
			Vector2(3.0, center_y + 6.0),
			Vector2(13.0, center_y),
		])
		draw_colored_polygon(points, HERO_TEXT)


var _status_dot: Label
var _day_badge: PanelContainer
var _day_label: Label
var _title_label: Label
var _subtitle_label: Label
var _launch_button: Button
var _launch_plate: PanelContainer
var _launch_sheen: TextureRect
var _launch_chevron: Label
var _bold_font_variation: FontVariation
var _pulse_tween: Tween
var _scale_tween: Tween
var _chevron_tween: Tween
var _is_active := false


func setup_hero() -> void:
	name = "CareerHeroCard"
	text = ""
	tooltip_text = ""
	custom_minimum_size = Vector2(360.0, 166.0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	_build_content()


func _ready() -> void:
	pressed.connect(_emit_launch_requested)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_sync_active_state)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_sync_active_state)
	resized.connect(_update_pivot)
	resized.connect(queue_redraw)
	_launch_button.pressed.connect(_emit_launch_requested)
	_launch_button.mouse_entered.connect(_sync_active_state)
	_launch_button.mouse_exited.connect(_sync_active_state)
	_launch_button.focus_entered.connect(_on_focus_entered)
	_launch_button.focus_exited.connect(_sync_active_state)
	_update_pivot()
	reapply_hero_style()
	_start_status_pulse()


func reapply_hero_style() -> void:
	_bold_font_variation = FontVariation.new()
	_bold_font_variation.base_font = get_theme_default_font()
	if _bold_font_variation.base_font == null:
		_bold_font_variation.base_font = ThemeDB.fallback_font
	_bold_font_variation.variation_embolden = 0.3
	var normal := _frame_style(_is_active)
	var active := _frame_style(true)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", active.duplicate(true))
	add_theme_stylebox_override("pressed", active.duplicate(true))
	add_theme_stylebox_override("focus", active.duplicate(true))
	add_theme_stylebox_override("disabled", normal.duplicate(true))
	add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	if is_instance_valid(_launch_button):
		_launch_button.custom_minimum_size.y = 38.0
		var empty_style := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			_launch_button.add_theme_stylebox_override(state, empty_style)
		_launch_button.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
		_launch_button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
		_launch_button.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
		_launch_button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	if is_instance_valid(_launch_plate):
		_launch_plate.add_theme_stylebox_override("panel", _cta_style(_is_active))
	if is_instance_valid(_launch_sheen):
		_launch_sheen.texture = _make_cta_gradient()
	if is_instance_valid(_status_dot):
		_status_dot.add_theme_font_size_override("font_size", 9)
		_status_dot.add_theme_color_override("font_color", HERO_EMERALD)
	if is_instance_valid(_status_label()):
		_status_label().add_theme_font_override("font", _bold_font_variation)
		_status_label().add_theme_font_size_override("font_size", 11)
		_status_label().add_theme_color_override("font_color", HERO_EMERALD)
		_status_label().add_theme_constant_override("font_spacing", 1)
	if is_instance_valid(_day_badge):
		_day_badge.add_theme_stylebox_override("panel", _day_pill_style())
	if is_instance_valid(_day_label):
		_day_label.add_theme_font_override("font", _bold_font_variation)
		_day_label.add_theme_font_size_override("font_size", 10)
		_day_label.add_theme_color_override("font_color", HERO_GOLD)
	if is_instance_valid(_title_label):
		_title_label.add_theme_font_size_override("font_size", 21)
		_title_label.add_theme_color_override("font_color", HERO_TEXT)
		_title_label.add_theme_constant_override("outline_size", 1)
		_title_label.add_theme_color_override("font_outline_color", HERO_TEXT)
	if is_instance_valid(_subtitle_label):
		_subtitle_label.add_theme_font_size_override("font_size", 12)
		_subtitle_label.add_theme_color_override("font_color", HERO_MUTED)
	if is_instance_valid(_launch_chevron):
		_launch_chevron.add_theme_font_size_override("font_size", 18)
		_launch_chevron.add_theme_color_override("font_color", HERO_GOLD)
	var cta_label := find_child("LaunchLabel", true, false) as Label
	if cta_label != null:
		cta_label.add_theme_font_size_override("font_size", 12)
		cta_label.add_theme_color_override("font_color", HERO_TEXT)
		cta_label.add_theme_constant_override("outline_size", 1)
		cta_label.add_theme_color_override("font_outline_color", HERO_TEXT)
	var keycap := find_child("EnterKeycap", true, false) as PanelContainer
	if keycap != null:
		keycap.add_theme_stylebox_override("panel", _keycap_style())
	var key_label := find_child("EnterKeyLabel", true, false) as Label
	if key_label != null:
		key_label.add_theme_font_size_override("font_size", 8)
		key_label.add_theme_color_override("font_color", HERO_MUTED)
	queue_redraw()


func update_career_progress(shift_day: int, shifts_completed: int, has_saved_progress: bool) -> void:
	if not is_instance_valid(_day_label):
		return
	_day_label.text = "DAY %02d • %d SHIFTS" % [maxi(1, shift_day), maxi(0, shifts_completed)]
	if is_instance_valid(_title_label):
		_title_label.text = "Continue Practice" if has_saved_progress else "Start Shift Rotation"


func _build_content() -> void:
	var art := HeroArtwork.new()
	art.name = "HeroArtworkLayer"
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 2.0
	art.offset_top = 6.0
	art.offset_right = -2.0
	art.offset_bottom = -2.0
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)

	var content := VBoxContainer.new()
	content.name = "CareerHeroContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 16.0
	content.offset_top = 8.0
	content.offset_right = -16.0
	content.offset_bottom = -8.0
	content.add_theme_constant_override("separation", 8)
	content.clip_contents = true
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)

	content.add_child(_build_status_row())

	var copy := VBoxContainer.new()
	copy.name = "CareerHeroCopy"
	copy.add_theme_constant_override("separation", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(copy)
	_title_label = Label.new()
	_title_label.name = "CareerHeroTitle"
	_title_label.text = "Start Shift Rotation"
	_title_label.add_theme_font_size_override("font_size", 21)
	_title_label.add_theme_color_override("font_color", HERO_TEXT)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(_title_label)
	_subtitle_label = Label.new()
	_subtitle_label.name = "CareerHeroSubtitle"
	_subtitle_label.text = "Community Outpatient Counter • Verify & counsel patients"
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", HERO_MUTED)
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(_subtitle_label)

	content.add_child(_build_launch_cta())


func _build_status_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "CareerHeroStatusRow"
	row.custom_minimum_size.y = 26.0
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dot = Label.new()
	_status_dot.name = "CareerShiftStatusDot"
	_status_dot.text = "●"
	_status_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_dot.add_theme_font_size_override("font_size", 9)
	_status_dot.add_theme_color_override("font_color", HERO_EMERALD)
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_status_dot)
	var status := Label.new()
	status.name = "CareerShiftStatusLabel"
	status.text = "CAREER SHIFT"
	status.add_theme_font_size_override("font_size", 11)
	status.add_theme_color_override("font_color", HERO_EMERALD)
	status.add_theme_constant_override("font_spacing", 1)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(status)

	_day_badge = PanelContainer.new()
	_day_badge.name = "CareerShiftDayBadge"
	_day_badge.custom_minimum_size = Vector2(148.0, 26.0)
	_day_badge.add_theme_stylebox_override("panel", _day_pill_style())
	row.add_child(_day_badge)
	_day_label = Label.new()
	_day_label.name = "CareerShiftDayLabel"
	_day_label.text = "DAY 01 • 0 SHIFTS"
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_day_label.add_theme_font_size_override("font_size", 10)
	_day_label.add_theme_color_override("font_color", HERO_GOLD)
	_day_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day_badge.add_child(_day_label)
	return row


func _build_launch_cta() -> Button:
	_launch_button = Button.new()
	_launch_button.name = "LaunchCTA"
	_launch_button.text = ""
	_launch_button.tooltip_text = ""
	_launch_button.custom_minimum_size = Vector2(0.0, 38.0)
	_launch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch_button.focus_mode = Control.FOCUS_ALL
	_launch_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_launch_button.clip_contents = true
	_launch_button.add_theme_font_size_override("font_size", 12)

	var empty_style := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_launch_button.add_theme_stylebox_override(state, empty_style)

	_launch_plate = PanelContainer.new()
	_launch_plate.name = "LaunchCTAPlate"
	_launch_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_launch_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch_plate.add_theme_stylebox_override("panel", _cta_style(false))
	_launch_button.add_child(_launch_plate)

	_launch_sheen = TextureRect.new()
	_launch_sheen.name = "LaunchCTAGradient"
	_launch_sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_launch_sheen.offset_left = 2.0
	_launch_sheen.offset_top = 5.0
	_launch_sheen.offset_right = -2.0
	_launch_sheen.offset_bottom = -5.0
	_launch_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch_sheen.texture = _make_cta_gradient()
	_launch_sheen.stretch_mode = TextureRect.STRETCH_SCALE
	_launch_button.add_child(_launch_sheen)

	var content := HBoxContainer.new()
	content.name = "LaunchCTAContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 14.0
	content.offset_top = 3.0
	content.offset_right = -14.0
	content.offset_bottom = -3.0
	content.add_theme_constant_override("separation", 8)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch_button.add_child(content)

	var play := PlayTriangle.new()
	play.name = "LaunchPlayIcon"
	content.add_child(play)
	var label := Label.new()
	label.name = "LaunchLabel"
	label.text = "ENTER PHARMACY FLOOR"
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", HERO_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)

	var keycap := PanelContainer.new()
	keycap.name = "EnterKeycap"
	keycap.custom_minimum_size = Vector2(49.0, 22.0)
	keycap.add_theme_stylebox_override("panel", _keycap_style())
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(keycap)
	var key_label := Label.new()
	key_label.name = "EnterKeyLabel"
	key_label.text = "[ENTER]"
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_label.add_theme_font_size_override("font_size", 8)
	key_label.add_theme_color_override("font_color", HERO_MUTED)
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_child(key_label)

	var arrow_dock := Control.new()
	arrow_dock.name = "LaunchChevronDock"
	arrow_dock.custom_minimum_size = Vector2(16.0, 24.0)
	arrow_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(arrow_dock)
	_launch_chevron = Label.new()
	_launch_chevron.name = "LaunchChevron"
	_launch_chevron.text = ">"
	_launch_chevron.position = Vector2.ZERO
	_launch_chevron.size = Vector2(14.0, 24.0)
	_launch_chevron.add_theme_font_size_override("font_size", 18)
	_launch_chevron.add_theme_color_override("font_color", HERO_GOLD)
	_launch_chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_launch_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_dock.add_child(_launch_chevron)
	return _launch_button


func _make_cta_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([
		Color(HERO_EMERALD.r, HERO_EMERALD.g, HERO_EMERALD.b, 0.0),
		Color(HERO_GOLD.r, HERO_GOLD.g, HERO_GOLD.b, 0.24),
	])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 64
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(1.0, 0.0)
	return texture


func _frame_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = HERO_FILL
	style.set_border_width_all(2)
	style.border_color = HERO_GOLD if active else HERO_BORDER
	style.set_corner_radius_all(12)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_color = Color(HERO_EMERALD.r, HERO_EMERALD.g, HERO_EMERALD.b,
		0.30 if active else 0.18)
	style.shadow_size = 11 if active else 8
	style.shadow_offset = Vector2(0.0, 5.0)
	style.anti_aliasing = true
	return style


func _cta_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.64, 0.42, 0.98) if active else CTA_FILL
	style.border_color = HERO_GOLD.lightened(0.12) if active else HERO_GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _day_pill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(HERO_GOLD.r, HERO_GOLD.g, HERO_GOLD.b, 0.12)
	style.border_color = Color(HERO_BORDER.r, HERO_BORDER.g, HERO_BORDER.b, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.045, 0.82)
	style.border_color = Color(0.83, 0.90, 0.86, 0.28)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _status_label() -> Label:
	return find_child("CareerShiftStatusLabel", true, false) as Label


func _start_status_pulse() -> void:
	if _status_dot == null:
		return
	if UiSettings.reduced_motion():
		_status_dot.modulate.a = 1.0
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(_status_dot, "modulate:a", 0.46, 0.72)
	_pulse_tween.tween_property(_status_dot, "modulate:a", 1.0, 0.72)


func _on_mouse_entered() -> void:
	_set_active(true)
	if focus_mode != Control.FOCUS_NONE:
		grab_focus()


func _on_focus_entered() -> void:
	_set_active(true)


func _sync_active_state() -> void:
	var pointer_inside := get_global_rect().has_point(get_global_mouse_position())
	var cta_focused := is_instance_valid(_launch_button) and _launch_button.has_focus()
	_set_active(has_focus() or cta_focused or pointer_inside)


func _set_active(active: bool) -> void:
	if _is_active == active:
		return
	_is_active = active
	_apply_frame_styles()
	if is_instance_valid(_launch_plate):
		_launch_plate.add_theme_stylebox_override("panel", _cta_style(active))
	_animate_chevron(active)
	if UiSettings.reduced_motion():
		scale = Vector2.ONE
	else:
		if _scale_tween != null and _scale_tween.is_running():
			_scale_tween.kill()
		_scale_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_scale_tween.tween_property(self, "scale", Vector2.ONE * (1.028 if active else 1.0), 0.15)
	if active:
		_play_ui("ui_hover")


func _apply_frame_styles() -> void:
	var normal := _frame_style(_is_active)
	var focused := _frame_style(true)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", focused.duplicate(true))
	add_theme_stylebox_override("pressed", focused.duplicate(true))
	add_theme_stylebox_override("focus", focused.duplicate(true))
	add_theme_stylebox_override("disabled", normal.duplicate(true))


func _animate_chevron(active: bool) -> void:
	if not is_instance_valid(_launch_chevron):
		return
	if _chevron_tween != null and _chevron_tween.is_running():
		_chevron_tween.kill()
	if UiSettings.reduced_motion():
		_launch_chevron.position.x = 4.0 if active else 0.0
		return
	_chevron_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chevron_tween.tween_property(_launch_chevron, "position:x", 4.0 if active else 0.0, 0.15)


func _emit_launch_requested() -> void:
	_play_ui("ui_click")
	card_clicked.emit("career_shift")


func _play_ui(cue: String) -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if audio_manager == null:
		audio_manager = get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue)


func _update_pivot() -> void:
	pivot_offset = size * 0.5


func _draw() -> void:
	var inset := 13.0
	var width := maxf(0.0, size.x - inset * 2.0)
	var segments := 48
	for index in segments:
		var start_x := inset + width * float(index) / float(segments)
		var end_x := inset + width * float(index + 1) / float(segments)
		var accent := HERO_EMERALD.lerp(HERO_GOLD, float(index) / float(segments - 1))
		draw_rect(Rect2(start_x, 1.0, end_x - start_x + 0.75, 4.0), accent)


func _exit_tree() -> void:
	for tween in [_pulse_tween, _scale_tween, _chevron_tween]:
		if tween != null and tween.is_running():
			tween.kill()
