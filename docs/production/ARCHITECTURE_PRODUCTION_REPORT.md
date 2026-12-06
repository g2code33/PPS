# Architecture Production Report — Pharmacy Shell

**Date:** 2026-12-06
**Scope:** the architectural shell of Environment 01 only. **No furniture, characters or
gameplay systems were created.** The Godot main scene was not touched.

---

## 1. What was produced

| Deliverable | Location | Status |
| --- | --- | --- |
| 23 runtime GLB assets | `assets/{architecture,floor,doors}/` | ✅ built and validated |
| Blender source script | `tools/architecture/build_shell_blender.py` | ⚠️ written, **not executed** |
| `.blend` source files | `production_assets/source_files/blender/` | ❌ **not produced** — see §6 |
| Geometry spec (single source of truth) | `tools/architecture/shell_spec.py` | ✅ |
| GLB producer (no Blender needed) | `tools/architecture/build_shell_glb.py` | ✅ run |
| Validators | `verify_shell.py`, `check_assembly.py` | ✅ run, passing |
| Preview render | `docs/design/diagrams/render_shell_overview.png` | ✅ |
| Build + validation JSON | `docs/production/ARCHITECTURE_*.json` | ✅ |

## 2. Assets, triangles and sizes

23 assets · **864 triangles total** · 33 draw calls ·
226 KB of geometry. The entire shell is **0.6 % of the 150k-triangle room budget** — the
shell was never going to be the constraint, and this leaves the budget untouched for
furniture and product density.

Adjacent elements meet edge-to-edge rather than overlapping (see the 550-pair
interpenetration test in §4), which is what keeps the room free of z-fighting. Total
surface thickness is 50 mm on the floor and ceiling planes; the walls close the room.

| Asset | Path | Tris | Draws | Mats | Size (m) |
| --- | --- | --- | --- | --- | --- |
| `PPS_ENV_CEILING` | `assets/floor/PPS_ENV_CEILING.glb` | 60 | 2 | 2 | 9.54 × 6.54 × 0.05 |
| `PPS_ENV_CEILING_SOFFIT` | `assets/floor/PPS_ENV_CEILING_SOFFIT.glb` | 24 | 2 | 2 | 5.77 × 1.2 × 0.58 |
| `PPS_ENV_DETAIL_SKIRTING_RUN` | `assets/floor/PPS_ENV_DETAIL_SKIRTING_RUN.glb` | 48 | 1 | 1 | 9.54 × 6.54 × 0.1 |
| `PPS_ENV_DOOR_CLINICAL` | `assets/doors/PPS_ENV_DOOR_CLINICAL.glb` | 72 | 3 | 3 | 0.9 × 0.16 × 2.1 |
| `PPS_ENV_DOOR_ENTRANCE` | `assets/doors/PPS_ENV_DOOR_ENTRANCE.glb` | 96 | 3 | 3 | 0.9 × 0.075 × 2.4 |
| `PPS_ENV_DOOR_STAFF` | `assets/doors/PPS_ENV_DOOR_STAFF.glb` | 36 | 2 | 2 | 0.9 × 0.14 × 2.1 |
| `PPS_ENV_FLOOR` | `assets/floor/PPS_ENV_FLOOR.glb` | 12 | 1 | 1 | 10 × 7 × 0.05 |
| `PPS_ENV_MOD_CEILING_600` | `assets/floor/PPS_ENV_MOD_CEILING_600.glb` | 12 | 1 | 1 | 0.58 × 0.58 × 0.02 |
| `PPS_ENV_MOD_ELECTRICAL` | `assets/floor/PPS_ENV_MOD_ELECTRICAL.glb` | 24 | 1 | 1 | 0.166 × 0.01 × 0.086 |
| `PPS_ENV_MOD_SKIRTING_600` | `assets/floor/PPS_ENV_MOD_SKIRTING_600.glb` | 12 | 1 | 1 | 0.6 × 0.012 × 0.1 |
| `PPS_ENV_MOD_WALL_1200` | `assets/architecture/PPS_ENV_MOD_WALL_1200.glb` | 12 | 1 | 1 | 1.2 × 0.115 × 3.2 |
| `PPS_ENV_MOD_WALL_600` | `assets/architecture/PPS_ENV_MOD_WALL_600.glb` | 12 | 1 | 1 | 0.6 × 0.115 × 3.2 |
| `PPS_ENV_MOD_WALL_CORNER` | `assets/architecture/PPS_ENV_MOD_WALL_CORNER.glb` | 24 | 1 | 1 | 0.6 × 0.6 × 3.2 |
| `PPS_ENV_MOD_WALL_DOOR` | `assets/architecture/PPS_ENV_MOD_WALL_DOOR.glb` | 36 | 1 | 1 | 0.9 × 0.115 × 3.2 |
| `PPS_ENV_PARTITION_P1` | `assets/architecture/PPS_ENV_PARTITION_P1.glb` | 12 | 1 | 1 | 0.115 × 3.37 × 3.18 |
| `PPS_ENV_PARTITION_P2` | `assets/architecture/PPS_ENV_PARTITION_P2.glb` | 36 | 1 | 1 | 3.735 × 0.115 × 3.15 |
| `PPS_ENV_SHUTTER` | `assets/doors/PPS_ENV_SHUTTER.glb` | 12 | 1 | 1 | 3 × 0.05 × 0.3 |
| `PPS_ENV_WALL_EAST` | `assets/architecture/PPS_ENV_WALL_EAST.glb` | 12 | 1 | 1 | 0.23 × 7 × 3.18 |
| `PPS_ENV_WALL_NORTH` | `assets/architecture/PPS_ENV_WALL_NORTH.glb` | 36 | 1 | 1 | 9.54 × 0.23 × 3.18 |
| `PPS_ENV_WALL_SOUTH` | `assets/architecture/PPS_ENV_WALL_SOUTH.glb` | 72 | 1 | 1 | 9.54 × 0.23 × 3.18 |
| `PPS_ENV_WALL_WEST` | `assets/architecture/PPS_ENV_WALL_WEST.glb` | 12 | 1 | 1 | 0.23 × 7 × 3.18 |
| `PPS_ENV_WINDOW_GLAZING` | `assets/doors/PPS_ENV_WINDOW_GLAZING.glb` | 72 | 2 | 2 | 3 × 0.05 × 2.4 |
| `PPS_ENV_WINDOW_WAITING` | `assets/doors/PPS_ENV_WINDOW_WAITING.glb` | 120 | 3 | 3 | 2.7 × 0.08 × 1.5 |

## 3. Dimensions — all match the approved blueprint

| Element | Specified | Built |
| --- | --- | --- |
| Interior | 10.000 × 7.000 m | ✅ |
| Ceiling height | 3.200 m | ✅ |
| Exterior wall thickness | 0.230 m | ✅ all four walls |
| Partition thickness | 0.115 m | ✅ P1, P2 |
| Entrance opening | 3.000 × 2.400 m at X 3.90–6.90 | ✅ |
| Waiting window | 2.700 × 1.500 m, sill 0.900 m at X 0.60–3.30 | ✅ |
| Rear service door | 0.900 × 2.100 m at X 3.98–4.88 | ✅ |
| Clinical door D1 | 0.900 × 2.100 m at X 2.60–3.50 | ✅ |
| Clinical partition P1 | X 3.850, Y 3.40–7.00 | ✅ |
| Counter soffit | Z 2.600, X 4.00–9.77 | ✅ |

No dimension was changed. **No correction to the approved layout was required.**

## 4. Validation results

Three independent checks, all passing:

| Check | What it proves | Result |
| --- | --- | --- |
| `verify_shell.py` | Per-asset: GLB structure, local bbox vs spec, normals unit-length, triangle winding agrees with normals, UVs present, material names and PBR ranges, provenance extras, register row, hinge origins | **PASS** 0 errors |
| `check_assembly.py` | Assembled: floor coverage, four walls enclose and are the right thickness, all four openings actually exist in the geometry, window sill solid below 0.9 m, ceiling at 3.20 m, partition positions, and **550 interpenetration pairs** | **PASS** 0 errors |
| `validate_assets.py` | Repository-wide gate: naming, register cross-check, budgets, draw calls | **PASS** 0 errors, 7 warnings (multi-material assets — see §5) |

### Defects found and fixed during this task

The pipeline caught **eight defect classes** that would otherwise have shipped:

1. **Five assets authored in local instead of DCS coordinates** (both windows, clinical door and staff door and the entrance). Their doors would have appeared at the wrong end of the building. Caught by the interpenetration test.
2. **Wall corners interpenetrating** — south/north walls ran the full 10 m through the east/west walls.
3. **Walls passing through the ceiling slab** — several visible z-fighting surfaces from inside the room.
4. **Soffit 30 mm inside the east wall.**
5. **The security shutter was fully buried inside the south wall** — physically present but invisible, and inside a wall it would have been unopenable. Moved to a surface-mounted head box on the street face (projects 180 mm), where it now reads correctly in the overview render.
6. **Wall kit modules were written to `assets/floor/`** alongside the ceiling kit. Moved to `assets/architecture/` with the walls they belong to.
7. **My own validator was wrong twice**: it compared local geometry against a world bbox (14 false failures), and it ignored asset origins when assembling (35 false failures). Both fixed; the real defects above were only visible after fixing the checker.
8. A latent Blender API break (`mat.blend_method` removed in 4.2+) fixed pre-emptively in the script.

## 5. Known warnings (accepted)

Seven assets use 2–3 primitives instead of 1, because one primitive is emitted per
material. `PPS_ENV_DOOR_ENTRANCE` needs three materials (aluminium, clear glass, frosted
glass) and cannot be a single draw call without a texture atlas. For a hero door, three
draw calls is the correct trade. Recorded rather than suppressed.

## 6. Honest limitations — read this before planning the next stage

1. **No `.blend` files exist.** Blender is not installed in this environment and its
   runtime libraries could not be obtained (`apt` mirrors unreachable, `pip install bpy`
   fails on `libXrender.so.1`). The Blender script is written, syntax-checked and reviewed,
   but **has never been run**. Running it on your machine is the first action of the next
   stage.
2. **Godot has not opened these files.** "Import compatibility" is verified *structurally*
   (valid glTF 2.0, correct extensions, Y-up, no unsupported features) — not by an actual
   engine import. This is why the assets are `approved`, not `integrated`.
3. **No real render exists.** Blender's renderer was unavailable, so the preview is a
   software-rasterised shaded view generated from the same spec. It proves geometry and
   layout, **not** material quality or lighting. Do not judge finish from it.
4. **No textures.** All 11 materials are flat PBR factors. Texture work is batch G1's
   remaining half.
5. **No UV2 / lightmaps** yet — the GLBs carry TEXCOORD_0 only. The Blender script adds
   UV2; the pure-Python producer cannot.

## 7. Recommended next stage

**Do these three things, in order, before any furniture work:**

1. **Blender hand-off (30 min).** Run
   `blender --background --python tools/architecture/build_shell_blender.py`.
   Then run `verify_shell.py` again — it will validate the regenerated GLBs, and the
   `.blend` sources will exist with proper bevels and UV2. Diff the triangle counts
   against §2; bevels should raise them modestly.
2. **Godot import test (15 min).** Drop `assets/architecture`, `assets/floor`, `assets/doors`
   into a new `scenes/environment/pharmacy_shell.tscn`, instance all 23 assets at their
   DCS origins using the conversion in `PHARMACY_ARCHITECTURAL_BLUEPRINT.md` §3.2, and
   walk it at 1.62 m eye height. This closes validation stage 3 and is the **G1 gate**.
3. **Texture pass.** Source the floor tile, paint and ceiling textures from Poly Haven /
   ambientCG (CC0), pack ORM, and apply. Then the shell is genuinely finished and batch
   G2 (doors) and G3 (shelving) can begin.

## 8. Open decisions carried forward

- **ADR-008** (parametric vs AI generation) is still unapproved — though this task is now
  evidence for the parametric case: 23 architecture assets in one pass, dimension-exact,
  zero licence exposure, no generator used.
- **Reference photography** still outstanding; the shell is dimensionally correct but its
  *finish* (tile colour, paint tone, signage) is still unverified against real pharmacies.
- **Git LFS** still undecided; 226 KB of GLB is fine now, but batch G3 adds product density.
