extends Node3D
## PatientSpawner — the staging controller for the pharmacy's patient slots.
##
## What it does
## ------------
## Reads the eight `CharSlot_*` markers from the shipped environment, matches each
## one against the cast, and stages exactly the patients that can actually be
## staged. Everything else is reported, not faked: a slot whose cast id has no
## exported GLB is left visibly empty and named in `blocked_slots()`.
##
## It also owns the one piece of behaviour the brief asks for that neither the
## actor nor the session can own by itself: **who is next**. A customer walks in
## through the shopfront, comes to the counter, is served, and leaves by the same
## door — one at a time, in a fixed order, with no randomness.
##
## Why one at a time and in a fixed order
## --------------------------------------
## The brief forbids random actions that interrupt an educational scenario. A
## waiting room where a different patient happens to be "next" each run makes the
## teaching case un-repeatable and makes a bug report un-reproducible. So the queue
## is the order patients were registered, and the next patient is only called when
## the current one has left. A student can therefore finish one conversation before
## another patient is even present at the counter.
##
## Scope
## -----
## No dispensing, no assessment, no scoring. When the queue empties, this reports
## it and stops.

signal patient_arrived(slot: String, character_id: String)
signal patient_blocked(slot: String, character_id: String, reason: String)
## The student may now talk to this session.
signal ready_to_serve(session: Node)
## Every registered patient has been served and has left.
signal queue_finished()
## A patient interaction probe asks the play session to open this consultation.
signal patient_interaction_requested(session: Node)

const VIEW_SCRIPT := "res://scripts/patient/patient_view.gd"
const ACTOR_SCRIPT := "res://scripts/patient/patient_actor.gd"
const SESSION_SCRIPT := "res://scripts/patient/patient_session.gd"
const INTERACTION_SCRIPT := preload("res://scripts/patient/patient_interactable.gd")
const ENGINE_SCRIPT := "res://scripts/dialogue/dialogue_engine.gd"
const SCN_DIR := "res://data/scenarios/records"
const ENCOUNTER_CONTEXT_SCRIPT := preload("res://scripts/gameplay/encounter_context.gd")

## Node holding the `CharSlot_*` markers. Found automatically if left empty.
@export var slots_root: NodePath = NodePath("../../Environment/Markers")
## Where a patient waits before being called. The waiting-area marker.
@export var waiting_slot: StringName = &"CharSlot_PATIENT_ADULT_M"
## Where a patient stands to be served. The at-counter marker.
@export var counter_slot: StringName = &"CharSlot_PATIENT_ADULT_F"
## Where a called patient first appears: the doorway, so they walk in from the
## street and come to the counter instead of materialising at it.
@export var entrance_slot: StringName = &"PlayerSpawn_SP01"
## False puts the patient straight at the counter, for any scene that wants a
## customer already in place rather than walking in.
@export var enter_through_door: bool = true
## Where patients walk out to. The same doorway, so the shop empties the way it
## filled. (This used to point at the clinical-room marker, which walked people
## out through the back wall.)
@export var exit_slot: StringName = &"PlayerSpawn_SP01"
## Node3D the patient faces while at the counter. The player rig if empty.
@export var counter_speaker_path: NodePath = NodePath("../../Player")
## Call the next patient as soon as the current one leaves. Off lets the caller
## drive `call_next()` from a UI ("Ready for the next patient").
@export var auto_advance: bool = true
## Call the first patient without being asked. The shop has a customer in it from
## the moment the shift starts; waiting for the student to press P left an empty
## counter, which is not what a pharmacy looks like.
@export var auto_greet: bool = true
## Seconds before that first patient is called, so the door animation and the
## room have a beat to settle.
@export var first_call_delay: float = 1.5
## Seconds between a patient leaving and the next being called. Not a game timer;
## the pause is so the doorway is not occupied by two people at once.
@export var between_patients: float = 1.0
## Scenario ids to stage, in service order. Read in `_ready()`; registering a
## missing record is reported, never silently skipped.
@export var scenarios: PackedStringArray = PackedStringArray([
	"scn_headache_adult", "scn_cough_adult",
])
## Tests and standalone showcases can opt out of the globally selected lesson so
## their explicitly configured queue remains deterministic.
@export var use_selected_encounter_context: bool = true
## Optional console to bind to. Found as a sibling if left empty.
@export var console_path: NodePath = NodePath("../PatientConsole")

var sessions: Array[Node] = []
var _scenarios: Array[Dictionary] = []
var _queue_index: int = -1
var _current: Node = null
var _patient_interaction: Node3D = null
var _cooldown: float = 0.0
var _slots: Dictionary = {}
var _markers: Dictionary = {}
var _counter_point: Vector3 = Vector3.ZERO
var _entrance_point: Vector3 = Vector3.ZERO
var _has_entrance: bool = false
var _exit_point: Vector3 = Vector3.ZERO
var _greet_countdown: float = -1.0
var _speaker: Node3D = null
var _station_walkup_suppressed := false
var encounter_context: RefCounted = null


func _ready() -> void:
	var station := get_node_or_null("../PrescriptionStation")
	_station_walkup_suppressed = station != null \
		and station.has_method("is_patient_walkup_enabled") \
		and bool(station.call("is_patient_walkup_enabled"))
	if _station_walkup_suppressed:
		# PrescriptionStation owns customer presentation in this scene. Avoid
		# staging the legacy dialogue queue that PlaySession immediately hides.
		suppress_for_station_walkup()
		return
	_scan_slots()
	var missing_markers: Array[String] = []
	for required_marker in [String(waiting_slot), String(counter_slot)]:
		if not _markers.has(required_marker):
			missing_markers.append(required_marker)
	if not missing_markers.is_empty():
		push_error("PatientSpawner: required marker(s) missing: %s; patient staging skipped"
			% ", ".join(missing_markers))
		return
	_speaker = get_node_or_null(counter_speaker_path) as Node3D
	if _speaker == null:
		push_warning("PatientSpawner: no counter speaker; patients will not turn to face anyone")
	_counter_point = _slot_position(counter_slot, Vector3.ZERO)
	# The door is a player spawn marker, not a CharSlot, so it is looked up by
	# name under the same root rather than through the slot dictionary.
	var door := _marker_node(entrance_slot)
	_has_entrance = door != null
	if door != null:
		_entrance_point = door.global_position
		_exit_point = _entrance_point
	else:
		# No doorway in this scene: fall back to the waiting area for arrivals and
		# a point out past the shopfront for departures.
		_exit_point = _marker_position(exit_slot, Vector3(0.0, 0.0, 4.0))
	if _slots.is_empty():
		push_warning("PatientSpawner: no CharSlot markers found under %s" % str(slots_root))
	var configured_rotation_queue := PackedStringArray()
	var encounter_config := ConfigFile.new()
	if encounter_config.load("user://pps_encounter.cfg") == OK \
			and not str(encounter_config.get_value("encounter", "rotation_id", "")).is_empty():
		var queue_value: Variant = encounter_config.get_value(
			"encounter", "rotation_patient_scenario_ids", PackedStringArray())
		if queue_value is PackedStringArray:
			configured_rotation_queue = queue_value
		elif queue_value is Array:
			for patient_scenario_id in queue_value as Array:
				configured_rotation_queue.append(str(patient_scenario_id))
	var valid_rotation_queue := PackedStringArray()
	for patient_scenario_id in configured_rotation_queue:
		if FileAccess.file_exists("%s/%s.json" % [SCN_DIR, patient_scenario_id]):
			valid_rotation_queue.append(patient_scenario_id)
	if not valid_rotation_queue.is_empty():
		scenarios = valid_rotation_queue
	encounter_context = ENCOUNTER_CONTEXT_SCRIPT.load_selected() \
		if use_selected_encounter_context else null
	if encounter_context != null and encounter_context.is_valid():
		if encounter_context.has_dialogue() and valid_rotation_queue.is_empty():
			scenarios = PackedStringArray([encounter_context.dialogue_scenario_id])
		elif not encounter_context.has_dialogue() and valid_rotation_queue.is_empty():
			push_warning("PatientSpawner: selected learning case '%s' has no dialogue record; "
				+ "using configured queue" % encounter_context.scenario_id)
	for sid in scenarios:
		var err := register_scenario(str(sid))
		if err != "":
			push_error("PatientSpawner: cannot register '%s': %s" % [str(sid), err])
	var console := get_node_or_null(console_path)
	if console != null and console.has_method("bind"):
		console.call("bind", self)
	stage_all()
	# The first customer is called by the shop, not by the student: they walk in
	# and come to the counter. The student calls *the next* one, once this
	# conversation is over.
	if auto_greet:
		_greet_countdown = maxf(0.0, first_call_delay)


func suppress_for_station_walkup() -> void:
	_station_walkup_suppressed = true
	_greet_countdown = -1.0
	_cooldown = 0.0
	_remove_patient_interaction()
	for session in sessions:
		if not is_instance_valid(session):
			continue
		var actor := session.get("actor") as Node3D
		var view := actor.get_parent() as Node3D if actor != null else null
		if view != null:
			view.visible = false
		if actor is CollisionObject3D:
			(actor as CollisionObject3D).collision_layer = 0
			(actor as CollisionObject3D).collision_mask = 0
			actor.set_physics_process(false)
		if actor != null:
			for actor_child in actor.get_children():
				if actor_child is CollisionShape3D:
					(actor_child as CollisionShape3D).disabled = true
	var console := get_node_or_null(console_path) as CanvasLayer
	if console != null:
		console.visible = false
	set_process(false)
	set_physics_process(false)


func is_suppressed_for_station_walkup() -> bool:
	return _station_walkup_suppressed


func _process(delta: float) -> void:
	if _station_walkup_suppressed:
		return
	if _greet_countdown > 0.0:
		_greet_countdown = maxf(0.0, _greet_countdown - delta)
		if _greet_countdown == 0.0 and _current == null:
			call_next()
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _cooldown == 0.0 and auto_advance:
			call_next()
	if _current != null and _current.has_method("is_done") and _current.call("is_done"):
		# The patient has walked out; free the chair for the next one.
		_remove_patient_interaction()
		_current = null
		if _queue_index + 1 >= sessions.size():
			queue_finished.emit()
		elif auto_advance:
			_cooldown = between_patients


# --- slot discovery ---------------------------------------------------------

func _scan_slots() -> void:
	_slots.clear()
	_markers.clear()
	var root := get_node_or_null(slots_root)
	if root == null:
		push_warning("PatientSpawner: slots root '%s' not found; no patients staged"
			% str(slots_root))
		return
	for child in root.get_children():
		if child is Node3D:
			_markers[String(child.name)] = child
			if String(child.name).begins_with("CharSlot_"):
				_slots[String(child.name)] = child


## Where a called patient first appears. The doorway by default; the waiting
## area when the door is not wanted or not present.
func _arrival_point() -> Vector3:
	if enter_through_door and _has_entrance:
		return _entrance_point
	return _slot_position(waiting_slot, Vector3.ZERO)


## Any marker under the slots root by node name, `CharSlot_*` or not. The door is
## a player spawn marker, so it is not in the `CharSlot_*` dictionary.
func _marker_node(marker_name: StringName) -> Node3D:
	var root := get_node_or_null(slots_root)
	if root == null:
		return null
	return root.get_node_or_null(String(marker_name)) as Node3D


func _marker_position(marker_name: StringName, fallback: Vector3) -> Vector3:
	var node := _marker_node(marker_name)
	return node.global_position if node != null else fallback


func _slot_position(slot: StringName, fallback: Vector3) -> Vector3:
	var node := _slots.get(String(slot), null) as Node3D
	if node == null:
		return fallback
	return node.global_position


## Slots whose cast id has no exported model. Empty is the honest, expected
## result today: seven of eight cast members are unexported.
func blocked_slots() -> Array[String]:
	var out: Array[String] = []
	var catalog := _catalog()
	for slot_name in _slots:
		var node: Node3D = _slots[slot_name]
		var cid := str(node.get_meta("character", ""))
		if cid == "" or not catalog.has(cid):
			out.append("%s(%s)" % [slot_name, cid])
	return out


func slot_catalog() -> Dictionary:
	var out := {}
	for slot_name in _slots:
		var node: Node3D = _slots[slot_name]
		out[slot_name] = str(node.get_meta("character", ""))
	return out


func _catalog() -> Dictionary:
	# Read from the view script's own default so there is one list, not two.
	var probe := load(VIEW_SCRIPT)
	if probe == null:
		return {}
	var inst: Object = probe.new()
	var cat: Dictionary = inst.get("character_catalog")
	inst.free()
	return cat


# --- registering patients ---------------------------------------------------

## Load a scenario record and register it as a patient in the queue. Returns ""
## on success or the reason it could not be registered.
func register_scenario(scenario_id: String) -> String:
	var path := "%s/%s.json" % [SCN_DIR, scenario_id]
	if not FileAccess.file_exists(path):
		return "no scenario record at %s" % path
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary:
		return "%s did not parse to a Dictionary" % path
	var d := doc as Dictionary
	_scenarios.append(d)
	return ""


## Build every registered patient in the waiting area. Only the first is placed
## visibly; the rest are staged off to the side and brought in when called, so the
## room never fills with queue-standers.
func stage_all() -> void:
	for i in _scenarios.size():
		var doc: Dictionary = _scenarios[i]
		var session := _make_session(doc, i == 0)
		if session == null:
			continue
		sessions.append(session)


func _make_session(doc: Dictionary, visible_now: bool) -> Node:
	var view := Node3D.new()
	view.set_script(load(VIEW_SCRIPT))
	view.name = "Patient_" + str(doc.get("patient", {}).get("patient_id", "unknown"))
	add_child(view)
	var profile: Dictionary = doc.get("patient", {})
	var bind_err: String = view.call(
		"bind", str(doc.get("hero_character", "")), profile)
	if bind_err != "":
		# Report and drop the slot. A placeholder body would be a lie about who is
		# standing there, so there is no fallback model.
		patient_blocked.emit(view.name, str(doc.get("hero_character", "")), bind_err)
		view.queue_free()
		return null

	var actor := CharacterBody3D.new()
	actor.set_script(load(ACTOR_SCRIPT))
	actor.name = "Actor"
	view.add_child(actor)
	# Capsule sized from the shipped player so a patient occupies the same space as
	# the student and cannot be walked through.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	actor.add_child(shape)
	actor.set("walk_speed", 0.85)
	actor.set("scenario_id", str(doc.get("scenario_id", "")))
	if view.has_method("has_model") and bool(view.call("has_model")):
		actor.call("bind_visual", view.get("model") as Node3D)

	var engine := Node.new()
	engine.set_script(load(ENGINE_SCRIPT))
	engine.name = "DialogueEngine"
	add_child(engine)
	var err: String = engine.call("load_scenario", doc)
	if err != "":
		push_error("PatientSpawner: scenario refused: %s" % err)
		engine.queue_free()
		actor.queue_free()
		view.queue_free()
		return null

	var session := Node.new()
	session.set_script(load(SESSION_SCRIPT))
	session.name = view.name + "_Session"
	add_child(session)
	session.set("engine", engine)
	session.set("actor", actor)
	session.set("counter_speaker", _speaker)
	session.set("counter_point", _counter_point)
	session.set("exit_point", _exit_point)
	session.set("wait_point", _slot_position(waiting_slot, Vector3.ZERO))
	session.set("auto_leave_on_complete", true)
	session.connect("phase_changed", _on_phase_changed.bind(session))

	if visible_now:
		session.call("place_waiting", session.get("wait_point"))
	else:
		# Off-stage: parked at the exit point and hidden. Placed there rather than
		# deleted so the body, engine and transcript lifetime are uniform.
		view.visible = false
		view.global_position = _exit_point
		session.call("place_waiting", _exit_point)
	patient_arrived.emit(view.name, str(doc.get("hero_character", "")))
	return session


# --- queue ------------------------------------------------------------------

## Walk the next customer in from the door and send them to the counter. Returns
## false when there is nobody left, or when a consultation is already in progress.
func call_next() -> bool:
	if _station_walkup_suppressed:
		return false
	if _current != null:
		return false
	_queue_index += 1
	if _queue_index >= sessions.size():
		queue_finished.emit()
		return false
	var session: Node = sessions[_queue_index]
	var start_point := _arrival_point()
	# Appear at the door, then walk: the same straight-line steering the actor
	# already uses for the counter, so no new movement code and no teleport.
	# Sessions are siblings of PatientView under PatientSpawner; moving the
	# session's parent would move the whole queue and its markers instead.
	var actor := session.get("actor") as Node3D
	var view := actor.get_parent() as Node3D if actor != null else null
	if view != null:
		view.visible = true
		view.global_position = start_point
	session.set("wait_point", start_point)
	session.set("counter_point", _counter_point)
	session.set("exit_point", _exit_point)
	session.call("place_waiting", start_point)
	var ok: bool = session.call("call_to_counter")
	if ok:
		_current = session
	return ok


## Serve the patient at the counter: route a question through their session.
func ask(intent_id: String, free_text: String = "") -> Dictionary:
	if _current == null:
		return {"spoken": false, "text": "", "reason": "nobody at the counter"}
	return _current.call("ask", intent_id, free_text)


func current_session() -> Node:
	return _current


func queue_status() -> Dictionary:
	var names: Array[String] = []
	for s in sessions:
		var scen: Dictionary = (s.get("engine") as Node).get("scenario") as Dictionary
		names.append(str(scen.get("scenario_id", "")))
	return {
		"registered": sessions.size(),
		"index": _queue_index,
		"current": "" if _current == null else str(_current.name),
		"served": maxi(0, _queue_index),
		"remaining": maxi(0, sessions.size() - _queue_index - 1),
		"order": names,
		"blocked_slots": blocked_slots(),
	}


func _on_phase_changed(phase: String, session: Node) -> void:
	if phase == "CONSULTING" and session == _current:
		# Arrival can emit this signal from PatientActor._physics_process(). A
		# collision probe must be added after the physics flush, not inside it.
		call_deferred("_ensure_patient_interaction", session)
		ready_to_serve.emit(session)
	elif session == _current and phase in ["CLOSING", "LEAVING", "DONE"]:
		_remove_patient_interaction()


func _ensure_patient_interaction(session: Node) -> void:
	if session != _current or not is_instance_valid(session) or not session.has_method("is_live") \
			or not bool(session.call("is_live")):
		return
	if _patient_interaction != null and is_instance_valid(_patient_interaction):
		if _patient_interaction.get("session") == session:
			return
		_remove_patient_interaction()
	var actor := session.get("actor") as Node3D
	if actor == null:
		return
	var interaction := Node3D.new()
	interaction.name = "PatientInteraction"
	interaction.set_script(INTERACTION_SCRIPT)
	interaction.set("session", session)
	actor.add_child(interaction)
	interaction.connect("talk_requested", Callable(self, "_on_patient_interaction_requested"))
	_patient_interaction = interaction


func _remove_patient_interaction() -> void:
	if _patient_interaction == null:
		return
	var interaction := _patient_interaction
	_patient_interaction = null
	if is_instance_valid(interaction):
		# Disable actions immediately; defer the physics-layer change and free.
		interaction.set("enabled", false)
		interaction.call_deferred("deactivate")


func _on_patient_interaction_requested(session: Node) -> void:
	patient_interaction_requested.emit(session)
