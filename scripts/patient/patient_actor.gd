extends CharacterBody3D
## PatientActor — a patient who waits, walks to the counter, talks and leaves.
##
## Behaviour is a state machine with **no autonomous decisions**
## ------------------------------------------------------------
## The brief asks for "reusable patient states and controlled behaviour", and
## forbids random actions that interrupt a scenario. So this class has no wander,
## no idle curiosity, no pathing to interesting objects: it does exactly one thing
## per state, and every transition is either requested by the session or caused by
## arriving at a waypoint.
##
## The states are deliberately few. A patient who can do more than this is a
## character with a life of its own, which is a different product:
##
##   WAITING   standing in the waiting area, idle animation
##   APPROACHING  walking to the counter waypoint
##   AT_COUNTER   in conversation, facing the pharmacist
##   LEAVING   walking to the exit
##   GONE      freed or hidden
##
## Movement is straight-line steering toward a waypoint, not navmesh pathfinding.
## That is a real limitation, not an oversight: the room's waiting area and counter
## are in one open zone with no obstacle between them (verified as route C1 in
## `world_spec.TEST_PASSAGES`), so a pathfinder would add a dependency to solve a
## problem this specific layout does not have. When patients need to cross the
## gondola, this must be replaced — and that is recorded in the report rather than
## discovered later.

signal arrived(state: String)
signal state_changed(from_state: String, to_state: String)

enum State { WAITING, APPROACHING, AT_COUNTER, LEAVING, GONE }

const FOOTSTEP_STREAMS := [
	preload("res://assets/audio/original/footstep_hard_01.wav"),
	preload("res://assets/audio/original/footstep_hard_02.wav"),
	preload("res://assets/audio/original/footstep_hard_03.wav"),
	preload("res://assets/audio/original/footstep_hard_04.wav"),
]

## Metres per second. Slower than the player on purpose: a patient hurrying reads
## as comedy, and a patient matching the player's speed reads as a chase.
@export var walk_speed: float = 0.85
## How close counts as arrived. 15 cm is inside the capsule's own radius, so a
## patient that stops this close is genuinely at the waypoint rather than near it.
@export var arrive_radius: float = 0.15
@export var turn_rate: float = 6.0
@export var gravity: float = 9.8
## Face the player when at the counter. Off for a patient who should keep looking
## at the shelf, e.g. a browsing customer.
@export var face_target_on_arrival: bool = true

## Clip names, matching the exported character's AnimationPlayer.
@export var idle_clip: String = "PPS_CHAR_ANIM_IDLE"
@export var idle_alt_clip: String = "PPS_CHAR_ANIM_IDLE_WEIGHT"
@export var walk_clip: String = "PPS_CHAR_ANIM_WALK"
@export var talk_clip: String = "PPS_CHAR_ANIM_TALKING"
@export var listen_clip: String = "PPS_CHAR_ANIM_LISTENING"
@export var greeting_clip: String = "PPS_CHAR_ANIM_GREETING"
@export var sitting_clip: String = "PPS_CHAR_ANIM_SITTING"
@export var stand_up_clip: String = "PPS_CHAR_ANIM_STAND_UP"

var state: State = State.WAITING
## Where the patient is heading. Ignored unless the state moves.
var target: Vector3 = Vector3.ZERO
## Who to look at while at the counter.
var facing: Node3D = null
## Scenario id this patient is playing. Empty for scenery patients.
var scenario_id: String = ""

var _anim: AnimationPlayer = null
var _prev_state: State = State.WAITING
var _speech_generation: int = 0
var _speech_pending: bool = false
var _visual: Node3D = null
var _visual_position_offset := Vector3.ZERO
var _visual_yaw_offset := 0.0
var _footstep_player: AudioStreamPlayer3D
var _footstep_meter := 0.0
var _footstep_index := 0


func _ready() -> void:
	_anim = _find_anim(self)
	if _anim == null and get_parent() != null:
		_anim = _find_anim(get_parent())
	if _anim == null:
		push_warning("PatientActor '%s': no AnimationPlayer; the patient will slide" % name)
	else:
		_play(idle_clip, 0.0)
		# Patients are on the Characters layer so the player can walk past them without
		# the camera boom treating them as a wall, and without them blocking a route.
		collision_layer = 8
		collision_mask = 1
		_create_footstep_player()


func _create_footstep_player() -> void:
	_footstep_player = AudioStreamPlayer3D.new()
	_footstep_player.name = "PatientFootsteps"
	_footstep_player.max_distance = 9.0
	_footstep_player.unit_size = 3.0
	_footstep_player.volume_db = -5.0
	if AudioServer.get_bus_index("SFX") >= 0:
		_footstep_player.bus = "SFX"
	add_child(_footstep_player)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_anim(child)
		if found != null:
			return found
	return null


func _physics_process(delta: float) -> void:
	match state:
		State.APPROACHING, State.LEAVING:
			_step_travel(delta)
		State.AT_COUNTER:
			_face_if_needed(delta)
		_:
			pass


## The exported model is a sibling of the collision actor under PatientView.
## Keep that existing hierarchy, but make the visible model follow the actor's
## local transform; the walk clips are in-place and provide no root motion.
func bind_visual(visual: Node3D) -> void:
	_visual = visual
	if _visual == null:
		return
	_visual_position_offset = _visual.position
	_visual_yaw_offset = _visual.rotation.y


func _process(_delta: float) -> void:
	sync_visual_transform()


func sync_visual_transform() -> void:
	if _visual == null or not is_instance_valid(_visual):
		return
	_visual.position = position + _visual_position_offset
	_visual.rotation.y = rotation.y + _visual_yaw_offset


func _step_travel(delta: float) -> void:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var to := flat_target - global_position
	var distance := Vector3(to.x, 0.0, to.z).length()
	if distance <= arrive_radius:
		var was := state
		velocity = Vector3.ZERO
		_footstep_meter = 0.0
		if _footstep_player != null:
			_footstep_player.stop()
		_play(idle_clip, 0.2)
		state = State.AT_COUNTER if was == State.APPROACHING else State.GONE
		if state == State.GONE and get_parent() is Node3D:
			(get_parent() as Node3D).visible = false
		_arrive()
		return

	var dir := Vector3(to.x, 0.0, to.z).normalized()
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	var before_move := global_position
	move_and_slide()
	var moved := global_position.distance_to(before_move)
	if moved > 0.01:
		_footstep_meter += moved
		if _footstep_meter >= 0.72:
			_play_next_footstep()
			_footstep_meter = fmod(_footstep_meter, 0.72)

	# Turn to face travel, not instantly: a body that snaps direction looks broken
	# even at walking pace.
	var want_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(turn_rate * delta, 0.0, 1.0))
	if _anim != null and _anim.current_animation != walk_clip:
		_play(walk_clip, 0.25)


func _face_if_needed(delta: float) -> void:
	if not face_target_on_arrival or facing == null:
		return
	var to := facing.global_position - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	var want_yaw := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(turn_rate * delta, 0.0, 1.0))


func _arrive() -> void:
	if state == State.AT_COUNTER and facing != null:
		# Snap the turn on arrival: the patient has stopped, so there is nothing
		# moving except the neck, and a slow crane around reads as a glitch.
		var to := facing.global_position - global_position
		to.y = 0.0
		if to.length() > 0.05:
			rotation.y = atan2(-to.x, -to.z)
	arrived.emit(_state_name(state))
	state_changed.emit(_state_name(_prev_state), _state_name(state))
	_prev_state = state


# --- requested transitions -------------------------------------------------
# Every one of these is called by the session or a test. None is called by the
# patient itself, which is the whole point.

## Start walking to `where`. Arrival moves the patient to AT_COUNTER.
func walk_to(where: Vector3, look_at_node: Node3D = null) -> void:
	target = where
	facing = look_at_node
	_enter(State.APPROACHING)


## Walk to the exit and disappear.
func leave_to(where: Vector3) -> void:
	target = where
	facing = null
	_enter(State.LEAVING)


## Conversation is starting: face the pharmacist and hold still.
func begin_consultation(pharmacist: Node3D) -> void:
	facing = pharmacist
	_enter(State.AT_COUNTER)
	if _anim != null:
		_play(greeting_clip, 0.2)


## The student is speaking. Patients listen; they do not talk over the student.
func on_student_speaking() -> void:
	if state != State.AT_COUNTER:
		return
	_speech_generation += 1
	_speech_pending = false
	_play(listen_clip, 0.25)


## The patient is speaking.
func on_patient_speaking(text: String = "") -> void:
	if state != State.AT_COUNTER:
		return
	_speech_generation += 1
	_speech_pending = true
	var generation := _speech_generation
	_play(talk_clip, 0.2)
	var word_count := maxi(1, text.strip_edges().split(" ", false).size())
	var hold_seconds := clampf(float(word_count) / 2.6, 0.9, 3.2)
	await get_tree().create_timer(hold_seconds).timeout
	if generation != _speech_generation or state != State.AT_COUNTER:
		return
	_speech_pending = false
	_play(listen_clip, 0.3)


## Back to a neutral listening pose.
func on_turn_end() -> void:
	if state != State.AT_COUNTER:
		return
	if _speech_pending:
		return
	_play(listen_clip, 0.3)


## Play only an exported patient animation while stopped at the counter. The
## encounter owns timing; this actor still owns its AnimationPlayer.
func play_reception_animation(clip: String) -> bool:
	if state != State.AT_COUNTER or _anim == null or not _anim.has_animation(clip):
		return false
	_speech_generation += 1
	_speech_pending = false
	_play(clip, 0.25)
	return true


func reception_animation_length(clip: String) -> float:
	if _anim == null or not _anim.has_animation(clip):
		return 0.0
	return _anim.get_animation(clip).length


func _play_next_footstep() -> void:
	if _footstep_player == null or _footstep_player.playing:
		return
	_footstep_player.stream = FOOTSTEP_STREAMS[_footstep_index % FOOTSTEP_STREAMS.size()]
	_footstep_index += 1
	_footstep_player.play()


func is_at_counter() -> bool:
	return state == State.AT_COUNTER


func is_gone() -> bool:
	return state == State.GONE


func _enter(next: State) -> void:
	_prev_state = state
	state = next
	state_changed.emit(_state_name(_prev_state), _state_name(state))


func _play(clip: String, blend: float) -> void:
	if _anim == null:
		return
	if not _anim.has_animation(clip):
		return
	if _anim.current_animation == clip and _anim.is_playing():
		return
	_anim.play(clip, blend)


func _state_name(s: State) -> String:
	match s:
		State.WAITING:
			return "WAITING"
		State.APPROACHING:
			return "APPROACHING"
		State.AT_COUNTER:
			return "AT_COUNTER"
		State.LEAVING:
			return "LEAVING"
		State.GONE:
			return "GONE"
	return "WAITING"
