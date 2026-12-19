# J & J Pharmacy Stage 2 — Repository audit and pre-build decisions

**Audit date:** 2026-12-17
**Repository:** `g2code33/PPS`
**Starting `main` / `origin/main`:** `425706c588bb2292fe8a0acba337006350ae38d6`
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf`
**Work branch:** `manus/jj-pharmacy-stage-2-greybox` (local, created from the clean Stage 1B `main`)
**Scope:** read-only repository/design audit and recorded decisions before Stage 2 code. No production asset, source or scene was edited during the audit.

## 1. Project and production architecture

`project.godot` identifies PPS — The Practice as a Godot 4.7 project using the GL Compatibility renderer. The viewport is 1280 × 720; 3D MSAA and screen-space AA are disabled. The project notes an Intel HD 520 integrated-GPU baseline, so Stage 2 should use shared opaque materials, simple box collision, limited shadow-casting lights and no costly post-processing. The audit established these settings, not target-device frame-rate or memory results.

The production pharmacy is assembled through `scenes/gameplay/pharmacy_play.tscn`, which instances `scenes/environment/pharmacy_environment.tscn` and the existing `scenes/player/player.tscn`, then adds gameplay/session, patient, interaction, medicine, UI and audio systems. The production environment uses existing static, furniture, props and stock GLB scenes. `tools/environment/build_environment_godot.py` regenerates production outputs and writes `scenes/environment/pharmacy_environment.tscn`; it is explicitly out of scope for Stage 2.

The production pharmacy uses the earlier approximately 10 × 7 m environment and its room-centred Godot coordinates. Its documented source conversion in `tools/environment/build_environment_godot.py` is DCS metres to Godot `(x - 5, z-up, 3.5 - y)`. That conversion is not suitable for an 18 × 14 m candidate without an independent origin offset.

## 2. Existing player, cameras, interactions and NPCs

The existing player scene is compositional: `scripts/player/player.gd` wires `scripts/player/input_router.gd`, `scripts/player/player_controller.gd`, and `scripts/player/camera_rig.gd`, plus the existing visual and interaction system. The controller is a `CharacterBody3D` with a 0.30 m radius / 1.70 m high capsule, camera-relative movement, indoor walk/run, collision movement and exported rectangular bounds. The rig supports first-/third-person toggling, shoulder swap, zoom and a sphere-cast camera boom against World collision. The reusable interaction contract is `scripts/interaction/interactable.gd`; `scripts/interaction/openable.gd` provides hinged/sliding openables, and the player’s sensor discovers interactables on the Interactable collision layer.

The current patient actor (`scripts/patient/patient_actor.gd`) moves directly toward a waypoint and has no obstacle pathfinding or local avoidance. `scripts/patient/patient_spawner.gd` stages deterministic scenario patients in the existing gameplay composition; it consumes existing environment markers and must not be wired into the Stage 2 scene unless its marker and workflow contract is deliberately adapted. Declarative rectangles in `resources/environment/nav_regions.tres` and the `NavigationRegion3D` nodes in the production scene are not, by themselves, proof of a baked/runtime navigation path.

## 3. Current baseline evidence

Before Stage 2 edits, `godot --headless --path . res://scenes/tests/player_test_room.tscn --quit-after 600` completed with **40 checks, 0 failed**, including actual capsule movement/collision, eight selected production passages, camera modes/collision, controller input and UI scrim checks. Godot printed resource-leak shutdown warnings after the test; its process exit code was 0. This baseline covers the existing small-room player setup only, not the new 18 × 14 m candidate.

`python3 tools/architecture/validate_jj_pharmacy_plan.py` completed with **23 checks, 0 failures and 3 warnings**. It confirms static plan facts; it does not check the conflicts below, in-engine clearance, runtime navigation, NPC movement, professional compliance or accessibility.

## 4. Authoritative Stage 1B inputs retained

The Stage 2 build reads `tools/architecture/jj_pharmacy_plan.py` as the plan authority. It specifies an 18.00 × 14.00 m interior (252 m²), 4.00 m clear-height target, six planning zones, 30 semantic fixtures F01–F30, openings O01–O02 and D01–D06, fixture access/orientation, and circulation intent. The existing SVG and design documents are useful cross-checks, but do not replace that source. All sizes remain conceptual and subject to professional review.

The design documents already qualify the washroom, door sweeps, accessibility, work flow and complete staff route as unresolved. The Stage 2 scene will keep these as visibly provisional geometry; neither plan validation nor game testing will be described as architectural, fire, accessibility, pharmacy-licensing or building-code compliance.

## 5. Genuine plan-to-build conflicts and provisional candidate resolutions

The following conflicts were found by comparing the actual source, generator partition lines, schedules and capsule size. They are recorded before implementing any correction. The authoritative Stage 1B plan and production files will not be edited to hide them.

### C-01 — Counselling enclosure and public approach

The Stage 1B SVG/generator draws partitions around the counselling room’s east side but does not close its retail-facing south edge at `y=8.25`. In addition, D03 is on the room’s east partition at `x=4.80`, while F11 begins at `x=5.15`; the resulting 0.35 m strip between the wall and the continuous counter is narrower than the player capsule diameter (0.60 m). A continuous counter therefore obstructs a capsule-sized customer approach from the public retail/queue side to D03, and the room is not fully enclosed in the drawn partition layout.

**Provisional Stage 2 treatment:** keep Z04 and D03 at their authoritative locations; add a clearly identified concept partition across the missing south edge of Z04, leaving D03 as its single customer access. Shorten the counter’s west end to create a candidate 0.90 m approach beside it, and mark that counter adjustment for pharmacist/architect review. Do not alter the plan source or claim this is the approved final architectural solution.

### C-02 — D06 controlled staff portal intersects the continuous counter

D06 is listed as a 1.20 m staff gate at the dispensing boundary (the SVG places it at the north/back edge of F11). F11 is a continuous 9.70 m counter occupying `x=5.15..14.85`, `y=8.50..9.15`; the remaining gap north of the counter to the zone line is only 0.30 m. A 0.30 m passage cannot pass the player’s 0.60 m capsule, and the D06 span overlaps the counter’s X range. The static validator does not test this door-to-counter conflict or an engine-scale route through it.

**Provisional Stage 2 treatment:** represent D06 as an access-controlled 1.20 m opening through the service boundary by splitting the visual/collision counter at the D06 span and maintaining four nominal service bays on the two counter runs. The gate will be visibly marked, closed/locked to public test actors, and usable by the authorized walkthrough player via the existing interactable/openable contract. This is a candidate-only interpretation, not a change to the Stage 1B source or a resolved security design.

### C-03 — Plan narrative versus operational claims

D03/D04/D05 operations remain provisional. The receiving-door exterior landing, refrigerator service sweep, WC turning/transfer and full staff route still lack authoritative swept-volume/clearance data. The Stage 2 geometry will show assumptions and test only the conditions that can be represented; missing evidence stays marked incomplete.

## 6. Isolation and implementation boundary

Build a separate J & J environment candidate and a dedicated walkthrough/test entry under the existing `scenes/tests/` convention. Reuse the existing player scene/controller and interaction contract, configuring candidate-specific bounds/spawn without modifying those production scenes. Generate the environment from the authoritative Python plan through a new candidate-only generator. Do not run the production environment generator as part of this milestone. Do not change `project.godot`’s main scene or replace the 10 × 7 m playable pharmacy.

The candidate’s DCS conversion will be one explicit adapter: world X = DCS X − 9; world Y = DCS Z; world Z = 7 − DCS Y. This centres the 18 × 14 m interior while keeping the street frontage at positive Godot Z, consistent with the existing player’s forward convention.

The isolated test entry will prove scene/resource loading, source-derived dimensions and required IDs, real player capsule collisions/selected routes, and both camera modes where automated checks permit. NPC route tests must be reported separately. If the existing NPC’s direct-waypoint controller cannot safely cover new obstacles, implement only a deterministic Stage 2 test harness and label pathfinding, avoidance, multi-agent flow and recovery incomplete rather than claiming them.

## 7. Files inspected

- `project.godot`
- `tools/architecture/jj_pharmacy_plan.py`
- `tools/architecture/generate_jj_pharmacy_plan.py`
- `tools/architecture/validate_jj_pharmacy_plan.py`
- `docs/design/JJ_PHARMACY_STAGE1B_ARCHITECTURAL_DESIGN.md`
- `docs/design/JJ_PHARMACY_STAGE1B_CIRCULATION_ACCESS_NAVIGATION.md`
- `docs/design/JJ_PHARMACY_STAGE1B_GEOMETRY_VALIDATION.md`
- `docs/design/JJ_PHARMACY_FIXTURE_SCHEDULE.md`
- `docs/design/JJ_PHARMACY_OPENING_SCHEDULE.md`
- `docs/design/JJ_PHARMACY_STAGE1_AUDIT_BLUEPRINT.md`
- `scenes/environment/pharmacy_environment.tscn`
- `scenes/gameplay/pharmacy_play.tscn`
- `scenes/player/player.tscn`
- `scripts/player/player.gd`, `player_controller.gd`, `camera_rig.gd`
- `scripts/interaction/interactable.gd`, `openable.gd`, `interaction_sensor.gd`
- `scripts/patient/patient_actor.gd`, `patient_spawner.gd`
- `tools/environment/build_environment_godot.py`
- `tests/player_walk_test.gd` and `scenes/tests/player_test_room.tscn`
