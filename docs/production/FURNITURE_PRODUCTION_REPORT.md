# Furniture Production Report — Pharmacy Interior Fixtures

**Date:** 2026-12-06
**Scope:** the furniture, shelving and fixed interior fixtures of Environment 01.
**No architecture was redesigned. No gameplay interaction was implemented. No
existing asset was overwritten.** The Godot main scene is untouched.

---

## 1. What was produced

| Deliverable | Location | Status |
| --- | --- | --- |
| **27 runtime GLB assets** | `assets/furn/`, `assets/shelf/`, `assets/prop/` | ✅ built, validated |
| Furniture preview sheet | `docs/design/diagrams/furniture_preview_sheet.png` | ✅ |
| Furniture-in-shell view | `docs/design/diagrams/render_furniture_in_shell.png` | ✅ |
| Blender source script | `tools/furniture/build_furniture_blender.py` | ⚠️ written, **not executed** |
| `.blend` source files | `production_assets/source_files/blender/furniture/` | ❌ **not produced** — folder carries a README explaining why; see §6 |
| Geometry spec (single source of truth) | `tools/furniture/furniture_spec.py` | ✅ |
| GLB producer | `tools/furniture/build_furniture_glb.py` | ✅ run |
| Per-asset validator | `tools/furniture/verify_furniture.py` | ✅ **PASS 0 errors** |
| Placement / clearance checker | `tools/furniture/check_placement.py` | ✅ **PASS 0 errors** |
| Reports | `docs/production/FURNITURE_{BUILD,VALIDATION,PLACEMENT}_REPORT.json` | ✅ |
| Asset register | `docs/production/ASSET_REGISTER.md` | ✅ 27 rows → `approved` |

**Total: 7,540 triangles, 695 KB, 101 nodes,
of which 47 are separately movable.**

For context, the whole furniture set is **5 % of the 150k-triangle room budget**.
The 13.9 m² of furniture footprint from the approved plan occupies 20 % of the floor.

## 2. Every asset

| Asset | Cat | W × D × H (mm) | Placement | Tris | Movable | Export |
| --- | --- | --- | --- | --- | --- | --- |
| `PPS_FURN_CONSULT_CHAIR` | FURN | 500 × 900 × 540 | F10 , F11 | 356 | 0 | `assets/furn/PPS_FURN_CONSULT_CHAIR.glb` |
| `PPS_FURN_CONSULT_DESK` | FURN | 1000 × 750 × 700 | F09 @ X 0.40, Y 4.30 | 380 | 1 | `assets/furn/PPS_FURN_CONSULT_DESK.glb` |
| `PPS_FURN_COUNTER_END_RETURN` | FURN | 1170 × 1050 × 700 | F08 @ X 8.60, Y 3.40 | 156 | 2 | `assets/furn/PPS_FURN_COUNTER_END_RETURN.glb` |
| `PPS_FURN_DISPENSING_COUNTER` | FURN | 3700 × 1450 × 700 | F07 @ X 4.00, Y 3.40 | 552 | 5 | `assets/furn/PPS_FURN_DISPENSING_COUNTER.glb` |
| `PPS_FURN_FRIDGE_HOUSING` | FURN | 700 × 1440 × 750 | F23a @ X 8.45, Y 6.25 *(provisional)* | 228 | 1 | `assets/furn/PPS_FURN_FRIDGE_HOUSING.glb` |
| `PPS_FURN_MEASURE_CHAIR` | FURN | 500 × 900 × 500 | F24 @ X 2.30, Y 5.60 | 308 | 0 | `assets/furn/PPS_FURN_MEASURE_CHAIR.glb` |
| `PPS_FURN_MEASURE_TABLE` | FURN | 850 × 780 × 550 | F14 @ X 2.20, Y 6.30 | 296 | 0 | `assets/furn/PPS_FURN_MEASURE_TABLE.glb` |
| `PPS_FURN_MOD_COUNTER_1200_CUPBOARD` | FURN | 1200 × 1050 × 700 | kit — not placed | 156 | 2 | `assets/furn/PPS_FURN_MOD_COUNTER_1200_CUPBOARD.glb` |
| `PPS_FURN_MOD_COUNTER_1200_DRAWERS` | FURN | 1200 × 1050 × 700 | kit — not placed | 168 | 1 | `assets/furn/PPS_FURN_MOD_COUNTER_1200_DRAWERS.glb` |
| `PPS_FURN_MOD_COUNTER_1200_OPEN` | FURN | 1200 × 1050 × 700 | kit — not placed | 108 | 0 | `assets/furn/PPS_FURN_MOD_COUNTER_1200_OPEN.glb` |
| `PPS_FURN_MOD_DESK_1200` | FURN | 1200 × 750 × 650 | kit — not placed | 320 | 0 | `assets/furn/PPS_FURN_MOD_DESK_1200.glb` |
| `PPS_FURN_OFFICE_CHAIR` | FURN | 600 × 1000 × 600 | F21 @ X 7.05, Y 5.70 | 432 | 1 | `assets/furn/PPS_FURN_OFFICE_CHAIR.glb` |
| `PPS_FURN_PREP_BENCH` | FURN | 1450 × 1200 × 600 | F16 @ X 5.10, Y 6.40 | 380 | 1 | `assets/furn/PPS_FURN_PREP_BENCH.glb` |
| `PPS_FURN_STAFF_LOCKER` | FURN | 550 × 1800 × 650 | F18 @ X 6.00, Y 5.25 | 300 | 2 | `assets/furn/PPS_FURN_STAFF_LOCKER.glb` |
| `PPS_FURN_STORAGE_CABINET` | FURN | 780 × 1800 × 450 | F25 @ X 8.32, Y 5.23 *(provisional)* | 264 | 2 | `assets/furn/PPS_FURN_STORAGE_CABINET.glb` |
| `PPS_FURN_WAITING_BENCH` | FURN | 530 × 850 × 1900 | F01 @ X 0.30, Y 0.60 | 144 | 0 | `assets/furn/PPS_FURN_WAITING_BENCH.glb` |
| `PPS_FURN_WAITING_CHAIR` | FURN | 520 × 850 × 500 | F02 , F03 , F04 | 296 | 0 | `assets/furn/PPS_FURN_WAITING_CHAIR.glb` |
| `PPS_FURN_WALL_CABINET` | FURN | 1200 × 800 × 322 | F26 @ X 4.20, Y 4.15, Z 1.85 *(provisional)* | 240 | 2 | `assets/furn/PPS_FURN_WALL_CABINET.glb` |
| `PPS_FURN_WORKSTATION_DESK` | FURN | 1500 × 950 × 650 | F19 @ X 6.70, Y 6.35 | 524 | 2 | `assets/furn/PPS_FURN_WORKSTATION_DESK.glb` |
| `PPS_PROP_SINK` | PROP | 600 × 1200 × 550 | F17 @ X 5.15, Y 6.45 | 348 | 0 | `assets/prop/PPS_PROP_SINK.glb` |
| `PPS_FURN_MEDICINE_SHELF` | SHELF | 900 × 1500 × 1600 | F05 @ X 7.40, Y 0.70 | 348 | 6 | `assets/shelf/PPS_FURN_MEDICINE_SHELF.glb` |
| `PPS_FURN_MOD_SHELF_600_1500` | SHELF | 600 × 1500 × 400 | kit — not placed | 204 | 3 | `assets/shelf/PPS_FURN_MOD_SHELF_600_1500.glb` |
| `PPS_FURN_MOD_SHELF_600_1800` | SHELF | 600 × 1800 × 400 | kit — not placed | 240 | 4 | `assets/shelf/PPS_FURN_MOD_SHELF_600_1800.glb` |
| `PPS_FURN_MOD_SHELF_600_1950` | SHELF | 600 × 1950 × 400 | kit — not placed | 240 | 4 | `assets/shelf/PPS_FURN_MOD_SHELF_600_1950.glb` |
| `PPS_FURN_SHELF_UPRIGHT` | SHELF | 58 × 1950 × 82 | kit — not placed | 60 | 0 | `assets/shelf/PPS_FURN_SHELF_UPRIGHT.glb` |
| `PPS_FURN_SHELF_WALL` | SHELF | 352 × 1800 × 2200 | F06 @ X 9.42, Y 0.70 | 228 | 4 | `assets/shelf/PPS_FURN_SHELF_WALL.glb` |
| `PPS_FURN_STORAGE_SHELF` | SHELF | 500 × 1950 × 1200 | F22 @ X 9.27, Y 5.35 | 264 | 4 | `assets/shelf/PPS_FURN_STORAGE_SHELF.glb` |

`Movable` counts drawers, hinged doors, removable shelves, trays and the task
chair's swivel seat — each one a separate node with its own pivot, so a future
animation is one translation or one rotation and the rest of the asset never moves.

## 3. Construction language

A coherent modern Ghanaian community pharmacy, built from a small kit:

- **Counters and cupboards** — 18 mm laminate carcass on a 100 mm recessed
  aluminium kickplate, 40 mm laminate worktop, brushed-steel pulls.
- **Desks and tables** — laminate top on a steel tube frame, black powder coat,
  modesty panel on the patient side.
- **Shelving** — white powder-coated slotted uprights with melamine boards and a
  near-white shelf-edge label strip on every display tier, galvanised for backstock.
- **Seating** — deep-green upholstery (the brand accent, not a bright green), timber
  frame on the waiting bench, steel legs elsewhere. No arms on the waiting or
  measurement chairs; arms only where a patient rests a cuffed arm.
- **Clinical surfaces** — stainless worktop and splashback on the preparation
  bench and the basin, because those are the surfaces that get cleaned.

Eleven `PPS_MAT_*` materials are shared verbatim with the architectural shell, so
the shell and the furniture use one material library. Nineteen are new furniture
surfaces.

## 4. Validation — two suites, both passing

| Suite | What it proves | Result |
| --- | --- | --- |
| `verify_furniture.py` | GLB structure, **geometry inside the declared envelope**, unit normals, **triangle winding agrees with the normal**, non-degenerate UVs, material names and library membership, provenance extras, node naming, **pivot inside the envelope with a declared axis**, register rows, triangle budget | **PASS** 0 errors |
| `check_placement.py` | every approved plan row is placed exactly once, **footprint matches the plan**, containment, headroom, **231 pairwise clashes** including walls and partitions, **9 corridors clear**, **3 door approaches clear**, **47 pivots** | **PASS** 0 errors |
| `validate_assets.py` (repo-wide) | naming, register cross-check, budgets | **PASS** 0 errors, 79 warnings |

The 79 warnings are all "this mesh uses more than one primitive", which happens
because one primitive is emitted per material. A door with an aluminium frame, a
glass panel and a steel handle genuinely needs three. Recorded, not suppressed.

### Defects found and fixed

The pipeline caught real problems that would otherwise have shipped:

1. **Each GLB node's accessors pointed at the first node's buffer.** Movable drawers
   and doors were exporting the *body's* vertices. Caught by the envelope check.
2. **Z-up was never converted to glTF Y-up** for the vertices — only the node
   translations. Every mesh was rotated 90° against its own pivot. Caught by the
   envelope check.
3. **Drawers were built outward from their face**, so every closed drawer stuck
   0.5 m into the room. Caught by the placement checker.
4. **The sink was a solid block** with the basin sealed inside it; rebuilt as a
   carcass with a genuinely open basin well. Caught by the preview render.
5. **Locker and cabinet doors stood in front of their carcasses**, exceeding their
   approved depths.
6. **A duplicated seat-shell volume** in the waiting chair.
7. **The wall cabinet hung at 1.55 m**, inside the staff aisle's walking band;
   raised to 1.85 m so it only occupies head room.
8. **The lockable cabinet had no clear floor in Z9** — three attempted positions
   clashed with the backstock rack or the refrigerator plinth before one fitted.
9. **Prism side normals were not unit length**, which shades incorrectly in engine.
10. **Two `origin` values were not the base-centre** of their assets, which would
    have made the drop-in-at-y=0 convention wrong for those pieces.

## 5. Design decisions you should know about

Three things were decided during production and are recorded here rather than
buried in the code:

1. **The counter's drawers and cupboard open on the STAFF side.** The brief says
   "3 locked drawers west", and the plan does not say which face they are on. I
   put them on the north face. A pharmacist cannot retrieve a bag from the customer
   side of their own counter. The public face is instead a clean panelled front with
   the 1.05 / 1.45 m shelves as specified.
2. **Assets are authored axis-aligned in room orientation.** The previous stage's
   worst bug was five assets authored in a local frame and placed as if absolute.
   Authoring in room orientation removes every 90° placement rotation; the waiting
   bench, which runs along the west wall, is modelled running north–south like it
   sits in the room.
3. **Three items are marked PROVISIONAL.** They are required by this brief but are
   *not* in the approved placement plan, so their positions need your sign-off:
   the lockable storage cabinet, the glazed wall cabinet, and the refrigerator
   plinth. The objects themselves are dimensioned and validated like everything
   else — only the *where* is unapproved.

## 6. Honest limitations — read before planning the next stage

1. **No `.blend` files exist.** Blender is not installed here and `bpy` cannot
   import (missing `libXrender.so.1`; no package mirrors). `build_furniture_blender.py`
   is written, syntax-checked and reviewed, but **has never run**. Running it is the
   first action of the next stage.
2. **Godot has not opened these files.** Import compatibility is verified
   *structurally* — valid glTF 2.0, Y-up, closed winding, unit normals, no
   unsupported features — not by an engine import. The assets are `approved`,
   not `integrated`.
3. **The preview sheet is not a render.** It is a software rasteriser with flat
   shading and one light, generated from the same spec. Use it to judge proportion
   and silhouette only. It cannot show you the laminate grain, the fabric or the
   lighting, because none of those exist yet.
4. **No textures, no UV2.** Every material is a flat PBR factor. UVs are
   metre-scaled and tiling-ready; the Blender script adds UVMap_Lightmap, but the
   tested GLBs carry TEXCOORD_0 only.
5. **No collision proxies are exported.** Collision is specified, not built —
   each asset declares its collision volumes in the spec, and Godot will need
   `-col` or explicit shapes. The plan is one box per asset plus a second volume
   for the counter, shelves and the workstation.

## 7. What the placement checker found about the approved plan

Worth your attention, because it is a real constraint rather than a defect:

- **The approved plan dimensions wall-backed furniture to the STRUCTURAL wall
  line**, 0.23 m behind the finished inner face. Desks, the prep bench, the sink
  and the storage rack are therefore modelled to sit *into* the wall recess. This
  is fine in a real building, but in engine either the wall finish or the furniture
  needs a small negative offset. It is reported as a note per asset, not an error.
- **Z9 (storage and cold chain) has very little free floor.** The refrigerator,
  the backstock rack and a lockable cabinet together consume nearly all of it. The
  cabinet only has one position that clears everything. If the owner wants more
  storage, that is a plan change, not an asset change.
- **The preparation bench and the hand-wash sink overlap by design.** The sink is
  set into the bench run, which is how a dispensing bench is actually built. The
  checker treats them as one physical object.

## 8. Integration instructions

**In Blender (to create the sources):**

```bash
blender --background --python tools/furniture/build_furniture_blender.py
python3 tools/furniture/verify_furniture.py     # re-validate the new GLBs
```

**In Godot 4.7.2:**

1. Copy `assets/furn`, `assets/shelf`, `assets/prop` into the project (they are
   already in the repository at those paths).
2. Import each `.glb`; confirm **Y-up**, no scale change, and that the materials
   import as `StandardMaterial3D` with the `PPS_MAT_*` names.
3. Each asset's root node is `SM_<ASSET_ID>_ROOT`, located at the asset's
   **base-centre**. Instance it and set only `position` — **no rotation** — using
   the DCS→Godot conversion:
   `x = DCS_X − 5.0`, `y = DCS_Z`, `z = 3.5 − DCS_Y`,
   with `DCS_X = placement.x0 + size.x / 2`, `DCS_Y = placement.y0 + size.y / 2`.
   The full table of placements is in `furniture_spec.py` under each asset's
   `"placement"` key.
4. Movable parts are **child nodes**, already at their pivots:
   - drawers — translate along the node's `slide_axis` (0, 0, ±1) in local space
   - hinged doors — rotate about local Z
   - removable shelves — translate along local Y (up)
   - the task chair's `SEAT` node — rotate about local Z
5. **Collision:** add one `StaticBody3D` + `BoxShape3D` per asset from its
   `collision` entry. Do not use the visual mesh as a trimesh.
6. Do **not** replace `scenes/boot/foundation_check.tscn`. Add the furniture to a
   new environment scene.

## 9. Recommended next stage

1. **Blender hand-off** (~30 min) — produce the `.blend` sources and re-validate.
2. **Godot import + walk test** — the G1 gate. Place all 27 assets and walk the
   room at 1.62 m. Confirm the 1.10 m staff aisle and the 0.90 m staff gate feel
   right, and that no counter edge is at the wrong height.
3. **Texture pass** — Poly Haven / ambientCG (CC0) laminate, tile and fabric;
   pack ORM; apply. Then the furniture reads as finished rather than blocked-out.
4. **Equipment batch** — the clinical equipment (scale, stadiometer, BP monitor,
   refrigerator) is deliberately out of scope here and is the next asset batch.

## 10. Open decisions carried forward

- **The three provisional placements** need sign-off (lockable cabinet, wall
  cabinet, fridge plinth).
- **ADR-008** (parametric building vs image-to-3D) is still unapproved. This task is
  further evidence for the parametric case: 27 dimension-exact assets, zero licence
  exposure, no generator used, 7.5k triangles.
- **Structural-vs-finished wall line** — whether to move the wall finish or accept a
  small offset. Affects 7 assets.
- **Git LFS** — 712 KB of furniture GLB is still fine, but the texture pass will
  change that.
