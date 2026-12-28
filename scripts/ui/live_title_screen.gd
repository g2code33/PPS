extends Control
## Asymmetric, 2D title stage: pharmacist key art stays in the left lane while
## the PPS lockup, play prompt and lightweight command stack live on the right.
## All decoration uses gradients, flat Controls, CanvasItem drawing and Tweens.

# Kept as a compatibility route for integrations that still request the old hub.
# The new Play action enters the active-career duty desk directly instead.
const TOP_LEVEL_MENU_SCENE := "res://scenes/ui/splash.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const NEW_GAME_SCENE := "res://scenes/ui/new_game_mode.tscn"
const LOAD_CAREER_SCENE := "res://scenes/ui/main_menu.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const CLEAN_KEY_ART := "res://assets/ui/title_key_art_clean.png"
const REFERENCE_RAY_SIZE := Vector2(1600.0, 950.0)
const ART_OVERSCAN := 24.0
const TITLE_TRANSITION_SECONDS := 0.35
const TRANSITION_HALF_SECONDS := TITLE_TRANSITION_SECONDS * 0.5
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const TitleMarkScript := preload("res://scripts/ui/pps_title_mark.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

const RAY_COLOR := Color(1.0, 0.86, 0.55, 0.08)
const EMERALD_INK := Color(0.006, 0.022, 0.017, 1.0)
const PAPER := Color(0.98, 0.99, 0.96, 1.0)
const MUTED := Color(0.78, 0.84, 0.80, 1.0)
const EMERALD := Color(0.13, 0.72, 0.45, 1.0)

var _background: ColorRect
var _art_viewport: Control
var _art_motion: Node2D
var _art_layer: TextureRect
var _emerald_glow: TextureRect
var _sunbeams: Node2D
var _title_lockup: VBoxContainer
var _title_mark: Control
var _command_list: VBoxContainer
var _command_buttons: Array[Button] = []
var _play_prompt: Label
var _prompt_label: Label
var _has_clean_art := false
var _transitioning := false
var _exit_confirmation: Control
var _title_ambience_started := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_build_stage()
	resized.connect(_layout_screen)
	get_viewport().size_changed.connect(_layout_screen)
	_layout_screen()
	_start_title_ambience()
	MenuStyle.fade_in(self)
	set_process(false)
	if not _command_buttons.is_empty():
		_command_buttons[0].grab_focus()
	else:
		grab_focus()


func _exit_tree() -> void:
	_stop_title_ambience()


func _build_stage() -> void:
	_background = ColorRect.new()
	_background.name = "EmeraldGradientFallback"
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.color = EMERALD_INK
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_background.add_child(_make_gradient_backdrop())

	_emerald_glow = _make_emerald_glow()
	_emerald_glow.z_index = 1
	add_child(_emerald_glow)

	_art_viewport = Control.new()
	_art_viewport.name = "ArtworkViewport"
	_art_viewport.clip_contents = true
	_art_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_viewport.z_index = 1
	add_child(_art_viewport)
	var art_texture := _load_key_art()
	if art_texture != null:
		_art_motion = Node2D.new()
		_art_motion.name = "KeyArtMotion"
		_art_viewport.add_child(_art_motion)
		_art_layer = TextureRect.new()
		_art_layer.name = "KeyArt"
		_art_layer.texture = art_texture
		_art_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art_layer.modulate = Color(0.88, 0.93, 0.87, 1.0)
		_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art_motion.add_child(_art_layer)

	_build_sunbeams()
	_build_arc_backdrop()
	_build_lower_vignette()
	_build_title_lockup()
	_build_play_prompt()
	_build_title_commands()
	_build_bottom_prompt()

	# The image contains no baked lettering; the vector lockup remains visible
	# even when the emerald gradient is serving as the artwork fallback.
	_title_lockup.visible = true


func _load_key_art() -> Texture2D:
	var clean_texture := _load_texture(CLEAN_KEY_ART)
	_has_clean_art = clean_texture != null
	return clean_texture


func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var resource_texture := ResourceLoader.load(path) as Texture2D
		if resource_texture != null:
			return resource_texture
	if not FileAccess.file_exists(path):
		return null
	# Image.load is a low-cost fallback for source PNGs not yet imported by the
	# editor, such as a clean headless checkout.
	var image := Image.new()
	if image.load(path) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _make_gradient_backdrop() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.025, 0.105, 0.067, 1.0),
		Color(0.014, 0.052, 0.038, 1.0),
		Color(0.004, 0.018, 0.015, 1.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 512
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var rect := TextureRect.new()
	rect.name = "EmeraldGradient"
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_emerald_glow() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.10, 0.52, 0.31, 0.22),
		Color(0.035, 0.20, 0.12, 0.12),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var glow := TextureRect.new()
	glow.name = "RightEmeraldGlow"
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glow


func _build_sunbeams() -> void:
	_sunbeams = Node2D.new()
	_sunbeams.name = "Sunbeams"
	_sunbeams.z_index = 2
	add_child(_sunbeams)
	# These narrow additive shafts stay within the pharmacist's left-side image.
	var definitions: Array[Dictionary] = [
		{"start": Vector2(-16.0, 80.0), "end": Vector2(430.0, 950.0),
			"start_width": 13.0, "end_width": 126.0},
		{"start": Vector2(-12.0, 215.0), "end": Vector2(520.0, 950.0),
			"start_width": 16.0, "end_width": 146.0},
		{"start": Vector2(0.0, 375.0), "end": Vector2(615.0, 950.0),
			"start_width": 19.0, "end_width": 166.0},
	]
	for index in definitions.size():
		var definition := definitions[index]
		var beam := Node2D.new()
		beam.name = "Sunbeam%02d" % (index + 1)
		beam.modulate = Color(1.0, 1.0, 1.0, 0.5)
		_sunbeams.add_child(beam)
		_add_soft_beam(beam, definition)


func _build_arc_backdrop() -> void:
	var arcs := ThemeFactory.FFXVIArcBackdrop.new() as Control
	arcs.name = "FFXVIArcBackdrop"
	arcs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arcs.overlay_color = Color("#0B0D0C", 0.14)
	arcs.z_index = 3
	add_child(arcs)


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
	_title_lockup.anchor_left = 0.0
	_title_lockup.anchor_right = 0.0
	_title_lockup.anchor_top = 0.0
	_title_lockup.anchor_bottom = 0.0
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

	var practice := _make_title_label("PracticeTagline", "THE PRACTICE", 22,
		ThemeFactory.FFXVI_GOLD, true)
	practice.custom_minimum_size.y = 29.0
	_title_lockup.add_child(practice)
	var subtitle := _make_title_label("CommunitySubtitle",
		"GHANAIAN COMMUNITY PHARMACY SIMULATION", 12, EMERALD, false)
	subtitle.custom_minimum_size.y = 20.0
	_title_lockup.add_child(subtitle)


func _build_play_prompt() -> void:
	_play_prompt = _make_title_label("PressEnterPrompt", "PRESS [ENTER] TO PLAY", 12,
		ThemeFactory.FFXVI_GOLD, true)
	_play_prompt.add_theme_constant_override("font_spacing", 2)
	_play_prompt.z_index = 7
	add_child(_play_prompt)


func _build_title_commands() -> void:
	_command_list = VBoxContainer.new()
	_command_list.name = "TitleCommandList"
	_command_list.anchor_left = 0.0
	_command_list.anchor_right = 0.0
	_command_list.anchor_top = 0.0
	_command_list.anchor_bottom = 0.0
	_command_list.add_theme_constant_override("separation", 4)
	_command_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_command_list.z_index = 8
	add_child(_command_list)

	var commands := [
		["Continue", "01", "CONTINUE", "OPEN THE PRACTICE HUB"],
		["NewGame", "02", "NEW GAME", "BEGIN A CAREER CAMPAIGN"],
		["LoadCareer", "03", "LOAD CAREER", "OPEN YOUR ACTIVE CAREER"],
		["Settings", "04", "SETTINGS", "TUNE YOUR SYSTEM"],
		["Quit", "05", "QUIT", "LEAVE THE PRACTICE"],
	]
	for command in commands:
		var action_id := str(command[0])
		var button := Button.new()
		button.name = "TitleCommand_%s" % action_id
		button.text = ""
		button.custom_minimum_size = Vector2(360.0, 44.0)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = "%s · %s" % [str(command[2]), str(command[3])]
		var resting := StyleBoxFlat.new()
		resting.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		resting.set_border_width_all(0)
		resting.set_corner_radius_all(0)
		for state in ["normal", "hover", "focus", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, resting.duplicate(true))
		button.add_theme_color_override("font_color", ThemeFactory.FFXVI_IVORY)

		var ornament := ThemeFactory.FFXVISelectableRow.new() as Control
		ornament.frame_only = true
		ornament.flare_visible = true
		ornament.name = "FFXVISelectionFrame"
		button.add_child(ornament)
		button.move_child(ornament, 0)
		ornament.call("bind_to", button)

		var content := HBoxContainer.new()
		content.name = "CommandContent"
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 34.0
		content.offset_right = -16.0
		content.offset_top = 1.0
		content.offset_bottom = -1.0
		content.add_theme_constant_override("separation", 12)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		var number := Label.new()
		number.name = "CommandNumber"
		number.text = str(command[1])
		number.custom_minimum_size.x = 26.0
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_font_size_override("font_size", 9)
		number.add_theme_color_override("font_color", ThemeFactory.FFXVI_EMERALD)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(number)

		var copy := VBoxContainer.new()
		copy.name = "CommandCopy"
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_theme_constant_override("separation", 0)
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(copy)
		var title := Label.new()
		title.name = "CommandTitle"
		title.text = str(command[2])
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", ThemeFactory.FFXVI_IVORY)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(title)
		var detail := Label.new()
		detail.name = "CommandDetail"
		detail.text = str(command[3])
		detail.add_theme_font_size_override("font_size", 7)
		detail.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(detail)
		var arrow := Label.new()
		arrow.name = "CommandArrow"
		arrow.text = "›"
		arrow.custom_minimum_size.x = 16.0
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow.add_theme_font_size_override("font_size", 22)
		arrow.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(arrow)

		button.pressed.connect(_on_title_command_pressed.bind(action_id))
		button.focus_entered.connect(_refresh_title_command_visuals.bind(button))
		button.focus_exited.connect(_refresh_title_command_visuals.bind(button))
		button.mouse_entered.connect(button.grab_focus)
		button.mouse_entered.connect(_refresh_title_command_visuals.bind(button))
		_command_list.add_child(button)
		_command_buttons.append(button)


func _refresh_title_command_visuals(button: Button) -> void:
	var active := button.has_focus() or bool(button.get_meta("ffxvi_hovered", false))
	var number := button.find_child("CommandNumber", true, false) as Label
	var title := button.find_child("CommandTitle", true, false) as Label
	var arrow := button.find_child("CommandArrow", true, false) as Label
	if number != null:
		number.add_theme_color_override("font_color",
			ThemeFactory.FFXVI_GOLD if active else ThemeFactory.FFXVI_EMERALD)
	if title != null:
		title.add_theme_color_override("font_color",
			ThemeFactory.FFXVI_GOLD if active else ThemeFactory.FFXVI_IVORY)
	if arrow != null:
		arrow.add_theme_color_override("font_color",
			ThemeFactory.FFXVI_GOLD if active else ThemeFactory.COL_TEXT_MUTED)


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
	stack.offset_top = -128.0
	stack.offset_bottom = -16.0
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.z_index = 6
	add_child(stack)

	_prompt_label = _make_title_label("BeginShiftPrompt", "SELECT A COMMAND", 10,
		PAPER, true)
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
	row.add_child(_make_keycap("↑ / ↓", "NAVIGATE"))
	row.add_child(_make_keycap("ENTER", "SELECT"))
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


func _layout_screen() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var viewport_width := size.x
	var viewport_height := size.y
	var art_width := viewport_width * 0.52
	if is_instance_valid(_art_viewport):
		_art_viewport.position = Vector2.ZERO
		_art_viewport.size = Vector2(art_width, viewport_height)
	if is_instance_valid(_art_motion) and is_instance_valid(_art_layer):
		_art_motion.position = Vector2.ZERO
		_art_motion.scale = Vector2.ONE * 1.045
		# The image itself overscans the full viewport, while its clipped Control
		# parent exposes only the left lane so no pharmacist art sits beneath copy.
		_art_layer.position = Vector2(-viewport_width * 0.30 - ART_OVERSCAN,
			-ART_OVERSCAN)
		_art_layer.size = size + Vector2.ONE * ART_OVERSCAN * 2.0
	if is_instance_valid(_emerald_glow):
		_emerald_glow.position = Vector2(art_width - viewport_width * 0.08,
			-viewport_height * 0.08)
		_emerald_glow.size = Vector2(viewport_width * 0.68, viewport_height * 1.16)
	if is_instance_valid(_sunbeams):
		_sunbeams.scale = Vector2(viewport_width / REFERENCE_RAY_SIZE.x,
			viewport_height / REFERENCE_RAY_SIZE.y)

	var right_width := viewport_width - art_width
	var content_margin := clampf(viewport_width * 0.03, 18.0, 42.0)
	var content_width := maxf(220.0, right_width - content_margin * 2.0)
	var lockup_top := maxf(28.0, viewport_height * 0.085)
	var lockup_height := 205.0
	var lockup_scale := clampf(minf(content_width / 540.0, viewport_height / 760.0),
		0.52, 1.0)
	if is_instance_valid(_title_lockup):
		_title_lockup.size = Vector2(content_width, lockup_height)
		_title_lockup.pivot_offset = _title_lockup.size * 0.5
		var lockup_visual_offset := _title_lockup.size * (1.0 - lockup_scale) * 0.5
		_title_lockup.position = Vector2(art_width + content_margin, lockup_top) \
			- lockup_visual_offset
		_title_lockup.scale = Vector2.ONE * lockup_scale

	var prompt_top := maxf(lockup_top + lockup_height * lockup_scale + 18.0,
		viewport_height * 0.36)
	if is_instance_valid(_play_prompt):
		_play_prompt.position = Vector2(art_width + content_margin, prompt_top)
		_play_prompt.size = Vector2(content_width, 32.0)
	if is_instance_valid(_command_list):
		var row_height := 44.0 if viewport_height >= 760.0 else 40.0 if viewport_height >= 600.0 else 36.0
		var row_gap := 4.0 if viewport_height >= 760.0 else 3.0 if viewport_height >= 600.0 else 2.0
		var command_width := minf(380.0, content_width)
		var command_height := row_height * float(_command_buttons.size()) \
			+ row_gap * float(maxi(0, _command_buttons.size() - 1))
		var footer_top := viewport_height - 128.0
		var maximum_top := maxf(prompt_top + 38.0, footer_top - command_height - 14.0)
		var desired_top := maxf(viewport_height * 0.50, prompt_top + 42.0)
		var command_top := minf(desired_top, maximum_top)
		var command_left := art_width + content_margin + (content_width - command_width) * 0.5
		_command_list.position = Vector2(command_left, command_top)
		_command_list.size = Vector2(command_width, command_height)
		_command_list.add_theme_constant_override("separation", int(row_gap))
		for button in _command_buttons:
			button.custom_minimum_size = Vector2(command_width, row_height)
			button.size = Vector2(command_width, row_height)


func _input(event: InputEvent) -> void:
	if _transitioning or _exit_modal_is_open():
		return
	var key_code := 0
	var key_pressed := false
	if event is InputEventKey:
		var key_event := event as InputEventKey
		key_code = key_event.keycode
		key_pressed = key_event.pressed and not key_event.echo
	var cancel_pressed := (not event is InputEventMouseButton \
		and event.is_action_pressed("ui_cancel")) or (key_pressed and key_code == KEY_ESCAPE)
	if cancel_pressed:
		_request_quit_to_desktop()
		get_viewport().set_input_as_handled()
		return
	var accept_pressed := (not event is InputEventMouseButton \
		and event.is_action_pressed("ui_accept")) \
		or (key_pressed and key_code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	if accept_pressed:
		_begin_transition()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _transitioning or _exit_modal_is_open() or not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
		_begin_transition()
		accept_event()


func _exit_modal_is_open() -> bool:
	return is_instance_valid(_exit_confirmation) \
		and _exit_confirmation.has_method("is_open") \
		and bool(_exit_confirmation.call("is_open"))


func _on_title_command_pressed(command: String) -> void:
	match command:
		"Continue":
			_begin_transition()
		"NewGame":
			_route_to_scene(NEW_GAME_SCENE)
		"LoadCareer":
			_route_to_scene(LOAD_CAREER_SCENE)
		"Settings":
			_route_to_scene(SETTINGS_SCENE)
		"Quit":
			_request_quit_to_desktop()


func _route_to_scene(scene_path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	_play_ui_click()
	var opened: bool = await MenuStyle.transition_to(get_tree(), scene_path)
	if not opened and is_instance_valid(self):
		_transitioning = false


func _request_quit_to_desktop() -> void:
	if _exit_modal_is_open():
		return
	_exit_confirmation = ConfirmActionModalScript.present(self,
		"EXIT PPS — THE PRACTICE?", "Close PPS — The Practice and leave the simulation?",
		"UNSAVED · SESSION PROGRESS MAY BE LOST", "gold", "EXIT PPS", "coral",
		Callable(self, "_confirm_quit_to_desktop"))


func _confirm_quit_to_desktop() -> void:
	get_tree().quit()


func _begin_transition() -> void:
	if _transitioning or _exit_modal_is_open():
		return
	_transitioning = true
	_play_ui_confirm()
	_change_to_main_menu()


func _change_to_main_menu() -> void:
	var packed := load(MAIN_MENU_SCENE) as PackedScene
	if packed == null:
		_transitioning = false
		push_error("LiveTitleScreen: main menu scene is missing: %s" % MAIN_MENU_SCENE)
		return
	var tree := get_tree()
	if UiSettings.reduced_motion():
		var reduced_result := tree.change_scene_to_packed(packed)
		if reduced_result != OK:
			_transitioning = false
			push_error("LiveTitleScreen: could not open main menu (%s)" % error_string(reduced_result))
		return

	var layer := CanvasLayer.new()
	layer.name = "TitleToMainMenuCrossfade"
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	var shade := ColorRect.new()
	shade.name = "EmeraldCrossfadeShade"
	shade.color = Color(EMERALD_INK.r, EMERALD_INK.g, EMERALD_INK.b, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade_out := layer.create_tween()
	fade_out.tween_property(shade, "color:a", 1.0, TRANSITION_HALF_SECONDS)
	fade_out.tween_callback(_commit_main_menu_transition.bind(tree, packed, layer, shade))


func _commit_main_menu_transition(tree: SceneTree, packed: PackedScene,
		layer: CanvasLayer, shade: ColorRect) -> void:
	var result := tree.change_scene_to_packed(packed)
	if result != OK:
		_transitioning = false
		layer.queue_free()
		push_error("LiveTitleScreen: could not open main menu (%s)" % error_string(result))
		return
	var reveal := layer.create_tween()
	reveal.tween_property(shade, "color:a", 0.0, TRANSITION_HALF_SECONDS)
	reveal.tween_callback(layer.queue_free)


func _change_to_top_level_menu_legacy() -> void:
	# Legacy compatibility only. The new Continue/Play action uses the direct
	# main-menu route above, while integrations may still explicitly request this.
	if ResourceLoader.exists(TOP_LEVEL_MENU_SCENE):
		await MenuStyle.transition_to(get_tree(), TOP_LEVEL_MENU_SCENE)


func _play_ui_click() -> void:
	_play_ui_cue("ui_click")


func _play_ui_confirm() -> void:
	_play_ui_cue("ui_confirm")


func _play_ui_cue(cue_id: String) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager == null:
		audio_manager = get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id)


func _start_title_ambience() -> void:
	var pharmacy_audio := get_node_or_null("/root/PharmacyAudio")
	if pharmacy_audio == null or not pharmacy_audio.has_method("start_pharmacy_ambience"):
		return
	# PharmacyAudio's Ambience bus is already set from the saved Sound settings;
	# requesting the loop does not override its saved level or the mute switch.
	pharmacy_audio.call("start_pharmacy_ambience")
	_title_ambience_started = true


func _stop_title_ambience() -> void:
	if not _title_ambience_started:
		return
	var pharmacy_audio := get_node_or_null("/root/PharmacyAudio")
	if pharmacy_audio != null and pharmacy_audio.has_method("stop_pharmacy_ambience"):
		pharmacy_audio.call("stop_pharmacy_ambience")
	_title_ambience_started = false
