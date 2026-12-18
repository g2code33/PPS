# J & J Pharmacy — Stage 2 greybox completion report

**Status:** Candidate complete for architectural review and player walkthrough; publication to `main` explicitly authorized by the user on 2026-12-18.
**Repository:** `g2code33/PPS`
**Base `main` / `origin/main`:** `425706c588bb2292fe8a0acba337006350ae38d6`
**Working branch:** `manus/jj-pharmacy-stage-2-greybox`
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf`, GL Compatibility, 1280 × 720 project viewport.
**Plan authority:** `tools/architecture/jj_pharmacy_plan.py` (unchanged).

## Summary

An isolated, walkable 18 × 14 m J & J candidate was generated from the Stage 1B plan and connected to the existing PPS player and camera rig. It contains the shell, zoning, openings, fixtures F01–F30, provisional doors and restricted D06 gate, plus an independent walkthrough/test host. The implementation adds no changes to the production pharmacy, its player/controller, `project.godot`, or the Stage 1B plan source.

The candidate was completed locally first. The user subsequently instructed **“PUSH TO MAIN”** on 2026-12-18. That instruction authorizes publishing this isolated Stage 2 candidate to `main`; it does not authorize a tag, release, or unrelated production redesign.

## A. Repository audit and isolation

The pre-build audit is recorded in [`JJ_PHARMACY_STAGE2_REPOSITORY_AUDIT.md`](JJ_PHARMACY_STAGE2_REPOSITORY_AUDIT.md). The base commit was checked against `origin/main`; both resolved to `425706c588bb2292fe8a0acba337006350ae38d6`. The audit inspected the Godot project/render setup, production environment and game composition, existing player/controller/camera, interactions/openables, patient actor, Stage 1B plan and geometry validator, fixture/opening schedules, and existing player test room.

The candidate uses a separate environment scene and host scene under `scenes/candidates/`, with its own scripts and harness. It instances the existing `scenes/player/player.tscn`; candidate-only world bounds and D06 authorization are applied in the candidate host. The production main scene, approximately 10 × 7 m pharmacy and production scripts are untouched.

Stage 1B coordinates are adapted with Godot `(DCS X − 9, DCS Z, 7 − DCS Y)`. The candidate interior is 18 × 14 m (252 m²) with a 4 m clear-height target. All 30 fixture IDs and six scheduled doors/openings are represented.

## B. Implementation files

New implementation files:

- `tools/architecture/build_jj_pharmacy_greybox.py` — candidate-only generator; reads the authoritative plan and writes only the candidate scenes.
- `scenes/candidates/jj_pharmacy_stage2_environment.tscn` — generated shell, zones, openings, fixture envelopes/collision and candidate gate.
- `scenes/candidates/jj_pharmacy_stage2_greybox.tscn` — standalone walkthrough/test entry using the existing PPS player.
- `scripts/candidates/jj_pharmacy_access_gate.gd` — candidate-only authorization layered on the existing `Openable` interaction contract.
- `scripts/candidates/jj_pharmacy_greybox_director.gd` — candidate HUD, ceiling toggle, evidence capture and optional performance sampler.
- `tests/jj_pharmacy_stage2_test.gd` — separate geometry/scene and real-player movement checks.
- `docs/design/JJ_PHARMACY_STAGE2_REPOSITORY_AUDIT.md` — pre-build audit and documented pre-implementation conflicts.
- `docs/design/JJ_PHARMACY_STAGE2_COMPLETION_REPORT.md` — this report.

The existing Stage 1B Python plan, production pharmacy scene, player/controller, patient code, and `project.godot` were not edited.

## C. Visual evidence and walkthrough

Ten 1280 × 720 PNGs are actual Godot captures from the candidate scene, not generated mockups. The exterior, entry, retail, gondola, counter, staff route and overhead captures use the in-scene evidence camera. Counselling, stockroom and cold-chain are high-angle orthographic captures to make the small room footprints and their placeholder fixtures visible; those three views are architectural evidence, not gameplay-camera screenshots.

- [01 — Exterior entrance](evidence/jj_pharmacy_stage2/01-exterior-entrance.png)
- [02 — Main entrance view](evidence/jj_pharmacy_stage2/02-entry-view.png)
- [03 — Wide retail](evidence/jj_pharmacy_stage2/03-wide-retail.png)
- [04 — Between gondolas](evidence/jj_pharmacy_stage2/04-between-gondolas.png)
- [05 — Dispensing counter](evidence/jj_pharmacy_stage2/05-dispensing-counter.png)
- [06 — Counselling room, high-angle](evidence/jj_pharmacy_stage2/06-counselling.png)
- [07 — Stockroom, high-angle](evidence/jj_pharmacy_stage2/07-stockroom.png)
- [08 — Cold-chain area, high-angle](evidence/jj_pharmacy_stage2/08-cold-chain.png)
- [09 — Staff circulation](evidence/jj_pharmacy_stage2/09-staff-circulation.png)
- [10 — Overall overhead](evidence/jj_pharmacy_stage2/10-overall-overhead.png)

Launch the candidate in Godot from the repository root:

```sh
godot --path . res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn
```

Walkthrough controls: **WASD** move, mouse look, **V** toggle first-/third-person, **E** interact with the authorized D06 candidate gate, and **F8** toggle the ceiling. The environment remains isolated; launching this scene does not enter the production pharmacy.

## D. Validation results (kept distinct)

### Stage 1B geometry validator

Command: `python3 tools/architecture/validate_jj_pharmacy_plan.py`
Result: **23 checks, 0 failures, 3 warnings**. The warnings remain the plan's unresolved accessibility/clearance dimensions and turning/door-sweep questions, and the fact that plan-level connectivity does not prove runtime paths. The validator output is not a compliance conclusion.

### Candidate scene load

Command: `godot --headless --path . res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn --quit-after 3`
Result: process exited successfully; candidate scene loaded. The measured command wall time was **0.478 s** for project startup, scene load and three headless frames with the existing local import cache. This is not a cold import benchmark or an isolated scene-initialization measurement. Godot also emitted an existing-resource Unicode decoding warning (`Invalid UTF-8 leading byte (b7)`); it did not prevent loading or capture.

### Candidate geometry/access/player movement harness

Command: `godot --headless --path . res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn -- --test`
Result: **62 checks, 0 failures**. Coverage includes source dimensions, required fixtures/openings, fixture collision, a capsule-clear entrance spine, D06 denial for an unauthorized actor and open/close for the authorized PPS player, public movement routes to three retail aisles/counter/counselling, authorized D06 traversal, staff movement to the D04 approach and a capsule approach to the F23 vicinity, and CameraRig first-/third-person toggling.

The counselling and staff results are movement demonstrations for this one instantiated player under deterministic test waypoints. The F23 check proves only approach to the placeholder. Its service clearance and door sweep remain explicitly unverified.

### NPC navigation

**Not demonstrated / incomplete.** The candidate does not claim a baked navigation mesh, runtime pathfinding, obstacle avoidance, multiple-agent circulation, queues, stuck recovery or deadlock testing. The existing PPS patient actor is direct-waypoint steering, not obstacle pathfinding. The Stage 1B validator's static connectivity checks and the player movement harness are not NPC navigation evidence.

### Performance

Measured using the optional `--perf` sampler in the walkthrough host: 120 warm-up frames followed by 600 measured frames. Configuration: Godot 4.7.2, GL Compatibility, 1280 × 720, Xvfb on this sandbox, Mesa 25.2.8 software renderer **llvmpipe (LLVM 20.1.2, 128 bits)**, V-Sync unavailable, audio falling back to the dummy driver.

- Average: **21.39 FPS**, **46.75 ms/frame**.
- Sampled frame-time range: **44.02–51.23 ms** (about **19.52–22.72 FPS**).
- Godot static-memory monitor: **44,757,705 bytes**; object count **2,291**, node count **462**.
- Last sampled frame: **166 draw calls**, **21,575 primitives**, **239 render objects**.

These numbers describe the software-rendered sandbox capture environment only. They do **not** estimate performance on the target Intel HD 520 machine. No target-device FPS, process RSS, cold import duration or navigation performance was measured. The llvmpipe frame rate is not an acceptable substitute for hardware validation; test on the target device before a performance sign-off. If it is slow there, profile mesh/material batching and draw-call contributors while preserving the approved dimensions.

## E. Outstanding architectural and technical issues

1. **Counselling edge and approach (C-01):** Stage 1B omits the room's retail-side partition and places D03 behind a 0.35 m gap between wall and F11, narrower than the 0.60 m player capsule. The candidate provisionally closes that edge and shortens F11's west end to DCS X=5.75 to create a 0.90 m approach. This is candidate-only and requires pharmacist/architect review; it does not amend Stage 1B.
2. **D06/counter conflict (C-02):** the 1.20 m D06 staff portal overlaps the continuous Stage 1B F11 counter. The candidate provisionally splits F11 around D06 and marks four nominal bays, with an authorized sliding gate. This is an evaluative interpretation, not a final security/casework solution.
3. **F23 refrigerator:** door sweep, service access and broader clearance are not verified. The test reaches only a south-side approach point.
4. **Other doors/operations:** D02/D03/D05 leaf, swing/parking or hardware assumptions, receiving landing, stock cart turns, washroom turning/transfer and accessible approaches remain provisional or unresolved. No accessibility, fire-safety, building-code, pharmacy licensing or Ghanaian regulatory compliance is claimed.
5. **NPC pathfinding:** not implemented or tested, as specified above.
6. **Greybox fidelity:** this is architectural placeholder geometry, not final art, stocked shelving, detailed products or finished casework.

## F. Production safety and Git state

Before the user's publication instruction, the branch was `manus/jj-pharmacy-stage-2-greybox` at the audited base plus new Stage 2 candidate/document/evidence files. The user then explicitly authorized pushing Stage 2 to `main`. The published change is limited to those new candidate, documentation, test and evidence files; no tracked production file, `project.godot`, or Stage 1B plan source was modified. Incidental, unrelated generated sidecars were removed. No separate tag or release was requested.

## G. Recommendation

- **Architectural review:** ready as a provisional spatial candidate, with C-01/C-02 and other unresolved decisions made explicit.
- **Player walkthrough:** ready; use the standalone launch command above and inspect both camera modes.
- **NPC testing:** not ready to claim or sign off; implement and demonstrate actual pathfinding/avoidance in a future isolated step.
- **Detailed 3D art production:** defer until the counselling approach, D06/F11 interface, F23 access, and other operational clearances receive review.
- **Hardware performance sign-off:** pending a run on the specified Intel HD 520 target; sandbox llvmpipe results do not substitute.
