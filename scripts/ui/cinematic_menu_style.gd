extends RefCounted
class_name CinematicMenuStyle
## Shared game-space styling for title, setup, settings, and information screens.

const INK := Color(0.012, 0.025, 0.023, 1.0)
const PANEL := Color(0.025, 0.055, 0.050, 0.94)
const PANEL_HOVER := Color(0.055, 0.095, 0.080, 0.98)
const GOLD := Color(0.94, 0.76, 0.30, 1.0)
const PAPER := Color(0.94, 0.95, 0.91, 1.0)
const MUTED := Color(0.70, 0.77, 0.72, 1.0)
const UiSettings := preload("res://scripts/ui/ui_settings.gd")


static func apply(root: Node) -> void:
	var audio_kit := root.get_node_or_null("AudioKit")
	for node in root.find_children("*", "Control", true, false):
		if node is Button:
			style_button(node as Button, audio_kit)
		elif node is PanelContainer:
			style_panel(node as PanelContainer)
		elif node is LineEdit:
			style_text_field(node as LineEdit)
		elif node is Label:
			var label := node as Label
			var title := label.name.ends_with("Title") or label.name in [
				"Title", "BrandName", "Name", "AudioTitle", "DisplayTitle",
				"ControlsTitle", "MenuTitle"]
			label.add_theme_color_override("font_color", GOLD if title else PAPER)
			if not title:
				label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.48))
				label.add_theme_constant_override("shadow_offset_x", 1)
				label.add_theme_constant_override("shadow_offset_y", 1)


static func fade_in(root: Control) -> void:
	if UiSettings.reduced_motion():
		return
	root.modulate.a = 0.0
	var tween := root.create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.28).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func transition_to(tree: SceneTree, scene_path: String) -> bool:
	var overlay := ColorRect.new()
	overlay.color = Color(0.008, 0.018, 0.016, 0.0)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	tree.root.add_child(overlay)
	if UiSettings.reduced_motion():
		overlay.color.a = 1.0
	else:
		var fade_out := tree.root.create_tween()
		fade_out.tween_property(overlay, "color:a", 1.0, 0.22)
		await fade_out.finished
	var result := tree.change_scene_to_file(scene_path)
	if result != OK:
		overlay.queue_free()
		push_error("CinematicMenuStyle: could not open scene %s (%s)" % [
			scene_path, error_string(result)])
		return false
	await tree.process_frame
	if UiSettings.reduced_motion():
		overlay.queue_free()
		return true
	var fade_in_tween := tree.root.create_tween()
	fade_in_tween.tween_property(overlay, "color:a", 0.0, 0.28).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await fade_in_tween.finished
	overlay.queue_free()
	return true


static func style_text_field(field: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.055, 0.050, 0.96)
	normal.border_color = Color(0.68, 0.78, 0.70, 0.42)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	field.add_theme_stylebox_override("normal", normal)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	field.add_theme_stylebox_override("focus", focus)
	field.add_theme_stylebox_override("read_only", normal)
	field.add_theme_color_override("font_color", PAPER)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	field.add_theme_color_override("font_selected_color", PAPER)
	field.add_theme_color_override("selection_color", Color(0.94, 0.76, 0.30, 0.35))
	field.add_theme_color_override("caret_color", GOLD)
	field.add_theme_color_override("clear_button_color", PAPER)
	field.add_theme_color_override("clear_button_color_pressed", GOLD)
	field.add_theme_font_size_override("font_size", 16)
	field.custom_minimum_size.y = maxf(field.custom_minimum_size.y, 44.0)


static func style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(0.68, 0.78, 0.70, 0.36)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.anti_aliasing = true
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	style.shadow_size = 12
	style.shadow_color = Color(0, 0, 0, 0.34)
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)


## Reference-style menu rows have no card fill. The gold keyline and label
## travel with focus instead of leaving a permanent highlighted button.
static func style_reference_row(button: Button) -> void:
	_reset_button_transform(button)
	var transparent := StyleBoxFlat.new()
	transparent.bg_color = Color(0, 0, 0, 0)
	transparent.set_border_width_all(0)
	transparent.content_margin_left = 10
	transparent.content_margin_right = 10
	transparent.content_margin_top = 8
	transparent.content_margin_bottom = 8
	var hover := transparent.duplicate()
	hover.border_color = Color(0.94, 0.76, 0.30, 0.70)
	hover.border_width_bottom = 1
	var focus := transparent.duplicate()
	focus.border_color = Color(0.94, 0.76, 0.30, 1.0)
	focus.border_width_bottom = 2
	button.add_theme_stylebox_override("normal", transparent)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", focus)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", transparent)
	button.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.94, 0.76, 0.30, 1.0))
	button.add_theme_color_override("font_focus_color", Color(0.94, 0.76, 0.30, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.70, 0.77, 0.72, 0.90))
	button.add_theme_color_override("font_outline_color", Color(0.01, 0.025, 0.022, 0.85))
	button.add_theme_constant_override("outline_size", 1)


static func style_button(button: Button, audio_kit: Node = null) -> void:
	_reset_button_transform(button)
	# No action carries a solid gold plate. A full gold face on one row is not an
	# emphasis — it is a second selection marker that never moves, so the menu
	# shows "gold on PLAY" and "gold on the arrow keys" at the same time. The
	# gold travels instead: the keyline thickens and the label warms up only on
	# the control that currently holds the selection.
	button.add_theme_stylebox_override("normal", _button_box(
		PANEL, Color(0.78, 0.62, 0.25, 0.42)))
	button.add_theme_stylebox_override("hover", _button_box(
		PANEL_HOVER, Color(0.98, 0.81, 0.35, 0.92), 2, true))
	button.add_theme_stylebox_override("pressed", _button_box(
		Color(0.10, 0.14, 0.11, 0.98), Color(1.0, 0.91, 0.60, 1.0), 2, true))
	button.add_theme_stylebox_override("focus", _button_box(
		PANEL_HOVER, GOLD, 3, true))
	button.add_theme_stylebox_override("disabled", _button_box(
		Color(0.03, 0.05, 0.045, 0.88), Color(0.45, 0.50, 0.46, 0.30)))
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.45))
	button.add_theme_font_size_override("font_size", 17)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	button.add_theme_constant_override("h_separation", 14)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wire_button_feedback(button, audio_kit)


static func _wire_button_feedback(button: Button, audio_kit: Node) -> void:
	if button.has_meta("pps_menu_feedback_wired"):
		return
	button.set_meta("pps_menu_feedback_wired", true)
	button.mouse_entered.connect(_focus_on_pointer.bind(button))
	if audio_kit != null:
		button.mouse_entered.connect(_play_hover.bind(audio_kit))
		button.pressed.connect(_play_click.bind(audio_kit, button))


## Pointer and keyboard share one selection cursor: hovering takes focus, so the
## gold keyline is never drawn on two rows at once.
static func _focus_on_pointer(button: Button) -> void:
	if not is_instance_valid(button) or button.focus_mode == Control.FOCUS_NONE:
		return
	# A disabled row must never wear the selection: the gold keyline says "this is
	# the action Enter will take", and hovering a greyed-out entry is not that.
	if button.disabled:
		return
	if button.has_focus():
		return
	button.grab_focus()


static func _play_hover(audio_kit: Node) -> void:
	if is_instance_valid(audio_kit):
		audio_kit.call("play", "ui_hover")


static func _play_click(audio_kit: Node, button: Button) -> void:
	if not is_instance_valid(audio_kit):
		return
	var key := "ui_back" if button.name == "Back" else "ui_confirm"
	audio_kit.call("play", key)


static func _reset_button_transform(button: Button) -> void:
	# Selection is communicated by the keyline and label colour only. Scaling a
	# Container child makes its text and hit area appear to jump between rows.
	button.scale = Vector2.ONE
	button.pivot_offset = Vector2.ZERO


static func _button_box(fill: Color, edge: Color, border_width: int = 1,
		glow: bool = false) -> StyleBoxFlat:
	# One radius for every state: a thicker border must not resize the plate, or
	# the row would jump as the selection moves onto it.
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.anti_aliasing = true
	style.shadow_size = 12 if glow else 7
	style.shadow_color = (Color(0.73, 0.47, 0.11, 0.30) if glow
		else Color(0, 0, 0, 0.24))
	style.shadow_offset = Vector2(0, 2)
	return style
