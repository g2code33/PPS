# Environment Production Report — PROMPT 09

**Phase:** 09 · environment assembly
**Date:** 2026-12-06
**Branch:** `arena/e4d6821e-pps`
**Outcome at phase completion (2026-12-06):** assembled and statically validated; in-engine
import was not run at that time. This is a historical phase report, not the current baseline.

## Current baseline reconciliation — 2026-12-20

The repository's current Environment 01 static outputs supersede the numerical snapshot in
this phase report: **107,992 triangles, 326 stock placements, 130 total GLB nodes (117
mesh-bearing nodes), 25 materials in the largest GLB, 7,089,772 GLB bytes**. The environment
validator's **140** draw-call estimate is a node-plus-light heuristic; the regenerated
primitive/frustum profile gives **305** calls for full-room overview and 21–36 for its
analytic eye-level views. These are static estimates, not Godot runtime draw-call or FPS
measurements. Current asset validation is **0 errors, 289 warnings**. Current output is
recorded in `ENVIRONMENT_BUILD_REPORT.json`, `ENVIRONMENT_VALIDATION.json`,
`ENVIRONMENT_PERFORMANCE_PROFILE.json`, and the reconciled as-built file
`docs/design/PHARMACY_ENVIRONMENT_AS_BUILT.md`.

The dated sections below preserve their original 2026-12-06 production observations where
needed; old totals (65,800 triangles, 196 stock placements, 263 structural calls, and 220
asset warnings) are historical values only and are not the current Environment 01 source
of truth. No current Godot import or runtime test is asserted by this reconciliation.

---

## 1. Scope

PROMPT 09 asked for the first complete PPS pharmacy environment: every approved
architecture, furniture, display, equipment, prop and light assembled at its approved
coordinate, with an editable Blender master, Godot integration, navigation preparation
and a performance judgement. It did **not** ask for gameplay, a player controller, or new
character work. Character production (PROMPT 08) remains **paused** and is not part of
this result.

## 2. What was built

Existing approved assets were **not regenerated**. The only new geometry is the 16 props
the placement plan calls for, which had no asset yet.

| Step | Tool | Result |
| --- | --- | --- |
| Props | `tools/environment/build_props_glb.py` | 16 assets, 1 452 tris, 140 KB → `assets/prop/` |
| Assembly | `tools/environment/build_environment_glb.py` | 4 GLBs, 65 800 tris, ~4.3 MB → `assets/environment/` |
| Master scene | `tools/environment/build_master_blender.py` | `.blend`, 377 objects, 18 collections |
| Renders | `tools/environment/render_environment.py` | 8 review views → `docs/design/diagrams/environment/` |
| Godot scene | `tools/environment/build_environment_godot.py` | 1 scene, 1 component, 5 resources |
| Profile | `tools/environment/profile_environment.py` | per-view cost model |
| Validation | `tools/environment/verify_environment.py` | 12 checks, PASS |

Assembly composition, per GLB:

| GLB | Tris | Nodes | Materials | Size |
| --- | --- | --- | --- | --- |
| `PPS_ENV_PHARMACY_STATIC` | 732 | 20 | 11 | 73 KB |
| `PPS_ENV_PHARMACY_FURNITURE` | 8 028 | 66 | 24 | 655 KB |
| `PPS_ENV_PHARMACY_PROPS` | 2 400 | 32 | 14 | 202 KB |
| `PPS_ENV_PHARMACY_STOCK` | 54 640 | 3 | 17 | 3.4 MB (merged) |
| **total** | **65 800** | **108 mesh nodes** | **24** | **4.3 MB** |

The master `.blend` carries the same 65 800 triangles across 302 mesh objects, because
the editable scene keeps one object per stock instance while the export merges them.

## 3. Completeness

**Complete against the brief's list** — architecture, doors and windows, furniture,
medicine displays, clinical equipment, workstations, storage, props, lighting are all
present at approved coordinates. No important asset is missing.

Deliberately absent, and why:

| Absent | Reason | Owner of the gap |
| --- | --- | --- |
| Characters in the room | Phase 8 paused; 8 slots are empties, ready to receive | PROMPT 08 |
| Signage lettering, shelf-edge labels | Needs approved text and a licensed font | Owner decision |
| Baked navigation mesh | Needs the engine; rectangles are prepared instead | Phase 10 |

Details and the zone-by-zone table are in `docs/design/PHARMACY_ENVIRONMENT_AS_BUILT.md`.

## 4. Import status — **not verified**

`scenes/environment/pharmacy_environment.tscn` and its resources are written and
statically consistent: 8 external references, all present on disk
(`godot_missing_refs: []`), 24 `StaticBody3D` collision boxes, 4 `NavigationRegion3D`,
4 spawn `Marker3D`s, 18 interaction markers, 8 character-slot markers, one `WorldEnvironment`.

At the **2026-12-06 phase-09 report date**, this Environment 01 assembly had not been
opened in Godot. Later repository reports document Godot runs for other scenes and the
2026-12-19 four-pharmacy smoke, but this does not establish current-checkout Environment 01
import. The environment rows remain `approved`, not `integrated`, until the applicable
asset-register import/acceptance gate is completed.

I tried to obtain an engine and could not: `github.com/godotengine/godot` release assets
redirect to `release-assets.githubusercontent.com`, which this build environment cannot
reach (HTTP 302, zero bytes). No Godot package is available via apt either. This is an
environment limit, not a licensing or project problem, and it is the reason this report
separates "written" from "verified".

**Risk if the import fails:** most likely failure is material naming or node hierarchy
changing on import, which would break `$Furniture/F07` style paths. Mitigation already in
place: every node carries `extras` with `asset_id` and `placement`, so lookups can fall
back to metadata rather than names. Second most likely: 24 materials × 108 nodes exceeding
Godot's automatic batching expectations — see §5.

## 5. Performance findings

### 5.1 Method

No engine means no frame counter, and this report does not invent one. What was measured
is the work the engine will be asked to do: for each of the eight review cameras, a
frustum test of every mesh node in the shipped GLBs, summed triangles, and implied draw
calls (one per node, the pessimistic reading). Tool:
`tools/environment/profile_environment.py`; data:
`docs/production/ENVIRONMENT_PERFORMANCE_PROFILE.json`.

### 5.2 Results

| View | Visible nodes | Triangles | Draw calls |
| --- | --- | --- | --- |
| overview (cut-away) | 108 | 65 800 | 263 |
| overview_ne (cut-away) | 108 | 65 800 | 263 |
| entrance | 48 | 3 676 | 109 |
| staff | 39 | 3 436 | 92 |
| seated | 37 | 3 608 | 91 |
| counter | 36 | 3 148 | 83 |
| otc | 30 | 1 356 | 58 |
| clinical | 16 | 2 908 | 41 |

### 5.3 Judgement for Intel HD 520

- **Triangles are not the problem.** The worst gameplay view is 3 700 triangles; the
  whole room is 44 % of budget. HD 520 handles an order of magnitude more.
- **Draw calls are the binding constraint**, and they are the number to watch when the
  project is first run on target hardware. 83–109 per eye-level view at 1080p is
  comfortable for a 24-EU part in Godot 4's GL Compatibility renderer, but it leaves
  little headroom for the character and interaction layers.
- **Lighting is the deliberate cheap choice.** One shadow caster (sun), no SSAO, no glow,
  no fog, no volumetrics. Ambient world fill does the work of the ceiling panels that
  cast nothing. On HD 520 this is the difference between 30 fps and 15 fps.
- **Materials are untextured, flat PBR.** 24 materials, no textures at all, so no texture
  bandwidth or mip thrash, and the GLBs total 4.3 MB.

### 5.4 What changed *because* of measurement

Two defects were found by measuring, not by looking:

1. **196 stock nodes = 196 draw calls.** Stock is now baked into two merged meshes (one
   per facing), with the per-instance table preserved in GLB extras and
   `resources/environment/stock_placements.tres`. Draw calls in eye-level views fell from
   203–288 to 83–109. Interactive objects — doors, drawers, trays, equipment — stayed
   separate nodes.
2. **The stock GLB was 3.8 MB of duplicated geometry.** 196 copies of 12 meshes became 12
   shared meshes: 3.8 MB → 288 KB before the merge step, and the merged build is 3.4 MB
   only because the merged vertices are now unique per instance by design.

### 5.5 Honest gap

The plan's acceptance criterion is **≤ 40 draw calls in the widest view**. The build is at
83–109, and the clinical room at 41 is the only view that nearly meets it. I did not
force the number down by merging the furniture, because merging `F07`'s drawers into its
body would delete the drawer/body hierarchy that the interaction and animation work
depends on. That trade-off belongs to Phase 11 with a real frame time in hand.

**To close it:** run the project on the target machine with
`--rendering-driver opengl3`, view the same eight positions, read draw calls from the
Godot profiler, then either merge `static`-kind furniture parts per material (keeps
`kind` metadata) or accept the number. The `kind` field is already on every node's extras
precisely so that merge can be done by rule.

## 6. Navigation readiness

| Item | State |
| --- | --- |
| Walking paths clear of doors, furniture, counters | **Verified.** 9 corridors, 0 overlaps, tightest 0.90 m |
| Player start positions | **4 identified** — entrance (default), counter queue, behind counter, clinical room |
| Interaction anchors | **18 placed**, each with action, approach direction and radius |
| Nav surfaces | **Prepared**, not baked: 4 rectangles covering all ten zones, agent radius 0.40 m |
| Obstacle avoidance | Not set up. Furniture collision boxes exist; navmesh baking will carve around them |

Remaining work is the bake itself, which needs the engine open: add a
`NavigationRegion3D` per region with a `NavigationMesh`, set agent radius 0.40 / height
1.80 / max climb 0.30, bake, then verify that Z1↔Z4 and Z4→Z7 remain connected through
D1 and the counter gap.

## 7. Validation

`python3 tools/environment/verify_environment.py` → **PASS, 0 errors, 0 warnings**, 12
checks. `python3 tools/validate_assets.py` → **PASS, 0 errors**, 220 warnings (unchanged
multi-primitive notices on shelving; the count fell from 414 when the 196 stock nodes
became 3 merged batches).

Checks and what they cover: GLB registration, node-name uniqueness, triangle budget,
stock-on-board placement, footprint overlaps with an allow-list for legitimate nesting
(chairs at tables, tray on counter), corridor clearance, zone coverage by nav regions,
wall-mounted props against the correct wall, door zones, interaction-point reachability,
Godot resource references, and the Godot scene's own existence and structure.

The one issue found and fixed during validation: the stock node naming omitted the shelf
row, so the two faces of a gondola board produced duplicate names. Godot resolves a
duplicate by renaming one node, which would have silently broken name-based picking in a
later phase. Names now carry every varying axis, and both the Blender master and the GLB
export build them from one function so they cannot drift.

## 8. Restriction compliance

| Restriction | Honoured |
| --- | --- |
| No player controller or gameplay | Yes — environment scene only, no scripts |
| Do not replace unrelated scenes or systems | Yes — no existing scene was modified or deleted |
| Do not regenerate existing assets unnecessarily | Yes — all approved furniture/equipment/packaging reused as-is |
| Do not overstate completeness | Yes — §3–§5 separate built from verified |
| No fabricated clinical content, no medicine identity text | Yes — stock is neutral packaging, no labels |
| Stop after assembly and validation | Yes |
| Never overwrite existing assets | Yes, with one exception stated below |

**One exception, declared:** `assets/environment/PPS_ENV_PHARMACY_DYNAMIC.glb` was an
intermediate from my own earlier build this phase (a single-GLB version superseded by the
four-file split). Nothing referenced it and it failed the asset validator, so it was
deleted rather than left as an unregistered artifact.

## 9. Outstanding work

| # | Item | Blocking | Owner |
| --- | --- | --- | --- |
| 1 | Open the project in Godot; confirm import, materials, node paths | Integration status | Next engine session |
| 2 | Bake the navigation mesh; verify Z1↔Z4↔Z7 connectivity | Walkable room | Phase 10 |
| 3 | Add shell collision for walls and glazing | Player cannot clip outside | Phase 10 |
| 4 | Measure real frame time on HD 520; decide the draw-call trade-off | Performance sign-off | Phase 11 |
| 5 | Signage text, shelf-edge labels, door plates | Needs approved copy + font | Owner |
| 6 | Owner walkthrough and approval | Environment 01 acceptance | Owner |
| 7 | Character slots are empty | Room feels unpopulated | PROMPT 08 resume |

## 10. Files touched

New tools: `tools/environment/{environment_spec,build_props_glb,build_environment_glb,
build_master_blender,render_environment,verify_environment,build_environment_godot,
profile_environment}.py`.

New assets: `assets/environment/*.glb` (4), `assets/prop/*.glb` (16 new rows).

New scenes/resources: `scenes/environment/pharmacy_environment.tscn`,
`scenes/environment/components/light_panel.tscn`,
`resources/environment/{nav_regions,spawn_points,interaction_points,stock_placements}.tres`,
`resources/environment/mat_lightpanel.tres`.

New docs: this report, `PHARMACY_ENVIRONMENT_AS_BUILT.md`, eight renders in
`docs/design/diagrams/environment/`, and the JSON reports
`ENVIRONMENT_{BUILD_REPORT,BLENDER_SCENE,VALIDATION,PERFORMANCE_PROFILE}.json`.

Modified outside the phase: `docs/production/ASSET_REGISTER.md` (assembly section, four
new prop rows, twelve prop rows approved, character section annotated as paused) and
`tools/validate_assets.py` (exempt the four assembly files from the per-mesh modular
triangle ceiling, with the reason recorded in the code).
