class_name ShiftHUD
extends CanvasLayer
## Glassmorphic in-shift HUD. This scene owns presentation and emits intent;
## the pharmacy station/gameplay owner remains authoritative for clinical rules.
## Edge-anchored clusters deliberately keep the centre of the 3D room open.

signal dispense_submitted(rx_id: String, checklist_state: Dictionary)
signal issue_flagged(rx_id: String)
signal pause_requested()
## Compatibility hooks retained for PlaySession and existing gameplay callers.
signal menu_requested()
signal perspective_requested()
signal patient_prompt_requested()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const PrescriptionCardScript := preload("res://scripts/ui/prescription_card.gd")
const FormularyOverlayScene := preload("res://scenes/ui/formulary_overlay.tscn")
const FormularyOverlayScript := preload("res://scripts/ui/formulary_overlay.gd")
const FormularyDatabase := preload("res://scripts/data/formulary_database.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

## Standalone F6 preview uses fictional sample data. Production instances turn this
## off until their active shift supplies real records.
@export var standalone_preview := true
## The production play scene keeps ownership of Escape and its existing PauseMenu.
@export var external_pause_owner := false

const EDGE_MARGIN := 16.0
const RX_MODAL_MAX_WIDTH := 944.0
const RX_MODAL_MAX_HEIGHT := 480.0
const RX_MODAL_CENTER_Y := 0.53
const FOOTER_HEIGHT := 54.0
const CORAL := Color(0.96, 0.34, 0.29, 1.0)

var _root: Control
var _rx_scrim: ColorRect
var _status_panel: PanelContainer
var _shift_badge: Label
var _career_profile_label: Label
var _profile_data: Dictionary = {}
var _career_progression: RefCounted
var _clock_label: Label
var _accuracy_label: Label
var _objective_label: Label
var _shift_progress_fill: ColorRect
var _queue_row: HBoxContainer
var _queue_data: Array[Dictionary] = []
var _queue_cards: Array[PanelContainer] = []
var _queue_limit := 4
var _xp_label: Label
var _dispensed_label: Label
var _pause_button: Button
var _perspective_button: Button
var _patient_prompt_button: Button
var _rx_card: Control
var _rx_toggle: Button
var _rx_open := false
var _focus_before_review: Control
var _review_tree_was_paused := false
var _review_mouse_mode_before_open := Input.MOUSE_MODE_VISIBLE
var _review_input_router: Node
var _review_move_was_enabled := true
var _review_look_was_enabled := true
var _review_gameplay_actions_were_enabled := true
var _bottom_panel: PanelContainer
var _context_label: Label
var _context_hint_text := ""
var _clinical_guidance_enabled := true
var _toast_canvas_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_title: Label
var _toast_detail: Label
var _toast_accent: ColorRect
var _toast_tween: Tween
var _pause_overlay: Control
var _pause_scrim: ColorRect
var _pause_open := false
var _confirmation: Control
var _formulary_overlay: CanvasLayer
var _focus_before_formulary: Control
var _active_prescription_data: Dictionary = {}
var _patient_available := false
var _patient_name := ""
var _mouse_mode_before_pause := Input.MOUSE_MODE_CAPTURED
var _audio_manager: Node
var _elapsed_seconds := 0.0
var _last_clock_second := -1
var _shift_index := 1
var _shift_progress := 0.0
var _accuracy_percent := 100
var _accuracy_known := true
var _xp_earned := 350
var _completed_orders := 3
var _total_orders := 15


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio_manager = get_node_or_null("/root/PharmacyAudio")
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_settings"):
		var settings: Dictionary = save_manager.call("get_settings")
		_clinical_guidance_enabled = bool(settings.get("clinical_guidance", true))
	layer = 5 if external_pause_owner else 20
	_career_progression = CareerProgressionScript.new()
	FormularyOverlayScript.ensure_toggle_action()
	_build_root()
	_build_review_scrim()
	_build_top_clusters()
	_build_prescription_dock()
	_build_footer()
	_build_feedback_toast()
	if not external_pause_owner:
		_build_pause_modal()
	get_viewport().size_changed.connect(_layout_for_viewport)
	if standalone_preview:
		load_prescription({})
		update_shift_stats(1.0, 350, 3, 15)
		update_patient_queue(_sample_queue())
	else:
		_rx_card.call("clear_prescription")
		_rx_open = false
		_accuracy_known = false
		_xp_earned = 0
		_completed_orders = 0
		_total_orders = 0
		_refresh_stats_labels()
		update_patient_queue([])
	set_prescription_open(standalone_preview, false)
	set_context_hint("Ready — Inspect prescription or select medication from shelf")
	_layout_for_viewport()
	call_deferred("_layout_for_viewport")


func _process(delta: float) -> void:
	if _pause_open or get_tree().paused:
		return
	_elapsed_seconds += delta
	var elapsed_whole := floori(_elapsed_seconds)
	if elapsed_whole != _last_clock_second:
		_last_clock_second = elapsed_whole
		_clock_label.text = _format_elapsed(elapsed_whole)


func _input(event: InputEvent) -> void:
	# BottleInspectorOverlay owns its F shortcut while the label card is open;
	# otherwise the HUD would open a second modal with the current-Rx seed.
	if not get_tree().get_nodes_in_group("bottle_label_inspector_open").is_empty():
		return

	if _rx_open:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			set_prescription_open(false)
			get_viewport().set_input_as_handled()
			return
		if _is_formulary_toggle(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo \
				and event.keycode == KEY_TAB:
			var focus_owner := get_viewport().gui_get_focus_owner()
			if is_instance_valid(focus_owner) and _rx_card.is_ancestor_of(focus_owner):
				return
			_focus_review_control((event as InputEventKey).shift_pressed)
			get_viewport().set_input_as_handled()
		return

	if _is_formulary_overlay_open():
		if _is_formulary_toggle(event):
			_formulary_overlay.call("close_formulary")
			get_viewport().set_input_as_handled()
		return

	if _is_formulary_toggle(event):
		if not _gameplay_pause_is_open():
			_open_formulary()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if not _pause_open:
			set_prescription_open(true)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if external_pause_owner:
			# PlaySession remains the single Escape router in the production scene.
			# Let it open the existing PauseMenu after this UI-level notification.
			pause_requested.emit()
			return
		if _pause_open:
			_resume_shift()
		else:
			_open_pause_modal()
		get_viewport().set_input_as_handled()


func _is_formulary_toggle(event: InputEvent) -> bool:
	if event.is_action_pressed("toggle_formulary"):
		return true
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo \
			and (key_event.keycode == KEY_F or key_event.physical_keycode == KEY_F)
	return false


func _is_formulary_overlay_open() -> bool:
	return is_instance_valid(_formulary_overlay) \
		and bool(_formulary_overlay.call("is_open"))


func _gameplay_pause_is_open() -> bool:
	if _pause_open or get_tree().paused:
		return true
	var pause_menu := get_parent().get_node_or_null("PauseMenu") if get_parent() != null else null
	return pause_menu != null and pause_menu.has_method("is_open") \
		and bool(pause_menu.call("is_open"))


func _open_formulary() -> void:
	_open_formulary_with_seed(_current_rx_primary_name(), _current_rx_drug_ids())


## PauseMenu's explicit Formulary action reuses the production HUD overlay.
func open_formulary_from_pause() -> void:
	_open_formulary()


## Opens the shared Formulary focused on a physical shelf item, while seeding the
## checker with the active Rx plus that item (up to its four-medicine limit).
func open_formulary_for_drug(drug_id: String) -> void:
	var normalized := drug_id.strip_edges().to_lower()
	var drug := FormularyDatabase.get_drug_by_id(normalized)
	if drug.is_empty():
		_open_formulary()
		return
	var seed := _current_rx_drug_ids()
	if normalized not in seed:
		if seed.size() >= 4:
			seed.pop_back()
		seed.append(normalized)
	_open_formulary_with_seed(str(drug.get("generic_name", "")), seed)


func _open_formulary_with_seed(initial_query: String, drug_ids: Array[String]) -> void:
	if _is_formulary_overlay_open():
		_formulary_overlay.call("open_formulary", initial_query, drug_ids)
		return
	_focus_before_formulary = get_viewport().gui_get_focus_owner()
	var overlay := FormularyOverlayScene.instantiate() as CanvasLayer
	overlay.name = "FormularyOverlay"
	overlay.layer = 100
	overlay.set("open_on_ready", false)
	overlay.set("pause_tree_on_open", true)
	overlay.set("demo_regimen_on_ready", false)
	_formulary_overlay = overlay
	add_child(overlay)
	overlay.connect("formulary_closed", Callable(self, "_on_formulary_closed"))
	overlay.connect("current_shift_rx_requested", Callable(self, "_on_formulary_current_rx_requested"))
	overlay.call("open_formulary", initial_query, drug_ids)


func is_formulary_open() -> bool:
	return _is_formulary_overlay_open()


func _on_formulary_closed() -> void:
	if is_instance_valid(_formulary_overlay):
		_formulary_overlay.queue_free()
	_formulary_overlay = null
	call_deferred("_restore_formulary_focus")


func _restore_formulary_focus() -> void:
	if is_instance_valid(_focus_before_formulary) \
			and _focus_before_formulary.is_visible_in_tree():
		_focus_before_formulary.grab_focus()
	_focus_before_formulary = null


func _on_formulary_current_rx_requested() -> void:
	if _is_formulary_overlay_open():
		_formulary_overlay.call("load_current_shift_rx", _current_rx_drug_ids())


func _current_rx_primary_name() -> String:
	var names := _current_rx_drug_names()
	return names[0] if not names.is_empty() else ""


func _current_rx_drug_names() -> Array[String]:
	var names: Array[String] = []
	var rx := _active_prescription_data
	var medicines: Variant = rx.get("medications", rx.get("items", []))
	if medicines is Array:
		for value in medicines as Array:
			if not value is Dictionary:
				continue
			var item: Dictionary = value as Dictionary
			var nested: Variant = item.get("medication", item.get("drug", item))
			var medication: Dictionary = nested as Dictionary if nested is Dictionary else item
			var name := str(item.get("drug_name", item.get("generic_name",
				item.get("name", medication.get("generic_name", medication.get("name", "")))))).strip_edges()
			if not name.is_empty() and name not in names:
				names.append(name)
	if names.is_empty():
		var nested: Variant = rx.get("medication", rx.get("drug", {}))
		var medication: Dictionary = nested as Dictionary if nested is Dictionary else {}
		var name := str(rx.get("drug_name", rx.get("generic_name",
			rx.get("name", medication.get("generic_name", medication.get("name", "")))))).strip_edges()
		if not name.is_empty():
			names.append(name)
	if names.is_empty() and standalone_preview:
		names.append("Amoxicillin")
	return names


func _current_rx_drug_ids() -> Array[String]:
	var result: Array[String] = []
	var rx := _active_prescription_data
	var medicines: Variant = rx.get("medications", rx.get("items", []))
	var records: Array = medicines as Array if medicines is Array else []
	if records.is_empty():
		records.append(rx)
	for value in records:
		if not value is Dictionary:
			continue
		var item: Dictionary = value as Dictionary
		var nested: Variant = item.get("medication", item.get("drug", item))
		var medication: Dictionary = nested as Dictionary if nested is Dictionary else item
		var explicit_id := str(item.get("formulary_drug_id", item.get("drug_id",
			medication.get("formulary_drug_id", medication.get("drug_id", ""))))).to_lower()
		if not explicit_id.is_empty() and not FormularyDatabase.get_drug_by_id(explicit_id).is_empty():
			if explicit_id not in result:
				result.append(explicit_id)
			continue
		var name := str(item.get("drug_name", item.get("generic_name",
			item.get("name", medication.get("generic_name", medication.get("name", "")))))).strip_edges()
		if name.is_empty():
			continue
		var matches: Array[Dictionary] = FormularyDatabase.search_drugs(name)
		if not matches.is_empty():
			var match_id := str(matches[0].get("id", ""))
			if not match_id.is_empty() and match_id not in result:
				result.append(match_id)
		if result.size() >= 4:
			break
	if result.is_empty() and standalone_preview:
		result.append("amoxicillin")
	return result


func _build_root() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func _build_review_scrim() -> void:
	_rx_scrim = ColorRect.new()
	_rx_scrim.name = "PrescriptionReviewScrim"
	_rx_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rx_scrim.color = Color(0.008, 0.018, 0.015, 0.48)
	_rx_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_rx_scrim.focus_mode = Control.FOCUS_NONE
	_rx_scrim.visible = false
	# Keep the patient dialogue bubble (z=40) below the review scrim.
	_rx_scrim.z_index = 50
	_rx_scrim.gui_input.connect(_on_review_scrim_gui_input)
	_root.add_child(_rx_scrim)


func _build_top_clusters() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "ShiftStatus"
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(10, true))
	_root.add_child(_status_panel)

	var status_content := VBoxContainer.new()
	status_content.name = "StatusContent"
	status_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_content.add_theme_constant_override("separation", 5)
	_status_panel.add_child(status_content)

	_shift_badge = _make_label("ShiftBadge", "SHIFT 01 • ACUTE CARE", 10,
		ThemeFactory.COL_EMERALD, true)
	status_content.add_child(_shift_badge)
	_career_profile_label = _make_label("CareerProfile", "DR. PHARMACIST • PHARMACY STUDENT", 8,
		ThemeFactory.COL_TEXT_MUTED)
	status_content.add_child(_career_profile_label)

	var progress_track := ColorRect.new()
	progress_track.name = "ShiftProgress"
	progress_track.custom_minimum_size = Vector2(0.0, 3.0)
	progress_track.color = Color(1.0, 1.0, 1.0, 0.10)
	progress_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_content.add_child(progress_track)
	_shift_progress_fill = ColorRect.new()
	_shift_progress_fill.name = "Fill"
	_shift_progress_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shift_progress_fill.anchor_right = 0.0
	_shift_progress_fill.offset_right = 0.0
	_shift_progress_fill.color = ThemeFactory.COL_GOLD
	_shift_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_track.add_child(_shift_progress_fill)

	var status_line := HBoxContainer.new()
	status_line.name = "ClockAndAccuracy"
	status_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_line.add_theme_constant_override("separation", 8)
	status_content.add_child(status_line)

	_clock_label = _make_label("ShiftClock", "00:00", 18, ThemeFactory.COL_TEXT_PRIMARY, true)
	_clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_line.add_child(_clock_label)

	var accuracy_pill := PanelContainer.new()
	accuracy_pill.name = "AccuracyPill"
	accuracy_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accuracy_pill.add_theme_stylebox_override("panel", _pill_style(ThemeFactory.COL_GOLD))
	status_line.add_child(accuracy_pill)
	_accuracy_label = _make_label("AccuracyValue", "100% ACCURACY", 8,
		ThemeFactory.COL_GOLD, true)
	_accuracy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	accuracy_pill.add_child(_accuracy_label)

	_objective_label = _make_label("Objective", "", 9, ThemeFactory.COL_TEXT_MUTED)
	_objective_label.clip_text = true
	_objective_label.visible = false
	status_content.add_child(_objective_label)

	_queue_row = HBoxContainer.new()
	_queue_row.name = "PatientQueue"
	_queue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_queue_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_queue_row.add_theme_constant_override("separation", 6)
	_root.add_child(_queue_row)

	var score_cluster := HBoxContainer.new()
	score_cluster.name = "TopRightStats"
	score_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_cluster.alignment = BoxContainer.ALIGNMENT_END
	score_cluster.add_theme_constant_override("separation", 6)
	_root.add_child(score_cluster)

	var xp_pill := _make_stat_pill("XpPill", "XP: +350", ThemeFactory.COL_GOLD)
	_xp_label = xp_pill.get_node("Value") as Label
	score_cluster.add_child(xp_pill)

	var dispensed_pill := _make_stat_pill("DispensedPill", "DISPENSED: 3/15",
		ThemeFactory.COL_EMERALD)
	_dispensed_label = dispensed_pill.get_node("Value") as Label
	score_cluster.add_child(dispensed_pill)

	_perspective_button = Button.new()
	_perspective_button.name = "PerspectiveButton"
	_perspective_button.text = "3P"
	_perspective_button.tooltip_text = "Switch between first- and third-person view (V)."
	_perspective_button.custom_minimum_size = Vector2(56.0, 48.0)
	_perspective_button.focus_mode = Control.FOCUS_ALL
	_perspective_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_perspective_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_perspective_button.add_theme_font_size_override("font_size", 10)
	_style_button(_perspective_button, ThemeFactory.COL_EMERALD, false)
	_perspective_button.pressed.connect(_on_perspective_button_pressed)
	score_cluster.add_child(_perspective_button)

	_pause_button = Button.new()
	_pause_button.name = "PauseButton"
	_pause_button.text = "[ESC] PAUSE"
	_pause_button.tooltip_text = "Pause the current shift."
	_pause_button.custom_minimum_size = Vector2(96.0, 48.0)
	_pause_button.focus_mode = Control.FOCUS_ALL
	_pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pause_button.add_theme_font_size_override("font_size", 9)
	_style_button(_pause_button, ThemeFactory.COL_GOLD, false)
	_pause_button.pressed.connect(_on_pause_button_pressed)
	score_cluster.add_child(_pause_button)


func _make_stat_pill(node_name: String, value: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(86.0, 44.0)
	panel.add_theme_stylebox_override("panel", _pill_style(accent))
	var label := _make_label("Value", value, 9, accent, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	return panel


func _build_prescription_dock() -> void:
	_rx_card = PrescriptionCardScript.new() as Control
	_rx_card.name = "PrescriptionCard"
	_rx_card.z_index = 51
	_root.add_child(_rx_card)
	_rx_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_rx_card.visible = false
	if _rx_card.has_signal("dispense_requested"):
		_rx_card.connect("dispense_requested", Callable(self, "_on_dispense_requested"))
	if _rx_card.has_signal("issue_flag_requested"):
		_rx_card.connect("issue_flag_requested", Callable(self, "_on_issue_flag_requested"))
	if _rx_card.has_signal("close_requested"):
		_rx_card.connect("close_requested", Callable(self, "_on_review_close_requested"))

	_rx_toggle = Button.new()
	_rx_toggle.name = "ToggleRx"
	_rx_toggle.text = "[TAB]  TOGGLE RX"
	_rx_toggle.tooltip_text = "Open the prescription review. The physical clipboard also opens it."
	_rx_toggle.custom_minimum_size = Vector2(160.0, 48.0)
	_rx_toggle.focus_mode = Control.FOCUS_ALL
	_rx_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_rx_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rx_toggle.add_theme_font_size_override("font_size", 10)
	_style_button(_rx_toggle, ThemeFactory.COL_EMERALD, false)
	_rx_toggle.pressed.connect(func() -> void: set_prescription_open(not _rx_open))
	_rx_toggle.z_index = 49
	_root.add_child(_rx_toggle)


func _build_footer() -> void:
	_bottom_panel = PanelContainer.new()
	_bottom_panel.name = "BottomActionBar"
	_bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_panel.add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(8, false))
	_root.add_child(_bottom_panel)

	var row := HBoxContainer.new()
	row.name = "FooterContent"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_bottom_panel.add_child(row)

	var context_group := HBoxContainer.new()
	context_group.name = "ContextPrompt"
	context_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_group.add_theme_constant_override("separation", 8)
	row.add_child(context_group)
	var context_key := _make_keycap("READY")
	context_group.add_child(context_key)
	_context_label = _make_label("ContextHint",
		"Ready — Inspect prescription or select medication from shelf", 10,
		ThemeFactory.COL_TEXT_MUTED)
	_context_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_context_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_context_label.clip_text = true
	context_group.add_child(_context_label)

	var key_prompts := HBoxContainer.new()
	key_prompts.name = "KeyPrompts"
	key_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_prompts.alignment = BoxContainer.ALIGNMENT_END
	key_prompts.add_theme_constant_override("separation", 8)
	row.add_child(key_prompts)
	key_prompts.add_child(_make_key_prompt("LMB", "Interact"))
	key_prompts.add_child(_make_key_prompt("R", "Inspect Bottle"))
	key_prompts.add_child(_make_key_prompt("TAB", "Toggle Rx"))
	key_prompts.add_child(_make_key_prompt("F", "Formulary"))
	key_prompts.add_child(_make_key_prompt("V", "View swap"))
	key_prompts.add_child(_make_key_prompt("C", "Shoulder"))
	key_prompts.add_child(_make_key_prompt("ESC", "Pause"))

	_patient_prompt_button = Button.new()
	_patient_prompt_button.name = "PatientPrompt"
	_patient_prompt_button.text = "E  SPEAK TO PATIENT"
	_patient_prompt_button.custom_minimum_size = Vector2(220.0, 48.0)
	_patient_prompt_button.focus_mode = Control.FOCUS_ALL
	_patient_prompt_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_patient_prompt_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_patient_prompt_button.tooltip_text = "Open the current patient's consultation."
	_patient_prompt_button.add_theme_font_size_override("font_size", 10)
	_patient_prompt_button.visible = false
	_style_button(_patient_prompt_button, ThemeFactory.COL_GOLD, false)
	_patient_prompt_button.pressed.connect(_on_patient_prompt_button_pressed)
	_root.add_child(_patient_prompt_button)


func _make_key_prompt(key_text: String, action_text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.name = "Prompt" + key_text.replace(" ", "")
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_constant_override("separation", 4)
	prompt.add_child(_make_keycap(key_text))
	var action := _make_label("Action", action_text, 9, ThemeFactory.COL_TEXT_MUTED)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_child(action)
	return prompt


func _make_keycap(key_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Keycap" + key_text.replace(" ", "")
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
	var key := _make_label("Key", key_text, 8, ThemeFactory.COL_TEXT_PRIMARY, true)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(key)
	return panel


func _build_feedback_toast() -> void:
	_toast_canvas_layer = CanvasLayer.new()
	_toast_canvas_layer.name = "FeedbackToastLayer"
	# Keep brief feedback visible over the end-of-shift scorecard as well as the HUD.
	_toast_canvas_layer.layer = 130
	add_child(_toast_canvas_layer)
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "FeedbackToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.z_index = 9
	_toast_panel.add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(10, true))
	_toast_canvas_layer.add_child(_toast_panel)

	var row := HBoxContainer.new()
	row.name = "ToastContent"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_toast_panel.add_child(row)
	_toast_accent = ColorRect.new()
	_toast_accent.name = "Accent"
	_toast_accent.custom_minimum_size = Vector2(3.0, 36.0)
	_toast_accent.color = ThemeFactory.COL_EMERALD
	_toast_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_toast_accent)
	var copy := VBoxContainer.new()
	copy.name = "Copy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_theme_constant_override("separation", 2)
	row.add_child(copy)
	_toast_title = _make_label("Title", "PRESCRIPTION VERIFIED", 11,
		ThemeFactory.COL_EMERALD, true)
	copy.add_child(_toast_title)
	_toast_detail = _make_label("Detail", "Dispensing record submitted.", 10,
		ThemeFactory.COL_TEXT_PRIMARY)
	_toast_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(_toast_detail)


func _build_pause_modal() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseModal"
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.visible = false
	_pause_overlay.z_index = 20
	_root.add_child(_pause_overlay)

	_pause_scrim = ColorRect.new()
	_pause_scrim.name = "Scrim"
	_pause_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_scrim.color = Color(0.008, 0.018, 0.015, 0.72)
	_pause_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.add_child(_pause_scrim)

	var panel := PanelContainer.new()
	panel.name = "PausePanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -218.0
	panel.offset_top = -204.0
	panel.offset_right = 218.0
	panel.offset_bottom = 204.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(12, true))
	_pause_overlay.add_child(panel)

	var content := VBoxContainer.new()
	content.name = "PauseContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	content.add_child(_make_label("PauseTitle", "SHIFT PAUSED", 22,
		ThemeFactory.COL_EMERALD, true))
	content.add_child(_make_label("PauseSubtitle", "Your pharmacy is waiting.", 11,
		ThemeFactory.COL_TEXT_MUTED))
	var rule := ColorRect.new()
	rule.name = "PauseRule"
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = ThemeFactory.COL_GOLD
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(rule)

	var resume := _make_pause_button("ResumeShift", "RESUME SHIFT", ThemeFactory.COL_EMERALD, true)
	resume.pressed.connect(_resume_shift)
	content.add_child(resume)
	var restart := _make_pause_button("RestartShift", "RESTART SHIFT", ThemeFactory.COL_GOLD, false)
	restart.pressed.connect(_restart_shift)
	content.add_child(restart)
	var return_to_menu := _make_pause_button("ReturnToMenu", "RETURN TO MAIN MENU",
		ThemeFactory.COL_TEXT_PRIMARY, false)
	return_to_menu.pressed.connect(_return_to_main_menu)
	content.add_child(return_to_menu)
	content.add_child(_make_label("PauseFootnote", "Progress is recorded by the active shift flow.",
		9, ThemeFactory.COL_TEXT_MUTED))


func _make_pause_button(node_name: String, text_value: String, accent: Color,
		primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0.0, 48.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 11)
	_style_button(button, accent, primary)
	return button


func _style_button(button: Button, accent: Color, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.20 if primary else 0.06)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.86)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.28 if primary else 0.14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.40 if primary else 0.20)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_TEXT_PRIMARY
	focus.set_border_width_all(2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.16, 0.20, 0.18, 0.74)
	disabled.border_color = Color(ThemeFactory.COL_TEXT_MUTED.r,
		ThemeFactory.COL_TEXT_MUTED.g, ThemeFactory.COL_TEXT_MUTED.b, 0.28)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_MUTED)


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.48))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		label.add_theme_constant_override("outline_size", 1)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.32))
	return label


func _pill_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.10)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _layout_for_viewport() -> void:
	if not is_instance_valid(_root):
		return
	var viewport := get_viewport().get_visible_rect().size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		viewport = _root.size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	var width := viewport.x
	var height := viewport.y
	var margin := clampf(width * 0.018, 12.0, EDGE_MARGIN)
	var gap := 10.0
	var left_width := clampf(width * 0.205, 176.0, 264.0)
	var right_width := clampf(width * 0.265, 252.0, 350.0)
	if width < 720.0:
		right_width = minf(right_width, maxf(210.0, width * 0.36))
		left_width = minf(left_width, maxf(160.0, width * 0.25))
	var max_right := maxf(180.0, width - margin * 2.0 - left_width - gap * 2.0)
	right_width = minf(right_width, max_right)

	_status_panel.position = Vector2(margin, margin)
	_status_panel.size = Vector2(left_width, 114.0 if _objective_label.visible else 96.0)

	var score_x := width - margin - right_width
	var queue_x := margin + left_width + gap
	var queue_right := score_x - gap
	var queue_width := maxf(0.0, queue_right - queue_x)
	_queue_row.position = Vector2(queue_x, margin)
	_queue_row.size = Vector2(queue_width, 76.0)
	_queue_row.visible = queue_width >= 104.0
	if width < 560.0:
		_queue_row.visible = false
	_perspective_button.visible = width >= 900.0
	_score_cluster_layout(score_x, margin, right_width)

	if width >= 980.0:
		_queue_limit = 4
	elif width >= 760.0:
		_queue_limit = 3
	elif width >= 560.0:
		_queue_limit = 2
	else:
		_queue_limit = 1
	_render_patient_queue(queue_width)

	var card_width := minf(RX_MODAL_MAX_WIDTH, maxf(1.0, width - margin * 2.0))
	var card_height := minf(RX_MODAL_MAX_HEIGHT, maxf(1.0, height - 24.0))
	var card_top := clampf(height * RX_MODAL_CENTER_Y - card_height * 0.5,
		12.0, maxf(12.0, height - card_height - 12.0))
	_rx_card.position = Vector2((width - card_width) * 0.5, card_top)
	_rx_card.size = Vector2(card_width, card_height)
	_rx_card.custom_minimum_size = Vector2(minf(320.0, card_width), 0.0)
	var toggle_width := minf(160.0, maxf(1.0, width - margin * 2.0))
	_rx_toggle.position = Vector2(width - margin - toggle_width,
		maxf(margin, height - FOOTER_HEIGHT - margin - 54.0))
	_rx_toggle.size = Vector2(toggle_width, 48.0)
	_rx_toggle.custom_minimum_size = Vector2(toggle_width, 48.0)
	_rx_toggle.visible = width >= 320.0 and not _rx_open

	_bottom_panel.position = Vector2(margin, height - FOOTER_HEIGHT - margin)
	_bottom_panel.size = Vector2(width - margin * 2.0, FOOTER_HEIGHT)
	_layout_footer(width)
	_patient_prompt_button.position = Vector2(margin,
		height - FOOTER_HEIGHT - margin - _patient_prompt_button.custom_minimum_size.y - 6.0)
	_patient_prompt_button.size = Vector2(minf(320.0, width - margin * 2.0), 48.0)
	_patient_prompt_button.visible = _patient_available and width >= 520.0

	var toast_width := minf(430.0, width - margin * 2.0)
	_toast_panel.position = Vector2((width - toast_width) * 0.5, 108.0)
	_toast_panel.size = Vector2(toast_width, 66.0)
	if _toast_panel.visible and _toast_tween != null and _toast_tween.is_running():
		# A viewport resize must not leave an in-flight toast off centre.
		_toast_panel.position.x = (width - toast_width) * 0.5


func _score_cluster_layout(x: float, y: float, width: float) -> void:
	var cluster := _root.get_node("TopRightStats") as HBoxContainer
	cluster.position = Vector2(x, y)
	cluster.size = Vector2(width, 76.0)
	var gap := 6.0
	var has_perspective := _perspective_button.visible
	var visible_controls := 4 if has_perspective else 3
	var gaps := gap * float(visible_controls - 1)
	var pause_width := minf(96.0, width * 0.28)
	var perspective_width := 56.0 if has_perspective else 0.0
	var remaining := maxf(0.0, width - pause_width - perspective_width - gaps)
	var xp_width := maxf(64.0, remaining * 0.40)
	var dispensed_width := maxf(72.0, remaining - xp_width)
	(cluster.get_node("XpPill") as Control).custom_minimum_size = Vector2(xp_width, 44.0)
	(cluster.get_node("DispensedPill") as Control).custom_minimum_size = Vector2(dispensed_width, 44.0)
	_perspective_button.custom_minimum_size = Vector2(perspective_width, 48.0)
	_pause_button.custom_minimum_size = Vector2(pause_width, 48.0)
	_refresh_stats_labels(width < 300.0)


func _refresh_stats_labels(compact: bool = false) -> void:
	_accuracy_label.text = "%d%% ACCURACY" % _accuracy_percent if _accuracy_known else "—% ACCURACY"
	_xp_label.text = "XP +%d" % _xp_earned if compact else "XP: +%d" % _xp_earned
	_dispensed_label.text = "%d/%d" % [_completed_orders, _total_orders] if compact else \
		"DISPENSED: %d/%d" % [_completed_orders, _total_orders]
	var font_size := 8 if compact else 9
	_xp_label.add_theme_font_size_override("font_size", font_size)
	_dispensed_label.add_theme_font_size_override("font_size", font_size)


func _layout_footer(width: float) -> void:
	var prompts := _bottom_panel.get_node("FooterContent/KeyPrompts") as HBoxContainer
	var prompt_count := prompts.get_child_count()
	for i in prompt_count:
		var prompt := prompts.get_child(i) as HBoxContainer
		prompt.visible = width >= 720.0 or i in [0, 2, 4, 5, 6]
	_context_label.visible = width >= 520.0 and _clinical_guidance_enabled


func _render_patient_queue(available_width: float) -> void:
	for card in _queue_cards:
		if is_instance_valid(card):
			_queue_row.remove_child(card)
			card.queue_free()
	_queue_cards.clear()
	if not _queue_row.visible:
		return

	var entries := mini(_queue_limit, _queue_data.size())
	if entries == 0:
		var empty := _make_patient_card({"name": "No patients waiting", "urgency": "routine"}, 0, available_width)
		_queue_row.add_child(empty)
		_queue_cards.append(empty)
		return
	var separation := float(_queue_row.get_theme_constant("separation"))
	var card_width := maxf(54.0, (available_width - separation * float(entries - 1)) / float(entries))
	for index in entries:
		var card := _make_patient_card(_queue_data[index], index, card_width)
		_queue_row.add_child(card)
		_queue_cards.append(card)


func _make_patient_card(data: Dictionary, index: int, card_width: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Patient%02d" % (index + 1)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(card_width, 76.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var active := bool(data.get("active", index == 0))
	var urgency := str(data.get("urgency", data.get("priority", "routine"))).to_lower()
	var accent := ThemeFactory.COL_EMERALD
	if urgency in ["priority", "high", "gold"]:
		accent = ThemeFactory.COL_GOLD
	elif urgency in ["urgent", "emergency", "critical", "coral"]:
		accent = CORAL
	var style := ThemeFactory.create_glass_panel(7, false)
	style.bg_color = Color(ThemeFactory.COL_BG_GLASS.r, ThemeFactory.COL_BG_GLASS.g,
		ThemeFactory.COL_BG_GLASS.b, 0.76)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.70 if active else 0.38)
	style.border_width_left = 3 if active else 1
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_size = 0
	card.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.name = "PatientCardContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 1)
	card.add_child(content)
	var title_row := HBoxContainer.new()
	title_row.name = "PatientTitle"
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 4)
	content.add_child(title_row)
	var dot := _make_label("UrgencyDot", "●", 9, accent, true)
	title_row.add_child(dot)
	var identifier := str(data.get("id", "#%02d" % (index + 1)))
	if not identifier.begins_with("#"):
		identifier = "#" + identifier
	var state_text := "ACTIVE" if active else "WAITING"
	var label_size := 8 if card_width < 90.0 else 9
	var title := _make_label("PatientId", "%s · %s" % [identifier, state_text], label_size,
		ThemeFactory.COL_TEXT_PRIMARY if active else ThemeFactory.COL_TEXT_MUTED, active)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title_row.add_child(title)
	var name_label := _make_label("PatientName", str(data.get("name", "Patient %02d" % (index + 1))),
		8, ThemeFactory.COL_TEXT_MUTED)
	name_label.clip_text = true
	content.add_child(name_label)

	var patience := ColorRect.new()
	patience.name = "Patience"
	patience.custom_minimum_size = Vector2(0.0, 3.0 if active else 0.0)
	patience.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patience.color = Color(1.0, 1.0, 1.0, 0.09)
	patience.visible = active
	patience.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var patience_value: Variant = data.get("patience", data.get("patience_percent", 100.0))
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.anchor_right = clampf(float(patience_value) / 100.0, 0.0, 1.0)
	fill.offset_right = 0.0
	fill.color = accent
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patience.add_child(fill)
	content.add_child(patience)
	return card


func _sample_queue() -> Array[Dictionary]:
	return [
		{"id": "01", "name": "Ama Serwaa", "urgency": "routine", "patience": 82.0, "active": true},
		{"id": "02", "name": "Kojo Mensah", "urgency": "priority", "patience": 66.0},
		{"id": "03", "name": "Esi Owusu", "urgency": "urgent", "patience": 51.0},
		{"id": "04", "name": "Kofi Boateng", "urgency": "routine", "patience": 91.0},
	]


func _format_elapsed(seconds: int) -> String:
	var safe_seconds := maxi(0, seconds)
	var minutes := floori(float(safe_seconds) / 60.0)
	var remaining := safe_seconds % 60
	return "%02d:%02d" % [minutes, remaining]


## Load a station-owned prescription; an empty record clears production data and
## restores fictional sample content only in an explicit standalone preview.
func load_prescription(rx_data: Dictionary) -> void:
	_active_prescription_data = rx_data.duplicate(true)
	if _rx_card == null or not is_instance_valid(_rx_card):
		return
	_rx_card.call("populate", rx_data, standalone_preview and rx_data.is_empty())


func clear_prescription() -> void:
	_active_prescription_data.clear()
	if _rx_card != null and is_instance_valid(_rx_card):
		_rx_card.call("clear_prescription")
	set_prescription_open(false)


## Accuracy accepts either a normalized 0–1 value or a percentage 0–100.
func update_shift_stats(accuracy: float, xp: int, completed: int, total: int) -> void:
	var percentage := accuracy * 100.0 if accuracy <= 1.0 else accuracy
	_accuracy_percent = roundi(clampf(percentage, 0.0, 100.0))
	_accuracy_known = true
	_xp_earned = maxi(0, xp)
	_total_orders = maxi(0, total)
	_completed_orders = clampi(completed, 0, _total_orders) if _total_orders > 0 else maxi(0, completed)
	_refresh_stats_labels(_root.size.x < 300.0)


## Read-only telemetry consumed by PauseMenu while the session remains live.
func get_shift_telemetry() -> Dictionary:
	return {
		"accuracy_percent": _accuracy_percent if _accuracy_known else -1,
		"xp_earned": _xp_earned,
		"completed_orders": _completed_orders,
		"total_orders": _total_orders,
		"elapsed_seconds": floori(_elapsed_seconds),
		"shift_index": _shift_index,
		"shift_progress": _shift_progress,
	}


## Draws up to four queue entries. Each record can provide id, name, urgency,
## patience (0–100), and active=true for the patient at the counter.
func update_patient_queue(patients: Array[Dictionary]) -> void:
	_queue_data.clear()
	for patient in patients:
		_queue_data.append(patient.duplicate(true))
	if is_instance_valid(_root):
		_layout_for_viewport()


func set_context_hint(text: String) -> void:
	_context_hint_text = text.strip_edges()
	if is_instance_valid(_context_label):
		_context_label.text = _context_hint_text if _clinical_guidance_enabled else ""


func set_clinical_guidance_enabled(enabled: bool) -> void:
	_clinical_guidance_enabled = enabled
	if not is_instance_valid(_context_label):
		return
	_context_label.text = _context_hint_text if enabled else ""
	var viewport_width := get_viewport().get_visible_rect().size.x if get_viewport() != null else 0.0
	_context_label.visible = enabled and viewport_width >= 520.0


## Compatibility with the existing PlaySession HUD contract.
func set_encounter(index: int, title: String, objective: String) -> void:
	set_shift(index, _shift_progress)
	_objective_label.text = objective.strip_edges()
	_objective_label.tooltip_text = title
	_objective_label.visible = _objective_label.text != ""
	call_deferred("_layout_for_viewport")


func set_objective(text: String) -> void:
	_objective_label.text = text.strip_edges()
	_objective_label.visible = _objective_label.text != ""
	call_deferred("_layout_for_viewport")


func clear_objective() -> void:
	set_objective("")


func set_shift(index: int, progress: float) -> void:
	_shift_index = maxi(1, index)
	_shift_progress = clampf(progress, 0.0, 1.0)
	_shift_badge.text = "SHIFT %02d • ACUTE CARE" % _shift_index
	_shift_progress_fill.anchor_right = _shift_progress
	_shift_progress_fill.offset_right = 0.0
	_shift_progress_fill.tooltip_text = "Shift progress: %d%%" % roundi(_shift_progress * 100.0)


func set_profile_data(profile: Dictionary) -> void:
	_profile_data = profile.duplicate(true)
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	if _career_progression.has_method("load_state"):
		_career_progression.call("load_state")
	var career_snapshot: Dictionary = _career_progression.call("snapshot")
	var rank: Dictionary = _career_progression.call("current_rank_definition")
	var pharmacist_name := ProfileIdentity.display_pharmacist_name(
		str(profile.get("pharmacist_name", ProfileIdentity.DEFAULT_PHARMACIST_NAME)))
	var rank_title := str(rank.get("label", "Pharmacy Student")).to_upper()
	var clinical_xp := maxi(0, int(career_snapshot.get("clinical_xp", 0)))
	_career_profile_label.text = "%s • %s · %s XP" % [
		pharmacist_name, rank_title, _format_integer(clinical_xp)]
	set_shift(int(profile.get("shift_day", _shift_index)), _shift_progress)


func get_profile_data() -> Dictionary:
	return _profile_data.duplicate(true)


func _format_integer(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return digits + result


func set_patient_prompt(available: bool, patient_name: String = "") -> void:
	_patient_available = available
	_patient_name = patient_name.strip_edges()
	_patient_prompt_button.text = "E  SPEAK TO " + (_patient_name.to_upper() if _patient_name != "" else "PATIENT")
	call_deferred("_layout_for_viewport")


func set_perspective(first_person: bool) -> void:
	_perspective_button.text = "1P" if first_person else "3P"
	var view_name := "third" if first_person else "first"
	_perspective_button.tooltip_text = "Switch to %s person view (V)." % view_name


func _play_ui_sound(cue_id: String, pitch_variance: float = 0.0) -> void:
	if _audio_manager == null:
		_audio_manager = get_node_or_null("/root/PharmacyAudio")
	if _audio_manager != null and _audio_manager.has_method("play_ui"):
		_audio_manager.call("play_ui", cue_id, pitch_variance)


func show_feedback(text: String, kind: String = "info") -> void:
	show_feedback_toast(kind.to_upper(), text, kind == "success")


## A toast remains visible for about 2.5 seconds including its short slide-in/out.
func show_feedback_toast(title: String, detail: String, is_success: bool) -> void:
	_play_ui_sound("rx_stamp")
	_play_ui_sound("clinical_success" if is_success else "clinical_error")
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	var accent := ThemeFactory.COL_EMERALD if is_success else ThemeFactory.COL_GOLD
	_toast_title.text = title.strip_edges().to_upper()
	_toast_title.add_theme_color_override("font_color", accent)
	_toast_detail.text = detail.strip_edges()
	_toast_accent.color = accent
	var panel_style := ThemeFactory.create_glass_panel(10, true)
	panel_style.border_color = accent
	_toast_panel.add_theme_stylebox_override("panel", panel_style)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	var width := minf(430.0, _root.size.x - EDGE_MARGIN * 2.0)
	var target := Vector2((_root.size.x - width) * 0.5, 108.0)
	_toast_panel.size = Vector2(width, 66.0)
	_toast_panel.position = Vector2(target.x, -76.0)
	_toast_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_panel, "position", target, 0.22)
	_toast_tween.tween_interval(2.06)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.22)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


## Open or close the prescription review. Production locks player input while
## keeping live patient dialogue responsive; preview runs need no gameplay owner.
func set_prescription_open(open: bool, _animate: bool = true) -> void:
	if not is_instance_valid(_rx_card) or not is_instance_valid(_rx_scrim) \
			or not is_instance_valid(_rx_toggle):
		_rx_open = open
		return
	var state_changed := _rx_open != open
	if state_changed and open:
		_focus_before_review = get_viewport().gui_get_focus_owner()
		_review_tree_was_paused = get_tree().paused
		_review_mouse_mode_before_open = Input.mouse_mode
		_lock_review_player_input()
	_rx_open = open
	_rx_toggle.text = "[TAB]  HIDE RX" if open else "[TAB]  TOGGLE RX"
	_rx_scrim.visible = open
	_rx_card.visible = open
	_rx_toggle.visible = not open
	if state_changed:
		_play_ui_sound("ui_open" if open else "ui_close")
		if not open:
			_restore_review_player_input()
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_layout_for_viewport()
		if state_changed:
			call_deferred("_focus_review_control", false)
	else:
		if state_changed and not _review_tree_was_paused:
			Input.mouse_mode = _review_mouse_mode_before_open
		_layout_for_viewport()
		if state_changed:
			call_deferred("_restore_review_focus")


func is_prescription_review_open() -> bool:
	return _rx_open


func _lock_review_player_input() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var player := parent.get_node_or_null("Player")
	if player == null:
		return
	var router := player.get_node_or_null("Body/InputRouter")
	if router == null or not router.has_method("set_gameplay_actions_enabled"):
		return
	_review_input_router = router
	_review_move_was_enabled = bool(router.get("move_enabled"))
	_review_look_was_enabled = bool(router.get("look_enabled"))
	_review_gameplay_actions_were_enabled = bool(router.get("gameplay_actions_enabled"))
	router.set("move_enabled", false)
	router.set("look_enabled", false)
	router.call("set_gameplay_actions_enabled", false)


func _restore_review_player_input() -> void:
	if not is_instance_valid(_review_input_router):
		_review_input_router = null
		return
	_review_input_router.set("move_enabled", _review_move_was_enabled)
	_review_input_router.set("look_enabled", _review_look_was_enabled)
	_review_input_router.call(
		"set_gameplay_actions_enabled", _review_gameplay_actions_were_enabled)
	_review_input_router = null


func _focus_review_control(reverse: bool = false) -> void:
	if is_instance_valid(_rx_card) and _rx_card.has_method("focus_review_control"):
		_rx_card.call("focus_review_control", reverse)


func _restore_review_focus() -> void:
	if is_instance_valid(_focus_before_review) \
			and _focus_before_review.is_visible_in_tree() \
			and not _rx_card.is_ancestor_of(_focus_before_review) \
			and _focus_before_review.focus_mode != Control.FOCUS_NONE:
		_focus_before_review.grab_focus()
	elif is_instance_valid(_rx_toggle) and _rx_toggle.is_visible_in_tree():
		_rx_toggle.grab_focus()
	_focus_before_review = null


func _on_review_close_requested() -> void:
	set_prescription_open(false)


func _on_review_scrim_gui_input(event: InputEvent) -> void:
	var outside_click := event is InputEventMouseButton \
		and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var outside_touch := event is InputEventScreenTouch \
		and (event as InputEventScreenTouch).pressed
	if outside_click or outside_touch:
		set_prescription_open(false)
		get_viewport().set_input_as_handled()


func _on_dispense_requested(rx_id: String, checklist_state: Dictionary) -> void:
	dispense_submitted.emit(rx_id, checklist_state.duplicate(true))
	show_feedback_toast(
		"VERIFICATION SUBMITTED", "Checklist complete · awaiting shift validation", true)


func _on_issue_flag_requested(rx_id: String) -> void:
	issue_flagged.emit(rx_id)
	show_feedback_toast("ISSUE FLAGGED", "Prescription paused for pharmacist review", false)


func _on_patient_prompt_button_pressed() -> void:
	if _patient_available:
		patient_prompt_requested.emit()


func _on_perspective_button_pressed() -> void:
	perspective_requested.emit()


func _on_pause_button_pressed() -> void:
	if external_pause_owner:
		pause_requested.emit()
		menu_requested.emit()
	else:
		_open_pause_modal()


func _open_pause_modal() -> void:
	if external_pause_owner or _pause_open:
		return
	_pause_open = true
	_play_ui_sound("ui_open")
	_mouse_mode_before_pause = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause_overlay.visible = true
	get_tree().paused = true
	pause_requested.emit()
	var resume := _pause_overlay.get_node("PausePanel/PauseContent/ResumeShift") as Button
	resume.grab_focus()


func _resume_shift() -> void:
	if not _pause_open:
		return
	_pause_open = false
	_pause_overlay.visible = false
	_play_ui_sound("ui_close")
	get_tree().paused = false
	if _mouse_mode_before_pause == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _restart_shift() -> void:
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RESTART CURRENT SHIFT?", "Your current shift will restart from Patient #01.",
		"WARNING · SHIFT PROGRESS WILL BE RESET", "gold", "CONFIRM RESTART", "gold",
		Callable(self, "_confirm_restart_shift"))


func _confirm_restart_shift() -> void:
	if _pause_open:
		_play_ui_sound("ui_close")
		_pause_open = false
		_pause_overlay.visible = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _return_to_main_menu() -> void:
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RETURN TO MAIN MENU?", "Leave this shift and return to the duty desk?",
		"UNSAVED · ACTIVE SHIFT PROGRESS MAY BE LOST", "gold", "RETURN TO MENU", "gold",
		Callable(self, "_confirm_return_to_main_menu"))


func _confirm_return_to_main_menu() -> void:
	if _pause_open:
		_play_ui_sound("ui_close")
		_pause_open = false
		_pause_overlay.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
