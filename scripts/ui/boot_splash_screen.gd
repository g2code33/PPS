extends Control
## Minimal two-stage startup card: a black PPS mark, then the existing title menu.
## Timing and typography are CanvasItem/Tween based for GL Compatibility hardware.

const LIVE_TITLE_SCENE := "res://scenes/ui/live_title_screen.tscn"
const FADE_IN_SECONDS := 0.5
const HOLD_SECONDS := 2.2
const CROSSFADE_SECONDS := 0.45
const HANDOFF_HALF_SECONDS := CROSSFADE_SECONDS * 0.5
const BootGlowScript := preload("res://scripts/ui/boot_splash_glow.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

var _background: ColorRect
var _glow: Control
var _lockup: VBoxContainer
var _wordmark: Label
var _practice: Label
var _intro_tween: Tween
var _handoff_started := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_build_stage()
	resized.connect(_layout_stage)
	get_viewport().size_changed.connect(_layout_stage)
	_layout_stage()
	set_process(false)
	_play_ui_cue("ui_open")
	_start_intro_sequence()


func _build_stage() -> void:
	_background = ColorRect.new()
	_background.name = "PitchBlackBackground"
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.color = Color.BLACK
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	_glow = BootGlowScript.new() as Control
	_glow.name = "BootRadialGlow"
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)

	_lockup = VBoxContainer.new()
	_lockup.name = "BootLockup"
	_lockup.anchor_left = 0.5
	_lockup.anchor_right = 0.5
	_lockup.anchor_top = 0.5
	_lockup.anchor_bottom = 0.5
	_lockup.offset_left = -300.0
	_lockup.offset_right = 300.0
	_lockup.offset_top = -74.0
	_lockup.offset_bottom = 74.0
	_lockup.alignment = BoxContainer.ALIGNMENT_CENTER
	_lockup.add_theme_constant_override("separation", 5)
	_lockup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lockup)

	_wordmark = Label.new()
	_wordmark.name = "BootPPSMark"
	_wordmark.text = "PPS"
	_wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wordmark.add_theme_font_size_override("font_size", 72)
	_wordmark.add_theme_constant_override("font_spacing", 14)
	_wordmark.add_theme_color_override("font_color", Color("#F2F4EF"))
	_wordmark.add_theme_color_override("font_shadow_color", Color(0.12, 0.56, 0.36, 0.26))
	_wordmark.add_theme_constant_override("shadow_offset_x", 0)
	_wordmark.add_theme_constant_override("shadow_offset_y", 2)
	_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lockup.add_child(_wordmark)

	var accent := ColorRect.new()
	accent.name = "BootAccentRule"
	accent.color = Color(0.48, 0.70, 0.53, 0.78)
	accent.custom_minimum_size = Vector2(46.0, 1.0)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lockup.add_child(accent)

	_practice = Label.new()
	_practice.name = "BootPracticeLine"
	_practice.text = "THE PRACTICE"
	_practice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_practice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_practice.add_theme_font_size_override("font_size", 16)
	_practice.add_theme_constant_override("font_spacing", 4)
	_practice.add_theme_color_override("font_color", Color("#D9E8DE"))
	_practice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lockup.add_child(_practice)
	_lockup.modulate.a = 0.0


func _layout_stage() -> void:
	if not is_instance_valid(_lockup):
		return
	var type_scale := clampf(minf(size.x / 1080.0, size.y / 720.0), 0.64, 1.0)
	_wordmark.add_theme_font_size_override("font_size", roundi(72.0 * type_scale))
	_practice.add_theme_font_size_override("font_size", roundi(16.0 * type_scale))
	_lockup.pivot_offset = _lockup.size * 0.5


func _start_intro_sequence() -> void:
	if _lockup == null or not is_instance_valid(_lockup):
		return
	if UiSettings.reduced_motion():
		_lockup.modulate.a = 1.0
		_glow.set("intensity", 0.78)
		_intro_tween = create_tween()
		_intro_tween.tween_interval(HOLD_SECONDS)
		_intro_tween.tween_callback(_begin_handoff)
		return

	_intro_tween = create_tween()
	_intro_tween.tween_property(_lockup, "modulate:a", 1.0, FADE_IN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.parallel().tween_property(_glow, "intensity", 0.78, FADE_IN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_interval(HOLD_SECONDS)
	_intro_tween.tween_callback(_begin_handoff)


func _input(event: InputEvent) -> void:
	if _handoff_started or not _is_skip_input(event):
		return
	_begin_handoff()
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _handoff_started or not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
		_begin_handoff()
		accept_event()


func _is_skip_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= 0.45
	return false


func _begin_handoff() -> void:
	if _handoff_started:
		return
	_handoff_started = true
	if _intro_tween != null and _intro_tween.is_running():
		_intro_tween.kill()
	var packed := load(LIVE_TITLE_SCENE) as PackedScene
	if packed == null:
		_handoff_started = false
		push_error("BootSplashScreen: could not load title scene %s" % LIVE_TITLE_SCENE)
		return
	var tree := get_tree()
	if UiSettings.reduced_motion():
		var reduced_result := tree.change_scene_to_packed(packed)
		if reduced_result != OK:
			_handoff_started = false
			push_error("BootSplashScreen: could not open title scene (%s)" % error_string(reduced_result))
		return

	var layer := CanvasLayer.new()
	layer.name = "BootCrossfade"
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	var shade := ColorRect.new()
	shade.name = "CrossfadeShade"
	shade.color = Color(0.0, 0.0, 0.0, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade_out := layer.create_tween()
	fade_out.tween_property(shade, "color:a", 1.0, HANDOFF_HALF_SECONDS)
	fade_out.parallel().tween_property(_lockup, "modulate:a", 0.0, HANDOFF_HALF_SECONDS)
	fade_out.parallel().tween_property(_glow, "intensity", 0.0, HANDOFF_HALF_SECONDS)
	fade_out.tween_callback(_commit_handoff.bind(tree, packed, layer, shade))


func _commit_handoff(tree: SceneTree, packed: PackedScene, layer: CanvasLayer,
		shade: ColorRect) -> void:
	var result := tree.change_scene_to_packed(packed)
	if result != OK:
		_handoff_started = false
		_lockup.modulate.a = 1.0
		_glow.set("intensity", 0.78)
		layer.queue_free()
		push_error("BootSplashScreen: could not open title scene (%s)" % error_string(result))
		return
	var reveal := layer.create_tween()
	reveal.tween_property(shade, "color:a", 0.0, HANDOFF_HALF_SECONDS)
	reveal.tween_callback(layer.queue_free)


func _play_ui_cue(cue_id: String) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager == null:
		audio_manager = get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id)
