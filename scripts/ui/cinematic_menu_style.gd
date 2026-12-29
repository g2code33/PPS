extends RefCounted
class_name CinematicMenuStyle
## Shared game-space styling for title, setup, settings, and information screens.

const INK := Color(0.009, 0.024, 0.019, 1.0)
const GLASS := Color(0.016, 0.038, 0.029, 0.95)
const PANEL := Color(0.016, 0.038, 0.029, 0.95)
const PANEL_HOVER := Color(0.035, 0.12, 0.076, 0.98)
const GOLD := Color(0.878431, 0.729412, 0.258824, 1.0)
const TEAL := Color(0.129412, 0.721569, 0.45098, 1.0)
const BORDER := Color(0.129412, 0.721569, 0.45098, 0.42)
const PAPER := Color(0.96, 0.97, 0.97, 1.0)
const MUTED := Color(0.72, 0.78, 0.75, 1.0)
const NAV_GOLD := Color("#E0BA42")
const NAV_EMERALD := Color("#21B873")
const NAV_PAPER := Color("#F5F7F3")
const NAV_MUTED := Color("#A8B5AF")
const NAV_TEXT_SHADOW := Color(0.0, 0.0, 0.0, 0.78)
const NAV_PILL_NAME := "PPSNavigationPill"
const NAV_REFERENCE_TWEEN_DURATION := 0.12
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const TRANSITION_LOGO := preload("res://assets/ui/PPS_OFFICIAL_LOGO_PRIMARY.png")


static func apply(root: Node) -> void:
	var audio_kit := root.get_node_or_null("AudioKit")
	for node in root.find_children("*", "Control", true, false):
		if node is Button:
			style_button(node as Button, audio_kit)
		elif node is Slider:
			style_slider(node as Slider)
		elif node is PanelContainer:
			style_panel(node as PanelContainer)
		elif node is LineEdit:
			style_text_field(node as LineEdit)
		elif node is RichTextLabel:
			var rich_text := node as RichTextLabel
			rich_text.add_theme_color_override("default_color", PAPER)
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
	tween.tween_property(root, "modulate:a", 1.0, 0.18).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _set_outgoing_backdrop_motion(scene: Node, enabled: bool) -> void:
	if scene == null or not is_instance_valid(scene):
		return
	for backdrop in scene.find_children("CinematicBackdrop", "", true, false):
		if backdrop.has_method("set_motion_enabled"):
			backdrop.call("set_motion_enabled", enabled)


static func transition_to(tree: SceneTree, scene_path: String) -> bool:
	# Load first. A synchronous scene load must never leave the old screen under a
	# featureless dark rectangle while the target is still being prepared.
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("CinematicMenuStyle: could not load scene %s" % scene_path)
		return false
	if UiSettings.reduced_motion():
		var reduced_result := tree.change_scene_to_packed(packed)
		if reduced_result != OK:
			push_error("CinematicMenuStyle: could not open scene %s (%s)" % [
				scene_path, error_string(reduced_result)])
			return false
		return true

	# A CanvasLayer keeps the branded overlay above the incoming scene. The old
	# transition was only a ColorRect: once it reached full opacity it looked like
	# a blank dark screen, even though the new scene was ready underneath.
	var layer := CanvasLayer.new()
	layer.name = "PPS Scene Transition"
	layer.layer = 100
	tree.root.add_child(layer)
	var overlay := Control.new()
	overlay.name = "Transition"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(INK.r, INK.g, INK.b, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var brand := Control.new()
	brand.name = "Brand"
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.anchor_left = 0.5
	brand.anchor_right = 0.5
	brand.anchor_top = 0.5
	brand.anchor_bottom = 0.5
	brand.offset_left = -220.0
	brand.offset_right = 220.0
	brand.offset_top = -170.0
	brand.offset_bottom = 170.0
	brand.pivot_offset = Vector2(220.0, 170.0)
	brand.modulate.a = 0.0
	var viewport_size := tree.root.size
	var brand_scale := clampf(minf(viewport_size.x / 900.0, viewport_size.y / 500.0),
		0.65, 1.0)
	if is_zero_approx(brand_scale):
		brand_scale = 1.0
	brand.scale = Vector2.ONE * brand_scale * 0.88
	overlay.add_child(brand)

	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = TRANSITION_LOGO
	# Set the expand mode before the rectangle. Changing it afterwards makes a
	# TextureRect snap back to the source image's native pixel size.
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(20.0, 0.0)
	logo.size = Vector2(400.0, 260.0)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_child(logo)
	logo.size = Vector2(400.0, 260.0)

	var caption := Label.new()
	caption.name = "Caption"
	caption.text = "ENTERING THE PRACTICE"
	caption.position = Vector2(0.0, 270.0)
	caption.size = Vector2(440.0, 28.0)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", GOLD)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_child(caption)

	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = GOLD
	rule.position = Vector2(170.0, 310.0)
	rule.size = Vector2(100.0, 3.0)
	rule.pivot_offset = Vector2(50.0, 1.5)
	rule.scale = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_child(rule)

	# The logo, caption and rule move together; there is no arbitrary hold on a
	# black frame. The scene change happens while this branded motion is visible.
	var enter := overlay.create_tween()
	enter.set_parallel(true)
	enter.tween_property(shade, "color:a", 1.0, 0.12)
	enter.tween_property(brand, "modulate:a", 1.0, 0.18)
	enter.tween_property(brand, "scale", Vector2.ONE * brand_scale, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	enter.tween_property(rule, "scale:x", 1.0, 0.22).set_delay(0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await enter.finished

	# The old scene can remain alive for the deferred scene swap. Stop its
	# backdrop clock before the new scene arrives so two animated images can
	# never be presented together during the handoff.
	var outgoing_scene := tree.current_scene
	_set_outgoing_backdrop_motion(outgoing_scene, false)
	var result := tree.change_scene_to_packed(packed)
	if result != OK:
		_set_outgoing_backdrop_motion(outgoing_scene, not UiSettings.reduced_motion())
		layer.queue_free()
		push_error("CinematicMenuStyle: could not open scene %s (%s)" % [
			scene_path, error_string(result)])
		return false
	# Let the deferred outgoing scene leave the tree before revealing the new one.
	await tree.process_frame
	await tree.process_frame
	var leave := overlay.create_tween()
	leave.tween_property(overlay, "modulate:a", 0.0, 0.20) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await leave.finished
	layer.queue_free()
	return true


static func style_slider(slider: Slider) -> void:
	if slider == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(INK.r, INK.g, INK.b, 0.98)
	track.border_color = Color(TEAL.r, TEAL.g, TEAL.b, 0.48)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0

	var fill := StyleBoxFlat.new()
	fill.bg_color = TEAL
	fill.set_corner_radius_all(4)
	var fill_highlight := fill.duplicate() as StyleBoxFlat
	fill_highlight.bg_color = Color(0.18, 0.86, 0.53, 1.0)

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	focus.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.85)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(5)

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_highlight)
	slider.add_theme_stylebox_override("focus", focus)
	slider.custom_minimum_size.y = maxf(slider.custom_minimum_size.y, 24.0)


static func style_text_field(field: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = GLASS
	normal.border_color = BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	field.add_theme_stylebox_override("normal", normal)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	focus.set_border_width_all(1)
	field.add_theme_stylebox_override("focus", focus)
	field.add_theme_stylebox_override("read_only", normal)
	field.add_theme_color_override("font_color", PAPER)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	field.add_theme_color_override("font_selected_color", PAPER)
	field.add_theme_color_override("selection_color", Color(GOLD.r, GOLD.g, GOLD.b, 0.25))
	field.add_theme_color_override("caret_color", TEAL)
	field.add_theme_color_override("clear_button_color", PAPER)
	field.add_theme_color_override("clear_button_color_pressed", GOLD)
	field.add_theme_font_size_override("font_size", 16)
	field.custom_minimum_size.y = maxf(field.custom_minimum_size.y, 44.0)


static func style_panel(panel: PanelContainer, accent: String = "emerald") -> void:
	if panel == null:
		return
	var accent_color := NAV_EMERALD
	match accent.to_lower():
		"gold":
			accent_color = NAV_GOLD
		"coral", "alert":
			accent_color = ThemeFactory.COL_CORAL
	var style := ThemeFactory.create_luminous_panel(accent, 8)
	style.bg_color = GLASS
	style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.62)
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	# No blurred shadow: the sharp obsidian keyline is inexpensive on integrated GPUs.
	style.shadow_size = 0
	style.shadow_color = Color(0, 0, 0, 0)
	style.shadow_offset = Vector2.ZERO
	panel.add_theme_stylebox_override("panel", style)
	ThemeFactory.add_luminous_sheen(panel, accent_color, 16.0)


static func style_scrim(scrim: ColorRect, opacity: float = 0.82) -> void:
	if scrim == null:
		return
	scrim.color = Color(INK.r, INK.g, INK.b, clampf(opacity, 0.0, 1.0))
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP


## Shared treatment for left-side navigation lists. Label composition stays
## owned by each screen; this helper supplies the FFXVI frame, keyboard focus
## feedback, chevron motion and legacy-compatible pill metadata.
static func style_reference_row(button: Button) -> void:
	if button == null:
		return
	_reset_button_transform(button)
	var resting := StyleBoxFlat.new()
	resting.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	resting.set_border_width_all(0)
	resting.set_corner_radius_all(0)
	resting.content_margin_left = 32.0
	resting.content_margin_right = 8.0
	resting.content_margin_top = 4.0
	resting.content_margin_bottom = 4.0
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, resting.duplicate(true))
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", NAV_GOLD)
	button.add_theme_color_override("font_pressed_color", NAV_GOLD)
	button.add_theme_color_override("font_focus_color", NAV_GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_color_override("font_outline_color", Color(INK.r, INK.g, INK.b, 0.0))
	button.add_theme_constant_override("outline_size", 0)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ensure_ffxvi_selection_frame(button)
	_ensure_navigation_content_clearance(button)
	_ensure_navigation_chevron(button)
	_ensure_navigation_pill(button)
	if not button.has_meta("pps_reference_row_wired"):
		button.set_meta("pps_reference_row_wired", true)
		button.focus_entered.connect(func() -> void:
			refresh_reference_row(button)
		)
		button.focus_exited.connect(func() -> void:
			refresh_reference_row(button)
		)
		button.mouse_entered.connect(func() -> void:
			button.set_meta("pps_reference_row_hovered", true)
			if not button.disabled and button.focus_mode != Control.FOCUS_NONE:
				button.grab_focus()
			refresh_reference_row(button)
		)
		button.mouse_exited.connect(func() -> void:
			button.set_meta("pps_reference_row_hovered", false)
			refresh_reference_row(button)
		)
		button.resized.connect(func() -> void:
			_layout_navigation_pill(button)
			refresh_reference_row(button)
		)
	refresh_reference_row(button)


static func refresh_reference_row(button: Button) -> void:
	if button == null or not is_instance_valid(button):
		return
	var hovered := bool(button.get_meta("pps_reference_row_hovered", false))
	var active := button.has_focus() or hovered
	var index := _navigation_label(button, ["ActionNumber", "Number", "Index"])
	var title := _navigation_label(button, ["ActionTitle", "Title"])
	var subtitle := _navigation_label(button, ["ActionSubtitle", "Subtitle"])
	var chevron := _navigation_label(button, ["ActionArrow", "Arrow", "Chevron"])
	if index != null:
		index.add_theme_color_override("font_color", NAV_GOLD if active else NAV_EMERALD)
	if title != null:
		title.add_theme_color_override("font_color", NAV_GOLD if active else NAV_PAPER)
	if subtitle != null:
		subtitle.add_theme_color_override("font_color", NAV_MUTED)
	if chevron != null:
		chevron.add_theme_color_override("font_color", NAV_GOLD if active else NAV_MUTED)
		_nudge_navigation_chevron(button, chevron, active)
	for label_value in button.find_children("*", "Label", true, false):
		var label := label_value as Label
		label.add_theme_color_override("font_shadow_color", NAV_TEXT_SHADOW)
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	var pill := button.get_node_or_null(NAV_PILL_NAME) as Panel
	if pill != null:
		pill.visible = true
		_animate_navigation_pill(pill, active)


static func _ensure_ffxvi_selection_frame(button: Button) -> void:
	var selection := button.get_node_or_null("FFXVISelectionFrame") as Control
	if selection != null:
		selection.set("frame_only", true)
		selection.set("flare_visible", false)
		return
	selection = ThemeFactory.FFXVISelectableRow.new() as Control
	selection.name = "FFXVISelectionFrame"
	selection.frame_only = true
	selection.flare_visible = false
	button.add_child(selection)
	button.move_child(selection, 0)
	selection.call("bind_to", button)


static func _ensure_navigation_content_clearance(button: Button) -> void:
	for content_name in ["NavigationContent", "Content"]:
		var content := button.get_node_or_null(str(content_name)) as Control
		if content != null:
			content.offset_left = maxf(content.offset_left, 32.0)
			return


static func _ensure_navigation_chevron(button: Button) -> void:
	var chevron := _navigation_label(button, ["ActionArrow", "Arrow", "Chevron"])
	if chevron == null:
		return
	var layer := button.get_node_or_null("PPSNavigationArrowLayer") as Control
	if layer == null:
		var content := chevron.get_parent() as Control
		if content != null:
			content.offset_right -= 24.0
			content.remove_child(chevron)
		layer = Control.new()
		layer.name = "PPSNavigationArrowLayer"
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.focus_mode = Control.FOCUS_NONE
		layer.z_index = 3
		button.add_child(layer)
		if content != null:
			layer.add_child(chevron)
	var needs_initial_layout := not chevron.has_meta("pps_reference_arrow_base_left")
	chevron.anchor_left = 1.0
	chevron.anchor_right = 1.0
	chevron.anchor_top = 0.5
	chevron.anchor_bottom = 0.5
	if needs_initial_layout:
		chevron.offset_left = -26.0
		chevron.offset_right = -8.0
		chevron.offset_top = -17.0
		chevron.offset_bottom = 17.0
		chevron.set_meta("pps_reference_arrow_base_left", chevron.offset_left)
		chevron.set_meta("pps_reference_arrow_base_right", chevron.offset_right)
	chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func _ensure_navigation_pill(button: Button) -> void:
	var pill := button.get_node_or_null(NAV_PILL_NAME) as Panel
	if pill == null:
		pill = Panel.new()
		pill.name = NAV_PILL_NAME
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.focus_mode = Control.FOCUS_NONE
		pill.z_index = 2
		# Keep the legacy 4×34 node and its focus-state metadata for callers that
		# inspect it, but suppress the old bar; the new diamond/flare is rendered
		# by PPSUITheme.FFXVISelectableRow.
		pill.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
		pill.modulate.a = 0.0
		var style := StyleBoxFlat.new()
		style.bg_color = NAV_GOLD
		style.set_border_width_all(0)
		style.set_corner_radius_all(2)
		style.content_margin_left = 0.0
		style.content_margin_right = 0.0
		style.content_margin_top = 0.0
		style.content_margin_bottom = 0.0
		style.shadow_size = 0
		pill.add_theme_stylebox_override("panel", style)
		button.add_child(pill)
	pill.visible = true
	_layout_navigation_pill(button)


static func _layout_navigation_pill(button: Button) -> void:
	var pill := button.get_node_or_null(NAV_PILL_NAME) as Control
	if pill == null:
		return
	pill.anchor_left = 0.0
	pill.anchor_right = 0.0
	pill.anchor_top = 0.5
	pill.anchor_bottom = 0.5
	pill.offset_left = 0.0
	pill.offset_right = 4.0
	pill.offset_top = -17.0
	pill.offset_bottom = 17.0


static func _navigation_label(button: Button, names: Array) -> Label:
	for label_name in names:
		var label := button.find_child(str(label_name), true, false) as Label
		if label != null:
			return label
	return null


static func _animate_navigation_pill(pill: Panel, active: bool) -> void:
	var target_alpha := 1.0 if active else 0.0
	const TARGET_META := "pps_reference_pill_target_alpha"
	const TWEEN_META := "pps_reference_pill_tween"
	if not pill.has_meta(TARGET_META):
		pill.set_meta(TARGET_META, target_alpha)
		pill.modulate.a = target_alpha
		return
	if is_equal_approx(float(pill.get_meta(TARGET_META)), target_alpha):
		return
	pill.set_meta(TARGET_META, target_alpha)
	var previous_tween := pill.get_meta(TWEEN_META) as Tween if pill.has_meta(TWEEN_META) else null
	if previous_tween != null and previous_tween.is_running():
		previous_tween.kill()
	if UiSettings.reduced_motion() or not pill.is_inside_tree():
		pill.modulate.a = target_alpha
		return
	var tween := pill.create_tween()
	pill.set_meta(TWEEN_META, tween)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(pill, "modulate:a", target_alpha, NAV_REFERENCE_TWEEN_DURATION)


static func _nudge_navigation_chevron(_button: Button, chevron: Label, active: bool) -> void:
	var base_left := float(chevron.get_meta("pps_reference_arrow_base_left", -26.0))
	var base_right := float(chevron.get_meta("pps_reference_arrow_base_right", -8.0))
	var nudge := 4.0 if active else 0.0
	var target_left := base_left + nudge
	var target_right := base_right + nudge
	const ACTIVE_META := "pps_reference_arrow_active"
	const TWEEN_META := "pps_reference_arrow_tween"
	if not chevron.has_meta(ACTIVE_META):
		chevron.set_meta(ACTIVE_META, active)
		chevron.offset_left = target_left
		chevron.offset_right = target_right
		return
	if bool(chevron.get_meta(ACTIVE_META)) == active:
		return
	chevron.set_meta(ACTIVE_META, active)
	var previous_tween := chevron.get_meta(TWEEN_META) as Tween if chevron.has_meta(TWEEN_META) else null
	if previous_tween != null and previous_tween.is_running():
		previous_tween.kill()
	if UiSettings.reduced_motion() or not chevron.is_inside_tree():
		chevron.offset_left = target_left
		chevron.offset_right = target_right
		return
	var tween := chevron.create_tween().set_parallel(true)
	chevron.set_meta(TWEEN_META, tween)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(chevron, "offset_left", target_left, NAV_REFERENCE_TWEEN_DURATION)
	tween.tween_property(chevron, "offset_right", target_right, NAV_REFERENCE_TWEEN_DURATION)


static func style_button(button: Button, audio_kit: Node = null) -> void:
	_reset_button_transform(button)
	# Gold follows focus; teal is reserved for hover/status. Every state keeps a
	# crisp 1 px edge and the same geometry so selection never makes rows jump.
	button.add_theme_stylebox_override("normal", _button_box(GLASS, BORDER, 1))
	button.add_theme_stylebox_override("hover", _button_box(
		PANEL_HOVER, TEAL, 1, true))
	button.add_theme_stylebox_override("pressed", _button_box(
		Color(0.025, 0.075, 0.045, 0.96), GOLD, 1))
	button.add_theme_stylebox_override("focus", _button_box(
		PANEL_HOVER, GOLD, 1, true))
	button.add_theme_stylebox_override("disabled", _button_box(
		Color(0.02, 0.04, 0.03, 0.90), Color(0.46, 0.55, 0.49, 0.36)))
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", TEAL)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_color_override("font_outline_color", INK)
	button.add_theme_constant_override("outline_size", 1)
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
	# One radius for every state: a focus border must not resize the plate, or
	# the row would jump as the selection moves onto it.
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.anti_aliasing = true
	style.shadow_size = 2 if glow else 0
	style.shadow_color = (Color(GOLD.r, GOLD.g, GOLD.b, 0.18) if glow
		else Color(0, 0, 0, 0))
	style.shadow_offset = Vector2.ZERO
	return style
