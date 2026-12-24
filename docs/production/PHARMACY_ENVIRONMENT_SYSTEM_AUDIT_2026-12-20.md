# PPS Pharmacy Environment System — Repository Audit

**Audit date:** 2026-12-20  
**Scope:** all four pharmacy environments, architecture and environment assets, scene assembly, available collision/interaction/navigation evidence, import state, visual evidence, static validation, recorded runtime evidence, performance evidence, and documentation consistency.  
**Branch:** `arena/08649871-pps` (audit-only change; no scene or asset rebuilt).  
**Audit result:** a multi-stage environment system exists, but the four environments are at materially different production stages. Specifications, GLBs, scenes, and old test reports are not equivalent to current engine-import proof or finished environments.

> **Snapshot note:** this was the pre-Milestone-C audit snapshot. Environment 01 figures and
> warning totals in this report were reconciled later on 2026-12-20. Use
> `ENVIRONMENT_MILESTONE_C_B_AUDIT_2026-12-20.md` and the current generated reports for
> baseline values; this file preserves the earlier audit state and recommendations.

## 1. Executive finding

There is substantial production work in the repository: 110 runtime GLBs under `assets/`, 37 Godot scenes, four separate pharmacy entry paths, a reusable Environment 01 asset pipeline, a plan-driven J & J candidate, and independent Adom and Kronum identity/configuration. The four pharmacies are **not** one scene with only a name or colour changed.

However, the evidence does **not** support a claim that all four are complete, equally polished, or verified to the same standard:

- **DADMUM / Environment 01** is the most systematically specified and procedurally assembled 10 m × 7 m × 3.2 m pharmacy. Its current assets pass the environment's static validator, but the checked-in completion/performance documents contain older and contradictory geometry counts. Navigation is represented as planning regions, not an engine-baked/verified navmesh. The production scene has no current owner walkthrough evidence in this audit.
- **J & J** has a separate 18 m × 14 m, 4 m-clear-height architectural **greybox candidate**, not a finished art environment or the shipping pharmacy scene. Its source plan passes 23 checks with 3 recorded warnings. Reported historical Godot movement tests are useful, but provisional architectural questions remain and must not be treated as resolved compliance or approved final design.
- **Adom Community Pharmacy** is a substantially assembled, distinct, large high-street chemist based on a third-party CC0 kit. It has documented Godot captures, a director-built collision layout, fixture prompts, and an explicit staff gate. The supplied low-poly/stylized appearance and open retail floor are visibly distinctive; the screenshots show sparse-looking areas and do not establish final environment-art quality. Physical collision remains approximate and is documented as needing hands-on review.
- **Kronum Community Pharmacy** is a separate static PSX-style drugstore asset with a small scene wrapper, simple walkable floor/boundaries, identity resource, and pharmacy entry scene. Its environment-specific collision and interactive access are much thinner than Adom's or the main pharmacy's. There is no repository visual walkthrough set or Kronum-specific movement test report located in this audit. Its asset licence needs to be respected in any distribution of raw/extractable model files.

**Engine status for this audit:** neither `godot`/`godot4` nor Blender is installed in this workspace, and `.godot/` is absent. Therefore I did not import or run the current checkout, capture new runtime images, test movement/collision, bake navigation, or measure FPS. Existing runtime evidence below is identified as **historical documentation**, not a test rerun or new verification.

## 2. Authority and audit method

The Environment 01 architectural baseline remains the approved **10.000 × 7.000 × 3.200 m** interior, with the documented 0.6 m architectural grid and coordinate conversion. This audit does not change or propose changing those dimensions. J & J's independent 18 × 14 m plan is a separate candidate design; its size is not an amendment to Environment 01.

The audit inspected the architecture blueprint, plan/zone/furniture/interaction documents, visual and asset standards, performance strategy, four scene entry paths, their environment scenes and scripts, current GLBs, source/provenance/licence notes, production reports, test harnesses, and committed image evidence. It then ran the current repository's available static tools. No environment asset, scene, script, or source was modified.

### Current commands actually run

| Check | Result | What it does and does not establish |
|---|---|---|
| `python3 tools/environment/verify_environment.py` | **PASS**, 0 errors, 0 warnings | Environment 01 assembly/layout checks; 54 placed asset types, 351 footprint pairs, 9 corridors, no corridor overlaps, 326 stock instances all on boards, GLB index checks, references, static budget estimate. Not an engine import, player walk, or navmesh bake. |
| `python3 tools/validate_assets.py` | **PASS**, 0 errors, **289 warnings** | Scans 110 assets; warnings principally report multi-primitive meshes and Kronum material/mesh naming. PASS does not waive those warnings or certify visual suitability. |
| `python3 tools/architecture/validate_jj_pharmacy_plan.py` | **23 checks, 0 failures, 3 warnings** | Validates the source planning data, not an engine scene, building-code compliance, or runtime routes. |
| `godot` / `godot4`, `blender` lookup | **Unavailable** | No present-session engine/runtime or Blender verification possible. |

The Environment 01 verifier rewrites `docs/production/ENVIRONMENT_VALIDATION.json` when run. I restored that generated report after recording the output, so this audit leaves no incidental validator-output change.

## 3. System-wide inventory and implementation status

| Domain | Repository evidence | Audit classification |
|---|---|---|
| Environment 01 approved architecture | `PHARMACY_ARCHITECTURAL_BLUEPRINT.md`, modular GLBs, editable Blender master and assembled 4-part environment | **Specification complete; geometry assembled; engine status unverified here.** The blueprint's banner still says “no 3D geometry built,” which is stale. |
| Architecture/furniture/product library | 110 GLBs in `assets/`, including modular wall/floor/door/furniture/equipment/pack assets and pharmacy-specific assembled GLBs | **Substantial library present.** File presence and `.import` sidecars do not prove Godot import success. |
| Godot scene assembly | Main DADMUM scene, isolated J & J candidate, Adom entry/environment, Kronum entry/environment | **All four paths exist and are separate.** Only DADMUM is the main playable pharmacy composition; J & J remains in `scenes/candidates/`. |
| Interaction readiness | Main pharmacy has 18 declared interaction markers; Adom has a gate and descriptive fixture prompts; J & J has a candidate access gate; Kronum scene shows no equivalent environment interaction setup | **Partial and inconsistent by environment.** Markers/prompts are not proof that every physical item has a connected, reachable interaction. |
| Collision/readiness | Main gameplay composition contains authored collision shapes; Adom director builds approximate box collision; J & J greybox has authored fixture/shell shapes and gate; Kronum wrapper has floor, three boundaries and counter collision | **Partial.** Exact walkability, door sweeps, glass and fixture clearance are not verified in this checkout. |
| Navigation | Environment 01 has declarative regions and spawn markers; J & J uses geometry/waypoint walkthrough tests; Adom/Kronum have no demonstrated environment-specific navmesh setup in the inspected scenes | **Navmesh/pathfinding incomplete or unverified.** Declared region rectangles and static route checks are not active navigation evidence. |
| Lighting/performance | Main Environment 01 uses one shadow-casting directional light per current validator and lightweight fills. Adom has documented historical profiling. Kronum has one shadow-casting directional and a strong omni fill. J & J uses a greybox lighting setup. | **Renderer-aware design exists; performance evidence is incomplete and non-comparable.** No current performance test run. |
| Visual finish | Committed images show an assembled main room, a greybox J & J, a stylized Adom, and no current Kronum evidence image set located | **Uneven.** There are working environment compositions, but the evidence does not justify a system-wide “final art” claim. |
| Asset provenance | Main generated assets have production pipeline/register records; Adom documents its supplied CC0 kit; Kronum licence text is preserved | **Mostly recorded.** Kronum distribution restrictions require specific packaging care (see §8). |

## 4. Pharmacy-by-pharmacy audit

### 4.1 DADMUM PHARMACY — Environment 01 / production scene

**Entry:** `scenes/gameplay/pharmacy_play.tscn` → `scenes/environment/pharmacy_environment.tscn`  
**Approved envelope:** 10 × 7 × 3.2 m.  
**Audit state:** most developed authored environment; actual present-checkout import/runtime state unverified.

**Present**

- An Environment 01 architectural blueprint defines openings, bands, zones, sightlines, accessibility targets, and a 0.6 m grid. The dimensions match the accepted baseline.
- A Blender master exists at `production_assets/source_files/blender/environment/PPS_ENV_PHARMACY_MASTER.blend`; four assembled runtime GLBs are instanced by the Godot environment scene: static shell, furniture, props, and stock.
- The current verifier reads **107,992 triangles**, **130 mesh nodes**, **25 materials**, **7,089,772 bytes**, and **326 stock instances**. The static estimate is **140 draw calls**; the shadow-caster check is 1. These are validator/model-derived figures, not an engine profiler measurement. Triangles are below the 150,000 whole-room target; the draw-call aspiration of 40 is not met by this estimate.
- Current static layout validation reports 54 distinct placed asset types, 351 footprint pairs tested, 9 corridors with zero overlaps, 326/326 stock instances on boards, and no missing Godot resource references. It provides zone coverage by declarative nav region.
- The production environment scene has lighting, external context, floor treatment, environment resource references, and the main gameplay scene adds player, collision and gameplay composition. Existing production reports describe 18 interaction anchors and four spawn points.

**Partial / missing / unverified**

- Current records disagree materially: the as-built and production reports describe **65,800 triangles / 196 stock instances**, while the current checked-in build report and the verifier describe **107,992 triangles / 326 stock instances**. The performance profile reports yet another stale scene summary (**65,800 triangles / 263 estimated calls**). The as-built report's claim of 24 collision bodies also differs from the production report's 24 furniture boxes plus shell/architecture collision records. Reconcile these before using old figures for a sign-off.
- The current validator's 140-call estimate is above the documented ≤40 goal. The older profile's 263-call static estimate is also not a runtime measurement. No optimization should remove animated/interactive furniture hierarchy without measured benefit and gameplay-owner coordination.
- Navigation regions/rectangles and interaction markers are prepared, but the Environment 01 production report explicitly says the navmesh is not baked. A marker count or zone-coverage check does not show active pathfinding or reachability from the player camera.
- Door/window assets and named interaction points exist, but this audit found no current evidence that all door leaves, drawers, cabinets, and cold-chain equipment are operable through the shared interaction contract. Shell/glazing collision coverage also needs a runtime walk-through check.
- The available Environment 01 images are static architectural/Blender renders, not fresh Godot player-perspective captures. The reviewed overview is very pale/low-contrast with large unoccupied floor area, mostly plain materials, and no legible signage/stock labels. The written design is more complete than the visible finish shown in evidence.
- The canonical blueprint status header (“no 3D geometry built”) conflicts with the built scene and production reports.

**Classification:** architectural specification **complete**; environment asset assembly **present**; static layout validation **pass**; visual finish **partial**; runtime import, camera walk, interaction reachability, shell collision, navmesh and target performance **unverified / incomplete**.

### 4.2 J & J PHARMACY — Stage 2 candidate

**Entry:** `scenes/candidates/jj_pharmacy_stage2_greybox.tscn` → `scenes/candidates/jj_pharmacy_stage2_environment.tscn`  
**Candidate envelope:** 18 × 14 m with 4 m clear-height target, based on a separate Stage 1B plan.  
**Audit state:** isolated architectural greybox candidate; not a final environment.

**Present**

- A plan-authoritative generated Godot scene includes the shell, facade openings, zone floor cues, fixture envelopes, simplified box collisions, provisional doors and D06 candidate gate. Scene metadata records dimensions and plan conversion. The candidate does not replace or edit the DADMUM production environment.
- Current planning validation: 23 checks pass, with 3 warnings retained in the plan validation report.
- The Stage 2 report documents ten Godot evidence captures and reports a historic 62-check harness (0 failures), including selected player movement/access tests and camera mode toggle. It also reports a candidate scene load and a software-renderer benchmark. Those are prior recorded results, not runs repeated in this audit.

**Partial / missing / owner review**

- The scene is generated primitive/box greybox geometry; there is no J & J-specific detailed 3D furniture/architecture GLB set or completed materials/medicine-stock art. This is consistent with its stage, not a false claim of final quality.
- Three plan warnings and explicit unresolved Stage 1B/Stage 2 questions remain, including accessibility/turning, door swings, provisional counselling closure, the counselling approach, D06/counter relationship, refrigerator service clearance, receiving and washroom operation. The candidate report says these decisions require architectural/pharmacy review and its temporary resolutions do not amend the source plan.
- Historical walkthrough checks do not prove NPC pathfinding, navmesh connectivity, queues, multi-agent movement, service clearance, code compliance, or final building licensing. Stage 2's own report is explicit about these limitations.
- The committed wide-retail image is visibly greybox/flat-material construction rather than a shippable art environment. The candidate remains under `scenes/candidates/` and is not selected by the production `pharmacy_play.tscn` scene.

**Classification:** source plan **partially approved / warnings open**; candidate shell and collision **assembled as greybox**; selected walk movement **historically documented**; finished environment, final approval, full interaction, NPC navigation and runtime on current checkout **incomplete or unverified**.

### 4.3 Adom Community Pharmacy

**Entry:** `scenes/pharmacy_02/pharmacy_02_entry.tscn` → `scenes/pharmacy_02/pharmacy_02_environment.tscn`  
**Documented approximate source footprint:** 20.17 × 16.73 m; this is a supplied kit-derived environment, not Environment 01's footprint.  
**Audit state:** separate, materially assembled pharmacy with meaningful operational zones; quality and collision need review.

**Present**

- `assets/pharmacy_02/PPS_ENV_HIGH_STREET_CHEMIST.glb` is the optimized supplied-kit runtime model. The pharmacy-specific director adds exterior apron/road/crossing, identity signage, lighting/overlay, simplified collision and seven descriptive fixture interaction points. Pharmacy identity is kept in its own resource.
- The written architecture includes three stocked gondola rows, tills, a dispensing counter, west consultation room, staff work area, backstock/cold-chain, controlled-drug safe and staff-only opening. An explicit gate blocks the rear area until opened. The staff gate and fixture prompts are not a full authorization or dispensing system.
- `docs/design/evidence/pharmacy_02/` contains nine documented Godot captures spanning exterior, retail, dispensing, consultation, camera views, staff and cold-chain zones. Reviewed captures show a visibly distinct, brightly coloured, low-poly/stylized high-street chemist with multiple retail displays and operational departments.
- The source document records CC0 1.0 provenance and rebuild procedure. It describes the original pack as 252 placed component instances / 58 named families, with a four-department static-batched runtime asset.
- The repository documents a Godot walkthrough test and a historical 600-frame performance sample on an Intel HD 520-class GPU; the stated host was **not confirmed** to be the named target HP EliteBook. The report's sample is static and states that movement/interaction costs were not isolated. It is useful historical evidence but not a current independent performance result.

**Partial / missing / unverified**

- The authored environment reads as a stylized kit-based retail pharmacy, not the realistic/near-photoreal professional art direction in the visual bible. This may be a valid distinct identity if intentionally approved, but no owner decision or quality acceptance is recorded in the inspected pharmacy document.
- The reviewed wide interior shows extensive open floor and a sparse visual composition relative to the area; product stock shapes are kit packaging rather than a clinically validated/searchable product stock set. Screenshot evidence cannot verify the stated 1:1 dimensions or all aisle clearance.
- Collision is assembled as authored boxes approximate to the supplied artwork. The pharmacy document explicitly calls it approximate and requests hands-on playtesting. Door/glass contact, actual clearance, consultation privacy, and interaction approach should be checked in motion.
- The documented interactions are descriptive only; no medicine records, OTC/POM classification, inventory, dispensing/payment, cold-chain telemetry, controlled-drug records or patient scenarios are attached. This is outside environment ownership but limits what “operational” means in-game.
- No active pharmacy-specific navmesh, NPC navigation or current target-device validation is evidenced.

**Classification:** distinct assembled architecture/assets **present**; documented visual captures and historical walkthrough/performance **present but not rerun**; physical clearances and collision **approximate / unverified in current checkout**; practice workflow and NPC navigation **not present**.

### 4.4 KRONUM COMMUNITY PHARMACY

**Entry:** `scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn` → `scenes/pharmacy_03/kronum_community_pharmacy_environment.tscn`  
**Asset:** `assets/pharmacy_03/PPS_ENV_KRONUM_COMMUNITY_PHARMACY.glb` (approximately 777 KB in this checkout).  
**Audit state:** distinct imported static environment with thin environment wrapper; further environment-system verification needed.

**Present**

- A separate assembled late-night/PSX-style drugstore GLB, pharmacy identity resource, entry scene, and director exist. Documentation describes storefront/night-street context, counter, gondolas, skincare endcap, chairs, BP bench, register, drink case and other set dressing.
- The wrapper adds a walkable floor, left/right/rear boundaries, one prescription-counter collider, a shadowed directional light, an omni fill, and a shared medicine-pack display. The identity resource has a Kronum-specific name/tagline/accent colour.
- An asset-specific licence is checked in. It permits use/modification in a packaged product but prohibits standalone redistribution of raw or modified asset files.

**Partial / missing / unverified**

- The scene is a static supplied model; its docs explicitly describe it as visual practice space only. The examined wrapper has a notably thinner collision layer than DADMUM, J & J or Adom: floor, three boundary planes and a counter are explicit, but no authored collision set for all gondolas, glass, service fixtures and doors is apparent in the wrapper. Do not assume source mesh collision is generated correctly without engine import inspection.
- No pharmacy-specific interactive doors, drawers, cabinets, clinical anchors or staff-only access logic were present in the inspected wrapper/director. The director only assigns identity metadata. The shared medicine pack display is not proof of a stocked, category-correct pharmacy inventory.
- Only one shadow-casting light is configured in the scene; the fill omni is bright. Visual appearance, player viewpoints, light balance and performance have not been inspected in a current runtime capture.
- No Kronum-specific static validator, movement test, screenshots or performance report were located in the inspected production evidence. Four-pharmacy smoke history only checks scene construction and presence of collision/static geometry; that is not a detailed environment QA pass.
- The visual identity is deliberately PSX-styled, which is different from the realism-first visual bible. Preserve this authored identity unless the owner directs a style change; do not silently remodel it into a generic pharmacy.

**Classification:** separate static art asset/scene and identity **present**; environment collision **partial**; detailed interaction, reachable layout, visual/runtime validation and performance **unverified or absent**.

## 5. Cross-system findings and conflicts

1. **Asset import vs. asset registration:** 110 GLBs are recognized by the asset validator and import sidecars exist, but the local `.godot/` import cache is absent. In the present audit, actual Godot import of the current checkout is **unverified**. Registration is not runtime readiness.
2. **Environment 01 source of truth has drifted:** blueprint status says no geometry; production/as-built docs retain old 65,800-triangle/196-stock figures; current build report and validator see 107,992 triangles/326 stock; performance profile still carries an old 65,800/263 estimate. Refresh/reconcile evidence and generated reports before a budget or acceptance decision.
3. **Asset warning count has drifted:** `KNOWN_ISSUES.md` references 220 warnings, whereas current `tools/validate_assets.py` reports 289. The current run passes with zero errors but that warning backlog remains visible and unwaived.
4. **Runtime-history docs conflict:** `KNOWN_ISSUES.md` says the project has never been opened/run in Godot and that `.godot/` has never been generated, while dated pharmacy reports document Godot captures/tests and the 2026-12-19 four-pharmacy smoke report documents an import pass and 41/41 checks. The repository therefore contains historical engine-run evidence, but its scope, branch/baseline, reproducibility and relationship to the current commit need reconciliation. In this workspace, the engine/cache are absent, so no current rerun was possible.
5. **The four-pharmacy smoke scope is deliberately shallow:** it checks load/instantiate, expected roots/shared player, and existence of some collision/static world geometry; it does not assert appropriate furniture dimensions, full collision boundaries, door function, navmesh, accessibility, pharmacy-specific interaction coverage, visuals or performance.
6. **Gameplay readiness varies:** the main room has many declared interaction anchors; Adom supplies seven fixture prompts and a gate; J & J has candidate-only gate and geometry test harness; Kronum's wrapper has no equivalent physical interaction anchors. A shared gameplay contract is not yet demonstrated across all four.
7. **Visual identity/finish is not consistent in maturity:** DADMUM has detailed design documentation but pale flat evidence renders; J & J is knowingly greybox; Adom is stylized high-street kit art; Kronum is PSX-style. Difference in identity is present, but there is no evidence that all four have reached an approved quality bar.
8. **No environment claims can be elevated to code or regulatory approval.** The repository design docs themselves defer qualified pharmacist/architect and accessibility review, especially J & J. This audit makes no Ghana pharmacy licensing, building-code, fire, accessibility, or clinical compliance claim.

## 6. Classification summary

| Pharmacy | Architecture / shell | 3D art & scene | Stock / equipment | Collision / interactions | Navigation | Static/runtime evidence | Overall status |
|---|---|---|---|---|---|---|---|
| DADMUM | Detailed approved 10 × 7 × 3.2 design; built assembly | Four runtime GLBs + Godot scene; visual finish partial | Extensive modeled stock/equipment, current static verifier counts 326 stock instances | Authored collision and 18 planned anchors; actual reachability/openables need runtime validation | Declarative regions, not verified baked navmesh | Current static verifier pass; historical docs inconsistent; no current runtime | **Most complete assembly; not accepted/finally verified** |
| J & J | Separate 18 × 14 plan; three source-plan warnings | Generated Godot greybox, not detailed final art | Fixture placeholders and plan-derived object envelopes | Many authored colliders; candidate gate/movement historically tested; provisional design defects remain | No navmesh/NPC navigation demonstrated | Plan validator current pass-with-warnings; historical Stage 2 engine report | **Greybox candidate only** |
| Adom | Large kit-derived shop and operational zones | One optimized supplied kit GLB + own scene/site elements; stylized | High stock density/department fixtures, but not validated clinical catalogue | Approximate authored boxes; gate and descriptive fixture prompts | Not evidenced | Nine historic Godot screenshots and documented walk/perf; not rerun | **Assembled distinct pharmacy; needs physical QA and finish acceptance** |
| Kronum | Static supplied night-drugstore art; simple wrapper | One static GLB, own entry/identity | Source model set dressing + shared pack display | Sparse explicit collision; no environment-specific interaction set evidenced | Not evidenced | Four-pharmacy historical smoke only; no specific visual/test set located | **Visual environment foundation; gameplay/collision readiness unproven** |

“Complete” in this table means evidence exists for a particular layer, not that the pharmacy is complete overall.

## 7. Prioritized development roadmap

### Milestone A — Current-checkout import and evidence baseline (recommended next)

**Objective:** turn the historical and static evidence into a reproducible, current-branch baseline without redesigning any pharmacy.  
**Scope:** clean Godot 4.7.2 import of current checkout; run all four entry-scene smoke tests; repeat focused Adom/J & J walkthrough harnesses; capture first-person and third-person views for each pharmacy; inspect errors and collision boundaries. No geometry expansion or style conversion.  
**Affected areas:** all four entry scenes, current scene dependencies and environment documentation/reports only as needed to record evidence.  
**Dependencies:** Godot 4.7.2/GL Compatibility available on a runtime-capable machine; import cache generated from clean checkout.  
**Acceptance:** no missing scene/resource imports or parse errors; four scenes load; clearly scoped smoke tests pass; each pharmacy has dated authentic captures; findings distinguish static checks from interaction/movement/performance. Record current revision and machine/renderer.  
**Verification:** `godot --headless --editor --quit-after 30 --path .`; `godot --headless --path . --script res://tests/four_pharmacy_runtime_smoke_test.gd`; `godot --headless --path . --script res://tests/pharmacy_02_walkthrough_test.gd`; `godot --headless --path . res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn -- --test`; then manually launch each of the four entry scenes for actual visual/collision walkthroughs.  
**Expected evidence:** clean import log, test transcripts, dated captures, environment-by-environment defect list, no unsupported FPS claims.

### Milestone B — Physical access, collision, and interaction-point verification

**Objective:** prove essential player movement and physical interaction approach paths using the existing player/interaction architecture.  
**Scope:** verify shell/glazing/fixture collision, entrances, staff boundaries, consultation and clinical approach clearances, staff gate/door sweep, and anchor positions. Repair only evidenced placement/collision defects; do not replace shared gameplay interaction logic.  
**Dependencies:** Milestone A; environment owner plus gameplay/interaction coordination.  
**Acceptance:** a recorded route matrix for each scene, no unintended exits/clipping/blocked intended paths, interaction anchors reachable from expected approach direction, explicit list of non-interactive set dressing, no claim of NPC pathfinding.  
**Verification:** player movement harnesses and in-editor hands-on walk; scene-specific collider inventory; targeted test cases for every entrance/staff boundary/anchor category.  
**Expected evidence:** route matrix, collider/anchor checks and before/after runtime captures for any correction.

### Milestone C — Close Environment 01 documentation and budget drift

**Objective:** make the Environment 01 as-built record match current generator outputs and approved documents.  
**Scope:** reconcile blueprint status banner, 65,800 vs 107,992 triangle totals, 196 vs 326 stock counts, collision-body accounting, draw-call estimates, and 220 vs 289 asset warnings; refresh only after a clean generated validation. Determine how generated outputs and reports are intended to be versioned.  
**Dependencies:** Milestone A import; report owners agree on the single source of truth.  
**Acceptance:** one build/validation/profile set all describe the same asset revision and measurement method; design document remains authoritative for design while as-built is explicitly as-built; no runtime metric stated without engine evidence.  
**Verification:** run `python3 tools/environment/verify_environment.py` and `python3 tools/validate_assets.py`; inspect full report output and reconcile generated JSON in a deliberate documentation change.  
**Expected evidence:** refreshed as-built report with figures, methodology, warning dispositions, and outstanding nav/collision limitations.

### Milestone D — Environment-specific art/architecture decisions

**Objective:** approve the visual quality bar and outstanding architectural decisions before major rework.  
**Scope:** owner review of Environment 01 entry/counter/clinical views; J & J provisional plan/counselling, washroom, D06, doors and service clearances; Adom stylized kit fidelity; Kronum PSX art identity and physical-access additions.  
**Dependencies:** owner direction; architect/pharmacist review where professional layout/accessibility is implicated.  
**Acceptance:** per-pharmacy signed direction: retain/refine style, specific architecture, primary clinical workflow, required changes and explicit exclusions. No change to Environment 01 dimensions without approval.  
**Verification:** annotated review captures and decision records, plan checks updated only after approved revisions.  
**Expected evidence:** owner decision and relevant review sign-off before modelling/geometry expansion.

### Milestone E — Performance and interaction polish

**Objective:** profile and optimize only after measured runtime baselines and preservation of interaction hierarchy.  
**Scope:** representative views on Intel HD 520 and low-end mobile; actual draw calls/frame time/RSS; investigate main-room draw-call estimate and per-environment material/mesh costs; tune collision and suitable static batching without losing animated/interactive nodes.  
**Dependencies:** Milestones A–B; target hardware or declared representative devices.  
**Acceptance:** reproducible 1280 × 720 results with renderer/device/configuration; visible triangle/draw-call goals reported as measured or explicitly unmet; interaction behavior survives changes.  
**Verification:** Godot profiler / RenderingServer metrics and warmed plus startup captures on target devices; re-run relevant movement/interaction tests.  
**Expected evidence:** versioned performance report with method, raw results, deviations, and no extrapolation from software rendering.

**Recommended immediate action:** Milestone A, not a redesign. It is the least risky way to resolve whether the current four scenes and imported models actually work together on this branch and to validate the conflicting historical reports. The major J & J design questions and any visual identity changes remain owner/reviewer decisions under Milestone D.

## 8. Provenance and distribution notes

- Environment 01 assets are generated/assembled with repository tooling and the editable master; source and runtime assets are separated. The current `ASSET_REGISTER.md` and production pipeline remain the relevant provenance map.
- Adom's pharmacy kit is documented as CC0 1.0 and has a repository rebuild script. Its source package documentation should remain with the asset.
- Kronum's checked-in licence permits using the model inside a compiled/packaged product where the asset is not offered standalone, but prohibits redistribution of raw or modified model files as standalone assets. Before any public source archive, asset package, mod kit, or loose-file distribution, the owner should confirm packaging stays within that licence. This is a distribution gate, not a claim that the existing repository use is unauthorized.
- No new assets were created in this audit; no asset provenance or licence was introduced.

## 9. Handover / owner approvals

No architecture was expanded, no environment was redesigned, and no gameplay/UI/audio subsystem was changed. No assets were rebuilt or deleted. No Godot runtime test was performed in this turn.

Before a significant next environment production step, owner direction is needed on:

1. Whether J & J remains an isolated greybox candidate or is intended to become a production pharmacy, and which provisional plan issues may be resolved.
2. Whether Adom's stylized high-street kit art and Kronum's PSX identity are accepted as intentionally distinct visual styles.
3. Which machine is available for the current-checkout import and walkthrough gate (the named HD 520 target is best; otherwise record the substitute and do not infer target performance).
4. Whether the owner wants to proceed with the bounded Milestone A verification pass first.
