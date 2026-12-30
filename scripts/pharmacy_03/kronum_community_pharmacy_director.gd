extends Node3D

const FixtureAnchorScript := preload("res://scripts/environment/pharmacy_fixture_anchor.gd")
const COLLIDABLE_MESH_PREFIXES := ["05_", "06_", "07_", "12_", "14_", "22_"]

@export var pharmacy_identity: Resource


func _ready() -> void:
	var host := get_parent() as Node3D
	if pharmacy_identity != null:
		host.set_meta("pharmacy_name", pharmacy_identity.get("pharmacy_name"))
		host.set_meta("pharmacy_tagline", pharmacy_identity.get("tagline"))
		print("Loaded ", pharmacy_identity.get("pharmacy_name"), " practice environment")
	else:
		push_error("Kronum director: pharmacy identity resource is missing")
	var environment := host.get_node_or_null("Environment") as Node3D
	if environment == null:
		push_error("Kronum director: Environment instance is missing")
		return
	_build_front_glazing_collision(environment)
	_build_fixture_collisions(environment)
	_build_interaction_anchors(environment)


func _build_front_glazing_collision(environment: Node3D) -> void:
	# The source storefront art has a central automatic-entry opening. Keep the
	# centre clear and collide only with the two fixed glass side panels.
	_add_box(environment, "FrontGlassLeft", Vector3(-2.72, 1.40, -3.08),
		Vector3(2.68, 2.80, 0.10))
	_add_box(environment, "FrontGlassRight", Vector3(2.72, 1.40, -3.08),
		Vector3(2.68, 2.80, 0.10))


func _build_fixture_collisions(environment: Node3D) -> void:
	var artwork := environment.get_node_or_null("AssembledNightDrugstore")
	if artwork == null:
		push_error("Kronum director: assembled GLB instance is missing")
		return
	for node in artwork.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var include := false
		for prefix in COLLIDABLE_MESH_PREFIXES:
			if mesh_node.name.begins_with(prefix):
				include = true
				break
		if not include:
			continue
		var bounds: AABB = mesh_node.get_transformed_aabb()
		if bounds.size.x < 0.10 or bounds.size.y < 0.10 or bounds.size.z < 0.10:
			continue
		var shape_size: Vector3 = bounds.size
		shape_size.y = maxf(shape_size.y, 0.18)
		_add_box(environment, "Fixture_%s" % mesh_node.name,
			environment.to_local(bounds.get_center()), shape_size)


func _build_interaction_anchors(environment: Node3D) -> void:
	_add_anchor(environment, "KRONUM_OTC_SHELVES", "OTC medicine displays",
		Vector3(1.55, 1.05, 1.48),
		"This is a visual practice display. Medicine records and stock selection are not connected.")
	_add_anchor(environment, "KRONUM_RX_INTAKE", "Prescription intake counter",
		Vector3(-2.15, 1.05, 1.20),
		"Prescription intake is an inspect-only anchor; no prescription workflow is connected.")
	_add_anchor(environment, "KRONUM_RX_HANDOVER", "Prescription handover counter",
		Vector3(-2.35, 1.05, -0.72),
		"Handover is an inspect-only anchor; no dispensing or patient workflow is connected.")
	_add_anchor(environment, "KRONUM_COUNSELLING", "Patient counselling approach",
		Vector3(-2.70, 1.0, -1.72),
			"This approach is not a separate private consultation or counselling room.")
	_add_anchor(environment, "KRONUM_COLD_CASE", "Display case",
		Vector3(3.15, 1.0, -1.25),
		"The artwork is a drink display case, not a verified pharmaceutical cold-chain refrigerator.")


func _add_anchor(parent: Node3D, anchor_id: String, title: String,
		at: Vector3, message: String) -> void:
	var anchor := Node3D.new()
	anchor.name = anchor_id
	anchor.set_script(FixtureAnchorScript)
	anchor.set("interaction_id", anchor_id)
	anchor.set("display_name", title)
	anchor.set("description", message)
	anchor.set("result_message", message)
	anchor.set("interact_range", 2.0)
	anchor.add_to_group("pharmacy_interaction_anchor")
	anchor.position = at
	parent.add_child(anchor)
	var area := Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 4
	area.collision_mask = 0
	anchor.add_child(area)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(1.10, 1.60, 1.10)
	shape.shape = box
	shape.position = Vector3(0.0, 0.55, 0.0)
	area.add_child(shape)


func _add_box(parent: Node3D, box_name: String, at: Vector3,
		size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body
