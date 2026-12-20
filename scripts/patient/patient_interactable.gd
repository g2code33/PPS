extends "res://scripts/interaction/interactable.gd"
## PatientInteractable — the interaction-facing side of one live patient session.
##
## PatientActor remains a CharacterBody3D and keeps its movement, collision and
## animation ownership. This small Interactable child supplies only the contract
## the existing sensor and arbiter need. Its probe uses the normal Interactable
## layer (4), so the patient actor's character layer (8) is not changed.

signal talk_requested(session: Node)

var session: Node = null
var _probe: StaticBody3D = null


func _ready() -> void:
	var session_name := "UNKNOWN"
	if session != null and is_instance_valid(session):
		session_name = str(session.name)
	interaction_id = "PATIENT_" + session_name
	display_name = "Patient"
	description = "A patient at the consultation counter."
	interact_range = 2.20
	aim_cone_deg = 40.0
	priority = 1
	if session != null and is_instance_valid(session):
		var engine := session.get("engine") as Node
		if engine != null:
			var doc: Dictionary = engine.get("scenario") as Dictionary
			var patient: Dictionary = doc.get("patient", {}) as Dictionary
			display_name = str(patient.get("display_name", "Patient"))
			description = "Speak with %s about the encounter." % display_name
	super._ready()
	_add_probe()
	var actor := get_parent()
	if actor != null and actor.has_method("sync_visual_transform"):
		actor.call("sync_visual_transform")


func _add_probe() -> void:
	# This is a detection target, not another physical patient. Layer 4 is the
	# existing Interactable layer; mask zero keeps it out of world collisions.
	_probe = StaticBody3D.new()
	_probe.name = "Probe"
	_probe.collision_layer = 4
	_probe.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.80
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.90, 0.0)
	_probe.add_child(shape)
	add_child(_probe)


func actions() -> Array[Dictionary]:
	if not _session_is_live():
		return []
	return [make_action("talk", "Speak to patient", {
		"prompt": "Speak to " + display_name,
	})]


func perform(_player: Node, action_id: String) -> Dictionary:
	if action_id != "talk":
		return {"ok": false, "reason": "unknown action"}
	if not _session_is_live():
		return {"ok": false, "reason": "patient is not ready to talk"}
	talk_requested.emit(session)
	return {"ok": true, "state": "talk requested"}


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 1.20, 0.0)


func is_patient_interaction() -> bool:
	return true


func interaction_bounds_root() -> Node3D:
	# The probe follows the actor, while the visible model is its sibling under
	# PatientView. Let the generic prompt measure the visible patient, not the
	# adapter's empty probe subtree.
	var actor := get_parent() as Node3D
	if actor != null and actor.get_parent() is Node3D:
		return actor.get_parent() as Node3D
	return self


func set_active(active: bool) -> void:
	enabled = active
	if _probe != null and is_instance_valid(_probe):
		_probe.collision_layer = 4 if active else 0


func deactivate() -> void:
	set_active(false)
	queue_free()


func _session_is_live() -> bool:
	return session != null and is_instance_valid(session) and session.has_method("is_live") \
		and bool(session.call("is_live")) and enabled
