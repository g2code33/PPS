extends Control
class_name ConfirmActionModal
## Reusable, keyboard-safe confirmation dialog for leaving PPS or discarding shift work.
## All surfaces are StyleBoxFlat / vector UI so the modal remains lightweight on GL Compatibility.

signal confirmed
signal cancelled

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const VectorIconScript := preload("res://scripts/ui/career_vector_icon.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

const MODAL_WIDTH := 460.0
const MODAL_HEIGHT := 300.0
const MOTION_SECONDS := 0.14
const SCRIM := Color(0.02, 0.04, 0.03, 0.84)
const GLASS := Color(0.04, 0.08, 0.07, 0.96)
const GHOST := Color(0.015, 0.028, 0.023, 0.88)
const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const CORAL := Color("#F07867")
const PAPER := Color("#F3F6F1")
const MUTED := Color("#A9B8AF")

var _dialog_title := "CONFIRM ACTION"
var _description := "Are you sure you want to continue?"
var _status_message := ""
var _status_tone := "emerald"
var _confirm_label := "CONFIRM EXIT"
var _confirm_tone := "coral"
var _previous_focus: Control
var _dialog_panel: PanelContainer
var _cancel_button: Button
var _confirm_button: Button
var _closing := false
var _accepted := false


static func present(
		owner: Node,
		dialog_title: String,
		description: String,
		status_message: String,
		status_tone: String = "emerald",
		confirm_label: String = "CONFIRM EXIT",
		confirm_tone: String = "coral",
		on_confirm: Callable = Callable(),
		on_cancel: Callable = Callable()
) -> ConfirmActionModal:
	if owner == null or not is_instance_valid(owner) or not owner.is_inside_tree():
		return null
	var modal := ConfirmActionModal.new()
	modal._dialog_title = dialog_title.strip_edges().to_upper()
	modal._description = description.strip_edges()
	modal._status_message = status_message.strip_edges()
	modal._status_tone = status_tone.to_lower()
	modal._confirm_label = confirm_label.strip_edges().to_upper()
	modal._confirm_tone = confirm_tone.to_lower()
	if on_confirm.is_valid():
		modal.confirmed.connect(on_confirm, CONNECT_ONE_SHOT)
	if on_cancel.is_valid():
		modal.cancelled.connect(on_cancel, CONNECT_ONE_SHOT)
	owner.add_child(modal)
	return modal


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 4096
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_previous_focus = get_viewport().gui_get_focus_owner() as Control
	# Reapply the full-rect anchors only after this Control has its real parent
	# and is inside the tree. Owners can use different layout/viewport geometry.
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	_build_modal()
	resized.connect(_layout_modal)
	get_viewport().size_changed.connect(_layout_modal)
	_layout_modal()
	_dialog_panel.pivot_offset = _dialog_panel.size * 0.5
	_cancel_button.call_deferred("grab_focus")
	_play_audio("ui_open")
	if UiSettings.reduced_motion():
		modulate.a = 1.0
		_dialog_panel.scale = Vector2.ONE
		return
	modulate.a = 0.0
	_dialog_panel.scale = Vector2(0.96, 0.96)
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, MOTION_SECONDS)
	tween.tween_property(_dialog_panel, "scale", Vector2.ONE, MOTION_SECONDS)


func _build_modal() -> void:
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "DialogPanel"
	_dialog_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dialog_panel.custom_minimum_size = Vector2(MODAL_WIDTH, MODAL_HEIGHT)
	_dialog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := ThemeFactory.create_pharmacy_glass_panel("gold", 12)
	panel_style.bg_color = GLASS
	panel_style.border_color = Color(0.78, 0.86, 0.82, 0.60)
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 20.0
	panel_style.content_margin_right = 20.0
	panel_style.content_margin_top = 18.0
	panel_style.content_margin_bottom = 16.0
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	panel_style.shadow_size = 16
	panel_style.shadow_offset = Vector2(0.0, 5.0)
	_dialog_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_dialog_panel)

	var content := VBoxContainer.new()
	content.name = "DialogContent"
	content.add_theme_constant_override("separation", 12)
	_dialog_panel.add_child(content)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 12)
	content.add_child(header)

	var emblem := VectorIconScript.new() as Control
	emblem.name = "ExitShieldEmblem"
	emblem.set("icon_kind", "shield")
	emblem.set("accent_color", CORAL)
	header.add_child(emblem)
	# The icon script supplies its own 42 px default minimum; keep this modal's
	# warning medallion crisp at the requested 36 px size.
	emblem.custom_minimum_size = Vector2(36.0, 36.0)
	emblem.size = Vector2(36.0, 36.0)

	var header_copy := VBoxContainer.new()
	header_copy.name = "HeaderCopy"
	header_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	header_copy.add_theme_constant_override("separation", 2)
	header.add_child(header_copy)

	var eyebrow := Label.new()
	eyebrow.name = "Eyebrow"
	eyebrow.text = "CONFIRM ACTION"
	eyebrow.add_theme_font_size_override("font_size", 9)
	eyebrow.add_theme_constant_override("font_spacing", 2)
	eyebrow.add_theme_color_override("font_color", EMERALD)
	header_copy.add_child(eyebrow)

	var title := Label.new()
	title.name = "DialogTitle"
	title.text = _dialog_title
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", PAPER)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.52))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_copy.add_child(title)

	var description := Label.new()
	description.name = "Description"
	description.text = _description
	description.custom_minimum_size.y = 34.0
	description.add_theme_font_size_override("font_size", 13)
	description.add_theme_color_override("font_color", MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(description)

	var status_panel := PanelContainer.new()
	status_panel.name = "SaveStatusPill"
	status_panel.custom_minimum_size.y = 32.0
	status_panel.add_theme_stylebox_override("panel", _status_style())
	content.add_child(status_panel)
	var status := Label.new()
	status.name = "StatusText"
	status.text = _status_message
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_constant_override("font_spacing", 1)
	status.add_theme_color_override("font_color", _tone_color(_status_tone))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_panel.add_child(status)

	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)

	_cancel_button = _make_action_button("CancelAction", "CANCEL  [ESC]", EMERALD, false)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	actions.add_child(_cancel_button)
	_confirm_button = _make_action_button("ConfirmAction", _confirm_label,
		_tone_color(_confirm_tone), true)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	actions.add_child(_confirm_button)

	var accent_edge := TextureRect.new()
	accent_edge.name = "GoldCoralEmeraldTopAccent"
	accent_edge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	accent_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	accent_edge.stretch_mode = TextureRect.STRETCH_SCALE
	accent_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_edge.z_index = 4
	accent_edge.texture = _make_accent_texture()
	add_child(accent_edge)
	set_meta("pps_confirm_accent", accent_edge)


func _make_action_button(node_name: String, text_value: String, accent: Color,
			filled: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0.0, 44.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_constant_override("h_separation", 6)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.12) if filled else GHOST
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.86)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	var hover := normal.duplicate(true) as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.22 if filled else 0.12)
	var pressed := normal.duplicate(true) as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.34 if filled else 0.19)
	var focus := normal.duplicate(true) as StyleBoxFlat
	focus.set_border_width_all(2)
	var disabled := normal.duplicate(true) as StyleBoxFlat
	disabled.bg_color = Color(0.10, 0.14, 0.12, 0.7)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_focus_color", PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED)
	return button


func _status_style() -> StyleBoxFlat:
	var accent := _tone_color(_status_tone)
	var style := ThemeFactory.create_difficulty_pill_style(
		"gold" if _status_tone == "gold" else "emerald")
	if _status_tone == "coral":
		style.bg_color = Color(accent.r, accent.g, accent.b, 0.10)
		style.border_color = Color(accent.r, accent.g, accent.b, 0.66)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _tone_color(tone: String) -> Color:
	match tone:
		"gold", "warning":
			return GOLD
		"coral", "danger":
			return CORAL
		_:
			return EMERALD


func _make_accent_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	gradient.colors = PackedColorArray([GOLD, CORAL, EMERALD])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 3
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _layout_modal() -> void:
	if not is_instance_valid(_dialog_panel):
		return
	var viewport_size := size if size.x > 0.0 and size.y > 0.0 else get_viewport_rect().size
	var width := minf(MODAL_WIDTH, maxf(300.0, viewport_size.x - 28.0))
	var height := minf(MODAL_HEIGHT, maxf(250.0, viewport_size.y - 28.0))
	var panel_position := (viewport_size - Vector2(width, height)) * 0.5

	# Use explicit top-left anchors and offsets rather than relying on inherited
	# layout state; the dialog must stay compact even when its owner is resized.
	_dialog_panel.anchor_left = 0.0
	_dialog_panel.anchor_top = 0.0
	_dialog_panel.anchor_right = 0.0
	_dialog_panel.anchor_bottom = 0.0
	_dialog_panel.offset_left = panel_position.x
	_dialog_panel.offset_top = panel_position.y
	_dialog_panel.offset_right = panel_position.x + width
	_dialog_panel.offset_bottom = panel_position.y + height

	var accent := get_meta("pps_confirm_accent") as TextureRect if has_meta("pps_confirm_accent") else null
	if accent != null:
		accent.anchor_left = 0.0
		accent.anchor_top = 0.0
		accent.anchor_right = 0.0
		accent.anchor_bottom = 0.0
		accent.offset_left = panel_position.x + 12.0
		accent.offset_top = panel_position.y
		accent.offset_right = panel_position.x + width - 12.0
		accent.offset_bottom = panel_position.y + 3.0


func _input(event: InputEvent) -> void:
	if not is_open() or _closing:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()


func _on_cancel_pressed() -> void:
	_close(false)


func _on_confirm_pressed() -> void:
	_close(true)


func _close(accepted: bool) -> void:
	if _closing:
		return
	_closing = true
	_accepted = accepted
	_play_audio("ui_close")
	if UiSettings.reduced_motion():
		_finish_close()
		return
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, MOTION_SECONDS)
	tween.tween_property(_dialog_panel, "scale", Vector2(0.96, 0.96), MOTION_SECONDS)
	tween.finished.connect(_finish_close, CONNECT_ONE_SHOT)


func _finish_close() -> void:
	visible = false
	if _accepted:
		confirmed.emit()
	else:
		cancelled.emit()
		if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree():
			_previous_focus.grab_focus()
	queue_free()


func is_open() -> bool:
	return visible and not _closing


func _play_audio(cue_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# PharmacyAudio exposes ui_open/ui_close directly. Map those cues to the
	# legacy AudioManager vocabulary when only that router is present.
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id)
		return
	audio_manager = get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		var legacy_cue := "ui_panel_open" if cue_id == "ui_open" else "ui_panel_close"
		audio_manager.call("play_ui", legacy_cue)
