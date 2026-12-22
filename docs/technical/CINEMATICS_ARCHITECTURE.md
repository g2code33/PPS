# Cinematics Architecture — real-time cutscenes

**Status:** Implemented · ADR-017 · Engine-run verification pending (see §8)
**Engine:** Godot 4.7.2-stable · GL Compatibility

PPS cutscenes are **real-time camera moves inside the already-loaded pharmacy
scene**. There is no `VideoStreamPlayer`, no pre-rendered `.ogv`/`.webm`, no
post-processing shader and no teleport to a second room — so a cutscene adds
exactly one `Camera3D` and zero shader compiles to a scene the Intel HD 520
already renders. Everything below runs within the existing pre-warmed scene.

---

## 1. Components

| Piece | Path | Role |
| --- | --- | --- |
| `CutsceneBeat` | `scripts/cinematics/cutscene_beat.gd` | One shot: duration, camera destination, FOV, ease, subtitle, audio cue. Data only. |
| `CutsceneSequence` | `scripts/cinematics/cutscene_sequence.gd` | Ordered beats + playback policy (`skippable`, `lock_player_input`, `hide_gameplay_hud`, entry/return blends). Data only. |
| `CutsceneManager` | `scripts/autoload/cutscene_manager.gd` | The autoload (ADR-017): playback state machine, input snapshot/lock/restore, its own `CutsceneCamera`, skip handling, audio-cue dispatch. |
| Cinematic overlay | `scenes/ui/cinematic_overlay.tscn` + `scripts/ui/cinematic_overlay.gd` | CanvasLayer at layer 9: animated letterbox bars, subtitle panel, `[Space / Esc] Skip` hint. Colours from `CinematicMenuStyle`, which mirrors `theme/tokens.tres`. |
| Sequences | `data/cinematics/*.tres` | `shift_intro`, `milestone_promotion`, `shift_end_summary`. Authored data, no code changes to add a shot. |
| Test | `tests/cinematics_test.gd` | Deterministic headless contract test (§8). |

## 2. Signal contracts

`CutsceneManager` emits (all consume-and-restore work happens **before**
`cutscene_finished`, so listeners observe a fully restored game):

| Signal | Payload | When |
| --- | --- | --- |
| `cutscene_started` | `sequence_id: String` | Playback accepted; lock applied, camera placed. |
| `beat_started` | `index: int, beat: CutsceneBeat` | Each beat begins (subtitle/audio/tween about to run). |
| `cutscene_finished` | `sequence_id: String, was_skipped: bool` | After restore. `was_skipped=true` also for a mid-playback scene-change abort — the sequence did not complete. |

Public API: `is_playing` / `current_sequence` (state),
`play_cutscene(sequence, context := {}) -> bool`, `play_sequence(...)`
(alias), `skip_cutscene()`, `is_cutscene_playing()`. `context` keys:
`"host"` (node whose `tree_exiting` aborts playback), `"first_beat_subtitle"`,
`"first_beat_speaker"` (per-play overrides; the `.tres` is never mutated).

Playing while a sequence is already active, or an invalid sequence (empty
id, no beats, non-positive beat duration), returns `false` with a warning and
no side effects.

## 3. How it hooks into the player camera

The manager owns a dedicated `Camera3D` child (`CutsceneCamera`). The player's
rig (`scripts/player/camera_rig.gd`) is **never written to**:

1. **Snapshot (read-only):** rig reference, player camera, `is_first_person`,
   `yaw`, `pitch`, `shoulder_side`, InputRouter flags, HUD visibility, mouse
   capture, previously-current camera.
2. **Enter:** the cutscene camera starts at the player's live transform
   (`enter_from_player_camera = true`, the default) or snapped onto beat 0
   (`false` — opening shots; the letterbox animation masks the cut), then
   `current = true`. Godot automatically de-currents the player camera.
3. **Beats:** each beat tweens `global_transform` (+ `fov` when authored) from
   the current pose to the beat pose over `beat.duration`, paced by a
   `SceneTreeTimer` of the same length. Timer pacing (not `Tween.finished`)
   is deliberate: killing a tween on skip cannot strand the playback
   coroutine — a generation token makes the stale wake-up return silently.
4. **Exit:** over `return_duration` the cutscene camera tweens back to the
   player's camera transform, then the snapshot is restored: HUD visibility,
   router flags, `player_camera.current = true`, `CameraRig.snap_to_target()`
   (re-snaps the rig to its own untouched yaw/pitch/perspective/boom — it does
   not restore anything from the snapshot because the rig was never changed),
   and mouse capture if it was captured before.

Result: **V (perspective), C (shoulder), R (reset), FOV and boom state are
exactly as they were when the cutscene started**, on every exit path.

## 4. Input lock, skip and the pause menu

While playing with `lock_player_input`, the manager sets the InputRouter's
`move_enabled`, `look_enabled` and `gameplay_actions_enabled` to false and
zeroes the body velocity — the same snapshot pattern `pause_menu.gd` and
prescription inspection use. Restore writes back the **snapshotted** values,
never hard-coded `true`, so a cutscene started underneath another modal
cannot un-park that modal's input.

Skip (`Space` or `Esc`, action `cutscene_skip`, plus gamepad button 7): the
manager's `_input` runs before `PlaySession._unhandled_input`, claims the
event and marks it handled, so **Esc skips instead of opening the pause
menu**. PlaySession additionally checks `is_playing` before routing Escape
(second line of defence), and `interaction (E)` / `patient_console (P)` are
blocked by the locked router flags. A 0.4 s hold-to-skip poll in `_process`
covers the case where GUI consumed the press event before `_input`. Skip
kills the tween, snaps the camera to the current beat's final pose, stops
speech (`/root/Speech`), restores control and emits
`cutscene_finished(id, true)`.

The overlay sits at CanvasLayer **9** — above HUD (5) and modal cards (8),
below Settings (10), Pause (11) and Results (12) — and every control is
`MOUSE_FILTER_IGNORE`; hidden while inactive.

## 5. Scenario lifecycle hooks (`scripts/gameplay/play_session.gd`)

PlaySession owns *when*; the manager owns *how*. The manager is resolved by
path (`/root/CutsceneManager`, the Speech precedent) so PlaySession still
parses in an editor session predating the autoload.

| Hook | Trigger | Sequence |
| --- | --- | --- |
| `play_intro_cutscene()` | Deferred at end of `PlaySession._ready`, after spawn resolution, unless `play_intro_cutscene_on_ready = false` | `shift_intro.tres` — entrance glide to the counter (5.2 s of beats), blend into the behind-counter third-person camera |
| `present_results(assessment)` | The end-of-shift entry a completed encounter calls | Sets context/assessment on `ResultsScreen`, plays `shift_end_summary.tres` (3.6 s pan), opens results on `cutscene_finished` (skip included). Falls back to opening immediately if no cutscene can play |
| `play_rank_promotion_cutscene(rank_name)` | **Hook only** — there is no runtime rank-progression service yet; levels are chosen difficulty. A future progression service calls this when a promotion is earned | `milestone_promotion.tres` (3.3 s push-in/orbit) with beat 0's subtitle overridden to name the rank |

Input-driving fixtures that instantiate `pharmacy_play.tscn` opt out of the
auto-intro with `play_intro_cutscene_on_ready = false` before adding the
scene to the tree (`tests/milestone_1a_test.gd`, `tests/visual_input_test.gd`,
`tests/interaction_test.gd`) — a shipped cutscene deliberately locks the
input those harnesses exercise.

## 6. Authoring a new sequence

1. In the editor (New Resource → `CutsceneSequence`) or by copying a file in
   `data/cinematics/`, set `sequence_id`, `display_title`, `source` (what
   scene/markers it was choreographed against — the §4.5 convention), policy
   flags and `return_duration`.
2. Add `CutsceneBeat` sub-resources in order. Fields:

   | Field | Meaning |
   | --- | --- |
   | `duration` | Seconds per beat; the camera move fills it. |
   | `camera_marker_path` | Destination Node3D (resolution order below). Empty = hold pose. |
   | `position_offset` | World offset from the marker. Pharmacy markers sit on the floor (y=0), so eye-height shots use e.g. `Vector3(0, 1.6, 0)`. |
   | `target_look_at_path` / `target_offset` | Optional look-at target (+ offset). Empty = marker orientation. |
   | `fov` | End-of-beat vertical FOV; `0` keeps current. |
   | `ease_type` | `LINEAR / IN_OUT / OUT / IN` (cubic except linear). |
   | `speaker_name` / `subtitle_text` | Overlay label + line. Empty text = bars only. |
   | `audio_cue_id` | AudioKit key from `scripts/audio/audio_kit.gd` (`STREAMS`), played once per beat. Unknown keys warn once, never block. |

3. **Path resolution order:** absolute `NodePath` → relative to the current
   scene root → relative to the tree root → recursive leaf-name search. The
   shipped sequences address the pharmacy's existing spawn markers
   (`Environment/Markers/PlayerSpawn_SP01` entrance, `SP02` counter queue,
   `SP03` behind counter) plus offsets — no new markers were needed, and no
   generated scene was edited.

Reduced motion (`UiSettings.reduced_motion()`): camera moves snap instead of
travelling, letterbox animates instantly; beat durations and subtitles are
unchanged.

## 7. Performance notes

One extra Camera3D (no render targets), one tween at a time, no shaders, no
asset imports, no scene loads. The player rig keeps its per-frame boom
sphere-cast during playback (it writes to a non-current camera) — removing
that work was considered and rejected: gating `CameraRig._process` would
risk stranding rig state, and one sphere-cast per frame is already the
shipped cost of standing still.

## 8. Verification

```bash
godot --headless --path . --script res://tests/cinematics_test.gd
godot --headless --path . res://scenes/tests/player_test_room.tscn --quit-after 900
godot --headless --path . --script res://tests/ui_test.gd
python3 tools/validate_assets.py
```

`cinematics_test.gd` builds a fixture from the **production** CameraRig and
InputRouter scripts and checks: autoload registration; shipped-sequence
shapes (intro 4–6 s, promotion 3–4 s, closing brief); overlay structure
(layer, mouse-ignore, subtitle/speaker, skip hint); lock during play with
beat advancement and signals; skip snapping to the beat pose; snapshot-exact
restore (including a pre-parked `look_enabled = false`); natural finish;
skip via the real `cutscene_skip` action; refusal of invalid/double plays;
idle skip as a no-op. It prints `CINEMATICS TESTS — N checks, M failed` and
quits non-zero on any failure.

**Status at implementation:** no Godot binary was available in the sandbox
(GitHub release assets redirect to an unallowlisted host — the same blocker
recorded at PROMPT 18), so the engine runs above are **not yet executed**.
What was verified in-sandbox: `gdlint` clean on all new/changed scripts,
`tools/player/check_gdscript_refs.py` PASS, `tools/validate_assets.py` PASS.
Run the three Godot commands on a machine with 4.7.2-stable before treating
the pipeline as engine-verified.
