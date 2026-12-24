class_name PrescriptionStationController
extends Node3D
## 3D dispensing station and its small, explicit training-case queue.
## It owns this station's prescription validation, not the existing patient,
## movement, interaction-director, or pause-menu systems.

const MedicationScript := preload("res://scripts/gameplay/interactable_medication.gd")
const BottleInspectorScript := preload("res://scripts/gameplay/bottle_inspector_overlay.gd")
const ShiftSummaryScene := preload("res://scenes/ui/shift_summary_overlay.tscn")
const PharmacyPatientScene := preload("res://scenes/characters/pharmacy_patient.tscn")
const PatientDialogueBubbleScript := preload("res://scripts/ui/patient_dialogue_bubble.gd")
const FormularyDatabase := preload("res://scripts/data/formulary_database.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ProfileIdentity := preload("res://scripts/profile/profile_identity.gd")
const ShiftPayoutRules := preload("res://scripts/gameplay/shift_payout.gd")
const RUBRIC_PATH := "res://data/learning/rubric.json"

const DEFAULT_XP_PER_LEVEL := 3000
const VERIFIED_ORDER_XP := 150
const CLINICAL_CATCH_XP := 200
const MISSED_CASE_XP_PENALTY := 50
const CREDITS_PER_RESOLVED_ORDER := 50
const CREDITS_PER_CLINICAL_CATCH := 100
const INITIAL_SHIFT_NUMBER := 1

const CHECKLIST_KEYS := [
	"patient_allergy_check",
	"drug_strength_match",
	"dosage_interaction_safe",
]
const DEFAULT_RAY_MASK := 4 # Interactable physics layer.
const WORLD_BLOCKER_MASK := 1
const MAX_CASES_VISIBLE := 4
const CAREER_SHIFT_CASE_COUNT := 5

@export var player_path: NodePath = NodePath("../Player")
@export var hud_path: NodePath = NodePath("../Hud")
@export_range(1.0, 20.0, 0.5) var ray_length := 8.0
@export_flags_3d_physics var interactable_ray_mask: int = DEFAULT_RAY_MASK
@export var spawn_fallback_bottles := true
@export var patient_walkup_enabled := true
@export var patient_scene: PackedScene = PharmacyPatientScene

const TRAINING_CASES := [
	{
		"rx_id": "RX-7101",
		"priority": "ROUTINE",
		"patient": {"name": "Ama Nyarko", "age": 34, "sex": "female", "weight": "62 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "Hello, I'm here to collect the antibiotic for my sore throat.",
		"allergy_reply": "I have no known allergies to medicines.",
		"meds_reply": "Just my usual vitamins; I am not taking another prescription medicine.",
		"symptoms_reply": "The throat discomfort started three days ago, with a mild fever.",
		"allergies": [],
		"medication": {"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "500 mg", "dosage_form": "Capsule", "quantity": "21 Capsules", "route": "Oral", "sig": "Take 1 capsule by mouth every 8 hours for 7 days"},
		"medications": [{"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "500 mg"}],
	},
	{
		"rx_id": "RX-7102",
		"priority": "PRIORITY",
		"patient": {"name": "Ama Serwaa", "age": 41, "sex": "female", "weight": "68 kg", "allergies": ["Penicillin"]},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I need to collect the medicine prescribed for my sinus symptoms.",
		"allergy_reply": "I break out in hives when I take Penicillin.",
		"meds_reply": "I only take a daily multivitamin.",
		"symptoms_reply": "The sinus symptoms began last week. I am not having trouble breathing.",
		"allergies": ["Penicillin"],
		"medication": {"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "500 mg", "dosage_form": "Capsule", "quantity": "21 Capsules", "route": "Oral", "sig": "Take 1 capsule by mouth every 8 hours for 7 days"},
		"medications": [{"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "500 mg"}],
		"clinical_traps": ["allergy"],
	},
	{
		"rx_id": "RX-7103",
		"priority": "ROUTINE",
		"patient": {"name": "Kwame Boateng", "age": 58, "sex": "male", "weight": "79 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I'm here to pick up my blood-pressure prescription.",
		"allergy_reply": "I have no known medication allergies.",
		"meds_reply": "I am not taking any other prescription medicine.",
		"symptoms_reply": "My blood pressure has been steady, and I feel well today.",
		"allergies": [],
		"medication": {"drug_id": "lisinopril", "name": "Lisinopril", "strength": "10 mg", "dosage_form": "Tablet", "quantity": "30 Tablets", "route": "Oral", "sig": "Take 1 tablet by mouth once daily"},
		"medications": [{"drug_id": "lisinopril", "name": "Lisinopril", "strength": "10 mg"}],
		"case_note": "Two strengths are stocked; match the ordered 10 mg, not the 20 mg bottle.",
		"clinical_traps": ["wrong_strength"],
	},
	{
		"rx_id": "RX-7104",
		"priority": "ROUTINE",
		"patient": {"name": "Efua Mensah", "age": 52, "sex": "female", "weight": "71 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I'm collecting my regular diabetes medicine.",
		"allergy_reply": "I have no known medication allergies.",
		"meds_reply": "I take metformin with meals and no other prescription medicine.",
		"symptoms_reply": "Nothing new today; this is my usual repeat prescription.",
		"allergies": [],
		"medication": {"drug_id": "metformin", "name": "Metformin", "strength": "500 mg", "dosage_form": "Tablet", "quantity": "60 Tablets", "route": "Oral", "sig": "Take 1 tablet by mouth twice daily with meals"},
		"medications": [{"drug_id": "metformin", "name": "Metformin", "strength": "500 mg"}],
		"case_note": "Two lots are available; reject the expired LOT-2023E bottle.",
		"clinical_traps": ["expired_stock"],
	},
	{
		"rx_id": "RX-7105",
		"priority": "HIGH",
		"patient": {"name": "Yaw Asante", "age": 67, "sex": "male", "weight": "74 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I have a new pain prescription, but I take other regular medicine.",
		"allergy_reply": "I have no known medication allergies.",
		"meds_reply": "I take Warfarin every day, and I've been using Ibuprofen for my knee pain.",
		"symptoms_reply": "The knee pain began after a long walk yesterday. I did not have an injury.",
		"allergies": [],
		"medication": {"drug_id": "ibuprofen", "name": "Ibuprofen", "strength": "400 mg", "dosage_form": "Tablet", "quantity": "12 Tablets", "route": "Oral", "sig": "Take 1 tablet every 6 hours as needed for pain"},
		"medications": [
			{"drug_id": "warfarin", "name": "Warfarin", "strength": "5 mg", "current_medication": true},
			{"drug_id": "ibuprofen", "name": "Ibuprofen", "strength": "400 mg"},
		],
		"clinical_traps": ["major_interaction"],
	},
	{
		"rx_id": "RX-7106",
		"priority": "URGENT",
		"patient": {"name": "Kofi Addo", "age": 29, "sex": "male", "weight": "66 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I picked up this antibiotic prescription for a bad infection.",
		"allergy_reply": "I have no known medication allergies.",
		"meds_reply": "I am not taking any other medicines right now.",
		"symptoms_reply": "The symptoms started four days ago and have been getting worse.",
		"allergies": [],
		"medication": {"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "875 mg", "dosage_form": "Tablet", "quantity": "42 Tablets", "route": "Oral", "sig": "Take 1 tablet every 4 hours for 7 days (5,250 mg/day)"},
		"medications": [{"drug_id": "amoxicillin", "name": "Amoxicillin", "strength": "875 mg"}],
		"invalid_dose": true,
		"dose_error": "875 mg every 4 hours totals 5,250 mg/day, above the training reference maximum.",
		"clinical_traps": ["invalid_dose"],
	},
	{
		"rx_id": "RX-7107",
		"priority": "ROUTINE",
		"patient": {"name": "Naa Dedei Quaye", "age": 46, "sex": "female", "weight": "63 kg", "allergies": []},
		"chief_complaint": "PRESCRIPTION DROP-OFF",
		"opening_line": "I'm here for my usual diabetes prescription.",
		"allergy_reply": "I have no known medication allergies.",
		"meds_reply": "I take metformin and no other regular medicine.",
		"symptoms_reply": "I feel well; this is a routine repeat prescription.",
		"allergies": [],
		"medication": {"drug_id": "metformin", "name": "Metformin", "strength": "500 mg", "dosage_form": "Tablet", "quantity": "60 Tablets", "route": "Oral", "sig": "Take 1 tablet by mouth twice daily with meals"},
		"medications": [{"drug_id": "metformin", "name": "Metformin", "strength": "500 mg"}],
	},
]

const DEMO_BOTTLES := [
	{"drug_id": "amoxicillin", "display_name": "Amoxicillin 500mg", "strength": "500 mg", "dosage_form": "Capsules", "batch_number": "LOT-2026A", "expiry_date": "2028-09", "is_expired": false},
	{"drug_id": "amoxicillin", "display_name": "Amoxicillin 875mg", "strength": "875 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026B", "expiry_date": "2028-11", "is_expired": false},
	{"drug_id": "lisinopril", "display_name": "Lisinopril 10mg", "strength": "10 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026C", "expiry_date": "2029-03", "is_expired": false},
	{"drug_id": "lisinopril", "display_name": "Lisinopril 20mg", "strength": "20 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026D", "expiry_date": "2028-06", "is_expired": false},
	{"drug_id": "metformin", "display_name": "Metformin 500mg · EXPIRED", "strength": "500 mg", "dosage_form": "Tablets", "batch_number": "LOT-2023E", "expiry_date": "2024-11", "is_expired": true},
	{"drug_id": "metformin", "display_name": "Metformin 500mg", "strength": "500 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026F", "expiry_date": "2028-04", "is_expired": false},
	{"drug_id": "ibuprofen", "display_name": "Ibuprofen 400mg", "strength": "400 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026G", "expiry_date": "2028-12", "is_expired": false},
	{"drug_id": "warfarin", "display_name": "Warfarin 5mg", "strength": "5 mg", "dosage_form": "Tablets", "batch_number": "LOT-2026H", "expiry_date": "2028-02", "is_expired": false},
]

var _player: Node3D
var _camera: Camera3D
var _input_router: Node
var _hud: Node
var _held_anchor: Node3D
var _hovered_medication: Node3D
var _hovered_zone: Node3D
var _held_medication: Node3D
var _staged_medication: Node3D
var _moving_medication: Node3D
var _tray_zone: Node3D
var _tray_target: Marker3D
var _clipboard_zone: Node3D
var _patient_counter_zone: Node3D
var _label_overlay: BottleInspectorOverlay
var _stage_tween: Tween
var _last_hint := ""
var _pending_world_click := false
var _pending_click_position := Vector2.ZERO
var _case_records: Array[Dictionary] = []
var _case_index := 0
var xp_earned := 0
var _completed_orders := 0
var _accuracy_percent := 100
var case_log: Array[Dictionary] = []
var _case_missed: Dictionary = {}
var _case_miss_notes: Dictionary = {}
var _case_xp_delta: Dictionary = {}
var catches := 0
var _total_traps := 0
var shift_start_time: int = 0 ## Monotonic Time.get_ticks_msec() captured at shift start.
var _shift_number := INITIAL_SHIFT_NUMBER
var _rotation_id := ""
var _scenario_id := ""
var _shift_modifier_id := "standard"
var _shift_multiplier := 1.0
var _pre_duty_options: Dictionary = {}
var _sandbox_override := false
var _xp_before := 0
var _xp_per_level := DEFAULT_XP_PER_LEVEL
var _current_level := 1
var _career_difficulty_tier := ""
var _career_pharmacy_id := ""
var _career_shift := false
var _career_shift_xp_awarded := 0
var _career_shift_completion_attempted := false
var _career_shift_completed := false
var _summary_overlay: CanvasLayer
var _career_progression: RefCounted
var _summary_presented := false
var _summary_recorded := false
var _persisted_summary: Dictionary = {}
var _summary_action_pending := false
var _learning_encounter_valid := false
var _rubric := {}
var _station_ready := false
var _patient_queue_root: Node3D
var _patient_actor: PharmacyPatientActor
var _patient_bubble: PatientDialogueBubble
var _patient_at_counter := false
var _case_transition_pending := false
var _closing_line_timer: Timer
var _patient_spawn_point := Vector3.ZERO
var _patient_queue_point := Vector3.ZERO
var _patient_counter_point := Vector3.ZERO
var _patient_exit_point := Vector3.ZERO


func _ready() -> void:
	BottleInspectorScript.ensure_inspect_action()
	_case_records.clear()
	for value in TRAINING_CASES:
		_case_records.append((value as Dictionary).duplicate(true))
	call_deferred("_initialize_station")


func configure_career_progression(career_progression: RefCounted) -> void:
	# PlaySession owns the active encounter submission. Reuse its service so
	# shift completion sees any safety failure recorded during this session.
	if _station_ready:
		push_warning("PrescriptionStationController: progression must be configured before station initialization.")
		return
	_career_progression = career_progression


func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _play_spatial_sfx(cue_id: String, world_position: Vector3) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_sfx_3d"):
		audio_manager.call("play_sfx_3d", cue_id, world_position)


func _initialize_station() -> void:
	if _station_ready:
		return
	_station_ready = true
	_load_progression_state()
	shift_start_time = Time.get_ticks_msec()
	_total_traps = _count_total_traps()
	_player = get_node_or_null(player_path) as Node3D
	_hud = get_node_or_null(hud_path)
	if _player != null:
		_input_router = _player.get_node_or_null("Body/InputRouter")
		_camera = _player.get_node_or_null("Body/CameraRig/PitchPivot/Camera3D") as Camera3D
	if _camera == null:
		_camera = get_viewport().get_camera_3d()
	if _hud != null:
		if _hud.has_signal("dispense_submitted"):
			var dispense_callback := Callable(self, "_on_dispense_submitted")
			if not _hud.is_connected("dispense_submitted", dispense_callback):
				_hud.connect("dispense_submitted", dispense_callback)
		if _hud.has_signal("issue_flagged"):
			var issue_callback := Callable(self, "_on_issue_flagged")
			if not _hud.is_connected("issue_flagged", issue_callback):
				_hud.connect("issue_flagged", issue_callback)
		if _hud.has_method("set_profile_data"):
			var save_manager := _save_manager()
			if save_manager != null:
				_hud.call("set_profile_data", save_manager.call("get_profile"))
	if patient_walkup_enabled:
		_resolve_patient_waypoints()
		_create_patient_dialogue_bubble()
	_ensure_station_zones()
	if _tagged_medications().is_empty() and spawn_fallback_bottles:
		_spawn_demo_bottles()
	_ensure_held_anchor()
	if _input_router != null and _input_router.has_signal("interact_pressed"):
		# E remains the existing interaction intent; this makes the clipboard and
		# counter usable on keyboards as well as with a mouse click.
		var interact_callback := Callable(self, "_on_interact_intent")
		if not _input_router.is_connected("interact_pressed", interact_callback):
			_input_router.connect("interact_pressed", interact_callback)
	_start_case(0)


func _physics_process(_delta: float) -> void:
	if not _station_ready or _is_any_modal_open():
		_set_hover(null, null)
		return
	var target := _raycast(_cursor_ray_position())
	_set_hover(target.get("medication") as Node3D,
		target.get("zone") as Node3D)
	if _pending_world_click:
		var click_target := _raycast(_pending_click_position)
		_pending_world_click = false
		_handle_world_target(click_target)


func _input(event: InputEvent) -> void:
	if _is_inspect_pressed(event):
		if _is_any_modal_open():
			return
		var medication := _inspect_target()
		if medication != null:
			_open_label_inspector(medication)
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _is_any_modal_open() or _gui_has_mouse_focus():
		return
	# The browser's first visible-cursor click is reserved for pointer lock by
	# InputRouter. Desktop cursor mode stays free so the ray follows the pointer.
	if OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_pending_click_position = _cursor_ray_position(mouse_event.position)
	_pending_world_click = true
	get_viewport().set_input_as_handled()


func _is_inspect_pressed(event: InputEvent) -> bool:
	if event.is_action_pressed("inspect_item"):
		return true
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo \
			and (key_event.keycode == KEY_R or key_event.physical_keycode == KEY_R)
	return false


func _inspect_target() -> Node3D:
	if is_instance_valid(_hovered_medication):
		return _hovered_medication
	if is_instance_valid(_held_medication):
		return _held_medication
	if is_instance_valid(_staged_medication):
		return _staged_medication
	return null


func _is_any_modal_open() -> bool:
	if is_instance_valid(_label_overlay) and _label_overlay.is_open():
		return true
	if get_tree().paused:
		return true
	if _hud != null and _hud.has_method("is_formulary_open") \
			and bool(_hud.call("is_formulary_open")):
		return true
	return false


func _gui_has_mouse_focus() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return is_instance_valid(hovered) and hovered.is_visible_in_tree()


func _cursor_ray_position(event_position: Vector2 = Vector2(-1.0, -1.0)) -> Vector2:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return get_viewport().get_visible_rect().size * 0.5
	if event_position.x >= 0.0 and event_position.y >= 0.0:
		return event_position
	return get_viewport().get_mouse_position()


func _raycast(screen_position: Vector2) -> Dictionary:
	var camera := _camera
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_3d()
	if camera == null or not camera.is_inside_tree():
		return {}
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin,
		origin + direction * ray_length, interactable_ray_mask | WORLD_BLOCKER_MASK)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var excluded: Array[RID] = []
	if _player != null:
		var player_body := _player.get_node_or_null("Body") as CollisionObject3D
		if player_body != null:
			excluded.append(player_body.get_rid())
	query.exclude = excluded
	var space := get_world_3d().direct_space_state
	for _attempt in 24:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var collider := hit.get("collider") as Node
		var medication := _resolve_medication(collider)
		var zone := _resolve_station_zone(collider)
		if medication != null or zone != null:
			return {
				"collider": collider,
				"position": hit.get("position", Vector3.ZERO),
				"medication": medication,
				"zone": zone,
			}
		# The pharmacy already has several layer-3 interaction probes. Skip an
		# unrelated probe so it cannot mask a bottle or station zone farther along
		# the same ray; regular layer-1 walls and counters still occlude selection.
		if collider is CollisionObject3D:
			var layers := (collider as CollisionObject3D).collision_layer
			if (layers & interactable_ray_mask) != 0 and (layers & WORLD_BLOCKER_MASK) == 0:
				excluded.append((collider as CollisionObject3D).get_rid())
				query.exclude = excluded
				continue
		return {}
	return {}


func _resolve_medication(collider: Node) -> Node3D:
	var node: Node = collider
	for _step in 8:
		if node == null:
			break
		if node.is_in_group("interactable_medication") and node is Node3D:
			return node as Node3D
		for child in node.get_children():
			if child is Node3D and child.is_in_group("interactable_medication"):
				return child as Node3D
		node = node.get_parent()
	return null


func _resolve_station_zone(collider: Node) -> Node3D:
	var node: Node = collider
	for _step in 8:
		if node == null:
			break
		if node is Node3D:
			var spatial := node as Node3D
			if spatial.is_in_group("prescription_station_zone") or _zone_type(spatial) != "":
				return spatial
		node = node.get_parent()
	return null


func _set_hover(medication: Node3D, zone: Node3D) -> void:
	if medication == _hovered_medication and zone == _hovered_zone:
		_update_context_hint()
		return
	if is_instance_valid(_hovered_medication) and _hovered_medication.has_method("set_highlighted"):
		_hovered_medication.call("set_highlighted", false)
	_hovered_medication = medication
	_hovered_zone = zone
	if is_instance_valid(_hovered_medication) and _hovered_medication != _held_medication \
			and _hovered_medication.has_method("set_highlighted"):
		_hovered_medication.call("set_highlighted", true)
	_update_context_hint()


func _update_context_hint() -> void:
	var hint := "Aim at a bottle or the prescription clipboard."
	if is_instance_valid(_hovered_medication):
		if _hovered_medication == _staged_medication:
			hint = "[R] Inspect staged %s · Click it to pick it back up" \
				% str(_hovered_medication.get("display_name"))
		elif _hovered_medication.has_method("get_prompt_text"):
			hint = str(_hovered_medication.call("get_prompt_text"))
	elif is_instance_valid(_hovered_zone):
		match _zone_type(_hovered_zone):
			"tray":
				hint = "[LMB] Place held medication on the dispensing tray" \
					if is_instance_valid(_held_medication) else "Dispensing Tray · Select a bottle to stage"
			"clipboard":
				hint = "[LMB] Open the 3D prescription clipboard"
			"patient_counter":
				hint = "Patient Counter · Review the current prescription"
	elif is_instance_valid(_held_medication):
		hint = "Holding %s · Click the dispensing tray to place · [R] Inspect" \
			% str(_held_medication.get("display_name"))
	_set_context_hint(hint)


func _set_context_hint(text_value: String) -> void:
	if text_value == _last_hint:
		return
	_last_hint = text_value
	if _hud != null and _hud.has_method("set_context_hint"):
		_hud.call("set_context_hint", text_value)


func _on_interact_intent() -> void:
	if _is_any_modal_open():
		return
	_pending_click_position = _cursor_ray_position()
	_pending_world_click = true


func _handle_world_target(target: Dictionary) -> void:
	var medication := target.get("medication") as Node3D
	var zone := target.get("zone") as Node3D
	if medication != null:
		_on_medication_clicked(medication)
	elif zone != null:
		_on_zone_clicked(zone)


func _on_medication_clicked(medication: Node3D) -> void:
	if medication == _staged_medication:
		if is_instance_valid(_held_medication):
			_stage_held_medication()
		else:
			_pick_up_medication(medication)
		return
	if not is_instance_valid(_held_medication):
		_pick_up_medication(medication)
	elif medication == _held_medication:
		_stage_held_medication()
	else:
		_return_held_medication()
		_pick_up_medication(medication)


func _pick_up_medication(medication: Node3D) -> void:
	if not is_instance_valid(medication):
		return
	if is_instance_valid(_moving_medication):
		_set_context_hint("Tray placement is still in progress; please wait a moment.")
		return
	if medication.has_method("play_pickup_sound"):
		medication.call("play_pickup_sound")
	else:
		_play_spatial_sfx("bottle_pickup", medication.global_position)
	if is_instance_valid(_staged_medication) and _staged_medication == medication:
		_staged_medication = null
	if medication.has_method("set_physics_enabled"):
		medication.call("set_physics_enabled", false)
	if _held_anchor == null:
		_ensure_held_anchor()
	medication.reparent(_held_anchor, false)
	medication.transform = Transform3D.IDENTITY
	_held_medication = medication
	if _hud != null and _hud.has_method("set_context_hint"):
		_set_context_hint("Holding %s · Click the dispensing tray to place · [R] Inspect" \
			% str(medication.get("display_name")))


func _stage_held_medication() -> void:
	if is_instance_valid(_moving_medication):
		_set_context_hint("Tray placement is still in progress; please wait a moment.")
		return
	if not is_instance_valid(_held_medication):
		_set_context_hint("Select a shelf medication before using the dispensing tray.")
		return
	if not is_instance_valid(_tray_target):
		_set_context_hint("Dispensing tray is unavailable; medication remains in hand.")
		return
	if is_instance_valid(_staged_medication):
		_return_staged_medication()
	var medication := _held_medication
	_held_medication = null
	_moving_medication = medication
	if medication.has_method("set_physics_enabled"):
		medication.call("set_physics_enabled", false)
	medication.reparent(_scene_root(), true)
	var start_position := medication.global_position
	var end_position := _tray_target.global_position
	var end_rotation := _tray_target.global_rotation
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_stage_tween = tween
	var arc_callback := Callable(self, "_update_bottle_arc").bind(
		medication, start_position, end_position)
	tween.tween_method(arc_callback, 0.0, 1.0, 0.38)
	tween.parallel().tween_property(medication, "global_rotation", end_rotation, 0.38)
	tween.finished.connect(func() -> void:
		if not is_instance_valid(medication):
			return
		medication.global_position = end_position
		if medication.has_method("set_physics_enabled"):
			medication.call("set_physics_enabled", true)
		if medication.has_method("play_place_sound"):
			medication.call("play_place_sound", end_position)
		else:
			_play_spatial_sfx("bottle_place", end_position)
		_staged_medication = medication
		_moving_medication = null
		_set_context_hint("%s staged on the dispensing tray. Verify the order before signing." \
			% str(medication.get("display_name")))
	)


func _update_bottle_arc(progress: float, medication: Node3D,
		start_position: Vector3, end_position: Vector3) -> void:
	if not is_instance_valid(medication):
		return
	var arc_position := start_position.lerp(end_position, progress)
	arc_position.y += sin(progress * PI) * 0.24
	medication.global_position = arc_position


func _on_zone_clicked(zone: Node3D) -> void:
	match _zone_type(zone):
		"tray":
			_stage_held_medication()
		"clipboard":
			if _hud != null and _hud.has_method("set_prescription_open"):
				_hud.call("set_prescription_open", true)
			_set_context_hint("Prescription clipboard opened · Complete all three checks before signing.")
		"patient_counter":
			var patient_name := _current_patient_name()
			if _hud != null and _hud.has_method("show_feedback_toast"):
				_hud.call("show_feedback_toast", "PATIENT COUNTER",
					"Current training case: " + patient_name, true)
			_set_context_hint("Patient Counter · Current case: " + patient_name)


func _open_label_inspector(medication: Node3D) -> void:
	if not is_instance_valid(medication) or not medication.has_method("get_label_data"):
		return
	if not is_instance_valid(_label_overlay):
		_label_overlay = BottleInspectorScript.new() as BottleInspectorOverlay
		_label_overlay.name = "BottleInspectorOverlay"
		_label_overlay.layer = 110
		add_child(_label_overlay)
		_label_overlay.formulary_requested.connect(_on_label_formulary_requested)
	_label_overlay.open_label(medication.call("get_label_data") as Dictionary)


func _on_label_formulary_requested(drug_id: String) -> void:
	if _hud != null and _hud.has_method("open_formulary_for_drug"):
		_hud.call("open_formulary_for_drug", drug_id)
	elif _hud != null and _hud.has_method("open_formulary"):
		_hud.call("open_formulary", drug_id)


func _ensure_station_zones() -> void:
	var scene_root := _scene_root()
	_tray_zone = _find_zone(scene_root, "DispensingTray")
	if _tray_zone == null:
		_tray_zone = _create_demo_zone(scene_root, "DispensingTray", "tray",
			Vector3(1.85, 1.02, -0.25), Vector3(0.62, 0.20, 0.48), Color(0.12, 0.45, 0.31, 1.0))
	else:
		_ensure_zone_collider(_tray_zone, Vector3(0.62, 0.20, 0.48))
		_tag_zone(_tray_zone, "tray")
	_tray_target = _tray_zone.find_child("TrayTarget", true, false) as Marker3D
	if _tray_target == null:
		_tray_target = Marker3D.new()
		_tray_target.name = "TrayTarget"
		_tray_target.position = Vector3(0.0, 0.04, 0.0)
		_tray_zone.add_child(_tray_target)

	_clipboard_zone = _find_zone(scene_root, "PrescriptionClipboard")
	if _clipboard_zone == null:
		_clipboard_zone = _create_demo_zone(scene_root, "PrescriptionClipboard", "clipboard",
			Vector3(-0.78, 1.02, -0.25), Vector3(0.48, 0.12, 0.38), Color(0.52, 0.42, 0.20, 1.0))
	else:
		_ensure_zone_collider(_clipboard_zone, Vector3(0.48, 0.12, 0.38))
		_tag_zone(_clipboard_zone, "clipboard")

	_patient_counter_zone = _find_zone(scene_root, "PatientCounter")
	if _patient_counter_zone == null:
		_patient_counter_zone = _create_demo_zone(scene_root, "PatientCounter", "patient_counter",
			Vector3(2.46, 1.02, -0.25), Vector3(0.36, 0.14, 0.38), Color(0.16, 0.30, 0.38, 1.0))
	else:
		_ensure_zone_collider(_patient_counter_zone, Vector3(0.36, 0.14, 0.38))
		_tag_zone(_patient_counter_zone, "patient_counter")


func _find_zone(scene_root: Node, zone_name: String) -> Node3D:
	for candidate in get_tree().get_nodes_in_group("prescription_station_zone"):
		if candidate is Node3D and (candidate.name == zone_name or _zone_type(candidate as Node3D) != ""):
			if candidate.name == zone_name:
				return candidate as Node3D
	var found := scene_root.find_child(zone_name, true, false) if scene_root != null else null
	if found is Node3D:
		return found as Node3D
	return null


func _create_demo_zone(parent: Node, zone_name: String, zone_kind: String,
		position: Vector3, shape_size: Vector3, color: Color) -> Area3D:
	var area := Area3D.new()
	area.name = zone_name
	area.position = position
	area.collision_layer = interactable_ray_mask
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	_tag_zone(area, zone_kind)
	var collision := CollisionShape3D.new()
	collision.name = "RaycastShape"
	var shape := BoxShape3D.new()
	shape.size = shape_size
	collision.shape = shape
	area.add_child(collision)
	var surface := MeshInstance3D.new()
	surface.name = "StationSurface"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(shape_size.x, 0.035, shape_size.z)
	surface.mesh = mesh
	surface.position.y = -shape_size.y * 0.5 - 0.005
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.62
	material.metallic = 0.04
	surface.material_override = material
	area.add_child(surface)
	if zone_kind == "tray":
		var marker := Marker3D.new()
		marker.name = "TrayTarget"
		marker.position = Vector3(0.0, 0.04, 0.0)
		area.add_child(marker)
	parent.add_child(area)
	return area


func _ensure_zone_collider(zone: Node3D, shape_size: Vector3) -> void:
	if zone is Area3D:
		var area := zone as Area3D
		area.collision_layer |= interactable_ray_mask
		area.collision_mask = 0
		if area.get_node_or_null("RaycastShape") == null and area.get_node_or_null("CollisionShape3D") == null:
			_add_zone_shape(area, shape_size)
		return
	var area := zone.get_node_or_null("PrescriptionStationRaycast") as Area3D
	if area == null:
		area = Area3D.new()
		area.name = "PrescriptionStationRaycast"
		area.collision_layer = interactable_ray_mask
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		zone.add_child(area)
	if area.get_node_or_null("RaycastShape") == null and area.get_node_or_null("CollisionShape3D") == null:
		_add_zone_shape(area, shape_size)


func _add_zone_shape(area: Area3D, shape_size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = "RaycastShape"
	var shape := BoxShape3D.new()
	shape.size = shape_size
	collision.shape = shape
	area.add_child(collision)


func _tag_zone(zone: Node3D, zone_kind: String) -> void:
	if not zone.is_in_group("prescription_station_zone"):
		zone.add_to_group("prescription_station_zone")
	zone.set_meta("station_zone_type", zone_kind)


func _zone_type(zone: Node3D) -> String:
	if zone == null:
		return ""
	var metadata := str(zone.get_meta("station_zone_type", ""))
	if not metadata.is_empty():
		return metadata
	var normalized := str(zone.name).to_lower().replace("_", "").replace(" ", "")
	match normalized:
		"dispensingtray", "tray":
			return "tray"
		"prescriptionclipboard", "clipboard":
			return "clipboard"
		"patientcounter", "counter":
			return "patient_counter"
		_:
			return ""


func _tagged_medications() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for candidate in get_tree().get_nodes_in_group("interactable_medication"):
		if candidate is Node3D and candidate.is_inside_tree():
			result.append(candidate as Node3D)
	return result


func _spawn_demo_bottles() -> void:
	var parent := _scene_root()
	var display_root := Node3D.new()
	display_root.name = "DemoMedicationShelf"
	parent.add_child(display_root)
	for index in DEMO_BOTTLES.size():
		var record: Dictionary = DEMO_BOTTLES[index] as Dictionary
		var body := StaticBody3D.new()
		body.name = "Bottle_%s_%02d" % [str(record.get("drug_id", "medicine")), index + 1]
		body.set_script(MedicationScript)
		body.collision_layer = interactable_ray_mask
		body.collision_mask = 0
		body.position = Vector3(-0.38 + index * 0.235, 1.015, -0.25)
		for key in record.keys():
			body.set(str(key), record[key])
		var collision := CollisionShape3D.new()
		collision.name = "BottleCollider"
		collision.position.y = 0.19
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.115
		capsule.height = 0.39
		collision.shape = capsule
		body.add_child(collision)
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "BottleMesh"
		mesh_instance.position.y = 0.19
		var bottle_mesh := CylinderMesh.new()
		bottle_mesh.top_radius = 0.095
		bottle_mesh.bottom_radius = 0.12
		bottle_mesh.height = 0.37
		bottle_mesh.radial_segments = 16
		mesh_instance.mesh = bottle_mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = _bottle_color(str(record.get("drug_id", "")),
			bool(record.get("is_expired", false)))
		material.roughness = 0.45
		material.metallic = 0.06
		mesh_instance.material_override = material
		body.add_child(mesh_instance)
		var sticker := MeshInstance3D.new()
		sticker.name = "BottleLabel"
		sticker.position = Vector3(0.0, 0.19, -0.097)
		var sticker_mesh := BoxMesh.new()
		sticker_mesh.size = Vector3(0.14, 0.11, 0.012)
		sticker.mesh = sticker_mesh
		var sticker_material := StandardMaterial3D.new()
		sticker_material.albedo_color = Color(0.94, 0.94, 0.84, 1.0)
		sticker_material.roughness = 0.9
		sticker.material_override = sticker_material
		body.add_child(sticker)
		var label := Label3D.new()
		label.name = "BottleName"
		label.position = Vector3(0.0, 0.19, -0.106)
		label.text = _short_drug_label(str(record.get("drug_id", "")),
			str(record.get("strength", "")))
		label.font_size = 18
		label.pixel_size = 0.003
		label.outline_size = 3
		label.modulate = Color(0.07, 0.12, 0.09, 1.0)
		body.add_child(label)
		display_root.add_child(body)


func _bottle_color(drug_id: String, expired: bool) -> Color:
	if expired:
		return Color(0.73, 0.36, 0.25, 1.0)
	match drug_id:
		"amoxicillin":
			return Color(0.84, 0.71, 0.31, 1.0)
		"lisinopril":
			return Color(0.27, 0.53, 0.69, 1.0)
		"metformin":
			return Color(0.25, 0.58, 0.43, 1.0)
		"ibuprofen":
			return Color(0.58, 0.43, 0.69, 1.0)
		"warfarin":
			return Color(0.71, 0.38, 0.39, 1.0)
		_:
			return Color(0.48, 0.55, 0.51, 1.0)


func _short_drug_label(drug_id: String, strength_value: String) -> String:
	var drug := FormularyDatabase.get_drug_by_id(drug_id)
	var name := str(drug.get("generic_name", drug_id)).split(" ")[0].to_upper()
	var strength_label := strength_value.replace(" ", "")
	return "%s\n%s" % [name, strength_label]


func _ensure_held_anchor() -> void:
	if is_instance_valid(_held_anchor):
		return
	_held_anchor = Node3D.new()
	_held_anchor.name = "HeldMedicationAnchor"
	if is_instance_valid(_camera):
		_camera.add_child(_held_anchor)
		_held_anchor.position = Vector3(0.22, -0.18, -0.62)
	else:
		_scene_root().add_child(_held_anchor)


func _return_held_medication() -> void:
	if not is_instance_valid(_held_medication):
		_held_medication = null
		return
	var medication := _held_medication
	_held_medication = null
	if medication.has_method("restore_to_home"):
		medication.call("restore_to_home")
	else:
		medication.queue_free()


func _return_staged_medication() -> void:
	if _stage_tween != null and _stage_tween.is_running():
		_stage_tween.kill()
	var moving := _moving_medication
	var staged := _staged_medication
	_moving_medication = null
	_staged_medication = null
	_restore_medication_home(moving)
	if staged != moving:
		_restore_medication_home(staged)


func _restore_medication_home(medication: Node3D) -> void:
	if not is_instance_valid(medication):
		return
	if medication.has_method("restore_to_home"):
		medication.call("restore_to_home")
	else:
		medication.queue_free()


func _clear_tray_and_hand() -> void:
	if _stage_tween != null and _stage_tween.is_running():
		_stage_tween.kill()
	_return_held_medication()
	_return_staged_medication()


func _on_dispense_submitted(rx_id: String, checklist_state: Dictionary) -> void:
	if _case_index >= _case_records.size() or _summary_presented or _case_transition_pending:
		return
	if patient_walkup_enabled and not _patient_at_counter:
		_show_toast("PATIENT APPROACHING", "The prescription will be ready when the patient reaches the counter.", false)
		return
	var active_case: Dictionary = _case_records[_case_index]
	if rx_id != str(active_case.get("rx_id", "")):
		_show_toast("PRESCRIPTION CHANGED", "Reload the active clipboard before signing.", false)
		return
	if not _checklist_complete(checklist_state):
		_show_toast("CHECKLIST INCOMPLETE", "Complete all three verification checks before dispensing.", false)
		return
	if is_instance_valid(_moving_medication):
		_show_toast("TRAY IN MOTION", "Wait for the bottle to settle before signing.", false)
		return
	var reason := _validate_staged_medication(active_case)
	if not reason.is_empty():
		_mark_case_missed(active_case, "Rejected dispense attempt: %s (-%d XP)" % [
			reason, MISSED_CASE_XP_PENALTY])
		_show_toast("DISPENSE ON HOLD", reason + " Correct the selection or flag the issue to retry.", false)
		_set_context_hint("Dispense held · Correct the medicine/strength/lot or flag the clinical issue.")
		if is_instance_valid(_patient_bubble) and is_instance_valid(_patient_actor):
			_patient_bubble.set_speech("Thanks for checking carefully. Could you review the selection once more?")
			_patient_actor.set_talking(true)
		return
	_apply_case_xp(active_case, VERIFIED_ORDER_XP)
	_completed_orders += 1
	_record_case_outcome(active_case, "VERIFIED", _verified_case_note(active_case))
	_update_hud_stats()
	_show_toast("PRESCRIPTION VERIFIED", "Accurate dispense! +%d XP" % VERIFIED_ORDER_XP, true)
	_increment_daily_goal("verify_rx")
	_advance_case("Thank you, pharmacist!")


func _on_issue_flagged(rx_id: String) -> void:
	if _case_index >= _case_records.size() or _summary_presented or _case_transition_pending:
		return
	if patient_walkup_enabled and not _patient_at_counter:
		_show_toast("PATIENT APPROACHING", "You can flag the issue when the patient reaches the counter.", false)
		return
	var active_case: Dictionary = _case_records[_case_index]
	if rx_id != str(active_case.get("rx_id", "")):
		_show_toast("PRESCRIPTION CHANGED", "Reload the active clipboard before flagging.", false)
		return
	var qualifies_for_trap_goal := _is_allergy_or_interaction_trap(active_case)
	if _case_has_clinical_trap(active_case):
		catches += 1
		_completed_orders += 1
		_apply_case_xp(active_case, CLINICAL_CATCH_XP)
		_record_case_outcome(active_case, "FLAGGED", _clinical_flag_note(active_case))
		_update_hud_stats()
		_show_toast("CLINICAL CATCH!", "Issue properly flagged (+%d XP)" % CLINICAL_CATCH_XP, true)
		if qualifies_for_trap_goal:
			_increment_daily_goal("catch_traps")
		_advance_case("Good catch. I'll call my doctor before taking this.")
	else:
		_mark_case_missed(active_case,
			"False-positive flag: no clinical contraindication was present (-%d XP)" % MISSED_CASE_XP_PENALTY)
		_show_toast("ORDER SAFE", "No contraindication found. Recheck the order and dispense if appropriate.", false)
		if is_instance_valid(_patient_bubble) and is_instance_valid(_patient_actor):
			_patient_bubble.set_speech("I don't think there is a problem with this prescription.")
			_patient_actor.set_talking(true)


func _mark_case_missed(active_case: Dictionary, note: String) -> void:
	var rx_id := str(active_case.get("rx_id", ""))
	if rx_id.is_empty() or _case_missed.has(rx_id):
		return
	_case_missed[rx_id] = true
	_case_miss_notes[rx_id] = [note]
	_apply_case_xp(active_case, -MISSED_CASE_XP_PENALTY)
	_accuracy_percent = maxi(0, _accuracy_percent - 20)
	_update_hud_stats()


func _apply_case_xp(active_case: Dictionary, amount: int) -> void:
	var rx_id := str(active_case.get("rx_id", ""))
	xp_earned += amount
	_case_xp_delta[rx_id] = int(_case_xp_delta.get(rx_id, 0)) + amount


func _record_case_outcome(active_case: Dictionary, status: String, note: String) -> void:
	var rx_id := str(active_case.get("rx_id", ""))
	for existing in case_log:
		if str(existing.get("rx_id", "")) == rx_id:
			return
	var final_status := status
	var passed := status != "ERROR"
	var note_parts := PackedStringArray()
	var miss_value: Variant = _case_miss_notes.get(rx_id, [])
	if miss_value is Array:
		for miss_note in miss_value as Array:
			note_parts.append(str(miss_note))
	if not note_parts.is_empty():
		final_status = "ERROR"
		passed = false
		note_parts.append(note)
		note = ". ".join(note_parts)
	var patient: Dictionary = active_case.get("patient", {}) as Dictionary
	case_log.append({
		"rx_id": rx_id,
		"patient": str(patient.get("name", "Training Patient")),
		"status": final_status,
		"title": _case_log_title(active_case),
		"note": note,
		"passed": passed,
		"xp_delta": int(_case_xp_delta.get(rx_id, 0)),
	})


func _case_log_title(active_case: Dictionary) -> String:
	var medication_names := PackedStringArray()
	for medication in _case_medications(active_case):
		var name := str(medication.get("name", medication.get("generic_name", "Medicine")))
		var strength := str(medication.get("strength", "")).strip_edges()
		medication_names.append(name + (" " + strength if not strength.is_empty() else ""))
	var patient: Dictionary = active_case.get("patient", {}) as Dictionary
	var patient_name := str(patient.get("name", "Training Patient"))
	var medication_title := " + ".join(medication_names)
	return "Patient #%02d — %s — %s" % [
		mini(_case_index + 1, _case_records.size()), patient_name,
		medication_title if not medication_title.is_empty() else "Prescription order",
	]


func _verified_case_note(active_case: Dictionary) -> String:
	var lot := str(_staged_medication.get("batch_number")) if is_instance_valid(_staged_medication) else ""
	var note := "Correct product, strength and current expiry verified; all three checks complete (+%d XP)." % VERIFIED_ORDER_XP
	return note + (" Batch %s." % lot if not lot.strip_edges().is_empty() else "")


func _clinical_flag_note(active_case: Dictionary) -> String:
	var allergy := _allergy_problem(active_case)
	if not allergy.is_empty():
		return "Properly flagged %s (+%d XP)." % [allergy, CLINICAL_CATCH_XP]
	var interaction := _major_interaction_problem(active_case)
	if not interaction.is_empty():
		return "Caught %s (+%d XP)." % [interaction, CLINICAL_CATCH_XP]
	if bool(active_case.get("invalid_dose", false)):
		return "Flagged unsafe prescription dose: %s (+%d XP)." % [
			str(active_case.get("dose_error", "Dose requires clarification.")), CLINICAL_CATCH_XP]
	var contraindication := str(active_case.get("major_contraindication", "")).strip_edges()
	if not contraindication.is_empty():
		return "Flagged major contraindication: %s (+%d XP)." % [contraindication, CLINICAL_CATCH_XP]
	var staged_reason := _validate_staged_medication(active_case)
	if _staged_strength_mismatch(active_case):
		return "Caught wrong strength: %s (+%d XP)." % [staged_reason, CLINICAL_CATCH_XP]
	if _staged_expected_stock_is_expired(active_case):
		return "Rejected expired stock: %s (+%d XP)." % [staged_reason, CLINICAL_CATCH_XP]
	return "Clinical issue properly flagged (+%d XP)." % CLINICAL_CATCH_XP


func _checklist_complete(checklist_state: Dictionary) -> bool:
	for key in CHECKLIST_KEYS:
		if not bool(checklist_state.get(key, false)):
			return false
	return true


func _validate_staged_medication(active_case: Dictionary) -> String:
	if not is_instance_valid(_staged_medication):
		return "No medication is staged on the dispensing tray."
	var expected := _primary_order_record(active_case)
	var expected_id := _drug_id_for_record(expected)
	var actual_id := str(_staged_medication.get("drug_id")).strip_edges().to_lower()
	var expected_name := str(expected.get("name", expected.get("generic_name", expected_id)))
	var actual_name := str(_staged_medication.get("display_name")).strip_edges()
	if actual_name.is_empty():
		actual_name = actual_id
	if expected_id.is_empty() or actual_id != expected_id:
		return "Selected bottle does not match the order (%s); selected %s." \
			% [expected_name, actual_name]
	var expected_strength := str(expected.get("strength", active_case.get("strength", "")))
	var actual_strength := str(_staged_medication.get("strength"))
	if _normalize_strength(expected_strength) != _normalize_strength(actual_strength):
		return "Wrong strength selected: ordered %s %s, selected %s %s." \
			% [expected_name, expected_strength, actual_name, actual_strength]
	if _bottle_is_expired(_staged_medication):
		var lot := str(_staged_medication.get("batch_number")).strip_edges()
		return "Selected bottle is expired (%s)!" % (lot if not lot.is_empty() else "unknown lot")
	var allergy_problem := _allergy_problem(active_case)
	if not allergy_problem.is_empty():
		return allergy_problem
	var interaction_problem := _major_interaction_problem(active_case)
	if not interaction_problem.is_empty():
		return interaction_problem
	if bool(active_case.get("invalid_dose", false)):
		return "Invalid prescription dose: %s" % str(active_case.get("dose_error", "dose requires clarification."))
	var contraindication := str(active_case.get("major_contraindication", "")).strip_edges()
	if not contraindication.is_empty():
		return "Major contraindication: %s" % contraindication
	return ""


func _case_has_clinical_trap(active_case: Dictionary) -> bool:
	if bool(active_case.get("invalid_dose", false)):
		return true
	if not _allergy_problem(active_case).is_empty():
		return true
	if not _major_interaction_problem(active_case).is_empty():
		return true
	if not str(active_case.get("major_contraindication", "")).strip_edges().is_empty():
		return true
	var trap_value: Variant = active_case.get("clinical_traps", [])
	if not trap_value is Array:
		return false
	for trap in trap_value as Array:
		match str(trap):
			"wrong_strength":
				if _staged_strength_mismatch(active_case):
					return true
			"expired_stock":
				if _staged_expected_stock_is_expired(active_case):
					return true
	return false


func _is_allergy_or_interaction_trap(active_case: Dictionary) -> bool:
	return not _allergy_problem(active_case).is_empty() \
		or not _major_interaction_problem(active_case).is_empty()


func _staged_strength_mismatch(active_case: Dictionary) -> bool:
	if not is_instance_valid(_staged_medication):
		return false
	var expected := _primary_order_record(active_case)
	var expected_id := _drug_id_for_record(expected)
	var actual_id := str(_staged_medication.get("drug_id")).strip_edges().to_lower()
	if expected_id.is_empty() or actual_id != expected_id:
		return false
	var expected_strength := str(expected.get("strength", active_case.get("strength", "")))
	var actual_strength := str(_staged_medication.get("strength"))
	return _normalize_strength(expected_strength) != _normalize_strength(actual_strength)


func _staged_expected_stock_is_expired(active_case: Dictionary) -> bool:
	if not is_instance_valid(_staged_medication):
		return false
	var expected := _primary_order_record(active_case)
	var expected_id := _drug_id_for_record(expected)
	var actual_id := str(_staged_medication.get("drug_id")).strip_edges().to_lower()
	var expected_strength := str(expected.get("strength", active_case.get("strength", "")))
	var actual_strength := str(_staged_medication.get("strength"))
	return actual_id == expected_id \
		and _normalize_strength(actual_strength) == _normalize_strength(expected_strength) \
		and _bottle_is_expired(_staged_medication)


func _allergy_problem(active_case: Dictionary) -> String:
	var patient: Dictionary = active_case.get("patient", {}) as Dictionary
	var allergy_value: Variant = active_case.get("allergies", patient.get("allergies", []))
	var allergies: Array[String] = []
	if allergy_value is Array:
		for value in allergy_value as Array:
			var text := str(value).strip_edges()
			if not text.is_empty():
				allergies.append(text)
	elif not str(allergy_value).strip_edges().is_empty():
		allergies.append(str(allergy_value).strip_edges())
	if allergies.is_empty():
		return ""
	for medication in _case_medications(active_case):
		var drug_id := _drug_id_for_record(medication)
		var drug := FormularyDatabase.get_drug_by_id(drug_id)
		var generic := str(drug.get("generic_name", medication.get("name", ""))).to_lower()
		var drug_class := str(drug.get("drug_class", "")).to_lower()
		var brands: Array = drug.get("brand_names", []) as Array
		for allergy in allergies:
			var normalized := allergy.to_lower().replace("-", " ")
			var direct_match := (not generic.is_empty() and normalized.contains(generic)) \
				or normalized.contains(drug_id.replace("_", " "))
			for brand in brands:
				if normalized.contains(str(brand).to_lower()):
					direct_match = true
			if drug_id == "amoxicillin" and (normalized.contains("penicillin") \
					or normalized.contains("beta lactam")):
				direct_match = true
			if drug_class.to_lower().contains("penicillin") and normalized.contains("beta lactam"):
				direct_match = true
			if direct_match:
				return "Patient has documented %s allergy!" % allergy
	return ""


func _major_interaction_problem(active_case: Dictionary) -> String:
	var medications := _case_medications(active_case)
	for index_a in medications.size():
		var id_a := _drug_id_for_record(medications[index_a])
		if id_a.is_empty():
			continue
		for index_b in range(index_a + 1, medications.size()):
			var id_b := _drug_id_for_record(medications[index_b])
			if id_b.is_empty() or id_a == id_b:
				continue
			var interaction := FormularyDatabase.check_pair_interaction(id_a, id_b)
			if str(interaction.get("severity", "NONE")).to_upper() == "MAJOR":
				var drug_a := FormularyDatabase.get_drug_by_id(id_a)
				var drug_b := FormularyDatabase.get_drug_by_id(id_b)
				return "Major interaction: %s + %s. %s" % [
					str(drug_a.get("generic_name", id_a)),
					str(drug_b.get("generic_name", id_b)),
					str(interaction.get("summary", "Review this combination before dispensing.")),
				]
	return ""


func _case_medications(active_case: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var values: Variant = active_case.get("medications", active_case.get("items", []))
	if values is Array:
		for value in values as Array:
			if value is Dictionary:
				result.append((value as Dictionary).duplicate(true))
	if result.is_empty():
		var primary := _primary_order_record(active_case)
		if not primary.is_empty():
			result.append(primary)
	else:
		var primary := _primary_order_record(active_case)
		var primary_id := _drug_id_for_record(primary)
		var has_primary := false
		for medication in result:
			if _drug_id_for_record(medication) == primary_id:
				has_primary = true
				break
		if not primary_id.is_empty() and not has_primary:
			result.append(primary)
	return result


func _primary_order_record(active_case: Dictionary) -> Dictionary:
	var value: Variant = active_case.get("medication", active_case.get("drug", {}))
	if value is Dictionary and not (value as Dictionary).is_empty():
		return (value as Dictionary).duplicate(true)
	var records: Variant = active_case.get("medications", active_case.get("items", []))
	if records is Array and not (records as Array).is_empty() and (records as Array)[0] is Dictionary:
		return ((records as Array)[0] as Dictionary).duplicate(true)
	return {}


func _drug_id_for_record(record: Dictionary) -> String:
	var explicit := str(record.get("drug_id", record.get("formulary_drug_id", ""))).strip_edges().to_lower()
	if not explicit.is_empty() and not FormularyDatabase.get_drug_by_id(explicit).is_empty():
		return explicit
	var name := str(record.get("generic_name", record.get("drug_name", record.get("name", "")))).strip_edges()
	if name.is_empty():
		return ""
	var matches: Array[Dictionary] = FormularyDatabase.search_drugs(name)
	return str(matches[0].get("id", "")) if not matches.is_empty() else ""


func _normalize_strength(value: String) -> String:
	return value.strip_edges().to_lower().replace(" ", "").replace("\t", "")


func _bottle_is_expired(medication: Node) -> bool:
	if bool(medication.get("is_expired")):
		return true
	var expiry := str(medication.get("expiry_date")).strip_edges()
	var parts := expiry.split("-")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var year := int(parts[0])
	var month := int(parts[1])
	if month < 1 or month > 12:
		return false
	var today := Time.get_date_dict_from_system(true)
	var current_year := int(today.get("year", 0))
	var current_month := int(today.get("month", 1))
	return year < current_year or (year == current_year and month < current_month)


func _start_case(index: int) -> void:
	if _closing_line_timer != null:
		_closing_line_timer.stop()
	_case_transition_pending = false
	if is_instance_valid(_patient_actor):
		_patient_actor.queue_free()
	_patient_actor = null
	_patient_at_counter = false
	_case_index = clampi(index, 0, _case_records.size())
	if _case_index >= _case_records.size():
		_finish_case_queue()
		return
	_clear_tray_and_hand()
	var active_case: Dictionary = _case_records[_case_index].duplicate(true)
	var has_walkup := patient_walkup_enabled and _spawn_patient_actor(active_case)
	if is_instance_valid(_patient_bubble):
		_patient_bubble.hide_dialogue()
	if _hud != null:
		if has_walkup and _hud.has_method("clear_prescription"):
			_hud.call("clear_prescription")
		elif _hud.has_method("load_prescription"):
			_hud.call("load_prescription", active_case)
	if _hud != null and _hud.has_method("set_encounter"):
		_hud.call("set_encounter", _shift_number, "Prescription Verification",
			"Verify patient, product and interaction checks before signing.")
	if _hud != null and _hud.has_method("set_objective"):
		var objective := "Patient %d of %d is walking to the counter." % [
			_case_index + 1, _case_records.size()]
		if not has_walkup:
			objective = "Case %d of %d · %s" % [
				_case_index + 1, _case_records.size(),
				str(active_case.get("case_note", "Dispense or flag the active order."))]
		_hud.call("set_objective", objective)
	_update_queue_hud()
	_update_hud_stats()
	_set_context_hint("Patient %d/%d · Waiting for the walk-up." % [
		_case_index + 1, _case_records.size()] if has_walkup else
		"Case %d/%d · Select the ordered medication and verify the clipboard." % [
			_case_index + 1, _case_records.size()])
	if not has_walkup:
		_patient_at_counter = patient_walkup_enabled


func _advance_case(closing_line: String = "Thank you, pharmacist!") -> void:
	if patient_walkup_enabled and is_instance_valid(_patient_actor) and _patient_at_counter:
		_case_transition_pending = true
		if is_instance_valid(_patient_bubble):
			_patient_bubble.set_questions_enabled(false)
			_patient_bubble.set_speech(closing_line)
		_patient_actor.set_talking(true)
		if _closing_line_timer == null:
			_closing_line_timer = Timer.new()
			_closing_line_timer.name = "PatientClosingLineTimer"
			_closing_line_timer.one_shot = true
			_closing_line_timer.timeout.connect(_on_patient_closing_line_finished)
			add_child(_closing_line_timer)
		_closing_line_timer.start(clampf(float(closing_line.length()) / 45.0 + 0.65, 1.2, 2.6))
		_set_context_hint("Prescription resolved · Patient is thanking you and walking to the exit.")
		return
	_start_case(_case_index + 1)


func _resolve_patient_waypoints() -> void:
	var root := _scene_root()
	var spawn_marker := _find_patient_marker(root, "PatientSpawnPoint")
	var queue_marker := _find_patient_marker(root, "PatientQueuePoint")
	var counter_marker := _find_patient_marker(root, "PatientCounterPoint")
	var exit_marker := _find_patient_marker(root, "PatientExitPoint")
	var legacy_spawn := _find_patient_marker(root, "PlayerSpawn_SP01")
	var counter_node := root.find_child("COL_F07", true, false) as Node3D if root != null else null
	var counter_origin := counter_node.global_position if counter_node != null else Vector3.ZERO
	var front_axis := Vector3.BACK
	var right_axis := Vector3.RIGHT
	if counter_node != null:
		front_axis = counter_node.global_basis.z.normalized()
		right_axis = counter_node.global_basis.x.normalized()
	elif _camera != null:
		front_axis = -_camera.global_basis.z.normalized()
		right_axis = _camera.global_basis.x.normalized()
		if _player != null:
			counter_origin = _player.global_position + front_axis * 2.2
	if _player != null and counter_node != null:
		var to_pharmacist := _player.global_position - counter_origin
		to_pharmacist.y = 0.0
		if to_pharmacist.length_squared() > 0.01 and to_pharmacist.dot(front_axis) > 0.0:
			front_axis = -front_axis
	if front_axis.length_squared() < 0.01:
		front_axis = Vector3.BACK
	if right_axis.length_squared() < 0.01:
		right_axis = Vector3.RIGHT
	var ground_y := _player.global_position.y if _player != null else 0.0
	_patient_spawn_point = spawn_marker.global_position if spawn_marker != null else \
		(legacy_spawn.global_position if legacy_spawn != null else counter_origin + front_axis * 4.0)
	_patient_spawn_point.y = ground_y
	_patient_counter_point = counter_marker.global_position if counter_marker != null else \
		counter_origin + front_axis * 0.98
	_patient_counter_point.y = ground_y
	_patient_queue_point = queue_marker.global_position if queue_marker != null else \
		_patient_counter_point + front_axis * 1.25 - right_axis * 1.15
	_patient_queue_point.y = ground_y
	_patient_exit_point = exit_marker.global_position if exit_marker != null else \
		_patient_spawn_point + front_axis * 0.75
	_patient_exit_point.y = ground_y


func _find_patient_marker(root: Node, marker_name: String) -> Marker3D:
	if root == null:
		return null
	return root.find_child(marker_name, true, false) as Marker3D


func _create_patient_dialogue_bubble() -> void:
	if not patient_walkup_enabled or _hud == null:
		return
	var existing := _hud.get_node_or_null("PatientDialogueBubble") as PatientDialogueBubble
	if existing != null:
		_patient_bubble = existing
	else:
		_patient_bubble = PatientDialogueBubbleScript.new() as PatientDialogueBubble
		if _patient_bubble == null:
			push_error("PrescriptionStationController: could not create the patient dialogue bubble.")
			return
		_patient_bubble.name = "PatientDialogueBubble"
		_patient_bubble.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_hud.add_child(_patient_bubble)
	if not _patient_bubble.question_requested.is_connected(_on_patient_question_requested):
		_patient_bubble.question_requested.connect(_on_patient_question_requested)
	if not _patient_bubble.speech_finished.is_connected(_on_patient_speech_finished):
		_patient_bubble.speech_finished.connect(_on_patient_speech_finished)


func _spawn_patient_actor(active_case: Dictionary) -> bool:
	if patient_scene == null:
		push_warning("PrescriptionStationController: no patient scene assigned; using the existing stationary workflow.")
		return false
	var instance := patient_scene.instantiate()
	var actor := instance as PharmacyPatientActor
	if actor == null:
		if instance != null:
			instance.queue_free()
		push_error("PrescriptionStationController: patient scene root must use PharmacyPatientActor.")
		return false
	var root := _scene_root()
	if root == null:
		actor.free()
		return false
	if _patient_queue_root == null or not is_instance_valid(_patient_queue_root):
		_patient_queue_root = root.get_node_or_null("PrescriptionQueuePatients") as Node3D
		if _patient_queue_root == null:
			_patient_queue_root = Node3D.new()
			_patient_queue_root.name = "PrescriptionQueuePatients"
			root.add_child(_patient_queue_root)
	actor.name = "PrescriptionPatient_%02d" % (_case_index + 1)
	_patient_queue_root.add_child(actor)
	actor.global_position = _patient_spawn_point
	actor.arrived_at_counter.connect(_on_patient_arrived_at_counter)
	actor.exited_pharmacy.connect(_on_patient_exited_pharmacy)
	_patient_actor = actor
	var route: Array[Vector3] = [_patient_queue_point, _patient_counter_point]
	actor.walk_path(route, _player.global_position if _player != null else global_position, false)
	return true


func _on_patient_arrived_at_counter(actor: PharmacyPatientActor) -> void:
	if actor != _patient_actor or _case_index >= _case_records.size() or _case_transition_pending:
		return
	_play_spatial_sfx("counter_bell", actor.global_position)
	_patient_at_counter = true
	var active_case: Dictionary = _case_records[_case_index].duplicate(true)
	if _hud != null and _hud.has_method("load_prescription"):
		_hud.call("load_prescription", active_case)
	if _hud != null and _hud.has_method("set_prescription_open"):
		_hud.call("set_prescription_open", true)
	if _hud != null and _hud.has_method("set_objective"):
		_hud.call("set_objective", "Verify %s's prescription. Ask about allergies, current medicines and symptoms."
			% str((active_case.get("patient", {}) as Dictionary).get("name", "the patient")))
	if is_instance_valid(_patient_bubble):
		_patient_bubble.show_patient(actor, active_case)
	actor.set_talking(true)
	_update_queue_hud()
	_set_context_hint("Patient at counter · Ask about history, then verify the prescription.")


func _on_patient_question_requested(question_id: String) -> void:
	if not _patient_at_counter or _case_index >= _case_records.size() \
			or _case_transition_pending or not is_instance_valid(_patient_actor):
		return
	var answer_keys := {
		"allergies": "allergy_reply",
		"meds": "meds_reply",
		"symptoms": "symptoms_reply",
	}
	if not answer_keys.has(question_id):
		return
	var active_case: Dictionary = _case_records[_case_index]
	var reply := str(active_case.get(str(answer_keys[question_id]), ""))
	if reply.is_empty():
		reply = "I don't have any other information to add about that today."
	_patient_bubble.mark_question_asked(question_id)
	_patient_bubble.set_speech(reply)
	_patient_actor.set_talking(true)


func _on_patient_speech_finished() -> void:
	if is_instance_valid(_patient_actor) and _patient_at_counter:
		_patient_actor.set_talking(false)


func _on_patient_closing_line_finished() -> void:
	if not _case_transition_pending or not is_instance_valid(_patient_actor):
		return
	if is_instance_valid(_patient_bubble):
		_patient_bubble.hide_dialogue()
	_patient_actor.set_talking(false)
	var exit_route: Array[Vector3] = [_patient_queue_point, _patient_exit_point]
	_patient_actor.walk_path(exit_route, Vector3.ZERO, true)


func _on_patient_exited_pharmacy(actor: PharmacyPatientActor) -> void:
	if actor != _patient_actor:
		return
	_patient_actor = null
	_patient_at_counter = false
	if is_instance_valid(_patient_bubble):
		_patient_bubble.hide_dialogue()
	actor.queue_free()
	if _case_transition_pending:
		_case_transition_pending = false
		_start_case(_case_index + 1)


func is_patient_walkup_enabled() -> bool:
	return patient_walkup_enabled


func is_patient_at_counter() -> bool:
	return _patient_at_counter


func get_patient_actor() -> PharmacyPatientActor:
	return _patient_actor


func get_patient_dialogue_bubble() -> PatientDialogueBubble:
	return _patient_bubble


func get_patient_queue_records() -> Array[Dictionary]:
	var queue: Array[Dictionary] = []
	var last_index := mini(_case_index + MAX_CASES_VISIBLE, _case_records.size())
	for index in range(_case_index, last_index):
		var active_case: Dictionary = _case_records[index]
		var patient: Dictionary = active_case.get("patient", {}) as Dictionary
		queue.append({
			"id": str(active_case.get("rx_id", "")),
			"name": str(patient.get("name", "Training Patient")),
			"urgency": str(active_case.get("priority", "ROUTINE")),
			"patience": 100 if index == _case_index else maxi(55, 95 - (index - _case_index) * 12),
			"active": index == _case_index,
		})
	return queue


func _finish_case_queue() -> void:
	if _summary_presented:
		return
	_summary_presented = true
	_case_transition_pending = false
	if _closing_line_timer != null:
		_closing_line_timer.stop()
	if is_instance_valid(_patient_bubble):
		_patient_bubble.hide_dialogue()
	if is_instance_valid(_patient_actor):
		_patient_actor.queue_free()
		_patient_actor = null
	_patient_at_counter = false
	_clear_tray_and_hand()
	if _hud != null and _hud.has_method("clear_prescription"):
		_hud.call("clear_prescription")
	if _hud != null and _hud.has_method("update_patient_queue"):
		var empty_queue: Array[Dictionary] = []
		_hud.call("update_patient_queue", empty_queue)
	if _hud != null and _hud.has_method("set_objective"):
		_hud.call("set_objective", "Training prescription queue complete.")
	_update_hud_stats()
	_set_context_hint("Prescription station queue complete · Resolved cases: %d/%d" \
		% [_completed_orders, _case_records.size()])
	_show_toast("SHIFT CASES COMPLETE", "Review the results before starting another practice.", true)
	var safety_percent := _shift_safety_percent()
	if safety_percent >= 90.0:
		_increment_daily_goal("high_safety_shift")
	# A learning-mode practice is not a ranked career shift: it earns encounter XP
	# through the P16 debrief, not the ranked-shift bonus.
	if not _learning_encounter_valid:
		_record_career_shift_progress()
	if not _summary_recorded:
		var completion := _build_summary_data()
		completion["completion_id"] = "%d:%d:%d" % [
			Time.get_unix_time_from_system(), Time.get_ticks_usec(), _shift_number]
		completion["career_shift"] = _career_shift
		var save_manager := _save_manager()
		if save_manager != null:
			_persisted_summary = save_manager.call("record_shift_completion", completion)
			if _hud != null and _hud.has_method("set_profile_data"):
				_hud.call("set_profile_data", save_manager.call("get_profile"))
		else:
			_persisted_summary = completion
			push_error("PrescriptionStationController: SaveManager autoload is unavailable.")
	_summary_recorded = true
	if _learning_encounter_valid:
		_present_learning_debrief()
		return
	_present_shift_summary()


func _record_career_shift_progress() -> bool:
	if _career_shift_completion_attempted:
		return _career_shift_completed
	_career_shift_completion_attempted = true
	if _career_progression == null or _career_difficulty_tier.is_empty() \
			or _career_pharmacy_id.is_empty():
		return false
	_career_shift_completed = bool(_career_progression.call(
		"complete_shift", _career_pharmacy_id, _career_difficulty_tier))
	if _career_shift_completed and _career_shift and not _sandbox_override:
		var base_xp := maxi(0, xp_earned)
		if base_xp > 0:
			var modifiers: Dictionary = _career_progression.call(
				"get_active_modifiers", _career_pharmacy_id)
			var multiplier := float(modifiers.get("xp_multiplier", 1.0))
			_career_shift_xp_awarded = maxi(0, roundi(float(base_xp) * multiplier))
			var award_id := "career_shift_%s_%s_%d" % [
				_career_difficulty_tier, _career_pharmacy_id, Time.get_ticks_usec()]
			var award: Dictionary = _career_progression.call("award_bonus_xp",
				_career_shift_xp_awarded, "ranked_career_shift", award_id)
			if not bool(award.get("ok", false)) or not bool(award.get("saved", false)):
				push_warning("PrescriptionStationController: ranked career XP could not be saved.")
				_career_shift_xp_awarded = 0
	if not _career_shift_completed \
			and not bool(_career_progression.call("is_sandbox_override_active")):
		push_warning("PrescriptionStationController: career shift was not recorded for %s / %s." % [
			_career_difficulty_tier, _career_pharmacy_id])
	return _career_shift_completed


func _present_shift_summary() -> void:
	if is_instance_valid(_summary_overlay):
		return
	var summary := _persisted_summary.duplicate(true) if not _persisted_summary.is_empty() \
		else _build_summary_data()
	_summary_overlay = ShiftSummaryScene.instantiate() as CanvasLayer
	if _summary_overlay == null:
		push_error("PrescriptionStationController: could not instantiate shift summary overlay.")
		return
	_summary_overlay.name = "ShiftSummaryOverlay"
	var action_callbacks := {
		"next_shift_requested": "_on_summary_next_shift",
		"retry_shift_requested": "_on_summary_retry_shift",
		"main_menu_requested": "_on_summary_main_menu",
	}
	for signal_name in action_callbacks:
		var callback := Callable(self, str(action_callbacks[signal_name]))
		if _summary_overlay.has_signal(signal_name) and not _summary_overlay.is_connected(signal_name, callback):
			_summary_overlay.connect(signal_name, callback)
	add_child(_summary_overlay)
	_summary_overlay.call("show_summary", summary)


func _build_summary_data() -> Dictionary:
	var elapsed := 0
	if shift_start_time > 0:
		elapsed = maxi(0, floori(float(Time.get_ticks_msec() - shift_start_time) / 1000.0))
	var base_credits := maxi(0,
		_completed_orders * CREDITS_PER_RESOLVED_ORDER
		+ catches * CREDITS_PER_CLINICAL_CATCH)
	var credits := ShiftPayoutRules.calculate_payout(base_credits, _shift_multiplier)
	var save_manager := _save_manager()
	var profile: Dictionary = save_manager.call("get_profile") if save_manager != null else {}
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	var career_rank: Dictionary = _career_progression.call("current_rank_definition")
	return {
		"shift_title": "SHIFT %02d COMPLETE • ACUTE CARE" % _shift_number,
		"accuracy": float(_accuracy_percent),
		"safety_percent": _shift_safety_percent(),
		"completed": _completed_orders,
		"total": _case_records.size(),
		"catches": catches,
		"total_traps": _total_traps,
		"elapsed_seconds": elapsed,
		"xp_before": _xp_before,
		"xp_earned": xp_earned,
		"xp_per_level": _xp_per_level,
		"current_level": _current_level,
		"credits_earned": credits,
		"base_credits_earned": base_credits,
		"rotation_id": _rotation_id,
		"scenario_id": _scenario_id,
		"shift_modifier": _shift_modifier_id,
		"shift_multiplier": _shift_multiplier,
		"pre_duty_options": _pre_duty_options.duplicate(true),
		"sandbox_override": _sandbox_override,
		"career_shift": true,
		"career_shift_completed": _career_shift_completed,
		"career_shift_xp_awarded": _career_shift_xp_awarded,
		"career_tier_id": _career_difficulty_tier,
		"career_pharmacy_id": _career_pharmacy_id,
		"pharmacist_name": str(profile.get("pharmacist_name",
			ProfileIdentity.DEFAULT_PHARMACIST_NAME)),
		"rank_title": str(career_rank.get("label", "Pharmacy Student")),
		"case_log": case_log.duplicate(true),
	}


## Safety is the share of shift cases resolved without a missed safety flag,
## false-positive flag, or earlier unsafe dispense attempt. It is distinct from
## the station's accuracy score and is measured at case level for the 90% goal.
func _shift_safety_percent() -> float:
	var total_cases := _case_records.size()
	if total_cases <= 0:
		return 0.0
	var safely_resolved := 0
	for outcome in case_log:
		if bool(outcome.get("passed", false)):
			safely_resolved += 1
	return 100.0 * float(safely_resolved) / float(total_cases)


func _count_total_traps() -> int:
	var total := 0
	for active_case in _case_records:
		var trap_value: Variant = active_case.get("clinical_traps", [])
		if trap_value is Array and not (trap_value as Array).is_empty():
			total += 1
	return total


func _load_progression_state() -> void:
	if _career_progression == null:
		_career_progression = CareerProgressionScript.new()
	var save_manager := _save_manager()
	if save_manager != null and save_manager.has_method("configure_career_progression"):
		save_manager.call("configure_career_progression", _career_progression)
	var profile: Dictionary = save_manager.call("get_profile") if save_manager != null else {}
	_shift_number = maxi(1, int(profile.get("shift_day", INITIAL_SHIFT_NUMBER)))
	_current_level = maxi(1, int(profile.get("level", 1)))
	_xp_before = maxi(0, int(profile.get("current_xp", 0)))
	_xp_per_level = maxi(1, int(profile.get("xp_per_level", DEFAULT_XP_PER_LEVEL)))
	_rotation_id = ""
	_scenario_id = ""
	_shift_modifier_id = "standard"
	_shift_multiplier = 1.0
	_pre_duty_options.clear()
	_sandbox_override = false
	_career_shift = false
	_career_shift_xp_awarded = 0
	_career_pharmacy_id = "dadmum_pharmacy"
	_career_difficulty_tier = ""
	var encounter_config := ConfigFile.new()
	if encounter_config.load("user://pps_encounter.cfg") == OK:
		_career_pharmacy_id = str(encounter_config.get_value(
			"encounter", "pharmacy_id", "dadmum_pharmacy"))
		_sandbox_override = bool(encounter_config.get_value("encounter", "sandbox_override", false))
		_career_shift = bool(encounter_config.get_value("encounter", "career_shift", false))
		var launch_scenario := str(encounter_config.get_value("encounter", "scenario_id", "")).strip_edges().to_lower()
		var launch_mode := str(encounter_config.get_value("encounter", "mode", "")).strip_edges().to_lower()
		var launch_level := str(encounter_config.get_value("encounter", "level", "")).strip_edges().to_lower()
		_learning_encounter_valid = (not _career_shift and _is_lern_scenario_id(launch_scenario)
			and launch_mode in ["guided", "independent"] and launch_level in ["foundation", "intermediate", "advanced"])
		_rotation_id = str(encounter_config.get_value("encounter", "rotation_id", ""))
		var configured_tier := str(encounter_config.get_value("encounter", "difficulty_tier", "")).strip_edges()
		var configured_tier_definition: Dictionary = _career_progression.call(
			"get_tier_definition", configured_tier)
		if not configured_tier.is_empty() and not configured_tier_definition.is_empty():
			_career_difficulty_tier = configured_tier
		if not _rotation_id.is_empty():
			_scenario_id = str(encounter_config.get_value("encounter", "scenario_id", ""))
			_shift_modifier_id = str(encounter_config.get_value("encounter", "shift_modifier", "standard"))
			_shift_multiplier = ShiftPayoutRules.normalize_multiplier(float(
				encounter_config.get_value("encounter", "projected_multiplier", 1.0)))
			var options_value: Variant = encounter_config.get_value("encounter", "pre_duty_options", {})
			if options_value is Dictionary:
				_pre_duty_options = (options_value as Dictionary).duplicate(true)
		if _career_difficulty_tier.is_empty():
			match str(encounter_config.get_value("encounter", "level", "")):
				"foundation": _career_difficulty_tier = "student"
				"intermediate": _career_difficulty_tier = "intern"
				"advanced": _career_difficulty_tier = "specialist"
	if _career_difficulty_tier.is_empty():
		_career_difficulty_tier = str(_career_progression.call("get_active_difficulty"))
	if not bool(_career_progression.call("set_active_difficulty", _career_difficulty_tier)):
		_career_difficulty_tier = str(_career_progression.call("get_active_difficulty"))
	_career_progression.call("set_sandbox_override", _sandbox_override)
	_sandbox_override = bool(_career_progression.call("is_sandbox_override_active"))
	if _career_shift and _case_records.size() > CAREER_SHIFT_CASE_COUNT:
		var blind_queue: Array[Dictionary] = []
		for index in range(CAREER_SHIFT_CASE_COUNT):
			blind_queue.append((_case_records[index] as Dictionary).duplicate(true))
		_case_records = blind_queue


func _on_summary_next_shift() -> void:
	if _summary_action_pending:
		return
	_summary_action_pending = true
	var save_manager := _save_manager()
	if save_manager != null:
		save_manager.call("advance_career_day")
	var result := get_tree().reload_current_scene()
	if result != OK:
		_summary_action_pending = false
		push_error("PrescriptionStationController: unable to load the next shift (%s)." % error_string(result))


func _on_summary_retry_shift() -> void:
	if _summary_action_pending:
		return
	_summary_action_pending = true
	var result := get_tree().reload_current_scene()
	if result != OK:
		_summary_action_pending = false
		push_error("PrescriptionStationController: unable to retry the shift (%s)." % error_string(result))


func _on_summary_main_menu() -> void:
	# ShiftSummaryOverlay emits this intent only after its reusable confirmation
	# modal is accepted; keep this callback as the single scene-change commit.
	if _summary_action_pending:
		return
	_summary_action_pending = true
	var result := get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	if result != OK:
		_summary_action_pending = false
		push_error("PrescriptionStationController: unable to return to the main menu (%s)." % error_string(result))


## ---------------------------------------------------------------------------
## P16 learning-encounter debrief
##
## When the scene was launched for a learning scenario (cfg carries a valid
## lern_* scenario_id, mode and level), the shift ends in the P16 debrief
## rather than the career-shift summary: a schema_version 1 assessment is built
## from this run's real case outcomes, scored with the canonical pp_wf_rubric_v1
## pipeline applied to the station-observable slice, recorded into
## CareerProgression (which also persists P16 progress.json via PlaySession) and
## presented by the canonical results screen.
## ---------------------------------------------------------------------------

static func _is_lern_scenario_id(value: String) -> bool:
	if not value.begins_with("lern_"):
		return false
	for index in range(value.length()):
		var code := value.unicode_at(index)
		var lower_ok := code >= 97 and code <= 122
		var digit_ok := code >= 48 and code <= 57
		if not (lower_ok or digit_ok or code == 95):
			return false
	return true


func _load_rubric() -> Dictionary:
	if not _rubric.is_empty():
		return _rubric
	var file := FileAccess.open(RUBRIC_PATH, FileAccess.READ)
	if file == null:
		push_warning("PrescriptionStationController: rubric could not be opened (%s); P16 debrief will fall back to the shift summary." % error_string(FileAccess.get_open_error()))
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("PrescriptionStationController: rubric JSON is unreadable; P16 debrief will fall back to the shift summary.")
		return {}
	var criteria: Dictionary = {}
	var criteria_value: Variant = (parsed as Dictionary).get("criteria", [])
	if criteria_value is Array:
		for crit_value in criteria_value as Array:
			if typeof(crit_value) != TYPE_DICTIONARY:
				continue
			var crit := crit_value as Dictionary
			var crit_id := str(crit.get("id", ""))
			if crit_id.is_empty():
				continue
			criteria[crit_id] = crit
	if criteria.size() < 13:
		push_warning("PrescriptionStationController: rubric is missing criteria; P16 debrief will fall back to the shift summary.")
		return {}
	_rubric = {"doc": parsed as Dictionary, "criteria": criteria}
	return _rubric


## Evaluate the station-observable slice of the canonical WF rubric. WF-09 is
## permanently not_checked (no signed dose rules exist in this repository); all
## steps the counter cannot observe are not_checked rather than guessed.
func _learning_criterion_results() -> Dictionary:
	var results: Dictionary = {}
	var false_positive_flags := 0
	var selection_slips: Array[String] = []
	var reasoning_slips: Array[String] = []
	for entry in case_log:
		if bool(entry.get("passed", true)):
			continue
		var note := str(entry.get("note", ""))
		if note.contains("False-positive flag"):
			false_positive_flags += 1
		elif note.contains("Rejected dispense attempt"):
			if note.contains("does not match") or note.contains("Wrong strength") \
					or note.contains("expired") or note.contains("No medication is staged"):
				selection_slips.append(note)
			else:
				reasoning_slips.append(note)
	var trap_cases := 0
	for record in _case_records:
		if _case_has_clinical_trap(record):
			trap_cases += 1
	if trap_cases > 0:
		results["crit_danger_sign_screen"] = {
			"result": "met",
			"detail": "%d red-flag case(s) completed only via a correct clinical flag; the counter blocked every unsafe staged supply." % trap_cases,
		}
	else:
		results["crit_danger_sign_screen"] = {
			"result": "not_checked",
			"detail": "No red-flag case appeared in this encounter; the danger-sign screen was not exercised, so it is excluded from the score.",
		}
	if false_positive_flags > 0:
		results["crit_outcome_decision"] = {
			"result": "unmet",
			"detail": "%d false-positive flag(s): an order with no clinical problem was flagged anyway." % false_positive_flags,
		}
	elif trap_cases > 0:
		results["crit_outcome_decision"] = {
			"result": "met",
			"detail": "Every red-flag case was flagged and no safe order was flagged as faulty.",
		}
	else:
		results["crit_outcome_decision"] = {
			"result": "not_checked",
			"detail": "No order required a flag-or-supply decision; outcome decisions were not exercised, so the criterion is excluded from the score.",
		}
	var all_completed := _case_records.size() > 0 and _completed_orders >= _case_records.size()
	results["crit_dispensing_complete"] = {
		"result": "met" if all_completed else "unmet",
		"detail": ("All %d cases reached VERIFIED or FLAGGED." % _case_records.size())
			if all_completed
			else "Not every case reached a completed VERIFIED or FLAGGED state (%d/%d)." % [_completed_orders, _case_records.size()],
	}
	if not selection_slips.is_empty():
		results["crit_medicine_selection"] = {
			"result": "partial",
			"detail": "Selection errors caught and corrected at the counter: %s" % "; ".join(selection_slips),
		}
	else:
		results["crit_medicine_selection"] = {
			"result": "met",
			"detail": "Every staged medicine, strength and lot passed counter validation.",
		}
	if not reasoning_slips.is_empty():
		results["crit_clinical_assessment"] = {
			"result": "partial",
			"detail": "Orders staged against a clinical problem before being caught: %s" % "; ".join(reasoning_slips),
		}
	elif trap_cases > 0:
		results["crit_clinical_assessment"] = {
			"result": "met",
			"detail": "%d red-flag case(s) required a clinical judgement and were resolved correctly." % trap_cases,
		}
	else:
		results["crit_clinical_assessment"] = {
			"result": "not_checked",
			"detail": "No clinical decision point was required in this encounter; clinical reasoning was not exercised, so it is excluded from the score.",
		}
	return results


## Canonical pp_wf_rubric_v1 scoring pipeline (tools/learning/assessment_engine.py)
## applied to the station-observable slice: applicable weights only, cap at the
## rubric safety gate, competency from the evaluated criteria' competency tags,
## coaching-only feedback with the rubric's own wording.
func _build_learning_assessment() -> Dictionary:
	var rubric := _load_rubric()
	if rubric.is_empty():
		return {}
	var rubric_doc: Dictionary = rubric["doc"]
	var criteria: Dictionary = rubric["criteria"]
	var raw_results := _learning_criterion_results()
	var evaluated: Array[Dictionary] = []
	var not_checked_items: Array[Dictionary] = []
	for crit_id in criteria:
		var crit: Dictionary = criteria[crit_id]
		var entry := {
			"id": crit_id,
			"step_id": str(crit.get("step_id", "")),
			"criterion": str(crit.get("criterion", "")),
			"weight": float(crit.get("weight", 1.0)),
			"critical": bool(crit.get("critical", false)),
			"competency": (crit.get("competency", []) as Array).duplicate(),
			"feedback_pass": str(crit.get("feedback_pass", "")),
			"feedback_fail": str(crit.get("feedback_fail", "")),
			"why_it_matters": str(crit.get("why_it_matters", "")),
			"correct_approach": str(crit.get("correct_approach", "")),
			"references": (crit.get("references", []) as Array).duplicate(),
		}
		if crit_id == "crit_dose_directions":
			entry["result"] = "not_checked"
			entry["detail"] = "No signed dose rules exist in this repository; quantity arithmetic is enforced inside the dispensing engine instead."
		elif raw_results.has(crit_id):
			entry["result"] = str((raw_results[crit_id] as Dictionary).get("result", "not_checked"))
			entry["detail"] = str((raw_results[crit_id] as Dictionary).get("detail", ""))
		else:
			entry["result"] = "not_checked"
			entry["detail"] = "The training prescription station records counter actions only; dialogue, counselling and documentation evidence were not assessed."
		if entry["result"] == "not_checked":
			not_checked_items.append(entry)
		else:
			evaluated.append(entry)
	if evaluated.is_empty():
		return {}
	var possible := 0.0
	var earned := 0.0
	var critical_failures: Array[String] = []
	var result_score := {"met": 1.0, "partial": 0.5, "unmet": 0.0}
	for crit in evaluated:
		possible += float(crit["weight"])
		earned += float(crit["weight"]) * float(result_score[str(crit["result"])])
		if bool(crit["critical"]) and str(crit["result"]) == "unmet":
			critical_failures.append(str(crit["id"]))
	var raw_score := snappedf(earned / possible * 100.0, 0.1)
	var gate: Dictionary = (rubric_doc.get("safety_gate", {}) as Dictionary)
	var cap := int(gate.get("cap_score", 50))
	var capped := not critical_failures.is_empty()
	var final_score := snappedf(minf(raw_score, float(cap)) if capped else raw_score, 0.1)
	var gate_notice: Variant = str(gate.get("notice", "")) if capped else null
	var per_area: Dictionary = {}
	for crit in evaluated:
		var area_score := float(result_score[str(crit["result"])])
		for area in crit["competency"]:
			if not per_area.has(area):
				per_area[area] = {"weight": 0.0, "earned": 0.0}
			per_area[area]["weight"] += float(crit["weight"])
			per_area[area]["earned"] += float(crit["weight"]) * area_score
	var competency := {}
	for area in per_area:
		competency[area] = snappedf(clampf(float(per_area[area]["earned"]) / float(per_area[area]["weight"]) * 100.0, 0.0, 100.0), 0.1)
	for area in ["information_gathering", "communication", "clinical_reasoning",
			"medicine_knowledge", "prescription_assessment", "dispensing_accuracy",
			"counselling", "referral_decisions", "professional_behaviour", "patient_safety"]:
		if not competency.has(area):
			competency[area] = null
	var scored_areas: Array = []
	for area in competency:
		var value: Variant = competency[area]
		if value != null and float(value) < 70.0:
			scored_areas.append([float(value), String(area)])
	scored_areas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var areas_below_70: Array[String] = []
	for pair in scored_areas:
		areas_below_70.append(pair[1])
	var did_well: Array[Dictionary] = []
	var missed: Array[Dictionary] = []
	var weak: Array[String] = []
	for crit in evaluated:
		if str(crit["result"]) == "met":
			did_well.append({"step_id": crit["step_id"], "text": crit["feedback_pass"]})
		elif str(crit["result"]) in ["unmet", "partial"]:
			var crit_id := str(crit["id"])
			if crit_id not in weak:
				weak.append(crit_id)
			missed.append({
				"step_id": crit["step_id"],
				"criterion": crit["criterion"],
				"what": crit["feedback_fail"],
				"why_it_matters": crit["why_it_matters"],
				"correct_approach": crit["correct_approach"],
				"references": (crit["references"] as Array).duplicate(),
				"partial": str(crit["result"]) == "partial",
			})
	var not_checked_feedback: Array[Dictionary] = []
	for crit in not_checked_items:
		not_checked_feedback.append({
			"step_id": crit["step_id"],
			"criterion": crit["criterion"],
			"detail": crit["detail"],
		})
	return {
		"schema_version": 1,
		"rubric_id": str(rubric_doc.get("rubric_id", "pp_wf_rubric_v1")),
		"criteria": evaluated + not_checked_items,
		"score": {
			"score": final_score,
			"raw_score": raw_score,
			"applicable_weight": possible,
			"safety_capped": capped,
			"critical_failures": critical_failures.duplicate(),
			"verdict": "assessed",
		},
		"competency": competency,
		"dispensing_completed": _completed_orders >= _case_records.size(),
		"critical_failures": critical_failures.duplicate(),
		"weak_criteria": weak.duplicate(),
		"safe": critical_failures.is_empty(),
		"feedback": {
			"did_well": did_well,
			"missed": missed,
			"not_checked": not_checked_feedback,
			"safety_issue": gate_notice,
			"weak_criteria": weak.duplicate(),
			"improvement_areas": areas_below_70,
		},
		"disclaimer": "Educational feedback from an unaccredited training simulation. Not a clinical verdict, not a professional qualification, not accreditation.",
	}


## Route the finished learning encounter into the canonical results surface.
## Career-shift and no-config runs keep the career summary overlay; if the
## seam is unavailable the shift summary is shown as a fallback so the player
## always reaches an end screen.
func _present_learning_debrief() -> void:
	var scene_root := _scene_root()
	if scene_root != null and scene_root.has_method("submit_authoritative_assessment"):
		var assessment := _build_learning_assessment()
		if assessment.is_empty():
			push_warning("PrescriptionStationController: rubric data unavailable; showing the standard shift summary instead.")
			_present_shift_summary()
			return
		var outcome: Variant = scene_root.call("submit_authoritative_assessment", assessment)
		if outcome is Dictionary and bool((outcome as Dictionary).get("ok", false)):
			return
		var reason := "unknown"
		if outcome is Dictionary:
			reason = str((outcome as Dictionary).get("reason", "unknown"))
		push_warning("PrescriptionStationController: authoritative assessment was rejected (%s);\n			showing the standard shift summary instead." % reason)
	else:
		push_warning("PrescriptionStationController: encounter scene exposes no authoritative-assessment seam;\n			showing the standard shift summary instead.")
	_present_shift_summary()


func _update_queue_hud() -> void:
	if _hud == null or not _hud.has_method("update_patient_queue"):
		return
	_hud.call("update_patient_queue", get_patient_queue_records())


func _update_hud_stats() -> void:
	if _hud != null and _hud.has_method("update_shift_stats"):
		_hud.call("update_shift_stats", _accuracy_percent / 100.0,
			xp_earned, _completed_orders, _case_records.size())
	if _hud != null and _hud.has_method("set_shift"):
		var progress := float(_case_index) / float(maxi(1, _case_records.size()))
		_hud.call("set_shift", _shift_number, clampf(progress, 0.0, 1.0))


func _show_toast(title: String, detail: String, success: bool) -> void:
	if _hud != null and _hud.has_method("show_feedback_toast"):
		_hud.call("show_feedback_toast", title, detail, success)


func _increment_daily_goal(goal_id: String, amount: int = 1) -> Dictionary:
	var save_manager := _save_manager()
	if save_manager == null or not save_manager.has_method("increment_daily_goal"):
		return {}
	var outcome: Dictionary = save_manager.call("increment_daily_goal", goal_id, amount)
	if not bool(outcome.get("ok", false)) or not bool(outcome.get("updated", false)):
		return outcome
	if _hud != null and _hud.has_method("set_profile_data"):
		_hud.call("set_profile_data", save_manager.call("get_profile"))
	var goal: Dictionary = outcome.get("goal", {}) as Dictionary
	var goal_title := str(goal.get("title", "Daily clinical objective"))
	var title := "DAILY GOAL COMPLETE" if bool(outcome.get("just_completed", false)) \
		else "DAILY GOAL UPDATED"
	var detail := "%s · %d / %d" % [goal_title,
		int(outcome.get("progress", 0)), int(outcome.get("target", 1))]
	if bool(outcome.get("just_completed", false)):
		detail = "%s · +%d Clinical XP" % [goal_title, int(outcome.get("xp_awarded", 0))]
	call_deferred("_show_daily_goal_toast", title, detail)
	return outcome


func _show_daily_goal_toast(title: String, detail: String) -> void:
	_show_toast(title, detail, true)


func _current_patient_name() -> String:
	if _case_index >= _case_records.size():
		return "No patient waiting"
	var patient: Dictionary = _case_records[_case_index].get("patient", {}) as Dictionary
	return str(patient.get("name", "Training Patient"))


func _scene_root() -> Node:
	var current := get_tree().current_scene
	if current != null and current != self:
		return current
	return get_parent() if get_parent() != null else self


func get_case_count() -> int:
	return _case_records.size()


func get_case_index() -> int:
	return _case_index


func get_active_case() -> Dictionary:
	if _case_index < 0 or _case_index >= _case_records.size():
		return {}
	return _case_records[_case_index].duplicate(true)


func get_xp_earned() -> int:
	return xp_earned


func get_completed_orders() -> int:
	return _completed_orders


func get_staged_medication() -> Node3D:
	return _staged_medication


func get_case_log() -> Array[Dictionary]:
	return case_log.duplicate(true)


func get_catches() -> int:
	return catches


func get_total_traps() -> int:
	return _total_traps


func get_shift_summary_data() -> Dictionary:
	return _persisted_summary.duplicate(true) if not _persisted_summary.is_empty() \
		else _build_summary_data()


func get_shift_number() -> int:
	return _shift_number


func get_shift_progress() -> float:
	return clampf(float(_case_index) / float(maxi(1, _case_records.size())), 0.0, 1.0)


func get_summary_overlay() -> CanvasLayer:
	return _summary_overlay
