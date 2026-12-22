extends Node
## CutsceneManager — real-time cinematic playback over the live pharmacy scene.
##
## Why an autoload (ADR-004 / ADR-017): a cutscene outlives the interaction
## that triggered it and is consumed by several owners at once — PlaySession
## (intro / closing hooks), the progression flow (promotion hook) and the
## overlay UI. That is the same "state that outlives every scene with more
## than one consumer" test Music and Speech passed.
##
## Hard constraints honoured here (see CINEMATICS_ARCHITECTURE.md):
##   * No VideoStreamPlayer, no pre-rendered video. Every shot is this node's
##     own Camera3D tweened between authored marker transforms inside the
##     already-loaded scene — no teleports, no new rooms to compile.
##   * The player's own CameraRig is never written to. Perspective (V),
##     shoulder (C), yaw/pitch and boom state are snapshotted read-only, so a
##     cutscene cannot corrupt the active perspective: the rig keeps running
##     on a camera that is simply not current, and restore hands the current
##     flag back and re-snaps the rig to its own untouched state.
##   * Input lock/restore is snapshot-based, exactly like the pause menu and
##     prescription inspection: whatever move/look/gameplay flags and mouse
##     capture were found at start are what gets restored — never a hard-coded
##     "enabled". A cutscene started while another modal has parked input
##     therefore cannot accidentally un-park it.
##   * Esc (`pause`) becomes skip while playing: this node's `_input` runs
##     before PlaySession's `_unhandled_input` route and marks the event
##     handled, so the pause menu never opens over a cutscene. PlaySession
##     additionally checks `is_playing` before routing Escape.

signal cutscene_started(sequence_id: String)
signal cutscene_finished(sequence_id: String, was_skipped: bool)
signal beat_started(index: int, beat: CutsceneBeat)

const OverlayScene := preload("res://scenes/ui/cinematic_overlay.tscn")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

## Fallback skip action if the project action is missing (very old checkout).
const SKIP_ACTION := "cutscene_skip"
## Seconds the skip action must be held when the press event was consumed by
## GUI before `_input` could see it (see `_process`).
const SKIP_HOLD_SECONDS := 0.4

var is_playing: bool = false
var current_sequence: CutsceneSequence = null

var _camera: Camera3D
var _overlay: CanvasLayer
var _tween: Tween
var _token: int = 0
var _beat_index: int = -1
var _context: Dictionary = {}
var _snapshot: Dictionary = {}
var _host: Node = null
var _warned_cues: Dictionary = {}
var _skip_hold_seconds: float = 0.0


func _ready() -> void:
	# Cutscenes must keep ticking if the tree is ever paused by a modal, and
	# the skip input must work regardless of scene-local process modes.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera3D.new()
	_camera.name = "CutsceneCamera"
	_camera.fov = 72.0
	_camera.near = 0.05
	_camera.far = 60.0
	_camera.current = false
	add_child(_camera)
	_overlay = OverlayScene.instantiate() as CanvasLayer
	add_child(_overlay)


func is_cutscene_playing() -> bool:
	return is_playing


# --- public API --------------------------------------------------------------

## Play a sequence now. `context` may carry:
##   "host": Node whose tree_exiting aborts playback (scene change safety)
##   "first_beat_subtitle" / "first_beat_speaker": per-playing overrides for
##     beat 0 (used by the rank-promotion hook; the .tres is never mutated)
## Returns false without side effects when a sequence is already playing or
## the sequence is invalid.
func play_cutscene(sequence: CutsceneSequence, context: Dictionary = {}) -> bool:
	if is_playing:
		push_warning("CutsceneManager: play refused, '%s' is already playing"
			% (current_sequence.sequence_id if current_sequence != null else "?"))
		return false
	if sequence == null:
		push_warning("CutsceneManager: play refused, sequence is null")
		return false
	var error := sequence.validation_error()
	if error != "":
		push_error("CutsceneManager: invalid sequence, not playing: %s" % error)
		return false
	_token += 1
	_context = context.duplicate()
	is_playing = true
	current_sequence = sequence
	_beat_index = -1
	_skip_hold_seconds = 0.0
	_snapshot = _capture_snapshot()
	_watch_host()
	_apply_lock(sequence)
	_place_camera_for_start(sequence)
	if _overlay != null and _overlay.has_method("begin"):
		_overlay.call("begin", sequence.skippable)
	cutscene_started.emit(sequence.sequence_id)
	_run_sequence(sequence, _token)
	return true


## Alias kept for callers that think in "sequences" rather than "cutscenes".
func play_sequence(sequence: CutsceneSequence, context: Dictionary = {}) -> bool:
	return play_cutscene(sequence, context)


## End the current sequence immediately: the camera snaps to the current
## beat's final pose, active tweens are killed, audio cues are stopped and
## gameplay control is restored from the snapshot. No-op when idle, so a
## stray skip press can never corrupt a live scene.
func skip_cutscene() -> void:
	if not is_playing:
		return
	_token += 1
	_kill_tween()
	if current_sequence != null and _beat_index >= 0 \
			and _beat_index < current_sequence.beats.size():
		var beat := current_sequence.beats[_beat_index]
		if beat != null:
			_camera.global_transform = _beat_camera_transform(beat)
			if beat.fov > 0.0:
				_camera.fov = beat.fov
	_stop_audio_cues()
	_finish_sequence(true)


# --- playback ------------------------------------------------------------------

func _run_sequence(sequence: CutsceneSequence, token: int) -> void:
	for index in sequence.beats.size():
		if token != _token or not is_playing:
			return
		var beat := sequence.beats[index]
		_beat_index = index
		beat_started.emit(index, beat)
		if _overlay != null and _overlay.has_method("set_subtitle"):
			_overlay.call("set_subtitle",
				_effective_speaker(index, beat), _effective_subtitle(index, beat))
		_play_audio_cue(beat.audio_cue_id)
		_tween_camera_to(beat)
		await get_tree().create_timer(beat.duration, true).timeout
		if token != _token or not is_playing:
			return
	# Blend back to the player's camera, then restore. A timer (not the
	# tween's finished signal) paces this coroutine, so killing the tween on
	# skip can never strand it: skip bumps the token and the timer wake-up
	# simply returns.
	var player_camera := _snapshot.get("player_camera") as Camera3D
	if player_camera != null and is_instance_valid(player_camera) \
			and sequence.return_duration > 0.0:
		_kill_tween()
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(_camera, "global_transform",
			player_camera.global_transform, sequence.return_duration)
		await get_tree().create_timer(sequence.return_duration, true).timeout
		if token != _token or not is_playing:
			return
	_finish_sequence(false)


func _finish_sequence(was_skipped: bool) -> void:
	if not is_playing:
		return
	var sequence_id := current_sequence.sequence_id if current_sequence != null else ""
	is_playing = false
	_beat_index = -1
	_kill_tween()
	_stop_audio_cues()
	_restore_snapshot()
	if _overlay != null and _overlay.has_method("end"):
		_overlay.call("end")
	_unwatch_host()
	current_sequence = null
	_context = {}
	_snapshot = {}
	cutscene_finished.emit(sequence_id, was_skipped)


func _tween_camera_to(beat: CutsceneBeat) -> void:
	_kill_tween()
	var target := _beat_camera_transform(beat)
	var seconds := beat.duration
	if UiSettings.reduced_motion():
		# Reduced motion: the shot changes without travelling, but the beat
		# (and its subtitle) still lasts its authored duration.
		seconds = 0.01
		_camera.global_transform = target
		if beat.fov > 0.0:
			_camera.fov = beat.fov
		return
	_tween = create_tween()
	_tween.set_trans(_trans_for(beat.ease_type)).set_ease(_ease_for(beat.ease_type))
	_tween.tween_property(_camera, "global_transform", target, seconds)
	if beat.fov > 0.0 and not is_equal_approx(beat.fov, _camera.fov):
		_tween.parallel().tween_property(_camera, "fov", beat.fov, seconds)


func _beat_camera_transform(beat: CutsceneBeat) -> Transform3D:
	var marker := _resolve_node3d(beat.camera_marker_path)
	var origin := _camera.global_position
	var basis := _camera.global_transform.basis
	if marker != null:
		origin = marker.global_position + beat.position_offset
		basis = marker.global_transform.basis
	var look_target := _resolve_node3d(beat.target_look_at_path)
	if look_target != null:
		var aim := look_target.global_position + beat.target_offset - origin
		if aim.length() > 0.05:
			var direction := aim.normalized()
			if absf(direction.dot(Vector3.UP)) < 0.999:
				basis = Basis.looking_at(direction, Vector3.UP)
	return Transform3D(basis.orthonormalized(), origin)


func _place_camera_for_start(sequence: CutsceneSequence) -> void:
	var first := sequence.beats[0]
	var player_camera := _snapshot.get("player_camera") as Camera3D
	if sequence.enter_from_player_camera and player_camera != null \
			and is_instance_valid(player_camera):
		_camera.global_transform = player_camera.global_transform
		_camera.fov = player_camera.fov
	else:
		_camera.global_transform = _beat_camera_transform(first)
		_camera.fov = first.fov if first.fov > 0.0 else 72.0
	_camera.current = true


func _trans_for(ease_type: int) -> Tween.TransitionType:
	match ease_type:
		CutsceneBeat.EaseType.LINEAR:
			return Tween.TRANS_LINEAR
		CutsceneBeat.EaseType.OUT:
			return Tween.TRANS_CUBIC
		CutsceneBeat.EaseType.IN:
			return Tween.TRANS_CUBIC
		_:
			return Tween.TRANS_CUBIC


func _ease_for(ease_type: int) -> Tween.EaseType:
	match ease_type:
		CutsceneBeat.EaseType.LINEAR:
			return Tween.EASE_IN_OUT
		CutsceneBeat.EaseType.OUT:
			return Tween.EASE_OUT
		CutsceneBeat.EaseType.IN:
			return Tween.EASE_IN
		_:
			return Tween.EASE_IN_OUT


func _effective_speaker(index: int, beat: CutsceneBeat) -> String:
	if index == 0 and str(_context.get("first_beat_speaker", "")) != "":
		return str(_context["first_beat_speaker"])
	return beat.speaker_name


func _effective_subtitle(index: int, beat: CutsceneBeat) -> String:
	if index == 0 and str(_context.get("first_beat_subtitle", "")) != "":
		return str(_context["first_beat_subtitle"])
	return beat.subtitle_text


# --- input lock / snapshot -----------------------------------------------------

func _capture_snapshot() -> Dictionary:
	var snap := {}
	var rig := _find_camera_rig()
	var router := _find_input_router()
	var player_camera := _player_camera_from(rig)
	if player_camera == null and get_viewport() != null:
		var current := get_viewport().get_camera_3d()
		if current != null and current != _camera:
			player_camera = current
	snap["rig"] = rig
	snap["router"] = router
	snap["player_camera"] = player_camera
	snap["was_current_camera"] = get_viewport().get_camera_3d() \
		if get_viewport() != null else null
	snap["hud"] = _find_hud()
	snap["hud_was_visible"] = true
	if snap["hud"] != null:
		snap["hud_was_visible"] = bool((snap["hud"] as CanvasLayer).visible)
	snap["move_enabled"] = _router_flag(router, "move_enabled", true)
	snap["look_enabled"] = _router_flag(router, "look_enabled", true)
	snap["gameplay_actions_enabled"] = _router_flag(router, "gameplay_actions_enabled", true)
	snap["mouse_was_captured"] = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Recorded, never written back (the rig is never modified): this is the
	# proof a cutscene cannot corrupt the active perspective, and the fields
	# a regression test can assert on.
	if rig != null:
		for key in ["is_first_person", "yaw", "pitch", "shoulder_side"]:
			if key in rig:
				snap[key] = rig.get(key)
	return snap


func _apply_lock(sequence: CutsceneSequence) -> void:
	if sequence.hide_gameplay_hud:
		var hud := _snapshot.get("hud") as CanvasLayer
		if hud != null and is_instance_valid(hud):
			hud.visible = false
	if not sequence.lock_player_input:
		return
	var router := _snapshot.get("router") as Node
	if router != null and is_instance_valid(router):
		if "move_enabled" in router:
			router.set("move_enabled", false)
		if "look_enabled" in router:
			router.set("look_enabled", false)
		if router.has_method("set_gameplay_actions_enabled"):
			router.call("set_gameplay_actions_enabled", false)
	_zero_body_velocity()


func _restore_snapshot() -> void:
	var router := _snapshot.get("router") as Node
	if router != null and is_instance_valid(router):
		if "move_enabled" in router:
			router.set("move_enabled", bool(_snapshot.get("move_enabled", true)))
		if "look_enabled" in router:
			router.set("look_enabled", bool(_snapshot.get("look_enabled", true)))
		if router.has_method("set_gameplay_actions_enabled"):
			router.call("set_gameplay_actions_enabled",
				bool(_snapshot.get("gameplay_actions_enabled", true)))
	_zero_body_velocity()
	var hud := _snapshot.get("hud") as CanvasLayer
	if hud != null and is_instance_valid(hud):
		hud.visible = bool(_snapshot.get("hud_was_visible", true))
	var player_camera := _snapshot.get("player_camera") as Camera3D
	if player_camera != null and is_instance_valid(player_camera):
		player_camera.current = true
	else:
		var was_current := _snapshot.get("was_current_camera") as Camera3D
		if was_current != null and is_instance_valid(was_current) and was_current != _camera:
			was_current.current = true
		# No gameplay camera existed (a menu scene): keep the cutscene camera
		# current rather than leaving the viewport with no camera at all.
	var rig := _snapshot.get("rig") as Node
	if rig != null and is_instance_valid(rig) and rig.has_method("snap_to_target"):
		rig.call("snap_to_target")
	if bool(_snapshot.get("mouse_was_captured", false)):
		if router != null and is_instance_valid(router) and router.has_method("capture_mouse"):
			router.call("capture_mouse")
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _router_flag(router: Node, key: String, fallback: bool) -> bool:
	if router != null and is_instance_valid(router) and key in router:
		return bool(router.get(key))
	return fallback


func _zero_body_velocity() -> void:
	for node in _all_nodes():
		if node.name == "Body" and node is CharacterBody3D:
			(node as CharacterBody3D).velocity = Vector3.ZERO
			return


# --- skip input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_playing or current_sequence == null or not current_sequence.skippable:
		return
	var action := _skip_action()
	if action != "" and event.is_action_pressed(action):
		skip_cutscene()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_playing or current_sequence == null or not current_sequence.skippable:
		_skip_hold_seconds = 0.0
		return
	# Fallback for a press consumed before `_input` (GUI focus fight): a short
	# hold polls true here and still skips cleanly. The normal camera-focus
	# case never reaches this because `_input` skips on the press itself.
	var action := _skip_action()
	if action != "" and Input.is_action_pressed(action):
		_skip_hold_seconds += delta
		if _skip_hold_seconds >= SKIP_HOLD_SECONDS:
			_skip_hold_seconds = 0.0
			skip_cutscene()
	else:
		_skip_hold_seconds = 0.0


func _skip_action() -> String:
	if InputMap.has_action(SKIP_ACTION):
		return SKIP_ACTION
	# Built-in ui_cancel (Esc) exists in every project; fresh checkouts of
	# this repo should have SKIP_ACTION, this is only belt-and-braces.
	if InputMap.has_action("ui_cancel"):
		return "ui_cancel"
	return ""


# --- scene-change safety --------------------------------------------------------

func _watch_host() -> void:
	_unwatch_host()
	var host := _context.get("host") as Node
	if host == null or not is_instance_valid(host):
		host = get_tree().current_scene
	_host = host
	if _host != null and is_instance_valid(_host) and _host != get_tree().root \
			and not _host.is_connected("tree_exiting", _on_host_tree_exiting):
		_host.connect("tree_exiting", _on_host_tree_exiting)


func _unwatch_host() -> void:
	if _host != null and is_instance_valid(_host) \
			and _host.is_connected("tree_exiting", _on_host_tree_exiting):
		_host.disconnect("tree_exiting", _on_host_tree_exiting)
	_host = null


func _on_host_tree_exiting() -> void:
	# The scene that owned the player/camera/HUD is going away mid-cutscene
	# (scene change or a fixture being freed). Finish as "skipped" — the
	# sequence did not complete — restoring only what is still valid.
	if not is_playing:
		return
	_token += 1
	_kill_tween()
	_stop_audio_cues()
	_finish_sequence(true)


# --- audio ------------------------------------------------------------------------

func _play_audio_cue(cue_id: String) -> void:
	if cue_id.strip_edges() == "":
		return
	var kit := _find_audio_kit()
	if kit != null and kit.has_method("play"):
		kit.call("play", cue_id)
	elif not bool(_warned_cues.get(cue_id, false)):
		_warned_cues[cue_id] = true
		push_warning("CutsceneManager: no AudioKit in scene for cue '%s'; skipped" % cue_id)


func _stop_audio_cues() -> void:
	# One-shots (AudioKit) finish on their own and have no stop API; the only
	# long-lived voice a cutscene can own is OS/PCM speech, so stop that.
	var speech := get_node_or_null("/root/Speech")
	if speech != null and speech.has_method("stop"):
		speech.call("stop")


func _find_audio_kit() -> Node:
	for node in _all_nodes():
		if node.name in ["RoomAudio", "AudioKit"] and node.has_method("play"):
			return node
	return null


# --- node discovery -----------------------------------------------------------------

func _search_root() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_tree().root


func _all_nodes() -> Array:
	var root_node := _search_root()
	var out: Array = [root_node]
	out.append_array(root_node.find_children("*", "", true, false))
	return out


func _find_camera_rig() -> Node:
	for node in _all_nodes():
		if node.name == "CameraRig" and node.has_method("camera"):
			return node
	return null


func _player_camera_from(rig: Node) -> Camera3D:
	if rig != null and is_instance_valid(rig) and rig.has_method("camera"):
		var camera := rig.call("camera") as Camera3D
		if camera != null and is_instance_valid(camera):
			return camera
	return null


func _find_input_router() -> Node:
	for node in _all_nodes():
		if node.name == "InputRouter" and "move_enabled" in node \
				and "gameplay_actions_enabled" in node:
			return node
	return null


func _find_hud() -> CanvasLayer:
	for node in _all_nodes():
		if node.name == "Hud" and node is CanvasLayer:
			return node as CanvasLayer
	return null


## Resolution order: absolute path, then relative to the current scene, then
## relative to the tree root, then a recursive search for the leaf name.
## The last step is what lets a fixture scene (or a script-mode test with no
## current scene) address markers by their unique name.
func _resolve_node3d(path_string: String) -> Node3D:
	if path_string.strip_edges() == "":
		return null
	var path := NodePath(path_string)
	var found: Node = null
	if path.is_absolute():
		found = get_node_or_null(path)
	if found == null:
		var scene := get_tree().current_scene
		if scene != null:
			found = scene.get_node_or_null(path)
	if found == null:
		found = get_tree().root.get_node_or_null(path)
	if found == null and path.get_name_count() > 0:
		var leaf := str(path.get_name(path.get_name_count() - 1))
		found = _search_root().find_child(leaf, true, false)
	return found as Node3D if found is Node3D else null


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
