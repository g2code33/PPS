extends Node3D
## InteractionSensor — finds the interactable the player is actually addressing.
##
## Why an area *and* an aim test, instead of a raycast
## ---------------------------------------------------
## A plain raycast is the usual approach and it is wrong for this room in three
## specific ways:
##
##   1. **It demands pixel accuracy.** A shelf bay at 1.6 m is a small target; a
##      ray makes the student aim like a sniper to open a fridge.
##   2. **It cannot see past the thing in front.** Standing between two counters,
##      the ray tells you only about the one it hit, even when both are in reach.
##   3. **First and third person disagree.** In third person the camera is 2.6 m
##      behind the player; a ray from the camera hits whatever is between the
##      camera and the player, which is not what the player is addressing.
##
## So: an `Area3D` finds every interactable within reach of the *player*, and the
## aim test then ranks them by how close each is to the camera's view direction.
## Both perspectives use the same code path because both measure from the player,
## and only the direction vector comes from the camera.
##
## The area is a cylinder the height of the player, not a sphere at the feet.
## A sphere at the feet detects everything on the floor and nothing at chest
## height; a sphere at the head rolls the interaction distance when you look up.
##
## Scoring, and why it is not just "closest"
## -----------------------------------------
## `score = aim_bonus + distance_bonus + priority`. Aim is worth more than
## distance because a student who turns to face the fridge means the fridge, even
## if the chair beside them is 20 cm nearer. Priority exists so that a container
## door can win over its own body without special-casing either.

## Emitted when the best candidate changes (or becomes nothing).
signal target_changed(target: Node3D)

@export_group("Detection")
## Radius of the detection cylinder, measured from the player. Slightly larger
## than the longest `interact_range` so the per-object reach is the deciding
## number, not this one.
@export var detect_radius: float = 2.60
## How far above and below the player's origin the cylinder reaches.
@export var detect_height: float = 2.20
## Objects closer than this are ignored: at 0 m the player is standing inside the
## object and the aim test has no meaningful direction.
@export var min_distance: float = 0.25
## Bit 3 (value 4) is the `Interactable` layer, per TECHNICAL_ARCHITECTURE §4.2.
@export_flags_3d_physics var detection_mask: int = 4
## Physics layers that block interaction sight lines (World layer by default).
@export_flags_3d_physics var world_occlusion_mask: int = 1
## Re-scan interval. The area's own `body_entered` signal is the primary source;
## this is a safety net for objects enabled at runtime, and 10 Hz is invisible.
@export var rescan_interval: float = 0.10

## The camera whose forward vector defines "looking at". Injected by the player
## so this node never reaches across the scene for it.
var view_camera: Camera3D = null
## The player body the distances are measured from. Injected by the player.
var player: Node3D = null
## Multiplier supplied by InteractionSystem; 1.0 preserves each object's range.
## The broadphase detection volume scales with it as well as the per-object filter.
var reach_scale: float = 1.0:
	set(value):
		reach_scale = clampf(value, 0.25, 4.0)
		if is_node_ready():
			_configure_shape()

## The current best candidate, or null.
var current: Node3D = null

## Full ranked list from the last evaluation. Exposed for the debug overlay and
## for tests that need to see what was rejected and why.
var last_ranking: Array[Dictionary] = []

var _candidates: Array[Node3D] = []
var _rescan: float = 0.0

@onready var _area: Area3D = $Area3D


func _ready() -> void:
	_area.collision_layer = 0
	_area.collision_mask = detection_mask
	_area.monitoring = true
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	_area.area_entered.connect(_on_area_entered)
	_area.area_exited.connect(_on_area_exited)
	_area.monitorable = false
	_configure_shape()


func _configure_shape() -> void:
	# A cylinder, because reach is horizontal in a shop: you do not gain access to
	# the top shelf by standing under it.
	var shape := _area.get_node_or_null("Shape") as CollisionShape3D
	if shape == null:
		push_error("InteractionSensor: Area3D/Shape missing")
		return
	var cyl := CylinderShape3D.new()
	cyl.radius = detect_radius * reach_scale
	cyl.height = detect_height
	shape.shape = cyl
	shape.position = Vector3(0.0, detect_height * 0.5 - 0.10, 0.0)


func _on_body_entered(body: Node3D) -> void:
	# A probe can be a child of the Interactable rather than the Interactable
	# itself (the patient adapter uses exactly that arrangement).
	_add(_owner_of(body))


func _on_body_exited(body: Node3D) -> void:
	_remove(_owner_of(body))


func _on_area_entered(area: Area3D) -> void:
	# Interactables may expose themselves as an Area3D (the architecture doc's
	# suggested pattern) or as a body. Accept both rather than forcing one.
	_add(_owner_of(area))


func _on_area_exited(area: Area3D) -> void:
	_remove(_owner_of(area))


## Walk up from a hit collider to the node that actually implements the contract.
## A `StaticBody3D` inside a fridge is not the fridge, and asking it for actions
## would silently return nothing.
func _owner_of(hit: Node) -> Node3D:
	var node: Node = hit
	for _i in range(8):
		if not is_instance_valid(node):
			return null
		if node.has_method("actions"):
			return node as Node3D
		node = node.get_parent()
	return null


func _add(node: Node3D) -> void:
	if not is_instance_valid(node) or not node.has_method("actions"):
		return
	if _candidates.has(node):
		return
	_candidates.append(node)


func _remove(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	_candidates.erase(node)
	if is_instance_valid(current) and current == node:
		_evaluate(true)


func _process(delta: float) -> void:
	_rescan -= delta
	if _rescan <= 0.0:
		_rescan = rescan_interval
		_rescan_area()
	_evaluate(false)


func _rescan_area() -> void:
	var shape := _area.get_node_or_null("Shape") as CollisionShape3D
	if shape == null or shape.shape == null:
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = detection_mask
	query.collide_with_bodies = true
	query.collide_with_areas = true
	var space := get_world_3d().direct_space_state
	for result in space.intersect_shape(query, 64):
		var owner_node := _owner_of(result.get("collider") as Node)
		if owner_node != null:
			_add(owner_node)
	# drop anything that has walked out of reach without the signal firing (an
	# object freed under us, or a parent that moved)
	for index in range(_candidates.size() - 1, -1, -1):
		var node: Variant = _candidates[index]
		if not is_instance_valid(node) or not node.is_inside_tree() \
				or not bool(node.get("enabled")):
			# Godot's typed Array operations validate a freed Object. Remove by
			# index instead of passing the invalid object to erase() or find().
			_candidates.remove_at(index)


## Rank every candidate and keep the best. Called every frame — the work is a
## square root and a dot product per candidate, and there are never more than a
## handful in a 2.6 m cylinder.
func _evaluate(force_emit: bool) -> void:
	var origin: Vector3 = player.global_position if player != null else global_position
	var forward := Vector3.FORWARD
	if view_camera != null:
		# The camera's own -Z is its view direction; using the basis keeps the
		# two perspectives identical, because both cameras look the same way.
		forward = -view_camera.global_transform.basis.z.normalized()

	var ranked: Array[Dictionary] = []
	for node in _candidates:
		if not is_instance_valid(node):
			continue
		var info := _score(node, origin, forward)
		if info.is_empty():
			continue
		ranked.append(info)

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"]))
	last_ranking = ranked

	var best: Node3D = ranked[0]["node"] if not ranked.is_empty() else null
	if best != current or force_emit:
		current = best
		target_changed.emit(current)


## Revalidate the currently addressed target at activation time. This closes the
## small frame-order window where a target could move out of reach after sensor
## evaluation but before the system handles the press.
func can_address(node: Node3D) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var origin: Vector3 = player.global_position if player != null else global_position
	var forward := Vector3.FORWARD
	if view_camera != null:
		forward = -view_camera.global_transform.basis.z.normalized()
	return not _score(node, origin, forward).is_empty()


## Returns {} when the candidate is out of reach or out of view, otherwise a
## dictionary with the node, its score and the numbers that produced it.
func _score(node: Node3D, origin: Vector3, forward: Vector3) -> Dictionary:
	var reach: float = float(node.get("interact_range"))
	if reach <= 0.0:
		reach = 1.6
	reach *= reach_scale
	# Measure to the object's focus point, not its pivot: a shelf's pivot is on
	# the floor at its centre, and the student is aiming at the bay at chest height.
	var point: Vector3 = node.global_position
	if node.has_method("focus_point"):
		point = node.call("focus_point")
	if _is_occluded(node, point):
		return {}
	var to_object: Vector3 = point - origin
	# Flatten for distance: standing on a threshold should not cost 0.4 m of reach
	# because the object's marker is at waist height.
	var flat := Vector3(to_object.x, 0.0, to_object.z)
	var distance := flat.length()
	if distance < min_distance or distance > reach:
		return {}

	var dir := flat.normalized() if distance > 0.0001 else forward
	# Aim is measured from the player's eye towards the object, against the
	# camera's view. Vertical aim counts: looking up at the shelf is addressing
	# the shelf.
	var to_point := to_object.normalized()
	var cos_angle := forward.dot(to_point)
	var cone: float = float(node.get("aim_cone_deg"))
	if cone <= 0.0:
		cone = 35.0
	var cos_limit := cos(deg_to_rad(cone))
	if cos_angle < cos_limit:
		return {}

	# 0..1 for aim (1 = dead centre), 0..1 for closeness, priority on top.
	var aim_norm := inverse_lerp(cos_limit, 1.0, cos_angle)
	var near_norm := 1.0 - clampf(distance / reach, 0.0, 1.0)
	var prio: float = float(node.get("priority"))
	var score := aim_norm * 0.62 + near_norm * 0.23 + clampf(prio, -5.0, 5.0) * 0.05
	return {
		"node": node,
		"score": score,
		"distance": distance,
		"aim_deg": rad_to_deg(acos(clampf(cos_angle, -1.0, 1.0))),
		"dir": dir,
	}


## Test the actual camera-to-focus segment against world geometry. Excluding every
## collision object belonging to the target avoids self-hits when a target also
## has world collision; the player is excluded explicitly as well.
func _is_occluded(node: Node3D, point: Vector3) -> bool:
	if world_occlusion_mask == 0 or view_camera == null:
		return false
	var start := view_camera.global_position
	# Most anchors are placed at the source geometry's origin, often on the floor.
	# A ray ending there can hit the floor just before the target and falsely hide
	# every grounded object. Aim the occlusion segment slightly above the player's
	# floor plane while leaving reach and aim scoring on the authored focus point.
	var sight_point := point
	if player != null:
		sight_point.y = maxf(sight_point.y, player.global_position.y + 0.25)
	var to_sight_point := sight_point - start
	var sight_distance := to_sight_point.length()
	const TARGET_COLLISION_CLEARANCE := 0.45
	if sight_distance <= TARGET_COLLISION_CLEARANCE:
		return false
	# Environment collision is generated separately from the visual anchor, so the
	# target's own hull may be the final ray hit. Stop just before the target; walls
	# and furniture earlier along the view segment remain blockers.
	var ray_end := sight_point - to_sight_point.normalized() * TARGET_COLLISION_CLEARANCE
	var query := PhysicsRayQueryParameters3D.create(start, ray_end, world_occlusion_mask)
	query.collide_with_bodies = true
	query.collide_with_areas = true
	var excluded: Array[RID] = []
	if player is CollisionObject3D:
		excluded.append((player as CollisionObject3D).get_rid())
	if node is CollisionObject3D:
		excluded.append((node as CollisionObject3D).get_rid())
	for child in node.find_children("*", "CollisionObject3D", true, false):
		excluded.append((child as CollisionObject3D).get_rid())
	# InteractionDirector parents each empty behaviour anchor to the furniture node
	# it represents. The host's collision body is therefore part of the target, not
	# an intervening wall; ignore that host geometry without excluding its siblings
	# or any other world object.
	var host := node.get_parent()
	if host is CollisionObject3D:
		excluded.append((host as CollisionObject3D).get_rid())
	if host != null:
		for child in host.find_children("*", "CollisionObject3D", true, false):
			excluded.append((child as CollisionObject3D).get_rid())
	query.exclude = excluded
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Sorted candidate list for the debug overlay. Never used for gameplay.
func ranking() -> Array[Dictionary]:
	return last_ranking
