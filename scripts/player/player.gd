extends Node3D
## Player — the assembly point. Wires input to camera to body, and nothing else.

const PharmacistCharacterCatalog := preload("res://scripts/profile/pharmacist_character_catalog.gd")
const DEFAULT_CHARACTER_MODEL := "res://production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb"
##
## Composition, and why each part is separate:
##   Body/CharacterBody3D   owns collision and translation   (PlayerController)
##   Body/CameraRig         owns look angles and boom length  (CameraRig)
##   Body/Visual            owns the skinned model and clips  (CharacterVisual)
##
## The player root never rotates. Rig and visual are separate children, so
## third-person body yaw (turning to face travel) and camera yaw stay
## independent — parenting a camera under a body that turns is the classic way
## to get a camera that rotates twice as fast as the mouse.

@export_group("Spawn")
## Which marker in the environment scene this player starts on. Resolved by
## `move_to_spawn()` when a host scene passes the marker in.
@export var start_spawn_id: String = "SP01"

@export_group("Debug")
## Draws the physics capsule. Off for a build, useful when tuning step height.
@export var show_capsule_debug: bool = false

var is_first_person: bool = true
var selected_character_id := ""

@onready var _body: Variant = $Body
@onready var _rig: Variant = $Body/CameraRig
@onready var _visual: Variant = $Body/Visual
@onready var _input: Variant = $Body/InputRouter
@onready var _debug: MeshInstance3D = $Body/CapsuleDebug
@onready var _interaction: Variant = $Body/InteractionSystem
@onready var _sensor: Variant = $Body/InteractionSystem/InteractionSensor
@onready var _carry_anchor: Node3D = $Body/InteractionSystem/CarryAnchor


func _enter_tree() -> void:
	# Select the saved model before CharacterVisual._ready() binds an
	# AnimationPlayer; replacing it later would leave the visual on a freed rig.
	_sync_character_model()


func _ready() -> void:
	# The controller reads the rig's yaw to decide which way "forward" is, and
	# the visual is driven from the controller's speed. Both are injected here
	# so a re-parented rig cannot silently invert movement.
	_body.camera_rig = _rig
	_body.visual = _visual

	_input.look_delta.connect(_rig.apply_look)
	_input.zoom_requested.connect(_rig.apply_zoom)
	_input.perspective_toggled.connect(_toggle_perspective)
	_input.shoulder_swapped.connect(_rig.toggle_shoulder_side)
	_input.camera_reset_requested.connect(_rig.reset_view)
	_rig.perspective_changed.connect(_on_perspective_changed)
	_rig.boom_collapsed.connect(_on_boom_collapsed)

	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("apply_player_preferences"):
		save_manager.call("apply_player_preferences")

	_wire_interaction()

	is_first_person = _rig.is_first_person
	_on_perspective_changed(is_first_person)
	_debug.visible = show_capsule_debug
	if show_capsule_debug:
		_align_debug_capsule()


func _sync_character_model() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var profile: Dictionary = save_manager.call("get_profile") if save_manager != null \
		and save_manager.has_method("get_profile") else {}
	selected_character_id = PharmacistCharacterCatalog.resolve_character_id(
		str(profile.get("selected_character_id", PharmacistCharacterCatalog.default_character_id())))
	var model_path := PharmacistCharacterCatalog.model_path_for_id(selected_character_id)
	if model_path.is_empty():
		return
	var model_slot := get_node_or_null("Body/Visual/ModelSlot") as Node3D
	if model_slot == null:
		push_warning("Player: model slot is missing; selected pharmacist model was not applied.")
		return
	var existing := model_slot.get_node_or_null("Model") as Node3D
	if existing != null:
		var current_character_id := str(existing.get_meta("character_id", ""))
		if current_character_id == selected_character_id \
				or (current_character_id.is_empty() and model_path == DEFAULT_CHARACTER_MODEL):
			existing.set_meta("character_id", selected_character_id)
			return
	var model_scene := ResourceLoader.load(model_path) as PackedScene
	if model_scene == null:
		push_warning("Player: could not load selected pharmacist model %s." % model_path)
		return
	var replacement := model_scene.instantiate() as Node3D
	if replacement == null:
		push_warning("Player: selected pharmacist model %s has no Node3D root." % model_path)
		return
	replacement.name = "Model"
	if existing != null:
		replacement.transform = existing.transform
		model_slot.remove_child(existing)
		existing.queue_free()
	else:
		replacement.rotation = Vector3(0.0, PI, 0.0)
		replacement.scale = Vector3.ONE * 0.2
	model_slot.add_child(replacement)
	replacement.set_meta("character_id", selected_character_id)


## Give the interaction system the three references it must not go hunting for.
##
## The sensor needs the *camera* (to know where the player is looking — which is
## the same in both perspectives) and the *player body* (to measure reach from
## where the player stands, not from where the camera floats). Passing the camera
## rather than the rig is deliberate: in third person the rig's own forward is the
## boom direction, which is the opposite of the view.
func _wire_interaction() -> void:
	_interaction.sensor = _sensor
	_interaction.player = _body
	_interaction.carry_anchor = _carry_anchor
	_sensor.player = _body
	_sensor.view_camera = _rig.call("camera") as Camera3D

	_input.interact_pressed.connect(_on_interact_pressed)
	_input.carry_pressed.connect(_on_carry_pressed)


func _on_interact_pressed() -> void:
	_interaction.call("activate", "")


func _on_carry_pressed() -> void:
	# One key does both, because the brief allows put-down as the inverse of
	# pick-up and two keys for one verb would be worse for a student. Carrying
	# something means "put it back"; empty hands mean "take this".
	if _interaction.get("carried") != null:
		_interaction.call("put_down")
	elif _interaction.get("target") != null:
		_interaction.call("pick_up")


func _toggle_perspective() -> void:
	_rig.toggle_perspective()


func _on_perspective_changed(first_person: bool) -> void:
	is_first_person = first_person
	_refresh_body_visibility()


## The boom was crushed against a wall (or the player backed into one).
func _on_boom_collapsed(_collapsed: bool) -> void:
	_refresh_body_visibility()


## The body is hidden in first person, not removed: it keeps animating, so a switch
## back to third person shows a walking character rather than a T-pose snapping into
## view for a frame. The same applies in third person when the camera has been pushed
## inside the model — drawing a character from the inside of its head is not a view.
func _refresh_body_visibility() -> void:
	_visual.set_body_visible(not is_first_person and not bool(_rig.is_boom_collapsed()))


## Place the player at a marker (a spawn point from the environment scene).
func move_to_spawn(spawn: Transform3D) -> void:
	_body.teleport_to(spawn)


## Find the named spawn marker under a host scene and stand on it. Returns false
## if the marker is absent, so a caller can fall back rather than teleport to the
## world origin — which in this room is inside the waiting bench.
func spawn_at_marker(host: Node, spawn_id: String = "") -> bool:
	var wanted: String = spawn_id if spawn_id != "" else start_spawn_id
	var group := host.get_tree().get_nodes_in_group("player_spawn")
	var candidates: Array[Node] = group
	if candidates.is_empty():
		candidates = host.find_children("*", "Marker3D", true, false)
	for marker in candidates:
		if marker is Node3D and str(marker.get_meta("spawn_id", "")) == wanted:
			move_to_spawn((marker as Node3D).global_transform)
			return true
	return false


func _align_debug_capsule() -> void:
	var shape := _body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape == null or not (shape.shape is CapsuleShape3D):
		return
	var capsule := shape.shape as CapsuleShape3D
	var mesh := CapsuleMesh.new()
	mesh.radius = capsule.radius
	mesh.height = capsule.height
	_debug.mesh = mesh
	_debug.position = shape.position
