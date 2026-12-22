# PPS gameplay and player experience repository audit

**Audit date:** 2026-12-19
**Repository:** `g2code33/PPS`
**Branch and revision:** `main` at `937e5dc` (`Add new game mode and career slot flow`)
**Audit mode:** Read-only source review plus documented headless validation. No commit or push was made.

## Assessment

The repository has a well-separated player foundation and meaningful automated coverage. Godot 4.7.2 opened and imported the project successfully. The documented player and interaction test rooms passed, as did the player-reference, rig, interaction, and Pharmacy 01 environment validators.

The main gameplay risks lie beyond basic movement: NPC steering does not pathfind around obstacles; Pharmacy 02 and 03 do not share the Pharmacy 01 patient-spawner contract; interaction targeting has no occlusion check; an exposed reach-scale setting is not applied; and equipment can publish a reading after being turned off during a measurement cycle. Camera reset and input-lock semantics also do not match what the configured actions or flag names imply.

## Repository and scope

The audit used the latest `main` checkout available during the session. The initial working tree was clean. The repository contains 1,893 tracked files, including 313 GDScripts and 46 scenes. Godot reports version `4.7.2.stable.official.ed1daf0bf`.

Reviewed areas included the player assembly, movement controller, camera rig, input router, player and test-room scenes, interaction framework, interaction test, patient movement and spawning, environment entry scenes, project settings, player and interaction documentation, and relevant static validators.

## Findings

### P1 — Equipment can complete a measurement while powered off

`Equipment` continues decrementing `_cycle_remaining` and publishes `has_reading = true` when the cycle ends. Its power-off action clears the visible reading but does not cancel the pending cycle. Turning an instrument off mid-cycle can therefore cause a new reading to appear while it is off. See `scripts/interaction/equipment.gd:49–57, 114–128`.

**Recommended next step:** cancel or invalidate the active cycle when power turns off, and add a test that powers off mid-cycle and confirms no reading is produced.

### P1 — NPC movement follows direct waypoint steering, not obstacle-aware paths

`PatientActor` uses direct-line steering rather than navigation/pathfinding. Its documented waiting-to-counter route works only while the route remains an open zone without intervening obstacles. A fixture, closed door, angled partition, or congestion can block a patient. The NPC collision mask also intentionally avoids blocking the player. See `scripts/patient/patient_actor.gd:21–27, 78–81`; waypoint provision is in `scripts/patient/patient_spawner.gd:43–58, 243–248`.

The `resources/environment/nav_regions.tres` file describes navigation regions and links, but the audit found it represented as data rather than runtime navigation regions/navmeshes. One clinical-to-rear transition is marked `kind: none` (`resources/environment/nav_regions.tres:4–46`).

**Recommended next step:** establish a real navigation contract with the environment owner and test patient routes with physical obstacles in each supported environment.

### P2 — Pharmacy-specific scene contracts prevent drop-in compatibility

`scenes/gameplay/pharmacy_play.tscn` integrates the generic environment, player, and patient spawner. That spawner expects specific `Environment/Markers` names and locations. Pharmacy 02 and Pharmacy 03 have independent entry and environment scenes and do not instance this patient spawner. Pharmacy 02 also overrides player bounds and spawn configuration; Pharmacy 03 has a separate collider layout. See `scenes/gameplay/pharmacy_play.tscn:840–849`, `scenes/pharmacy_02/pharmacy_02_entry.tscn:3–14`, `scripts/pharmacy_02/pharmacy_02_director.gd:27–39, 46–100`, `scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn:3–15`, and `scenes/pharmacy_03/kronum_community_pharmacy_environment.tscn:7–61`.

Spawn behavior also has brittle fallback behavior. The patient spawner can fall back to world origin or `(0,0,4)` when expected markers are absent, which can silently place an actor outside the intended staging area. See `scripts/patient/patient_spawner.gd:83–86, 128–132`.

**Recommended next step:** define and validate a shared environment marker/spawn contract. Add one automated contract test per pharmacy that checks named markers, spawn clearance, bounds, and viable patient routes.

### P2 — Interaction selection has no line-of-sight test

The sensor ranks candidates by distance and aim, but does not test whether geometry blocks the view. Objects behind a wall or partition may remain targetable after layout changes. See `scripts/interaction/interaction_sensor.gd:176–204, 206–249`. The technical and production docs acknowledge the limitation (`docs/technical/INTERACTION_SYSTEM.md:89–94`; `docs/production/INTERACTION_PRODUCTION_REPORT.md:167–170`).

The interaction test's wall-related assertion only checks that a particular gondola is not currently selected from one spawn. It does not establish an in-range target through an intervening wall. See `tests/interaction_test.gd:316–336`.

**Recommended next step:** add a camera-to-target visibility query and a test with a known in-range target behind an explicit blocking wall.

### P2 — `reach_scale` is an exported setting with no effect

`InteractionSystem` exports `reach_scale`, but the activation path does not apply it. The sensor compares against each object's `interact_range` without using that setting. See `scripts/interaction/interaction_system.gd:38–45, 106–137` and `scripts/interaction/interaction_sensor.gd:206–223`.

**Recommended next step:** either apply the multiplier in target scoring/range checks or remove the unused option and its implied accessibility contract.

### P2 — Camera reset is mapped but not implemented; `C` also has duplicate actions

`project.godot:107–110` maps `C` to `camera_shoulder`, and `project.godot:142–146` also maps `C` to `camera_reset`. The input router handles shoulder swapping but has no camera-reset consumer. `CameraRig` exposes no reset method. As shipped, reset does nothing and the shared key has ambiguous intent. See `scripts/player/input_router.gd:82–103`.

**Recommended next step:** decide whether `C` should reset or swap shoulders, remove the duplicate mapping, and test the resulting action.

### P2 — Movement bounds are clamped before the physics move

The controller applies the bounds clamp before `move_and_slide()`. A sufficiently large physics delta or velocity can move the body outside the envelope after that clamp and until the next tick. This does not match the nearby comment claiming the clamp cannot be tunnelled at low frame rates. See `scripts/player/player_controller.gd:96–102, 262–277`.

**Recommended next step:** add an extreme-delta boundary test and clamp or resolve post-move displacement without teleporting the character through colliders.

### P2 — Input enable flags do not suppress all gameplay actions

`move_enabled` and `look_enabled` gate movement and look, but `_unhandled_input` continues emitting perspective, shoulder, zoom, carry, and interaction intents. See `scripts/player/input_router.gd:72–74, 82–115, 126–136`.

If UI, dialogue, or a cutscene relies on these flags as a complete gameplay lock, non-movement actions remain active. The contract needs to be clarified or a separate action-suppression mechanism needs to be wired and tested.

### P3 — Locking an open object removes its close action

When an openable object is locked, its offered actions include Inspect and a disabled Open action regardless of its current state. If it is locked while already open, no Close action is offered. See `scripts/interaction/openable.gd:94–105`.

**Recommended next step:** separate permission to open from permission to close and test locking while open.

### P3 — Player-control documentation is out of sync with implementation

The technical control document lists movement speeds and acceleration/turn values that do not match the controller and player scene defaults. It also describes `Input.get_vector`, while the router uses `Input.get_axis`. Compare `docs/technical/PLAYER_CONTROL.md:46–50, 139` with `scripts/player/player_controller.gd:19–26` and `scripts/player/input_router.gd:132–135`.

**Recommended next step:** update the specification or centralize tunables so the documented values stay linked to the implementation.

### P3 — Camera-clearance language overstates the guarantee

The camera boom collision code enforces a minimum boom length of 0.35 m even when a collision cast reports a nearer obstruction. The technical document notes this tradeoff, but test/report wording can be read as a global guarantee that the camera never intersects geometry. See `scripts/player/camera_rig.gd:179–188`, `docs/technical/PLAYER_CONTROL.md:115–117`, and `tests/player_walk_test.gd:179–200`.

**Recommended next step:** describe the guarantee as coverage of selected test cases and add close-wall/head-clearance cases if absolute non-clipping is required.

## Architecture strengths

- Player assembly, input intent routing, physical movement, camera behavior, visual animation, and interaction are separated into distinct components. `player.gd` wires their references and signals centrally.
- Movement uses camera-yaw-relative direction, normalizes diagonal input, and applies bounded acceleration/deceleration. The body yaw is independent of camera yaw.
- Third-person camera collision uses a sphere cast against the world layer and excludes the player capsule.
- The player test suite exercises actual scene physics and currently covers spawn clearance, passages, counter collision, bounds, perspective, camera boom, shoulder swap, zoom, animation, keyboard directions, mouse look, walking pace, sprint pace, and modal scrims.
- Interaction code has a reusable action contract, signals success/failure, and separates target selection from action dispatch. The static interaction validator checks generated scene values, collision layers, asset nodes, and duplicate direct input consumers.
- Clinical and simulated measurement boundaries are explicit in interaction code. The equipment implementation avoids fabricating clinical values, and medicine leaflet content checks teachability conditions.

## Validation performed

| Check | Result | Notes |
|---|---|---|
| `godot --headless --path . --editor --quit` | Exit 0 | Editor opened and imported assets. First import generated local `.import` outputs; these were removed/restored after tests. |
| `godot --headless --path . --quit-after 600 res://scenes/tests/player_test_room.tscn` | PASS | Player walk test: 56 checks, 0 failed. |
| `godot --headless --path . --quit-after 600 res://scenes/tests/interaction_test_room.tscn` | PASS | Interaction test: 36 passed, 0 failures. It emitted a patient-model/demographic mismatch warning while staging a female scenario with the adult-male model. |
| `python3 tools/player/check_gdscript_refs.py` | PASS | 66 scripts, 0 errors. |
| `python3 tools/player/validate_player_rig.py` | PASS | 27 groups and 8 passages; 0 errors, 0 warnings. |
| `python3 tools/interaction/validate_interaction.py` | PASS | 130 GLB nodes and 25 instances resolved; 0 errors. |
| `python3 tools/environment/verify_environment.py` | PASS | 351 footprint pairs and 9 corridors checked; 0 errors, 0 warnings. |

An initial attempt invoked the player test with `--script` rather than its documented test-room scene. It was interrupted and is not counted as a test. All reported behavioral results above come from the documented scene-based invocations.

## Gaps and next priorities

- No actual visual gameplay testing was performed. This audit did not verify subjective feel, animation quality by eye, controller operation on physical hardware, or performance on the HP EliteBook 840 G3 target.
- The automated player room covers Pharmacy 01 geometry, not the full Pharmacy 02/03 player-and-patient combinations.
- The interaction suite has no equipment mid-cycle power-off test, no true line-of-sight test, no real controller-device coverage, and limited navigation-based interaction coverage.
- Controller and accessibility behavior, menu/dialogue action suppression, extreme-delta movement, and door/furniture avoidance for patients need explicit behavioral tests.
- Patient content availability is limited: the spawner documents seven of eight cast members as unexported and reports incompatible patient IDs rather than substituting them. See `scripts/patient/patient_spawner.gd:135–145, 201–207`, `docs/production/PATIENT_PRODUCTION_REPORT.md:68–76, 108–115`, and `docs/production/QA_TEST_REPORT.md:173–180`.

Recommended order: fix the equipment-cycle state leak and action-routing contract; resolve camera reset binding and interaction visibility/range semantics; establish cross-environment spawn/navigation contracts; then expand behavioral testing and conduct visual playtests on target hardware.

## Final repository state

The checkout was initially clean. Godot import outputs produced during validation were reverted or removed. The only current untracked file is this audit report; no tracked source files were changed. Nothing was committed or pushed.


---

## Post-remediation update — 2026-12-20

The findings and repository-state statements above describe the **historical audit
baseline** (`937e5dc`), not the current tree. The remediation was completed on the
refreshed `main` baseline `1c370a9da1db21e0c76c64da5aa3e7253648466c`; the source
findings below were rechecked against that checkout. This addendum supersedes the
baseline's old validation counts and final-state paragraph.

### Findings disposition and retained boundaries

- **Addressed in this milestone:** equipment power-off cancels a pending cycle and
  clears its reading; subsequent completed-cycle readings require an explicit
  `Take a reading`; `reach_scale` clamps to 0.25–4.0 and scales both authored reach
  and detector volume, with activation/pickup revalidation; world-layer occlusion
  is checked and a partition test rejects a blocked target; camera reset is on R
  and distinct from C shoulder swap; modal UI locks/restores gameplay actions;
  extreme movement bounds are clamped after displacement; a locked-open object
  retains a Close action; patient-spawner required waiting/counter marker
  validation is explicit. Measurement values and clinical interpretation were
  not changed.
- **Not addressed or claimed:** patient steering remains direct waypoint movement,
  not obstacle-aware navigation. No full clinical, content, visual, performance,
  export, or device validation was performed. Seat movement/camera wiring,
  mobile controls, hardware-controller coverage and human assessment remain outside
  this evidence.
- **Scope/ownership:** these changes concern gameplay/player input, camera,
  physical interaction mechanics, equipment cycle mechanics and automated tests.
  No approval was obtained to alter clinical rules or measurement meaning, and no
  such changes were made. The adult-male patient model warning remains unresolved;
  selecting/providing a correct demographic asset is a content-owner dependency.

### Final automated evidence

All commands below ran on Godot 4.7.2 (`ed1daf0bf`) after the editor import cache
was rebuilt. Each reported exit code is 0.

| Command / scope | Result |
|---|---|
| `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path . --quit-after 5000 res://scenes/tests/interaction_test_room.tscn` | 54 passed, 0 failed; patient-model mismatch and room-default scenario warnings |
| `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path . --quit-after 600 res://scenes/tests/player_test_room.tscn` | 64 checks, 0 failed; shoulder transition +0.41 m to −0.42 m, position unchanged |
| `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path . --script tests/four_pharmacy_runtime_smoke_test.gd` | 41 checks, 0 failed; four entry scenes instantiate with shared Player/CameraRig and collision/world geometry, plus limited patient/results presence checks |
| `python3 tools/player/validate_player_rig.py` | 27 groups; 0 errors, 0 warnings |
| `python3 tools/player/check_gdscript_refs.py` | 66 scripts; 0 errors |
| `python3 tools/interaction/validate_interaction.py` | PASS; 0 errors |
| `python3 tools/environment/verify_environment.py` | PASS; 0 errors, 0 warnings |

The player test's headless look check verifies queued input intent reaches camera
rotation; it does **not** simulate a captured desktop OS pointer. Player and
pharmacy smoke logs also report four leaked ObjectDB instances and two resources
still in use at process exit. These teardown warnings did not fail assertions but
remain cleanup items; no visual test was performed.

### Pharmacy-specific compatibility evidence and limitations

| Pharmacy / tested entry | Automated evidence | Not established |
|---|---|---|
| DADMUM — `scenes/gameplay/pharmacy_play.tscn` | Scene/root, shared Environment and Player/CameraRig, collision/world geometry, patient subsystem and results surface present | Full gameplay, patient route viability, clinical correctness, visual quality |
| J&J greybox — `scenes/candidates/jj_pharmacy_stage2_greybox.tscn` | Scene/root, shared Environment and Player/CameraRig, collision/world geometry, entry playable body present | Patient/results workflow equivalence and full gameplay |
| Adom — `scenes/pharmacy_02/pharmacy_02_entry.tscn` | Scene/root, shared Environment and Player/CameraRig, collision/world geometry, entry playable body present | DADMUM marker contract, complete encounter/results workflow, full gameplay |
| Kronum — `scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn` | Scene/root, shared Environment and Player/CameraRig, collision/world geometry, entry playable body present | DADMUM marker contract, complete encounter/results workflow, full gameplay |

This 41-check smoke is a scene/resource-presence check, not four end-to-end
playthroughs; it does not prove obstacle-aware NPC navigation, full pharmacy
compatibility, clinical correctness, geometry quality, or export readiness.

### Repository/push state

Immediately before validation, `git fetch origin main` confirmed local `main` and
`origin/main` both at `1c370a9da1db21e0c76c64da5aa3e7253648466c`. The original
pre-refresh worktree remains preserved in `stash@{0}`. Regenerated `.import`
metadata and generated validator JSON are excluded from the milestone changes;
an unrelated generated untracked `.uid` file is left untouched.
