extends Control
## Animated 2D title stage for the Ghanaian community-pharmacy key art.
## The motion is deliberately inexpensive for GL Compatibility / Intel HD 520.

const TOP_LEVEL_MENU_SCENE := "res://scenes/ui/splash.tscn"
const CLEAN_KEY_ART := "res://assets/ui/title_key_art_clean.png"
const FALLBACK_KEY_ART := "res://assets/ui/title_key_art.png"
const REFERENCE_RAY_SIZE := Vector2(1600.0, 950.0)
const ART_OVERSCAN := 24.0
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const TitleMarkScript := preload("res://scripts/ui/pps_title_mark.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")

const RAY_COLOR := Color(1.0, 0.86, 0.55, 0.08)
const GOLD_DUST := Color(1.0, 0.90, 0.65, 0.45)
const EMERALD_INK := Color(0.006, 0.022, 0.017, 1.0)
const PAPER := Color(0.98, 0.99, 0.96, 1.0)
const MUTED := Color(0.78, 0.84, 0.80, 1.0)
const EMERALD := Color(0.13, 0.72, 0.45, 1.0)

var _background: ColorRect
var _art_motion: Node2D
var _art_layer: TextureRect
var _sunbeams: Node2D
var _dust: CPUParticles2D
var _title_lockup: VBoxContainer
var _title_mark: Control
var _prompt_label: Label
var _transition_overlay: ColorRect
var _has_clean_art := false
var _using_baked_fallback := false
var _elapsed := 0.0
var _mouse_parallax := Vector2.ZERO
var _transitioning := false
var _exit_confirmation: Control


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_build_stage()
	resized.connect(_layout_screen)
	get_viewport().size_changed.connect(_layout_screen)
	_layout_screen()
	_start_sunbeam_pulses()
	_start_prompt_pulse()
	set_process(true)
	grab_focus()


func _build_stage() -> void:
	_background = ColorRect.new()
	_background.name = "EmeraldGradientFallback"
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.color = EMERALD_INK
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_background.add_child(_make_gradient_backdrop())

	var art_texture := _load_key_art()
	if art_texture != null:
		_art_motion = Node2D.new()
		_art_motion.name = "KeyArtMotion"
		_art_motion.z_index = 1
		add_child(_art_motion)
		_art_layer = TextureRect.new()
		_art_layer.name = "KeyArt"
		_art_layer.texture = art_texture
		_art_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art_motion.add_child(_art_layer)

	_build_sunbeams()
	_build_dust_particles()
	_build_lower_vignette()
	_build_title_lockup()
	_build_bottom_prompt()
	_build_transition_overlay()

	# The legacy fallback may contain its own rasterized lettering. Do not stack
	# the custom vector title on top of any baked-in brand mark.
	_title_lockup.visible = not _using_baked_fallback


func _load_key_art() -> Texture2D:
	var clean_texture := _load_texture(CLEAN_KEY_ART)
	if clean_texture != null:
		_has_clean_art = true
		return clean_texture
	var fallback_texture := _load_texture(FALLBACK_KEY_ART)
	if fallback_texture != null:
		_using_baked_fallback = true
		return fallback_texture
	return null


func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var resource_texture := ResourceLoader.load(path) as Texture2D
		if resource_texture != null:
			return resource_texture
	if not FileAccess.file_exists(path):
		return null
	# Image.load is a low-cost fallback for source PNGs that have not yet been
	# imported by the editor (for example, a clean headless checkout).
	var image := Image.new()
	if image.load(path) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _make_gradient_backdrop() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.015, 0.075, 0.050, 1.0),
		Color(0.018, 0.042, 0.034, 1.0),
		Color(0.006, 0.018, 0.015, 1.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 512
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.name = "EmeraldGradient"
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _build_sunbeams() -> void:
	_sunbeams = Node2D.new()
	_sunbeams.name = "Sunbeams"
	_sunbeams.z_index = 2
	add_child(_sunbeams)
	var definitions: Array[Dictionary] = [
		{"start": Vector2(-16.0, 80.0), "end": Vector2(1110.0, 950.0),
			"start_width": 15.0, "end_width": 170.0},
		{"start": Vector2(-12.0, 215.0), "end": Vector2(1320.0, 950.0),
			"start_width": 19.0, "end_width": 190.0},
		{"start": Vector2(0.0, 375.0), "end": Vector2(1545.0, 950.0),
			"start_width": 22.0, "end_width": 215.0},
	]
	for index in definitions.size():
		var definition := definitions[index]
		var beam := Node2D.new()
		beam.name = "Sunbeam%02d" % (index + 1)
		beam.modulate = Color(1.0, 1.0, 1.0, 0.5)
		_sunbeams.add_child(beam)
		_add_soft_beam(beam, definition)


func _add_soft_beam(parent: Node2D, definition: Dictionary) -> void:
	var start: Vector2 = definition["start"]
	var finish: Vector2 = definition["end"]
	var direction := (finish - start).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var start_outer := float(definition["start_width"]) * 0.5
	var end_outer := float(definition["end_width"]) * 0.5
	var start_core := start_outer * 0.36
	var end_core := end_outer * 0.38
	var left_outer_start := start - normal * start_outer
	var left_inner_start := start - normal * start_core
	var right_inner_start := start + normal * start_core
	var right_outer_start := start + normal * start_outer
	var left_outer_end := finish - normal * end_outer
	var left_inner_end := finish - normal * end_core
	var right_inner_end := finish + normal * end_core
	var right_outer_end := finish + normal * end_outer

	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var clear_ray := Color(RAY_COLOR.r, RAY_COLOR.g, RAY_COLOR.b, 0.0)
	var feather_ray := Color(RAY_COLOR.r, RAY_COLOR.g, RAY_COLOR.b, RAY_COLOR.a * 0.62)
	_add_beam_polygon(parent, "FeatherLeft",
		PackedVector2Array([left_outer_start, left_inner_start, left_inner_end, left_outer_end]),
		PackedColorArray([clear_ray, feather_ray, feather_ray, clear_ray]), material)
	_add_beam_polygon(parent, "Core",
		PackedVector2Array([left_inner_start, right_inner_start, right_inner_end, left_inner_end]),
		PackedColorArray([RAY_COLOR, RAY_COLOR, RAY_COLOR, RAY_COLOR]), material)
	_add_beam_polygon(parent, "FeatherRight",
		PackedVector2Array([right_inner_start, right_outer_start, right_outer_end, right_inner_end]),
		PackedColorArray([feather_ray, clear_ray, clear_ray, feather_ray]), material)


func _add_beam_polygon(parent: Node2D, polygon_name: String,
		points: PackedVector2Array, colors: PackedColorArray,
		material: CanvasItemMaterial) -> void:
	var polygon := Polygon2D.new()
	polygon.name = polygon_name
	polygon.polygon = points
	polygon.vertex_colors = colors
	polygon.color = Color.WHITE
	polygon.material = material
	parent.add_child(polygon)


func _build_dust_particles() -> void:
	_dust = CPUParticles2D.new()
	_dust.name = "SunlitDust"
	_dust.amount = 28
	_dust.lifetime = 8.0
	_dust.preprocess = 4.0
	_dust.emitting = true
	_dust.one_shot = false
	_dust.local_coords = true
	_dust.texture = _make_dust_texture()
	_dust.color = GOLD_DUST
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(420.0, 260.0)
	_dust.direction = Vector2(1.0, -0.12)
	_dust.spread = 65.0
	_dust.gravity = Vector2(0.0, -1.5)
	_dust.initial_velocity_min = 5.0
	_dust.initial_velocity_max = 15.0
	_dust.angular_velocity_min = -8.0
	_dust.angular_velocity_max = 8.0
	_dust.damping_min = 0.2
	_dust.damping_max = 0.7
	_dust.scale_amount_min = 1.5
	_dust.scale_amount_max = 3.5
	_dust.z_index = 3
	add_child(_dust)


func _make_dust_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.42),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 8
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _build_lower_vignette() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.02, 0.04, 0.03, 0.88),
		Color(0.02, 0.04, 0.03, 0.0),
		Color(0.02, 0.04, 0.03, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 512
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 1.0)
	texture.fill_to = Vector2(0.5, 0.0)
	var vignette := TextureRect.new()
	vignette.name = "LowerThirdVignette"
	vignette.texture = texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.z_index = 4
	add_child(vignette)


func _build_title_lockup() -> void:
	_title_lockup = VBoxContainer.new()
	_title_lockup.name = "TitleLockup"
	_title_lockup.anchor_left = 0.04
	_title_lockup.anchor_right = 0.54
	_title_lockup.anchor_top = 0.49
	_title_lockup.anchor_bottom = 0.83
	_title_lockup.offset_left = 0.0
	_title_lockup.offset_right = 0.0
	_title_lockup.offset_top = 0.0
	_title_lockup.offset_bottom = 0.0
	_title_lockup.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_lockup.add_theme_constant_override("separation", 1)
	_title_lockup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lockup.z_index = 5
	add_child(_title_lockup)

	_title_mark = TitleMarkScript.new() as Control
	_title_mark.name = "PPSTitleMark"
	_title_mark.custom_minimum_size = Vector2(540.0, 108.0)
	_title_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title_lockup.add_child(_title_mark)

	var practice := _make_title_label("PracticeTagline", "T H E   P R A C T I C E", 22,
		PAPER, true)
	practice.custom_minimum_size.y = 29.0
	_title_lockup.add_child(practice)
	var subtitle := _make_title_label("CommunitySubtitle",
		"GHANAIAN COMMUNITY PHARMACY SIMULATION", 12, EMERALD, false)
	subtitle.custom_minimum_size.y = 20.0
	_title_lockup.add_child(subtitle)


func _make_title_label(node_name: String, text_value: String, font_size: int,
		color: Color, shadow: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color",
		Color(0.0, 0.0, 0.0, 0.70) if shadow else Color(0.0, 0.0, 0.0, 0.38))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_bottom_prompt() -> void:
	var stack := VBoxContainer.new()
	stack.name = "BottomPromptStack"
	stack.anchor_left = 0.0
	stack.anchor_right = 1.0
	stack.anchor_top = 1.0
	stack.anchor_bottom = 1.0
	stack.offset_left = 20.0
	stack.offset_right = -20.0
	stack.offset_top = -132.0
	stack.offset_bottom = -24.0
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.z_index = 6
	add_child(stack)

	_prompt_label = _make_title_label("BeginShiftPrompt", "PRESS ENTER TO BEGIN SHIFT", 15,
		PAPER, true)
	_prompt_label.modulate.a = 0.60
	stack.add_child(_prompt_label)
	stack.add_child(_build_keycap_row())
	var disclaimer := _make_title_label("EducationalDisclaimer",
		"An educational simulation. Not a diagnostic service, not accredited training.",
		11, MUTED, false)
	stack.add_child(disclaimer)


func _build_keycap_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "StartAndQuitKeycaps"
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_make_keycap("ENTER", "BEGIN SHIFT"))
	var or_label := _make_title_label("KeycapOr", "OR", 9, MUTED, false)
	or_label.custom_minimum_size.x = 18.0
	or_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(or_label)
	row.add_child(_make_keycap("SPACE", "GAMEPAD A / CLICK"))
	var divider := _make_title_label("KeycapDivider", "•", 12, MUTED, false)
	divider.custom_minimum_size.x = 12.0
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	row.add_child(_make_keycap("ESC", "QUIT"))
	return row


func _make_keycap(key_text: String, action_text: String) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.name = "Keycap" + key_text.capitalize()
	pair.add_theme_constant_override("separation", 5)
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := PanelContainer.new()
	key.name = "Key"
	key.custom_minimum_size = Vector2(48.0, 26.0)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
	var key_label := _make_title_label("KeyLabel", key_text, 8, PAPER, true)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_child(key_label)
	pair.add_child(key)
	var action := _make_title_label("ActionLabel", action_text, 9, PAPER, false)
	action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pair.add_child(action)
	return pair


func _build_transition_overlay() -> void:
	_transition_overlay = ColorRect.new()
	_transition_overlay.name = "EmeraldCrossfade"
	_transition_overlay.color = Color(EMERALD_INK.r, EMERALD_INK.g, EMERALD_INK.b, 0.0)
	_transition_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_overlay.z_index = 20
	add_child(_transition_overlay)


func _start_sunbeam_pulses() -> void:
	for index in _sunbeams.get_child_count():
		var beam := _sunbeams.get_child(index) as Node2D
		var half_cycle := 2.25 + float(index) * 0.5
		_animate_sunbeam(beam, half_cycle, float(index) * 0.73)


func _animate_sunbeam(beam: Node2D, half_cycle: float, phase_delay: float) -> void:
	if phase_delay > 0.0:
		await get_tree().create_timer(phase_delay).timeout
	if not is_instance_valid(beam):
		return
	var tween := create_tween().set_loops()
	tween.tween_property(beam, "modulate:a", 1.375, half_cycle) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(beam, "modulate:a", 0.5, half_cycle) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_prompt_pulse() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_prompt_label, "modulate:a", 1.0, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_prompt_label, "modulate:a", 0.60, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _layout_screen() -> void:
	if is_instance_valid(_art_motion) and is_instance_valid(_art_layer):
		_art_motion.position = size * 0.5
		_art_motion.scale = Vector2.ONE * _breathing_scale()
		_art_layer.position = -size * 0.5 - Vector2.ONE * ART_OVERSCAN
		_art_layer.size = size + Vector2.ONE * ART_OVERSCAN * 2.0
	if is_instance_valid(_sunbeams):
		_sunbeams.scale = Vector2(size.x / REFERENCE_RAY_SIZE.x,
			size.y / REFERENCE_RAY_SIZE.y)
	if is_instance_valid(_dust):
		_dust.position = Vector2(size.x * 0.29, size.y * 0.48)
		_dust.emission_rect_extents = Vector2(size.x * 0.33, size.y * 0.34)


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_art_motion) and is_instance_valid(_art_layer):
		var mouse_position := get_local_mouse_position()
		var target := Vector2.ZERO
		if size.x > 0.0 and size.y > 0.0:
			var normalized := Vector2(
				clampf((mouse_position.x / size.x - 0.5) * 2.0, -1.0, 1.0),
				clampf((mouse_position.y / size.y - 0.5) * 2.0, -1.0, 1.0))
			target = -normalized * 10.0
		_mouse_parallax = _mouse_parallax.lerp(target, 1.0 - exp(-delta * 2.4))
		var drift := Vector2(sin(_elapsed * 0.45) * 6.0,
			cos(_elapsed * 0.35) * 4.0)
		_art_motion.position = size * 0.5 + drift + _mouse_parallax
		_art_motion.scale = Vector2.ONE * _breathing_scale()


func _breathing_scale() -> float:
	return 1.045 + sin(_elapsed * 0.20) * 0.01


func _gui_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			_begin_transition()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("ui_cancel"):
		_request_quit_to_desktop()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		_begin_transition()
		get_viewport().set_input_as_handled()


func _request_quit_to_desktop() -> void:
	if is_instance_valid(_exit_confirmation) and _exit_confirmation.has_method("is_open") \
			and bool(_exit_confirmation.call("is_open")):
		return
	_exit_confirmation = ConfirmActionModalScript.present(self,
		"QUIT TO DESKTOP?", "Close PPS — The Practice and leave the simulation?",
		"UNSAVED · SESSION PROGRESS MAY BE LOST", "gold", "QUIT TO DESKTOP", "coral",
		Callable(self, "_confirm_quit_to_desktop"))


func _confirm_quit_to_desktop() -> void:
	get_tree().quit()


func _begin_transition() -> void:
	if _transitioning:
		return
	_transitioning = true
	_play_ui_click()
	var tween := create_tween()
	tween.tween_property(_transition_overlay, "color:a", 1.0, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_change_to_main_menu)


func _change_to_main_menu() -> void:
	if not ResourceLoader.exists(TOP_LEVEL_MENU_SCENE):
		push_error("LiveTitleScreen: top-level menu scene is missing: %s" % TOP_LEVEL_MENU_SCENE)
		_transitioning = false
		var recovery := create_tween()
		recovery.tween_property(_transition_overlay, "color:a", 0.0, 0.2)
		return
	var result := get_tree().change_scene_to_file(TOP_LEVEL_MENU_SCENE)
	if result != OK:
		push_error("LiveTitleScreen: could not open the top-level menu (%s)." % error_string(result))
		_transitioning = false
		var recovery := create_tween()
		recovery.tween_property(_transition_overlay, "color:a", 0.0, 0.2)


func _play_ui_click() -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if audio_manager == null:
		audio_manager = get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", "ui_click")
