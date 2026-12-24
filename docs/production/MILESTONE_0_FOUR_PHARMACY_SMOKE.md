# Milestone 0 four-pharmacy runtime smoke evidence

**Run date:** 2026-12-19  
**Repository baseline:** `13fb84a` plus this test artifact  
**Command:** `godot --headless --path . --script tests/four_pharmacy_runtime_smoke_test.gd`  
**Result:** `FOUR PHARMACY RUNTIME SMOKE: 41 checks, 0 failures`

The test loaded and instantiated these exact repository scenes sequentially:

| Pharmacy | Scene | Checks included |
|---|---|---|
| DADMUM PHARMACY | `scenes/gameplay/pharmacy_play.tscn` | Root, Environment, Player, Body, CameraRig, assembled collision/world geometry, Patients, ResultsScreen |
| J & J PHARMACY | `scenes/candidates/jj_pharmacy_stage2_greybox.tscn` | Root, Environment, Player, Body, CameraRig, assembled collision/world geometry |
| Adom Community Pharmacy | `scenes/pharmacy_02/pharmacy_02_entry.tscn` | Root, Environment, Player, Body, CameraRig, director-built collision/world geometry |
| KRONUM COMMUNITY PHARMACY | `scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn` | Root, Environment, Player, Body, CameraRig, assembled collision/world geometry |

The test deliberately validates the assembled runtime world rather than requiring every pharmacy to use the same scene-tree layout. This accommodates Adom’s director-built collision while preventing a pharmacy-specific coordinate or scene implementation from becoming the shared contract.

## Scope limitation

This is a **headless scene/runtime smoke test**, not an interactive playthrough. It does not prove patient dialogue completion, NPC queue navigation, clinical correctness, performance targets, save/load persistence, physical-device compatibility, or export-build functionality. Those remain separate Milestone 0 gates.

## Import observation

The first run in the sandbox failed because Godot’s local `.godot` import cache did not contain generated texture/mesh artifacts. Running `godot --headless --editor --quit-after 30 --path .` completed the import pass, after which the same smoke test passed with 41/41 checks. This is evidence that the repository scenes load after import regeneration; it is not a substitute for an owner-machine first-import test.
