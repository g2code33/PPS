# Pharmacy Environment 01 — As Built

> **Status:** geometry assembled; static layout validation passed on 2026-12-20; current Godot import and owner walkthrough are **not verified**.
> **Last reconciled:** 2026-12-20 · branch `arena/08649871-pps`
>
> This document records the current file-based assembly and distinguishes static checks
> from engine/runtime acceptance. The normative design remains in
> `PHARMACY_ARCHITECTURAL_BLUEPRINT.md`, the zone specifications and floor plan. Current
> static build/validation/profile records are in `docs/production/ENVIRONMENT_BUILD_REPORT.json`,
> `ENVIRONMENT_VALIDATION.json` and `ENVIRONMENT_PERFORMANCE_PROFILE.json`; their metrics
> have different counting methods.

## 1. What exists

| Layer | File | Notes |
| --- | --- | --- |
| Editable master | `production_assets/source_files/blender/environment/PPS_ENV_PHARMACY_MASTER.blend` | 538 objects, 459 meshes, 61 empties, 10 lights, 7 cameras, 62 materials, 19 collections; includes sidewalk, road, neighboring facades and pharmacy sign |
| Exported shell | `assets/environment/PPS_ENV_PHARMACY_STATIC.glb` | 732 tris, 20 GLB nodes, 11 materials, 74,852 bytes |
| Exported furniture | `assets/environment/PPS_ENV_PHARMACY_FURNITURE.glb` | 9,012 tris, 75 GLB nodes, 25 materials, 764,508 bytes |
| Exported props | `assets/environment/PPS_ENV_PHARMACY_PROPS.glb` | 2,400 tris, 32 GLB nodes, 14 materials, 207,264 bytes |
| Exported stock | `assets/environment/PPS_ENV_PHARMACY_STOCK.glb` | 95,848 tris, 3 GLB nodes, 15 materials, 6,019,444 bytes |
| Godot scene | `scenes/environment/pharmacy_environment.tscn` | 4 GLB instances, exterior street context, floor shader, sign, nav-region/spawn resources, 18 declared interaction markers and 8 character slots; scene references are statically checked, current engine import unverified |
| Reusable component | `scenes/environment/components/light_panel.tscn` | one ceiling panel, instanced 5 times |
| Data resources | `resources/environment/` | nav regions, spawns, interaction points, stock placements, panel material and generated tile-floor shader |

**Current static totals:** 107,992 triangles (72.0% of the 150,000 target), 326 stock
placements, 130 GLB nodes total, 117 mesh-bearing nodes in the analytic profile, 25
materials in the largest single GLB (65 material definitions summed across files), and
7,089,772 bytes across the four GLBs. `verify_environment.py` reports a coarse 140-call
heuristic (130 nodes + 10 lights); `profile_environment.py` reports 305 primitive-derived
calls for its full-room overview and 21–36 in its analytic eye-level views. These are
**static structural estimates, not Godot draw-call measurements**. The JSON reports above
are the current source of truth for their specific methods.

## 2. Completeness against the brief

The brief's list, item by item. "Present" means a named object exists at an approved
coordinate and survives validation — not that it looks finished.

| Required | State | Detail |
| --- | --- | --- |
| Approved architecture | **Present** | Floor, ceiling, four walls, two partitions, three openings, skirting, counter soffit. Interior 10.0 × 7.0 m, clear height 3.2 m. |
| Doors and windows | **Present** | Glazed entrance (3.0 × 2.4 m in the south wall), rear service door, clinical door D1, shopfront glazing, security shutter. |
| Furniture | **Present** | 24 approved `F01`–`F24` rows placed: counter, gondola, wall shelf, storage shelving, desk, fridge, waiting seating, clinical chairs and table, lockers. |
| Medicine displays | **Present** | 326 stock placements in the current generated layout; the static validator verified 326/326 on shelf boards. This verifies placement data, not clinical product identities or runtime shelf selection. |
| Clinical equipment | **Present** | BP monitor, weighing scale, thermometer, stethoscope, dispensing tray, label printer, fridge, monitor/keyboard — 32 product assets in total, `assets/equip`, `assets/elec`. |
| Workstations | **Present** | Dispensing counter with monitors, keyboard, trays; rear desk with monitor, phone, label printer. |
| Storage | **Present** | 4-tier storage shelving, lockers, stock cartons, cold chain fridge. |
| Props | **Present** | 16 procedural props in `assets/prop`, placed 31 times: queue posts, poster frames, notice board, clock, bins, leaflets, stationery. |
| Lighting | **Present** | One sun through the south glazing as the only shadow caster, four omni ceiling panels, three spots (clinical, OTC accent, dispensing), two emissive surfaces. |

**Missing objects:** none from the brief's list. Two things the plan calls for are
*deliberately* absent because they are later phases, not omissions:

- **Patient-cast crowd** (the environment's 8 placement slots remain authoring
  markers). The playable pharmacist is a separate rigged character scene.
- **Shelf-edge medicine labels.** Product identity remains runtime data; the branded
  room signage is not a source of clinical information.

## 3. Zones and circulation

| Zone | Extent X × Y (m) | Occupant content |
| --- | --- | --- |
| Z1 entrance threshold | 3.9–6.9 × 0.0–0.23 | threshold mat, entrance door leaf |
| Z2 customer waiting | 0.23–3.4 × 0.23–3.28 | 4 chairs, 4-seat bench, magazine rack, notice board |
| Z3 medicine display (OTC) | 7.2–9.77 × 0.23–3.28 | gondola, wall shelf, 326 stock placements |
| Z4 public circulation | 3.4–7.2 × 0.23–3.4 | 3 queue posts, the walking spine |
| Z5 dispensing counter | 4.0–9.77 × 3.4–4.1 | counter (top 1.05 m), monitors, trays |
| Z6 dispensing / staff aisle | 3.965–9.77 × 4.1–5.2 | label printer, sink, staff aisle |
| Z7 consultation & clinical | 0.23–3.85 × 3.4–7.0 | 2 chairs, examination table, weighing scale |
| Z8 pharmacist workstation | 6.6–8.3 × 5.2–7.0 | desk, monitor, phone, keyboard |
| Z9 storage & cold chain | 8.3–9.77 × 5.2–7.0 | fridge, storage shelving, cartons |
| Z10 staff workspace | 3.965–6.6 × 5.2–7.0 | lockers, basin, rear door |

The current static layout validator checks all nine corridors and reports zero corridor
overlaps. It tested **351 footprint pairs** and placed all 326 stock instances on boards.
The tightest corridor result and capsule clearance remain static plan tests; they do not
establish runtime route connectivity, camera clearance, or navmesh traversal.

## 4. Lighting

Energy was set by eye against renders, not by photometric target, and one full pass was
discarded for being blown out. What is in the file:

| Light | Type | Colour | Energy | Notes |
| --- | --- | --- | --- | --- |
| L1 | sun (directional) | 5 500 K | 1.4 W/m² | the **only** shadow caster |
| L2, L3 | omni, public ceiling | 5 000 K | 0.20 each | soft, no shadow |
| L4 | omni, dispensing ceiling | 5 200 K | 0.20 | slightly brighter per area |
| L5 | spot, clinical | 4 000 K | 0.35 | warm, pools in the room corner |
| L6–L8 | spots, OTC accent / dispensing | 4 600–5 000 K | 0.35 | grazing on the shelf faces |
| L9, L10 | omni, staff and storage | 5 000 K | 0.20 | |
| World | ambient | (0.62, 0.66, 0.70) | 0.55 | fills the ceiling shadow |

View transform AgX, exposure −1.6 EV. No bloom, no fog, no volumetric pass, no SSAO.
The green ceiling band and the fridge interior are the only emissive surfaces; nothing
flashes or glows.

## 5. Known limitations

1. **No owner acceptance walkthrough is recorded here.** Static renders do not establish
   circulation comfort, sightlines from behind the counter, or the read of the room in
   either player camera mode.
2. **Performance is structurally estimated, not measured for Environment 01.** The current
   validator totals 107,992 triangles and reports a coarse 140-call heuristic. The current
   analytic GLB profiler estimates 305 primitive-derived calls for a full-room overview
   and 21–36 for its eye-level views. Both are non-engine static models; neither is an FPS,
   Godot draw-call capture, or HD 520 measurement. See the production performance report.
3. **Do not compare old view numbers directly to the current profile.** The former
   65,800-triangle/196-placement/263-call snapshot is superseded. The current profile
   counts glTF primitives and uses conservative bounds for merged stock batches; its
   eye-level triangle totals can include most of the large stock batch when its bound is
   visible. Validate with Godot telemetry before optimization.
4. **Navigation is prepared, not baked.** Four rectangular `NavigationRegion3D` declarations
   and static zone coverage do not constitute an active `NavigationMesh`, connected runtime
   paths, or NPC pathfinding.
5. **Collision is authored but not runtime verified.** Static scenes contain collision
   shapes for shell/furniture and the playable scene assembles collision. The static layout
   validator does not prove that imported GLB collision, glazing, door openings, player
   capsule, or first-/third-person camera clearance behave correctly in Godot.
6. **Signage is modelled but blank**, as described in §2.
7. **No runtime interaction claim is implied by 18 markers.** Anchors are declared in
   `resources/environment/interaction_points.tres`; current reachability and binding to
   the shared player interaction contract still require the Milestone B engine walkthrough.

## 6. How to open it

```bash
# rebuild everything from the spec (no Blender needed for the GLBs)
python3 tools/environment/build_props_glb.py
python3 tools/environment/build_environment_glb.py
python3 tools/environment/build_environment_godot.py
python3 tools/environment/profile_environment.py
python3 tools/environment/verify_environment.py

# the master scene and renders need Blender
blender --background --python tools/environment/build_master_blender.py
blender --background --python tools/environment/render_environment.py
```

The renders in `docs/design/diagrams/environment/` are produced by that last command
and are the fastest way to see the room without opening Godot.
