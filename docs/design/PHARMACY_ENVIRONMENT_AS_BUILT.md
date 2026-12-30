# Pharmacy Environment 01 — As Built

> **Status:** assembled and validated, **not yet walked by the owner**.
> 2026-12-06 · branch `arena/e4d6821e-pps`
>
> This document records the room *as it now exists in files*, and says plainly where
> that differs from the approved design. The design intent lives in
> `PHARMACY_ENVIRONMENT_SPECIFICATION.md`, `PHARMACY_ZONE_SPECIFICATIONS.md` and the
> floor plan; this is the record of what was actually built from it.

## 1. What exists

| Layer | File | Notes |
| --- | --- | --- |
| Editable master | `production_assets/source_files/blender/environment/PPS_ENV_PHARMACY_MASTER.blend` | 538 objects, 459 meshes, 61 empties, 10 lights, 7 cameras, 62 materials, 19 collections; includes sidewalk, road, neighboring facades and pharmacy sign |
| Exported shell | `assets/environment/PPS_ENV_PHARMACY_STATIC.glb` | 732 tris, 20 nodes |
| Exported furniture | `assets/environment/PPS_ENV_PHARMACY_FURNITURE.glb` | 8 028 tris, 66 nodes |
| Exported props | `assets/environment/PPS_ENV_PHARMACY_PROPS.glb` | 2 400 tris, 32 nodes |
| Exported stock | `assets/environment/PPS_ENV_PHARMACY_STOCK.glb` | 54 640 tris, 3 nodes (two merged batches) |
| Godot scene | `scenes/environment/pharmacy_environment.tscn` | 4 GLB instances, exterior street context, tiled floor shader, branded sign, 24 collision bodies, 4 nav regions, 4 spawns, 18 interaction markers, 8 character slots |
| Reusable component | `scenes/environment/components/light_panel.tscn` | one ceiling panel, instanced 5 times |
| Data resources | `resources/environment/` | nav regions, spawns, interaction points, stock placements, panel material and generated tile-floor shader |

Total geometry is **65 800 triangles**, 44 % of the 150 000 room budget. The full
numeric record is in `docs/production/ENVIRONMENT_BUILD_REPORT.json` and
`ENVIRONMENT_VALIDATION.json`.

## 2. Completeness against the brief

The brief's list, item by item. "Present" means a named object exists at an approved
coordinate and survives validation — not that it looks finished.

| Required | State | Detail |
| --- | --- | --- |
| Approved architecture | **Present** | Floor, ceiling, four walls, two partitions, three openings, skirting, counter soffit. Interior 10.0 × 7.0 m, clear height 3.2 m. |
| Doors and windows | **Present** | Glazed entrance (3.0 × 2.4 m in the south wall), rear service door, clinical door D1, shopfront glazing, security shutter. |
| Furniture | **Present** | 24 approved `F01`–`F24` rows placed: counter, gondola, wall shelf, storage shelving, desk, fridge, waiting seating, clinical chairs and table, lockers. |
| Medicine displays | **Present** | 196 stock instances on 3 units, every one verified to sit on a real shelf board read back out of the furniture geometry. |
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
| Z3 medicine display (OTC) | 7.2–9.77 × 0.23–3.28 | gondola, wall shelf, 196 stock facings |
| Z4 public circulation | 3.4–7.2 × 0.23–3.4 | 3 queue posts, the walking spine |
| Z5 dispensing counter | 4.0–9.77 × 3.4–4.1 | counter (top 1.05 m), monitors, trays |
| Z6 dispensing / staff aisle | 3.965–9.77 × 4.1–5.2 | label printer, sink, staff aisle |
| Z7 consultation & clinical | 0.23–3.85 × 3.4–7.0 | 2 chairs, examination table, weighing scale |
| Z8 pharmacist workstation | 6.6–8.3 × 5.2–7.0 | desk, monitor, phone, keyboard |
| Z9 storage & cold chain | 8.3–9.77 × 5.2–7.0 | fridge, storage shelving, cartons |
| Z10 staff workspace | 3.965–6.6 × 5.2–7.0 | lockers, basin, rear door |

All nine corridors pass their clear-width test. The tightest is **C5 at 0.90 m**, the
clinical-room door approach, then C4, C7 and C9 at 0.90 m. All are at or above the
specified minimum and leave clearance for the 0.40 m agent radius. Nothing overlaps a
corridor: 276 footprint pairs tested, 0 collisions inside a route.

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

1. **Nobody has walked it.** Every view is a still. Circulatory comfort, sightlines from
   behind the counter and the read of the room on entry can only be judged in motion,
   on the target hardware, by the owner.
2. **Performance is analysed, not measured.** No Godot binary was available
   (release downloads are unreachable from the build environment). Section 3 of
   `ENVIRONMENT_PERFORMANCE_PROFILE.json` is a frustum-culled cost model over the
   shipped GLBs. See "Performance" in the production report for the numbers and the
   exact procedure to turn them into frame times.
3. **Draw calls exceed the plan's own 40-per-view target** in most views (83–109 at eye
   height). The plan's figure was written before stock existed as geometry. Closing the
   gap means merging static furniture parts per material, which loses the parent/child
   structure the interaction system relies on; it is left as a decision for Phase 11 with
   a measurement on real hardware, not pre-empted here.
4. **Navigation is prepared, not baked.** Four rectangular `NavigationRegion3D` nodes
   carry the walkable rectangles (corner metadata only). A real `NavigationMesh` bake
   needs the engine, and hand-authored geometry here would be a guess dressed up as a
   result.
5. **Collision covers furniture footprints, not the shell.** Walls get their collision
   from the shell GLB only when the importer generates it; the 24 `StaticBody3D` boxes
   are furniture. This is sufficient for a walking test and is flagged for Phase 10.
6. **Signage is modelled but blank**, as described in §2.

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
