extends Node
## PatientSession — one patient's arrival, consultation and departure.
##
## What this class is responsible for
## ----------------------------------
## The dialogue engine decides *what a patient says*. The actor decides *where a
## patient stands*. This class is the only thing that decides *when*: it runs the
## encounter as an explicit phase machine and owns the queue of patients waiting
## to be served.
##
##   QUEUED     patient is in the waiting area, not yet called
##   ARRIVING   walked to the counter (or is walking)
##   CONSULTING dialogue is live at the counter
##   CLOSING    requirements met, saying goodbye
##   LEAVING    walking out
##   DONE       free for the next patient
##
## Deliberately absent
##   * no scoring — the final assessment is excluded from this phase;
##   * no dispensing — that is the excluded workflow;
##   * no timer-driven pressure and no random events, because the brief forbids
##     anything that interrupts the educational arc. A patient who wanders off
##     mid-history teaches nothing except that the simulator is unreliable.
##
## Timeouts exist only as a safety net for a broken scene (a waypoint that cannot
## be reached). They are not part of the simulation and are reported as an error,
## not as a gameplay event.

signal phase_changed(phase: String)
signal consultation_started(scenario_id: String)
signal consultation_ended(summary: Dictionary)
## Emitted when a phase is held for longer than its timeout. This is a scene bug,
## not a patient decision; the caller should surface it rather than hide it.
signal stalled(phase: String, seconds: float)

enum Phase { IDLE, QUEUED, ARRIVING, CONSULTING, CLOSING, LEAVING, DONE }

const PHASE_NAMES := {
	Phase.IDLE: "IDLE",
	Phase.QUEUED: "QUEUED",
	Phase.ARRIVING: "ARRIVING",
	Phase.CONSULTING: "CONSULTING",
	Phase.CLOSING: "CLOSING",
	Phase.LEAVING: "LEAVING",
	Phase.DONE: "DONE",
}

## Walk speed is the actor's; this is only how long to wait before deciding a
## waypoint is unreachable. 30 s is far longer than any legal walk in this room.
@export var arrival_timeout: float = 30.0
## Grace period after the last turn before the close prompt is offered.
@export var close_delay: float = 0.0
## Call leave_to() automatically once the dialogue is complete.
@export var auto_leave_on_complete: bool = true

## The engine that supplies the patient's words. Assigned by the caller.
var engine: Variant = null
## The body. Assigned by the caller.
var actor: Node3D = null
## Node3D the patient faces at the counter (the student camera rig or pharmacist).
var counter_speaker: Node3D = null
## Vector3 waypoint at the counter. Set by the caller from a CharSlot marker.
var counter_point: Vector3 = Vector3.ZERO
## Vector3 waypoint to walk out to.
var exit_point: Vector3 = Vector3.ZERO
## Vector3 waypoint in the waiting area.
var wait_point: Vector3 = Vector3.ZERO

var phase: Phase = Phase.IDLE
var scenario_id: String = ""

var _elapsed: float = 0.0
var _stall_reported: bool = false


func _process(delta: float) -> void:
	if phase in [Phase.IDLE, Phase.CONSULTING, Phase.DONE]:
		return
	_elapsed += delta
	if phase == Phase.CLOSING:
		_process_closing()
	var limit := arrival_timeout
	if phase == Phase.CLOSING:
		limit = maxf(close_delay, 0.5)
	if _elapsed >= limit and not _stall_reported:
		_stall_reported = true
		stalled.emit(_phase_name(phase), _elapsed)
		# Advance rather than freeze: a stuck scene should not wedge the session
		# forever, but the stall signal must have been raised first so it is not
		# silently swallowed.
		if phase == Phase.ARRIVING:
			_set_phase(Phase.CONSULTING)
		elif phase == Phase.LEAVING:
			_set_phase(Phase.DONE)


# --- queueing ---------------------------------------------------------------

## Put a patient in the waiting area. Does not start anything; `call_next()` does.
func queue(wait_at: Vector3) -> void:
	wait_point = wait_at
	_enter_queue()
	if actor != null and actor.has_method("walk_to"):
		actor.call("walk_to", wait_at)


## Put a patient straight into the waiting area without walking (already placed).
func place_waiting(wait_at: Vector3) -> void:
	wait_point = wait_at
	_enter_queue()


func _enter_queue() -> void:
	_elapsed = 0.0
	_stall_reported = false
	_set_phase(Phase.QUEUED)


## The patient is called to the counter.
func call_to_counter() -> bool:
	if phase != Phase.QUEUED:
		return false
	if actor == null:
		push_error("PatientSession: no actor assigned")
		return false
	_elapsed = 0.0
	_stall_reported = false
	_set_phase(Phase.ARRIVING)
	if actor.has_method("walk_to"):
		actor.call("walk_to", counter_point, counter_speaker)
	if actor.has_signal("arrived"):
		if not actor.is_connected("arrived", _on_actor_arrived):
			actor.connect("arrived", _on_actor_arrived)
	return true


func _on_actor_arrived(actor_state: String) -> void:
	# Only an arrival while APPROACHING starts the consultation; an arrival while
	# LEAVING means the patient reached the exit.
	if phase == Phase.ARRIVING and actor_state == "AT_COUNTER":
		begin_consultation()
	elif phase == Phase.LEAVING and actor_state == "GONE":
		_elapsed = 0.0
		_stall_reported = false
		_set_phase(Phase.DONE)


# --- consultation -----------------------------------------------------------

## Start talking. Safe to call twice; the second call is ignored.
func begin_consultation() -> void:
	if phase == Phase.CONSULTING:
		return
	if phase not in [Phase.ARRIVING, Phase.QUEUED]:
		return
	_elapsed = 0.0
	_stall_reported = false
	scenario_id = str(engine.scenario.get("scenario_id", "")) if engine != null else ""
	_set_phase(Phase.CONSULTING)
	if actor != null and actor.has_method("begin_consultation"):
		actor.call("begin_consultation", counter_speaker)
	if engine != null and engine.has_signal("scenario_completed"):
		if not engine.is_connected("scenario_completed", _on_scenario_completed):
			engine.connect("scenario_completed", _on_scenario_completed)
	consultation_started.emit(scenario_id)


## Route one student question through the engine, with the patient's body reacting.
## Returns the engine's turn dictionary unchanged: this class adds timing and
## posture, never words.
func ask(intent_id: String, free_text: String = "") -> Dictionary:
	if phase != Phase.CONSULTING:
		return {"intent_id": intent_id, "text": "", "disclosed_new": false,
			"spoken": false, "reason": "not consulting"}
	if engine == null:
		push_error("PatientSession: no dialogue engine assigned")
		return {"intent_id": intent_id, "text": "", "disclosed_new": false,
			"spoken": false, "reason": "no engine"}
	if actor != null and actor.has_method("on_student_speaking"):
		actor.call("on_student_speaking")
	var turn: Dictionary = engine.call("ask", intent_id, free_text)
	turn["spoken"] = true
	if actor != null:
		if actor.has_method("on_patient_speaking"):
			actor.call("on_patient_speaking", str(turn.get("text", "")))
		if actor.has_method("on_turn_end"):
			actor.call("on_turn_end")
	return turn


## The student ends the conversation. Refuses while requirements are unmet, so a
## student cannot skip the history and call it a consultation.
func request_close() -> bool:
	if phase != Phase.CONSULTING:
		return false
	if engine != null and engine.has_method("check_completion"):
		if not bool(engine.call("check_completion")):
			return false
	_set_phase(Phase.CLOSING)
	_elapsed = 0.0
	_stall_reported = false
	if engine != null and engine.has_method("summary"):
		consultation_ended.emit(engine.call("summary"))
	return true


func _on_scenario_completed(summary: Dictionary) -> void:
	if phase != Phase.CONSULTING:
		return
	# Requirements have been met, but the encounter is not over: a student who has
	# asked everything still owes the patient a closing and a goodbye. So this
	# moves to CLOSING, and the patient leaves after `close_delay` — immediately
	# when the delay is zero, which is the default for tests. Walking out the
	# instant the last requirement lands would teach that the conversation is a
	# checklist rather than a conversation.
	consultation_ended.emit(summary)
	if auto_leave_on_complete:
		_set_phase(Phase.CLOSING)
		_elapsed = 0.0
		_stall_reported = false


func _begin_leaving() -> void:
	if phase == Phase.LEAVING or phase == Phase.DONE:
		return
	_set_phase(Phase.LEAVING)
	_elapsed = 0.0
	_stall_reported = false
	if actor != null and actor.has_method("leave_to"):
		actor.call("leave_to", exit_point)


func _process_closing() -> void:
	if phase == Phase.CLOSING and _elapsed >= close_delay:
		_begin_leaving()


func _set_phase(next: Phase) -> void:
	if phase == next:
		return
	phase = next
	phase_changed.emit(_phase_name(next))


func _phase_name(p: Phase) -> String:
	return str(PHASE_NAMES.get(p, "IDLE"))


# --- queries for the UI and for tests ---------------------------------------

func is_live() -> bool:
	return phase == Phase.CONSULTING


func is_done() -> bool:
	return phase == Phase.DONE


## What the UI should show about the encounter. Not a score.
func status() -> Dictionary:
	var out := {
		"scenario_id": scenario_id,
		"phase": _phase_name(phase),
		"waiting": phase == Phase.QUEUED,
		"at_counter": phase == Phase.CONSULTING or phase == Phase.CLOSING,
		"complete": phase in [Phase.CLOSING, Phase.LEAVING, Phase.DONE],
	}
	if engine != null and engine.has_method("summary"):
		out["summary"] = engine.call("summary")
	return out
