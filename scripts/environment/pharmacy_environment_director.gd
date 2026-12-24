extends Node
## Shared entry contract for every pharmacy composition.
##
## Keep pharmacy-specific scene assembly in its existing director. This adapter
## publishes the common identity, spawn, zone, interaction-query and transition
## surface without moving clinical workflow into a global service.

const FixtureAnchorScript := preload("res://scripts/environment/pharmacy_fixture_anchor.gd")
const InteractionPromptScript := preload("res://scripts/interaction/interaction_prompt.gd")
const ENTRY_SCENES := {
	"DADMUM": "res://scenes/gameplay/pharmacy_play.tscn",
	"ADOM": "res://scenes/pharmacy_02/pharmacy_02_entry.tscn",
	"KRONUM": "res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn",
	"JJ": "res://scenes/pharmacy_04/jj_pharmacy_entry.tscn",
}

@export var pharmacy_id: StringName = &""
@export var pharmacy_name: String = ""
@export var default_spawn_id: StringName = &"entrance"
@export var zone_ids: PackedStringArray = PackedStringArray()
@export var player_path: NodePath = NodePath("../Player")
@export var place_player_on_ready: bool = false
@export var player_bounds_x: Vector2 = Vector2.ZERO
@export var player_bounds_z: Vector2 = Vector2.ZERO
@export var authorized_player_group: StringName = &""
@export var create_interaction_prompt: bool = false

var _host: Node3D


func _ready() -> void:
	_host = get_parent() as Node3D
	if _host == null:
		push_error("PharmacyEnvironmentDirector must be a child of the pharmacy root")
		return
	_host.set_meta("pharmacy_id", String(pharmacy_id))
	_host.set_meta("pharmacy_name", pharmacy_name)
	_host.set_meta("environment_contract_version", 1)
	_host.set_meta("default_spawn_id", String(default_spawn_id))
	_host.set_meta("zone_ids", Array(zone_ids))
	_configure_player()
	if create_interaction_prompt:
		_ensure_interaction_prompt()
	if pharmacy_id == &"JJ":
		_build_jj_practice_anchors()
	_validate_contract()
	if place_player_on_ready and not spawn_player(String(default_spawn_id)):
		push_error("%s: default player spawn '%s' was not found" % [
			String(pharmacy_id), String(default_spawn_id),
		])


func _configure_player() -> void:
	var player := get_node_or_null(player_path) as Node3D
	if player == null:
		return
	var body := player.get_node_or_null("Body")
	if body == null:
		return
	if player_bounds_x != Vector2.ZERO:
		body.set("bounds_x", player_bounds_x)
	if player_bounds_z != Vector2.ZERO:
		body.set("bounds_z", player_bounds_z)
	if authorized_player_group != &"":
		body.add_to_group(authorized_player_group)
	if body.get("start_spawn_id") != null:
		body.set("start_spawn_id", String(default_spawn_id))


func _validate_contract() -> void:
	if String(pharmacy_id).is_empty():
		push_error("PharmacyEnvironmentDirector: pharmacy_id is required")
	if String(pharmacy_name).strip_edges().is_empty():
		push_error("PharmacyEnvironmentDirector: pharmacy_name is required")
	if get_spawn_marker(String(default_spawn_id)) == null:
		push_error("%s: default spawn marker '%s' is absent" % [
			String(pharmacy_id), String(default_spawn_id),
		])


func _ensure_interaction_prompt() -> void:
	if _host.get_node_or_null("InteractionPrompt") != null:
		return
	var player := get_node_or_null(player_path) as Node3D
	var system := player.get_node_or_null("Body/InteractionSystem") if player != null else null
	if system == null:
		push_warning("%s: no InteractionSystem for the prompt" % String(pharmacy_id))
		return
	var prompt := CanvasLayer.new()
	prompt.name = "InteractionPrompt"
	prompt.set_script(InteractionPromptScript)
	_host.add_child(prompt)
	prompt.call_deferred("set_system", system)


func _build_jj_practice_anchors() -> void:
	var environment := _host.get_node_or_null("Environment") as Node3D
	if environment == null:
		push_error("J & J production entry: Environment instance is missing")
		return
	_add_fixture_anchor(environment, "JJ_OTC_SHELVES", "OTC medicine displays",
		Vector3(0.0, 1.0, 2.6),
		"Visual shelf anchor only; no medicine database or stock-selection workflow is attached.")
	_add_fixture_anchor(environment, "JJ_COUNSELLING", "Counselling room approach",
		Vector3(-5.8, 1.0, -2.6),
			"Stage 2 counselling is greybox; privacy, clinical fit and accessibility remain under review.")
	_add_fixture_anchor(environment, "JJ_COLD_CHAIN", "Cold-chain fixture approach",
		Vector3(6.5, 1.0, -2.9),
		"Inspect-only placeholder; no validated temperature or medicine-stock workflow is attached.")


func _add_fixture_anchor(parent: Node3D, anchor_id: String, title: String,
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


func get_spawn_marker(spawn_id: String) -> Node3D:
	if _host == null:
		return null
	for marker in _host.get_tree().get_nodes_in_group("player_spawn"):
		if marker is Node3D and _host.is_ancestor_of(marker) \
				and String(marker.get_meta("spawn_id", "")) == spawn_id:
			return marker as Node3D
	for marker in _host.find_children("*", "Marker3D", true, false):
		if String(marker.get_meta("spawn_id", "")) == spawn_id:
			return marker as Node3D
	return null


func get_patient_spawn_markers() -> Array[Node3D]:
	var markers: Array[Node3D] = []
	if _host == null:
		return markers
	for marker in _host.get_tree().get_nodes_in_group("patient_spawn"):
		if marker is Node3D and _host.is_ancestor_of(marker):
			markers.append(marker as Node3D)
	return markers


func get_patient_spawn_marker(spawn_id: String) -> Node3D:
	if _host == null:
		return null
	for marker in get_patient_spawn_markers():
		if String(marker.get_meta("patient_spawn_id", "")) == spawn_id:
			return marker
	return null


func get_zone_ids() -> PackedStringArray:
	return zone_ids.duplicate()


func get_interaction_anchors() -> Array[Node3D]:
	var anchors: Array[Node3D] = []
	if _host == null:
		return anchors
	for node in _host.find_children("*", "Node3D", true, false):
		if node.is_in_group("interactable") and node.has_method("actions"):
			anchors.append(node as Node3D)
	return anchors


func spawn_player(spawn_id: String = "") -> bool:
	if _host == null:
		return false
	var player := get_node_or_null(player_path)
	if player == null or not player.has_method("spawn_at_marker"):
		return false
	var wanted := spawn_id if not spawn_id.is_empty() else String(default_spawn_id)
	return bool(player.call("spawn_at_marker", _host, wanted))


func get_entry_scene_path(target_id: String) -> String:
	var normalized := target_id.to_upper()
	if normalized == "J_AND_J":
		normalized = "JJ"
	return str(ENTRY_SCENES.get(normalized, ""))


func transition_to_pharmacy(target_id: String) -> Error:
	var scene_path := get_entry_scene_path(target_id)
	if scene_path.is_empty():
		return ERR_DOES_NOT_EXIST
	if not ResourceLoader.exists(scene_path):
		return ERR_FILE_NOT_FOUND
	return _host.get_tree().change_scene_to_file(scene_path)
