extends Node
## FootstepTracker — observes the player and asks the audio kit for steps.
##
## This node does not move anyone and does not read input. It watches the
## CharacterBody3D's already-public `planar_speed` and accumulates distance;
## at roughly every 0.72 m it asks the kit to play the next footstep. If the
## body is missing or airborne, nothing happens. No randomness: the kit
## rotates the four baked steps deterministically.

@export var step_distance_m: float = 0.72
@export var min_speed_mps: float = 0.4

var _body: Node = null
var _kit: Node = null
var _accumulated_m: float = 0.0


func bind(body: Node, kit: Node) -> void:
	_body = body
	_kit = kit


func _physics_process(delta: float) -> void:
	if _body == null or _kit == null:
		return
	var on_floor := true
	if _body.has_method("is_on_floor"):
		on_floor = bool(_body.call("is_on_floor"))
	if not on_floor:
		_accumulated_m = 0.0
		return
	var speed := float(_body.get("planar_speed")) if "planar_speed" in _body else 0.0
	if speed < min_speed_mps:
		_accumulated_m = 0.0
		return
	_accumulated_m += speed * delta
	if _accumulated_m >= step_distance_m:
		_accumulated_m = 0.0
		_kit.call("play_footstep")
