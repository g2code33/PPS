# Four-pharmacy production-lineup standardization

**Status:** shared entry contract and scene-path promotion implemented; Godot import, runtime collision, interaction reachability and player-camera clearance are **not verified in this workspace**.

This is an authored/static change set, not a gameplay acceptance sign-off. It does not change Environment 01's approved 10 × 7 × 3.2 m dimensions, the J & J plan, or any GLB. It distinguishes inspect-only anchors from real dispensing, stock, access-control or clinical workflows.

## 1. Shared entry contract

`scenes/gameplay/pharmacy_play.tscn`, Adom's entry, Kronum's entry and the new J & J production entry each expose a child `PharmacyDirector` using `scripts/environment/pharmacy_environment_director.gd`. The director publishes root metadata (`pharmacy_id`, `pharmacy_name`, contract version, default spawn and semantic zone IDs) and the common methods:

- `get_spawn_marker(spawn_id)`
- `get_patient_spawn_markers()` and `get_patient_spawn_marker(spawn_id)`
- `get_zone_ids()`
- `get_interaction_anchors()`
- `spawn_player(spawn_id)`
- `get_entry_scene_path(target_id)` and `transition_to_pharmacy(target_id)`

The entry map accepts `DADMUM`, `ADOM`, `KRONUM`, and `JJ` (`J_AND_J` is accepted as an alias). A transition changes the current scene only after checking the configured project path. No global singleton or clinical rule was added. Semantic zone IDs are labels; they do not claim that a NavigationMesh or navigation graph exists.

Player and patient marker groups are now declared across the lineup. DADMUM's existing player starts are retained; its waiting and counter patient markers are exposed via `patient_spawn`. Adom's manual entrance position is now resolved from the named `entrance` marker rather than being an unrelated hard-coded-only placement.

## 2. Lineup matrix

| Pharmacy | Canonical entry | Static contract / interaction state | Collision boundary |
|---|---|---|---|
| DADMUM | `scenes/gameplay/pharmacy_play.tscn` | Shared director publishes `DADMUM`; retains PlaySession's `behind counter` spawn and the existing interaction director. Existing fixture anchors remain attached to the canonical shared interaction system. | Existing authored architecture/furniture box shapes are unchanged. No new collider claim is made. |
| Adom | `scenes/pharmacy_02/pharmacy_02_entry.tscn` | Shared director plus Adom director. The entrance is an authored `player_spawn`; an arrival `patient_spawn` is declared. Seven inspect/group anchors and the operable staff gate remain separate from inventory/dispensing. | Existing Adom director-authored world boxes and separate barrier remain; editor/runtime fit is unverified. |
| Kronum | `scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn` | Shared director, entrance and patient-arrival markers, prompt wiring, and five explicit inspect-only anchors for displays/counter/counselling approach/display case. These are not inventory, prescription, privacy-room, cold-chain or gate workflows. | Wrapper retains floor, side/rear boundaries and counter; runtime director adds two fixed storefront side-glazing boxes and simplified AABB boxes for selected GLB gondola/island/endcap/bench/display-case/aisle-screen meshes. The entrance centre stays open. No animated door or staff gate is authored. These generated boxes require in-engine fit review. |
| J & J | **New:** `scenes/pharmacy_04/jj_pharmacy_entry.tscn` → `scenes/pharmacy_04/jj_pharmacy_environment.tscn` | A production-directory copy of the Stage 2 greybox geometry uses production-directory gate/station scripts; the old candidate scene remains unchanged. The shared director adds interaction prompt wiring and OTC, counselling-approach and cold-chain-placeholder anchors. A J & J adapter joins the five prescription stations to an ordered practice sequence. No medicine records or clinical prescription processing are connected. | Authored greybox boxes, gate leaf and station probes remain; no movement or camera clearance is asserted. |

The old `scenes/candidates/jj_pharmacy_stage2_greybox.tscn`, its environment and its test harness are retained for compatibility; the production environment has a separate scene file and `scripts/pharmacy_04/` gate/station scripts. The promoted entry deliberately does not instantiate the candidate screenshot/performance HUD director. Promotion is an entry-path change, **not** a claim that the Stage 2 greybox has become finished pharmacy art or professionally approved architecture.

## 3. Interaction and access contract

The shared player interaction system detects `Area3D` or physics-body targets on layer 4. New fixture anchors use an `Interactable` subclass and a simplified layer-4 `Area3D` probe; they return only an explicit inspect message. Existing DADMUM/Adom/J & J station actions are preserved. Kronum's generated anchors explicitly state the limits of the underlying visual asset: in particular, its drink case is not represented as a pharmaceutical refrigerator, and the counselling approach is not represented as a separate private consultation room.

The J & J ordered sequence checks that the requested station is the next station and returns a demonstration result. It is not a validated dispensing workflow, and the result is not connected to clinical data, stock, assessment or patient records. Adom's gate remains physical-access interaction, not role authorization.

## 4. Licensing and source/runtime policy

No GLB, raw texture, or Blender source was added or moved. J & J reuses its already-authored scene; Kronum continues to instance its existing individually tracked GLB. The checked-in Kronum licence still restricts standalone redistribution of raw/modified GLBs. The asset register records owner-confirmed permission, but a separate rights-holder grant covering public raw-GLB source hosting is absent. **Public raw-GLB distribution therefore remains clearance-required.** This work does not resolve or legally assess that pre-existing issue; do not treat this branch as clearance to publish the Kronum file.

## 5. Performance and verification limits

The target remains Godot 4.7.2-stable with GL Compatibility on Intel HD 520. The new colliders and anchors are simple boxes/areas; no forbidden renderer effect was intentionally added. However, no editor import, scene execution, first-/third-person walkthrough, occlusion/reachability review, draw-call capture or HD 520 measurement ran here. No frame rate or budget pass is claimed. The authored Kronum GLB itself remains unchanged; its material/draw-call concerns and licence risk remain tracked separately.

Static verification available in this workspace:

- `python3 tools/environment/validate_pharmacy_contract.py` checks entry metadata, scene references, marker declarations and the preserved J & J compatibility harness. It is a text-level check, not a Godot parser.
- `python3 tools/validate_assets.py .` checks GLB asset standards/provenance; it does not validate GDScript or scene import.
- `python3 tools/environment/verify_environment.py` validates Environment 01 only; it is not a four-pharmacy collision test.

Godot is not installed in this workspace. These required runtime commands must be run on a Godot 4.7.2 environment before claiming runtime acceptance:

```bash
godot --headless --path . res://scenes/tests/player_test_room.tscn --quit-after 900
godot --headless --path . --script res://tests/four_pharmacy_runtime_smoke_test.gd
```

Also run the maintained focused regressions after import:

```bash
godot --headless --path . --script res://tests/pharmacy_02_walkthrough_test.gd
godot --headless --path . res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn -- --test
```

The four-pharmacy smoke now targets the promoted J & J production scene while preserving the existing Stage 2 harness path. These tests must confirm parse/load success, spawn resolution, group discovery, collider placement, staff gate behavior, and both camera modes in the actual engine. A manual first-/third-person walkthrough remains necessary.

## 6. Remaining sign-off items

1. Run a clean Godot import and the runtime commands above; address parse/import errors before merging a release candidate.
2. Walk every entry in first and third person, including approach to shelves, counter, consultation/counselling, gates and doors; verify player capsule and camera against glazing and fixtures.
3. Recheck Kronum's generated AABB locations against imported GLB orientation and fix any overlap/snags in Godot before treating its collider pass as complete.
4. Obtain/document rights-holder permission covering public repository hosting of Kronum's raw GLB, or replace/remove that raw-file distribution through an owner-approved compliant asset path.
5. Keep J & J architectural review notes open (greybox status, cold-chain fixture, counselling/privacy, door and service clearances); this entry-path promotion does not close them.
