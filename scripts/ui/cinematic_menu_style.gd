extends RefCounted
class_name CinematicMenuStyle
## Shared in-game styling for title, setup, and options screens.

const INK := Color(0.012, 0.025, 0.023, 0.94)
const PANEL := Color(0.025, 0.055, 0.050, 0.90)
const PANEL_HOVER := Color(0.055, 0.095, 0.080, 0.98)
const GOLD := Color(0.94, 0.76, 0.30, 1.0)
const PAPER := Color(0.94, 0.95, 0.91, 1.0)
const MUTED := Color(0.70, 0.77, 0.72, 1.0)


static func apply(root: Node) -> void:
	for node in root.find_children("*", "Control", true, false):
		if node is Button:
			style_button(node as Button)
		elif node is PanelContainer:
			style_panel(node as PanelContainer)
		elif node is Label:
			var label := node as Label
			var title := label.name in ["Title", "BrandName", "Name", "AudioTitle",
				"DisplayTitle", "ControlsTitle", "MenuTitle"]
			label.add_theme_color_override("font_color", GOLD if title else PAPER)
			if not title:
				label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
				label.add_theme_constant_override("shadow_offset_x", 1)
				label.add_theme_constant_override("shadow_offset_y", 1)


static func fade_in(root: Control) -> void:
	if UiSettings.reduced_motion():
		return
	root.modulate.a = 0.0
	var tween := root.create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.28).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func transition_to(tree: SceneTree, scene_path: String) -> void:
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
		return
	await tree.process_frame
	if UiSettings.reduced_motion():
		overlay.queue_free()
		return
	var fade_in_tween := tree.root.create_tween()
	fade_in_tween.tween_property(overlay, "color:a", 0.0, 0.28).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await fade_in_tween.finished
	overlay.queue_free()


static func style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(0.68, 0.71, 0.61, 0.28)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)


static func style_button(button: Button, primary: bool = false) -> void:
	var normal := _button_box(GOLD if primary else PANEL,
		GOLD if primary else Color(0.68, 0.71, 0.61, 0.30))
	var hover := _button_box(Color(1.0, 0.84, 0.44, 1.0) if primary else
		Color(0.13, 0.16, 0.11, 0.98), GOLD)
	var pressed := _button_box(GOLD, GOLD)
	var focus := _button_box(GOLD if primary else Color(0.06, 0.10, 0.08, 0.98), GOLD)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", _button_box(Color(0.03, 0.05, 0.045, 0.75),
		Color(0.45, 0.50, 0.46, 0.20)))
	button.add_theme_color_override("font_color", INK if primary else PAPER)
	button.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.45))
	button.add_theme_font_size_override("font_size", 16)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	button.add_theme_constant_override("h_separation", 14)


static func _button_box(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


const UiSettings := preload("res://scripts/ui/ui_settings.gd")
