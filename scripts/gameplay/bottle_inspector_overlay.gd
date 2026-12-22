class_name BottleInspectorOverlay
extends CanvasLayer
## Pausing, keyboard-accessible glassmorphic medicine label.

signal label_closed()
signal formulary_requested(drug_id: String)

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const FormularyDatabase := preload("res://scripts/data/formulary_database.gd")
const COL_CORAL := Color(0.96, 0.34, 0.29, 1.0)

@export var pause_tree_on_open := true

var _root: Control
var _frame: PanelContainer
var _generic_name: Label
var _brand_name: Label
var _drug_class: Label
var _strength: Label
var _dosage_form: Label
var _batch_number: Label
var _expiry_date: Label
var _expired_badge: Label
var _formulary_button: Button
var _close_button: Button
var _is_open := false
var _drug_id := ""
var _pause_before_open := false
var _mouse_mode_before_open := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	_build_overlay()
	get_viewport().size_changed.connect(_layout_overlay)
	_root.visible = false
	_layout_overlay()


static func ensure_inspect_action() -> void:
	if not InputMap.has_action("inspect_item"):
		InputMap.add_action("inspect_item")
	var has_r := false
	for event in InputMap.action_get_events("inspect_item"):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.keycode == KEY_R or key_event.physical_keycode == KEY_R:
				has_r = true
				break
	if not has_r:
		var key_event := InputEventKey.new()
		key_event.keycode = KEY_R
		key_event.physical_keycode = KEY_R
		InputMap.action_add_event("inspect_item", key_event)


func _build_overlay() -> void:
	_root = Control.new()
	_root.name = "BottleInspectorRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.name = "BackdropDimmer"
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.012, 0.025, 0.022, 0.76)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dimmer)

	_frame = PanelContainer.new()
	_frame.name = "BottleLabelCard"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(_frame)

	var margin := MarginContainer.new()
	margin.name = "CardMargin"
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(margin)

	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)
	var header_stack := VBoxContainer.new()
	header_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_stack.add_theme_constant_override("separation", 2)
	header.add_child(header_stack)
	var eyebrow := _make_label("Eyebrow", "PPS PHARMACY  ·  STOCK LABEL", 9,
		ThemeFactory.COL_EMERALD, true)
	header_stack.add_child(eyebrow)
	_generic_name = _make_label("GenericName", "Medicine", 24,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	_generic_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_stack.add_child(_generic_name)
	_close_button = _make_button("CloseLabel", "[R / ESC] CLOSE LABEL", ThemeFactory.COL_GOLD)
	_close_button.custom_minimum_size = Vector2(150.0, 46.0)
	_close_button.pressed.connect(close_label)
	header.add_child(_close_button)

	content.add_child(_make_rule())
	_brand_name = _make_label("BrandName", "BRAND  ·  —", 11, ThemeFactory.COL_TEXT_MUTED)
	_brand_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_brand_name)
	_drug_class = _make_label("DrugClass", "DRUG CLASS  ·  —", 10,
		ThemeFactory.COL_EMERALD, true)
	_drug_class.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_drug_class)

	var grid := GridContainer.new()
	grid.name = "LabelDetails"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	_strength = _add_detail(grid, "STRENGTH", "StrengthValue", "—")
	_dosage_form = _add_detail(grid, "DOSAGE FORM", "DosageFormValue", "—")
	_batch_number = _add_detail(grid, "BATCH / LOT", "BatchValue", "—")
	_expiry_date = _add_detail(grid, "EXPIRY DATE", "ExpiryValue", "—")

	_expired_badge = _make_label("ExpiredNotice", "EXPIRED — DO NOT DISPENSE", 11, COL_CORAL, true)
	_expired_badge.visible = false
	content.add_child(_expired_badge)
	content.add_child(_make_rule())
	var notice := _make_label("TrainingNotice",
		"TRAINING PROP ONLY  ·  Confirm product, patient, batch and expiry before use.",
		9, ThemeFactory.COL_TEXT_MUTED)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(notice)

	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	_formulary_button = _make_button("OpenInFormulary", "[F] OPEN IN FORMULARY",
		ThemeFactory.COL_EMERALD)
	_formulary_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_formulary_button.pressed.connect(_request_formulary)
	actions.add_child(_formulary_button)
	var close_action := _make_button("CloseLabelAction", "[R / ESC] CLOSE LABEL",
		ThemeFactory.COL_GOLD)
	close_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_action.pressed.connect(close_label)
	actions.add_child(close_action)


func _add_detail(parent: GridContainer, caption: String, value_name: String,
		value_text: String) -> Label:
	var cell := PanelContainer.new()
	cell.name = value_name + "Cell"
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_theme_stylebox_override("panel", _detail_style())
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 3)
	cell.add_child(stack)
	stack.add_child(_make_label("Caption", caption, 8, ThemeFactory.COL_TEXT_MUTED, true))
	var value := _make_label(value_name, value_text, 13, ThemeFactory.COL_TEXT_PRIMARY, true)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(value)
	parent.add_child(cell)
	return value


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.28))
		label.add_theme_constant_override("outline_size", 1)
	return label


func _make_button(node_name: String, text_value: String, accent: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size.y = 46.0
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 9)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.11)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.66)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 9.0
	normal.content_margin_right = 9.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.23)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_TEXT_PRIMARY
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	return button


func _make_rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1.0
	rule.color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.4)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _panel_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(12, true)
	style.bg_color = Color(ThemeFactory.COL_BG_GLASS.r, ThemeFactory.COL_BG_GLASS.g,
		ThemeFactory.COL_BG_GLASS.b, 0.96)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.56)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.shadow_size = 10
	return style


func _detail_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(7, false)
	style.bg_color = Color(0.015, 0.035, 0.03, 0.68)
	style.border_color = Color(ThemeFactory.COL_BORDER_SUBTLE.r,
		ThemeFactory.COL_BORDER_SUBTLE.g, ThemeFactory.COL_BORDER_SUBTLE.b, 0.42)
	style.shadow_size = 0
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _layout_overlay() -> void:
	if not is_instance_valid(_frame):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(660.0, maxf(300.0, viewport_size.x - 32.0))
	var height := minf(430.0, maxf(300.0, viewport_size.y - 32.0))
	_frame.position = (viewport_size - Vector2(width, height)) * 0.5
	_frame.size = Vector2(width, height)


func open_label(label_data: Dictionary) -> void:
	if not is_instance_valid(_root):
		return
	if not _is_open:
		_pause_before_open = get_tree().paused
		_mouse_mode_before_open = Input.mouse_mode
		if pause_tree_on_open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().paused = true
		_is_open = true
		add_to_group("bottle_label_inspector_open")
	var data := label_data.duplicate(true)
	_drug_id = str(data.get("drug_id", "")).strip_edges().to_lower()
	var drug := FormularyDatabase.get_drug_by_id(_drug_id)
	var generic := str(data.get("generic_name", drug.get("generic_name",
		data.get("display_name", "Unknown medicine"))))
	var brands: Array = drug.get("brand_names", []) as Array
	var brand := str(data.get("brand_name", "")).strip_edges()
	if brand.is_empty():
		brand = ", ".join(brands) if not brands.is_empty() else "Not listed"
	_generic_name.text = generic
	_brand_name.text = "BRAND  ·  %s" % brand
	var drug_class_text := str(drug.get("drug_class", data.get("drug_class", "Not listed in training formulary")))
	_drug_class.text = "DRUG CLASS  ·  %s" % drug_class_text
	_strength.text = str(data.get("strength", "Not listed"))
	_dosage_form.text = str(data.get("dosage_form", "Not listed"))
	_batch_number.text = str(data.get("batch_number", "Not listed"))
	var expiry := str(data.get("expiry_date", "Not listed"))
	var expired := bool(data.get("is_expired", false)) or _date_is_expired(expiry)
	_expiry_date.text = expiry + ("  ·  EXPIRED" if expired else "")
	_expiry_date.add_theme_color_override("font_color",
		COL_CORAL if expired else ThemeFactory.COL_TEXT_PRIMARY)
	_expired_badge.visible = expired
	_formulary_button.disabled = drug.is_empty()
	_root.visible = true
	call_deferred("_focus_close_button")


func _focus_close_button() -> void:
	if _is_open and is_instance_valid(_close_button):
		_close_button.grab_focus()


func close_label() -> void:
	if not _is_open:
		return
	_is_open = false
	_root.visible = false
	remove_from_group("bottle_label_inspector_open")
	var focus_owner := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner) and _root.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
	if pause_tree_on_open:
		get_tree().paused = _pause_before_open
		Input.mouse_mode = _mouse_mode_before_open
	label_closed.emit()


func is_open() -> bool:
	return _is_open


func _request_formulary() -> void:
	if _drug_id.is_empty() or _formulary_button.disabled:
		return
	var requested_id := _drug_id
	# Restore the state that existed before this label opened before asking the
	# ShiftHUD to open the Formulary (which takes pause ownership itself).
	close_label()
	formulary_requested.emit(requested_id)


func _input(event: InputEvent) -> void:
	if not _is_open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if key == KEY_F or event.is_action_pressed("toggle_formulary"):
		_request_formulary()
		get_viewport().set_input_as_handled()
	elif key == KEY_R or key == KEY_ESCAPE or event.is_action_pressed("ui_cancel"):
		close_label()
		get_viewport().set_input_as_handled()


func _date_is_expired(expiry: String) -> bool:
	var parts := expiry.strip_edges().split("-")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var year := int(parts[0])
	var month := int(parts[1])
	if month < 1 or month > 12:
		return false
	var today := Time.get_date_dict_from_system(true)
	return year < int(today.get("year", 0)) or (year == int(today.get("year", 0))
		and month < int(today.get("month", 1)))
