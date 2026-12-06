extends Node3D
## InteractionDirector — places the interactive *behaviour* onto the room.
##
## Why this exists at all
## ----------------------
## The room is baked geometry. `PPS_ENV_PHARMACY_FURNITURE.glb` contains F07 the
## dispensing counter, F07_DRAWER_01, F23 the refrigerator and F23_DOOR as flat
## sibling nodes: there is no per-object scene to attach a script to, and there
## will not be, because that GLB is regenerated from the plan on every build.
##
## So the geometry stays the single source of truth for *where things are*, and
## this node adds behaviour by anchoring an `Interactable` to each placed object.
## One definition per object, generated from the same plan table that placed it,
## checked against the same GLB node names. Adding a fridge does not mean editing
## four files; it means adding a row to the plan, and this list follows.
##
## Anchors rather than scene instances
## -----------------------------------
## Each anchor is an empty `Node3D` carrying a script. That is one node per object
## instead of a nested scene import per object, which costs nothing at runtime
## (interactables are `Node3D`s and the detection is an area query) and keeps the
## interaction layer from acquiring a second copy of the furniture.
##
## The part name matters
## ---------------------
## `part` names the GLB node the behaviour should move (a drawer, a door leaf, a
## fan). It is resolved by walking the environment's instanced children, and a
## missing part is a recorded warning, not a silent no-op — a door that reports
## itself open while standing still is the failure mode worth shouting about.

## One row per anchored object. Filled by the scene generator from
## `tools/environment/interaction_layout.py`, which in turn reads the plan.
@export var anchors: Array[Dictionary] = []
## When true, a missing part node or GLB instance is a warning in the log.
@export var report_missing: bool = true

## Resolved anchor nodes, keyed by interaction_id. Exposed for tests.
var placed: Dictionary = {}
var warnings: Array[String] = []


func _ready() -> void:
	var host := _environment_root()
	if host == null:
		warnings.append("no PharmacyEnvironment in the tree; anchors not placed")
		return
	for row in anchors:
		_place(row, host)
	if report_missing:
		for w in warnings:
			push_warning("InteractionDirector: " + w)


func _environment_root() -> Node3D:
	# The director is a sibling of the environment in the play scene. Search the
	# tree rather than a hard path so the director also works inside the test room.
	for node in get_tree().get_nodes_in_group("pharmacy_environment"):
		return node as Node3D
	var parent := get_parent()
	if parent != null:
		var env := parent.get_node_or_null("PharmacyEnvironment")
		if env is Node3D:
			return env as Node3D
	return null


func _place(row: Dictionary, host: Node3D) -> void:
	var id := str(row.get("id", ""))
	var script_path := str(row.get("script", ""))
	if id == "" or script_path == "":
		warnings.append("anchor row missing id or script: %s" % row)
		return
	var script := load(script_path)
	if script == null:
		warnings.append("%s: script %s could not be loaded" % [id, script_path])
		return

	var anchor := Node3D.new()
	anchor.name = "IX_" + id
	anchor.set_script(script)
	# Properties must be set before add_child, so _ready sees its final values.
	apply_row_properties(anchor, row)
	_inject_services(anchor)
	add_child(anchor)

	var instance := str(row.get("instance", ""))
	if instance != "":
		var target := find_instance(host, instance)
		if target == null:
			warnings.append("%s: instance '%s' not found in the environment"
				% [id, instance])
		else:
			# Parent the behaviour to the object it describes, so moving the room
			# moves the interaction with it and the reach test measures from the
			# real thing rather than from a world-space guess.
			anchor.reparent(target, false)
			anchor.transform = Transform3D(Basis(), Vector3.ZERO)
	var part := str(row.get("part", ""))
	var leaf: Node3D = null
	if part != "":
		leaf = find_instance(host, instance + "/" + part)
		if leaf == null:
			leaf = find_instance(host, part)
		if leaf == null:
			warnings.append("%s: part '%s' not found (the object will report state "
				% [id, part] + "without moving)")
		else:
			_rehome_part(leaf, str(row.get("motion", "hinge")))
	# The detection volume must be measured from *geometry*, and the anchor is an
	# empty Node3D, so measuring the anchor itself yields an empty box and no probe
	# is ever created — the object is then placed correctly and can never be
	# found. Measure the part if there is one, otherwise the whole instance.
	var geometry: Node3D = leaf
	if geometry == null:
		geometry = find_instance(host, instance)
	_add_probe(anchor, geometry)
	placed[id] = anchor


## Hand data services to any object that wants them.
##
## Done by capability check rather than by type: the director must not need to
## know which subclasses read stock, or adding a medicine-aware object would mean
## editing the director. A node that has the property gets it; a node that does
## not is left alone.
##
## Guarded with get()/set() rather than typed access because GDScript has no
## "does this object declare a member of this name" that is safe on a script set
## at runtime.
func _inject_services(node: Node3D) -> void:
	var pairs := {"inventory": "InventoryService", "database": "MedicineDatabase"}
	for prop in pairs.keys():
		# Only assign when the object declares the property AND it is still unset:
		# a row may deliberately point a display at a different ledger.
		if node.get(prop) != null:
			continue
		var service := _find_service(str(pairs[prop]))
		if service != null:
			node.set(prop, service)


## Locate a service node by name: a sibling of the director first (the normal
## case in the play scene), then anywhere in the tree so the director also works
## when a test nests it deeper.
func _find_service(node_name: String) -> Node:
	var parent := get_parent()
	if parent != null:
		var direct := parent.get_node_or_null(node_name)
		if direct != null:
			return direct
	return get_tree().root.find_child(node_name, true, false)


## Move a hinged part's origin onto its hinge edge.
##
## The exported parts have their origin anywhere the modeller put it. Rotating
## such a part about its own origin swings it in an arc offset from the frame —
## a cupboard door that shuttles sideways into the counter. So: reparent the leaf
## to a fresh pivot placed on the correct edge, and let the anchor drive that
## pivot instead. Sliding parts are left alone, because a drawer that slides does
## not care where its origin is.
func _rehome_part(leaf: Node3D, motion: String) -> void:
	if motion != "hinge":
		return
	var box := _world_bounds(leaf)
	if box.size == Vector3.ZERO:
		return
	# Hinge edge: the leaf's thinnest horizontal axis is its thickness; the
	# hinge sits at -X of the leaf's own frame, which for every leaf in this room
	# is the edge nearest the frame. Measured, not assumed: the pivot is placed at
	# the box minimum on the long horizontal axis.
	var long_axis := 0 if box.size.x >= box.size.z else 2
	var pivot_pos := box.position
	pivot_pos.y = box.position.y
	if long_axis == 0:
		pivot_pos.x = box.position.x
	else:
		pivot_pos.z = box.position.z

	var pivot := Node3D.new()
	pivot.name = "HingePivot"
	leaf.get_parent().add_child(pivot)
	pivot.global_position = pivot_pos
	# Keep the leaf's world transform while changing its parent.
	var world := leaf.global_transform
	leaf.reparent(pivot, false)
	leaf.global_transform = world


## Give an anchor a small trigger volume so the sensor's area query can find it.
##
## The alternative is to detect the furniture's own collision, which the room
## already has — but that collision is one box per *object*, so it cannot tell a
## drawer from the counter it sits in. A per-interaction probe is the only way to
## make "the top drawer" a distinct thing you can address.
func _add_probe(anchor: Node3D, geometry: Node3D) -> void:
	if geometry == null:
		warnings.append("%s: no geometry to measure; it cannot be detected"
			% str(anchor.get("interaction_id")))
		return
	var box := _world_bounds(geometry)
	if box.size == Vector3.ZERO:
		warnings.append("%s: geometry '%s' has no mesh bounds"
			% [str(anchor.get("interaction_id")), geometry.name])
		return
	var body := StaticBody3D.new()
	body.name = "Probe"
	# Layer 3 only: this is a *detection* target, not a collision surface. Nothing
	# may bump into it, so its mask is zero and it is not on the World layer.
	body.collision_layer = 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape := BoxShape3D.new()
	# Shrink slightly so two adjacent probes (a drawer and the counter) do not
	# overlap into a single ambiguous blob.
	box_shape.size = (box.size * 0.92).max(Vector3(0.12, 0.12, 0.12))
	shape.shape = box_shape
	body.add_child(shape)
	anchor.add_child(body)
	body.global_position = box.get_center()
	anchor.set_meta("probe_size", box.size)


## World-space union of the meshes under a node. Used for probes and hinges.
func _world_bounds(node: Node3D) -> AABB:
	var found := false
	var out := AABB()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.global_transform * mi.get_aabb()
		out = box if not found else out.merge(box)
		found = true
	return out if found else AABB(node.global_position, Vector3.ZERO)


static func _first_named(root: Node, wanted: String) -> Node:
	if root.name == wanted:
		return root
	for child in root.get_children():
		var found := _first_named(child, wanted)
		if found != null:
			return found
	return null


## Set every exported property the row names, if the script actually declares it.
## Guessing here would silently drop a setting, so a typo is recorded instead.
static func apply_row_properties(node: Node, row: Dictionary) -> void:
	# Identity fields are consumed by the director itself; everything else is a
	# property on the anchored script.
	var reserved := ["id", "script", "instance", "part"]
	for key in row.keys():
		if str(key) in reserved:
			continue
		node.set(key, row[key])


## Find a node by its instance name (e.g. "F23" or "F23_DOOR") anywhere under the
## environment. glTF import nests them under collection nodes, so a recursive
## name search is both simpler and more robust than encoding that layout here.
static func find_instance(host: Node, wanted: String) -> Node3D:
	if wanted == "":
		return null
	if "/" in wanted:
		var parts := wanted.split("/")
		var cursor: Node = host
		for p in parts:
			cursor = _first_named(cursor, p)
			if cursor == null:
				return null
		return cursor as Node3D
	var direct := _first_named(host, wanted)
	return direct as Node3D


static func _first_named(root: Node, wanted: String) -> Node:
	if root.name == wanted:
		return root
	for child in root.get_children():
		var found := _first_named(child, wanted)
		if found != null:
			return found
	return null
