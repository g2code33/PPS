# Asset Register

Single source of truth for asset provenance and licensing.
**Compulsory: an asset without a cleared row here is not committed.** Enforced by
`tools/validate_assets.py`, which fails any `.glb` whose asset ID has no row in this file.

> **2026-12-06 — PROMPT 18 audit note.** No assets were added, removed or re-licensed by
> the audit. `export_presets.cfg` is configuration, not an asset. No build of any kind has
> ever been produced, so no exported resource has been validated in-engine; the
> `integrated` status of the P17 UI layer (18 icons + 26 audio files) refers to them
> being referenced by shipped scenes, not to an engine having loaded them.

## Schema

| Field | Meaning |
| --- | --- |
| `asset_id` | Canonical ID per `ASSET_STANDARD.md` §3 |
| `name` | Human-readable name |
| `category` | `ARCH` `FLOOR` `DOOR` `FURN` `SHELF` `PACK` `EQUIP` `ELEC` `CHAR` `CUSTOMER` `PROP` `LIGHT` `SIGN` `SW` `AUD` `UI` |
| `source` | URL or library the asset came from |
| `creator` | Generator, artist or provider |
| `location` | File path in this repository |
| `licence` | Exact licence identifier |
| `attribution` | `Yes` / `No`, and the exact credit line if `Yes` |
| `commercial` | Is commercial use permitted? |
| `modifications` | What changed from the original |
| `acquired` | Date acquired (ISO) |
| `status` | `pending` → `approved` → `integrated`; or `rejected` |

**Status meaning:** `pending` = identified, not yet built · `approved` = clear to build and
licence known · `integrated` = in its declared shipped location and passed all three
validation stages.

> **2026-12-06 — architectural shell built.** The 23 `PPS_ENV_*` shell assets are now
> `approved`: geometry has been produced into `assets/`, and it passes scale, normal,
> winding, material, UV, provenance and assembly validation. They are **not** `integrated`
> because stage 3 (in-engine import) could not be performed — no Godot executable was
> available. See `ARCHITECTURE_PRODUCTION_REPORT.md`.

> **2026-12-06 — furniture collection built.** The 27 furniture, shelving and fixture
> assets in `tools/furniture/furniture_spec.py` are `approved`: geometry is in
> `assets/furn`, `assets/shelf` and `assets/prop`, and passes envelope, normal, winding,
> UV, material, provenance, pivot and placement validation. They are **not** `integrated`
> for the same reason as the shell: no Godot executable was available, so the in-engine
> import stage has not been performed. See `FURNITURE_PRODUCTION_REPORT.md`.
> **2026-12-06 — medicines, packaging and clinical equipment built.** 32 assets in
> `tools/products/product_spec.py` are `approved`: geometry is in `assets/pack`,
> `assets/equip` and `assets/elec`, and passes envelope, normal, winding, UV, material,
> provenance, pivot, clinical-boundary, distinctness and plan-fit validation. Every row's
> licence is **self-authored** — nothing in this collection is third-party, and the
> stethoscope, which the inventory had provisionally marked `CC0 (verify)`, was modelled
> from scratch instead so there is nothing to verify. Not `integrated`: no Godot executable
> was available for the in-engine import stage. See `PRODUCT_PRODUCTION_REPORT.md`.
> Rows are pre-seeded from `tools/assets/asset_inventory_data.py` so that licence
> provenance is decided *before* an asset exists, not afterwards.
>
> Packaging rows deliberately record **no** medicine identity, strength or dose
> information in this file either. The asset is a container; what goes in it is clinical
> data with a cited source (`CLINICAL_CONTENT_SPEC.md` §2.1).

---

## Provenance summary

| Licence class | Count | Notes |
| --- | --- | --- |
| Self-authored (PPS) | 92 | No obligation, no risk |
| Self-authored + CC0 texture | 1 | CC0 imposes no attribution |
| Mixamo (in-build only) | 5 | **Never commit raw files** |
| CC0 (verify at download) | 1 | Verify per asset |
| Godot built-in (MIT) | 7 | Engine notice only |

Most assets in this inventory require no in-game attribution. The policy is to prefer
CC0 and self-authored works. The approved V14 customer is an explicit exception:
Raven67’s shirt readme requests credit and a link when sharing or reuploading the
artwork, so that obligation is recorded in the V14 row and `THIRD_PARTY_NOTICES.md`
and displayed by the in-game Credits screen.


---

## 1. Architecture (shell)

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_FURN_MOD_COUNTER_1200_DRAWERS` | Counter bay module, drawers (variant A) | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MOD_COUNTER_1200_DRAWERS.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_COUNTER_1200_OPEN` | Counter bay module, open (variant B) | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MOD_COUNTER_1200_OPEN.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_COUNTER_1200_CUPBOARD` | Counter bay module, cupboard (variant C) | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MOD_COUNTER_1200_CUPBOARD.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_SHELF_600_1500` | Shelf bay module, 1.50 m (variant A) | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_MOD_SHELF_600_1500.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_SHELF_600_1800` | Shelf bay module, 1.80 m (variant B) | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_MOD_SHELF_600_1800.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_SHELF_600_1950` | Shelf bay module, 1.95 m (variant C) | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_MOD_SHELF_600_1950.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_STORAGE_CABINET` | Lockable storage cabinet, 2-door | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_STORAGE_CABINET.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_WALL_CABINET` | Wall-mounted glazed cabinet | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_WALL_CABINET.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_FRIDGE_HOUSING` | Refrigerator plinth + log cleat | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_FRIDGE_HOUSING.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_PHARMACY_MAIN` | Pharmacy shell assembly | ARCH | local production | PPS | `scenes/environment/pps_env_pharmacy_main.tscn` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_ENV_WALL_NORTH` | Rear wall assembly | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_WALL_NORTH.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_WALL_SOUTH` | Street frontage wall assembly | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_WALL_SOUTH.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_WALL_EAST` | East wall | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_WALL_EAST.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_WALL_WEST` | West wall | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_WALL_WEST.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_PARTITION_P1` | Clinical room east partition | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_PARTITION_P1.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_PARTITION_P2` | Clinical room south partition | ARCH | n/a — procedural Blender | PPS | `assets/arch/PPS_ENV_PARTITION_P2.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 2. Floor, wall and ceiling modules

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_ENV_CEILING` | Ceiling assembly | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_CEILING.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_CEILING_SOFFIT` | Counter soffit / signage band | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_CEILING_SOFFIT.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_FLOOR` | Finished floor | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_FLOOR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_WALL_600` | Wall module 600 | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_WALL_600.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_WALL_1200` | Wall module 1200 | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_WALL_1200.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_WALL_DOOR` | Wall module with door opening | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_WALL_DOOR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_WALL_CORNER` | Corner module | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_WALL_CORNER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_CEILING_600` | Ceiling tile 600 | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_CEILING_600.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_SKIRTING_600` | Skirting board 600 | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_SKIRTING_600.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_DETAIL_SKIRTING_RUN` | Skirting perimeter runs | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_DETAIL_SKIRTING_RUN.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_MOD_ELECTRICAL` | Socket / switch / trunking set | FLOOR | n/a — procedural Blender | PPS | `assets/floor/PPS_ENV_MOD_ELECTRICAL.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 3. Doors and windows

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_ENV_DOOR_ENTRANCE` | Glazed entrance door leaf | DOOR | local production | PPS | `assets/door/PPS_ENV_DOOR_ENTRANCE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_WINDOW_GLAZING` | Shopfront fixed glazing | DOOR | local production | PPS | `assets/door/PPS_ENV_WINDOW_GLAZING.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_SHUTTER` | Security shutter | DOOR | n/a — procedural Blender | PPS | `assets/door/PPS_ENV_SHUTTER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_DOOR_STAFF` | Rear service door | DOOR | local production | PPS | `assets/door/PPS_ENV_DOOR_STAFF.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_DOOR_CLINICAL` | Clinical room door D1 | DOOR | local production | PPS | `assets/door/PPS_ENV_DOOR_CLINICAL.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_WINDOW_WAITING` | Waiting-area shopfront window | DOOR | n/a — procedural Blender | PPS | `assets/doors/PPS_ENV_WINDOW_WAITING.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_ENV_DOOR_HARDWARE` | Door hardware set | DOOR | n/a — procedural Blender | PPS | `assets/door/PPS_ENV_DOOR_HARDWARE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |

---

## 4. Pharmacy furniture

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_FURN_DISPENSING_COUNTER` | Dispensing counter, main run | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_DISPENSING_COUNTER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_COUNTER_END_RETURN` | Counter end return | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_COUNTER_END_RETURN.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_COUNTER_1200` | Counter bay module | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MOD_COUNTER_1200.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_FURN_CONSULT_DESK` | Consultation desk | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_CONSULT_DESK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_WORKSTATION_DESK` | Pharmacist workstation desk | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_WORKSTATION_DESK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MEASURE_TABLE` | Measurement table | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MEASURE_TABLE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_PREP_BENCH` | Preparation bench | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_PREP_BENCH.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_WAITING_BENCH` | Waiting bench, 3-seat | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_WAITING_BENCH.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_WAITING_CHAIR` | Waiting chair | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_WAITING_CHAIR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_CONSULT_CHAIR` | Consultation chair | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_CONSULT_CHAIR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MEASURE_CHAIR` | Patient measurement chair | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MEASURE_CHAIR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_OFFICE_CHAIR` | Task chair | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_OFFICE_CHAIR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_STAFF_LOCKER` | Staff lockers, 2-door | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_STAFF_LOCKER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_DESK_1200` | Desk module (shared kit) | FURN | n/a — procedural Blender | PPS | `assets/furn/PPS_FURN_MOD_DESK_1200.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 5. Shelves and displays

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_FURN_MEDICINE_SHELF` | OTC gondola, 3-tier | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_MEDICINE_SHELF.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_SHELF_WALL` | Wall shelf unit | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_SHELF_WALL.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_STORAGE_SHELF` | Storage shelving, 4-tier | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_STORAGE_SHELF.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_FURN_MOD_SHELF_600` | Shelf bay module | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_MOD_SHELF_600.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_FURN_SHELF_UPRIGHT` | Shelf upright + bracket | SHELF | n/a — procedural Blender | PPS | `assets/shelf/PPS_FURN_SHELF_UPRIGHT.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 5a. Environment assemblies

The four files below are **not** new art: each is a merge of assets already registered
above, instanced onto the approved plan coordinates by
`tools/environment/build_environment_glb.py`. They are registered separately because they
are the artifacts Godot actually loads, and a licence question about a GLB on disk must be
answerable by looking it up. Licensing is inherited from the constituent assets, all
self-authored, so these rows introduce no new obligation.

They are `approved`, not `integrated`: `tools/validate_assets.py` applies the per-mesh 800-triangle
`ENV` ceiling, which is a rule for a single modular shell piece and is meaningless for an
assembly of 66 nodes. Re-basing an assembly against that rule would be the wrong fix; the
assembly's own budget (150 000 tris for the whole room) is enforced by
`tools/environment/verify_environment.py` instead. No Godot binary was available for the
stage-3 in-engine import, which is the other condition for `integrated`.

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_ENV_PHARMACY_STATIC` | Shell, doors and windows assembly | ENV | derived | PPS | `assets/environment/PPS_ENV_PHARMACY_STATIC.glb` | self-authored (inherited) | No | Yes | merged from `ARCH`/`FLOOR`/`DOOR` assets | 2026-12-06 | approved |
| `PPS_ENV_PHARMACY_FURNITURE` | Built-in furniture assembly | ENV | derived | PPS | `assets/environment/PPS_ENV_PHARMACY_FURNITURE.glb` | self-authored (inherited) | No | Yes | merged from `FURN`/`SHELF` assets at plan coordinates | 2026-12-06 | approved |
| `PPS_ENV_PHARMACY_PROPS` | Loose props and signage assembly | ENV | derived | PPS | `assets/environment/PPS_ENV_PHARMACY_PROPS.glb` | self-authored (inherited) | No | Yes | merged from `PROP`/`SIGN`/`EQUIP` assets | 2026-12-06 | approved |
| `PPS_ENV_PHARMACY_STOCK` | Shelf stock instances | ENV | derived | PPS | `assets/environment/PPS_ENV_PHARMACY_STOCK.glb` | self-authored (inherited) | No | Yes | 326 current placements of 12 `PACK` assets; statically verified on shelf boards 2026-12-20 | 2026-12-20 | approved |
| `PPS_ENV_HIGH_STREET_CHEMIST` | Pharmacy 02 runtime environment assembly | ENV | derived from supplied CC0 pack | PPS | `assets/pharmacy_02/PPS_ENV_HIGH_STREET_CHEMIST.glb` | CC0 1.0 Universal | No | Yes | batched static runtime conversion; staff-gate wall panel omitted | 2026-12-19 | approved |
| `PPS_ENV_KRONUM_COMMUNITY_PHARMACY` | Fourth pharmacy runtime environment assembly | ENV | supplied assembled Night Drugstore GLB | geneshokai | `assets/pharmacy_03/PPS_ENV_KRONUM_COMMUNITY_PHARMACY.glb` | Creator-supplied licence prohibits standalone raw/modified file redistribution; asset-register owner-confirmed permission is not accompanied by a separate creator grant in this repository | Credit appreciated (`3D props: geneshokai`) | Packaged-product use permitted by checked-in licence; public raw-GLB hosting requires separate documented clearance | static 24-mesh/36-placement assembly; PPS adds walkable collision and lighting | 2026-12-19 | needs clearance |

---

## 6. Medicine packages and containers

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_PROD_CARTON_A` | Carton, small (10-20 tab) | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_CARTON_A.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_CARTON_B` | Carton, medium (blister box) | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_CARTON_B.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_BOTTLE_A` | HDPE tablet bottle 100 ml | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_BOTTLE_A.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_SYRUP_BOTTLE` | Syrup bottle 100 ml + carton | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_SYRUP_BOTTLE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_CREAM_TUBE` | Cream / ointment tube | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_CREAM_TUBE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_BLISTER` | Blister pack | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_BLISTER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_SACHET` | Sachet (foil laminate) | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_SACHET.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_BOTTLE_CAPSULE` | Capsule bottle 200 ml | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_BOTTLE_CAPSULE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_SUSPENSION_BOTTLE` | Oral suspension bottle, wide mouth | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_SUSPENSION_BOTTLE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_EYEDROP` | Eye-drop bottle 10 ml | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_EYEDROP.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_INHALER` | Metered-dose inhaler | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_INHALER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_ORAL_SYRINGE` | Oral dosing syringe | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_ORAL_SYRINGE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_MEASURING_SPOON` | Double-ended medicine spoon | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_MEASURING_SPOON.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_STORAGE_CONTAINER` | Stackable medicine bin | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_STORAGE_CONTAINER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROD_CARTON_ATLAS` | Packaging artwork atlas | PACK | n/a — procedural Blender | PPS | n/a — not built | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_PROD_DISPENSED_BAG` | Dispensing bag | PACK | n/a — procedural Blender | PPS | `assets/pack/PPS_PROD_DISPENSED_BAG.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

| `PPS_PROD_MEDIPACK_LIBRARY` | MEDIPACK visual medicine model library | PACK | supplied MEDIPACKS.zip; Godot runtime edition integrated | PPS project owner (permission confirmed) | `assets/medicine/medsPack/` and `scenes/medicine/medipack_display.tscn` | Redistribution permission confirmed by project owner; no standalone licence text was included in source upload | As supplied | Yes, per owner confirmation | 70 visual models and supporting textures; clinical meaning is not inferred from artwork | 2026-12-19 | approved |

---

## 7. Clinical equipment

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_EQUIP_BP_MONITOR` | BP monitor + cuff | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_BP_MONITOR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_THERMOMETER` | Digital thermometer | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_THERMOMETER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_GLUCOMETER` | Glucometer + strips | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_GLUCOMETER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_WEIGHING_SCALE` | Standing weighing scale | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_WEIGHING_SCALE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_STADIOMETER` | Stadiometer | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_STADIOMETER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_STETHOSCOPE` | Stethoscope | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_STETHOSCOPE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_BP_MANUAL` | Aneroid BP apparatus (manual) | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_BP_MANUAL.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_PULSE_OXIMETER` | Fingertip pulse oximeter | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_PULSE_OXIMETER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_REFRIGERATOR` | Pharmaceutical refrigerator | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_REFRIGERATOR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_COLD_BOX` | Vaccine carrier / cold box | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_COLD_BOX.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_HAND_SANITISER` | Hand sanitiser dispenser | EQUIP | n/a — procedural Blender | PPS | `assets/equip/PPS_EQUIP_HAND_SANITISER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 8. Computers and electronics

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_EQUIP_MONITOR` | Monitor + keyboard + mouse | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_MONITOR.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_PC_TOWER` | PC tower | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_PC_TOWER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_PHONE` | Desk telephone | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_PHONE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_LABEL_PRINTER` | Label printer | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_LABEL_PRINTER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_BARCODE_SCANNER` | Barcode scanner | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_BARCODE_SCANNER.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_EQUIP_AC_CASSETTE` | Ceiling AC cassette | ELEC | n/a — procedural Blender | PPS | `assets/elec/PPS_EQUIP_AC_CASSETTE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 9. Characters and animation

> **The patient cast is still incomplete.** One existing adult-male patient GLB is
> present in the repository. It has 23 joints, 3,476 triangles and 14 embedded clips.
> The adult-male model is only staged for compatible adult-male scenarios. The tracked
> Blender source exists, but the model's original creator, export date and licence are
> not recorded. Its status remains conditional pending provenance confirmation. The
> owner-authorized Drive folder contained no patient model files. No raw animation FBX
> files are committed. The separate, explicitly approved V14 customer/NPC is integrated
> only for matching adult-male profiles; it does not change the original patient's
> conditional provenance status or fill any female, elderly, or child role.

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_CHAR_PHARMACIST` | Pharmacist | CHAR | Tripo Starter (paid), exported 2026-12-12; owner Drive `PPS/MANUS/GAME PPS` | PPS owner via Tripo; Adobe Mixamo clips | `production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb` | Tripo Terms §5.2.2 (paid content); Adobe Mixamo FAQ | No attribution required per cited terms | Yes | 65-joint skinned mesh; 18,891 triangles; 3 embedded 1024 px textures; idle/walk/run; measured 1.649 m after scene transform. Direct Godot GLTFDocument parse passed; no rendered validation claimed. | 2026-12-12 | integrated — owner confirmed Starter tier, export date, and repository/game use |
| `PPS_CHAR_PATIENT_ADULT_M` | Adult male patient | CHAR | pre-existing repository asset; original source not recorded | unknown | `production_assets/exports/characters/PPS_CHAR_PATIENT_ADULT_M.glb`; authoring source `production_assets/source_files/blender/characters/PPS_CHAR_PATIENT_ADULT_M.blend` | unrecorded | unknown | unknown | 23 joints; 3,476 triangles; 14 animation clips; no embedded images; runtime accepts adult male profiles only | unknown | conditional — source rights and creator need confirmation |
| `PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14` | Adult-male customer/NPC (CORE BOYS D v14) | CUSTOMER | CGTrader item 7804935 (mannequin) and owner Drive CORE BOYS RAR (shirt artwork) | minusdegree-cho; Raven67; PPS rigging/animation conversion | `production_assets/exports/characters/PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14.glb`; source `production_assets/source_files/blender/customers/PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14.blend` | CGTrader Royalty Free License (no AI) for the mannequin; owner-confirmed commercial/modification/redistribution permission for the Raven67 shirt artwork (no standalone shirt licence text) | Yes — Raven67 shirt: credit and link to the original page when sharing/reuploading | Yes — per CGTrader listing and project-owner confirmation | High-detail V14 authoring blend; production GLB is a 9,999-triangle LOD with the approved 23-bone patient rig, 14 clips, fitted shirt, full-detail front print decal, UVs and embedded texture | 2026-12-20 | integrated — owner visual approval, rights confirmation, Godot import and patient/UI/dialogue validation |
| `PPS_CHAR_PATIENT_ADULT_F` | Adult female patient | CHAR | no model on disk | n/a | planned only | n/a | n/a | n/a | not produced; no substitution with the adult-male model | n/a | blocked |
| `PPS_CHAR_PATIENT_ELDERLY` | Elderly patient | CHAR | no model on disk | n/a | planned only | n/a | n/a | n/a | not produced | n/a | blocked |
| `PPS_CHAR_PATIENT_CHILD` | Child patient (accompanied) | CHAR | no model on disk | n/a | planned only | n/a | n/a | n/a | not produced | n/a | blocked |
| `PPS_CHAR_STAFF_TECH` | Pharmacy technician | CHAR | local production | PPS | `assets/char/PPS_CHAR_STAFF_TECH.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_CHAR_RIG` | Shared humanoid rig | CHAR | local production | PPS | `assets/char/PPS_CHAR_RIG.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_CHAR_ANIM_IDLE` | Animation: idle / shift weight | CHAR | mixamo.com (Adobe) | PPS | `assets/char/PPS_CHAR_ANIM_IDLE.glb` | Mixamo | No (in-build use only) | Yes | none yet | 2026-12-06 | pending |
| `PPS_CHAR_ANIM_TALK` | Animation: conversational gesture | CHAR | mixamo.com (Adobe) | PPS | `assets/char/PPS_CHAR_ANIM_TALK.glb` | Mixamo | No (in-build use only) | Yes | none yet | 2026-12-06 | pending |
| `PPS_CHAR_ANIM_WALK` | Animation: walk | CHAR | mixamo.com (Adobe) | PPS | `assets/char/PPS_CHAR_ANIM_WALK.glb` | Mixamo | No (in-build use only) | Yes | none yet | 2026-12-06 | pending |
| `PPS_CHAR_ANIM_SIT` | Animation: sit / stand | CHAR | mixamo.com (Adobe) | PPS | `assets/char/PPS_CHAR_ANIM_SIT.glb` | Mixamo | No (in-build use only) | Yes | none yet | 2026-12-06 | pending |

> **V14 LOD note:** the production export keeps the approved V14 ID and is the
> 9,999-triangle staging LOD. The high-detail `.blend` remains the authoring source;
> the original high-detail GLB is retained only as cache comparison evidence, not as
> another accepted character or scenario binding.

---

## 10. Props

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_PROP_POSTER_FRAME` | Health poster set | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_POSTER_FRAME.glb` | self-authored artwork | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_PROP_NOTICE_BOARD` | Community notice board | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_NOTICE_BOARD.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_PROP_QUEUE_POST` | Queue post + belt | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_QUEUE_POST.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_PROP_MAGAZINE_RACK` | Magazine rack | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_MAGAZINE_RACK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_PROP_BIN_GENERAL` | General waste bin | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_BIN_GENERAL.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_BIN_SHARPS` | Sharps container | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_BIN_SHARPS.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_SINK` | Hand-wash sink + tap | PROP | local production | PPS | `assets/prop/PPS_PROP_SINK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_DISPENSING_TRAY` | Dispensing tray + spatula | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_DISPENSING_TRAY.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_CASH_TRAY` | Cash tray | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_CASH_TRAY.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_PRESCRIPTION_PAD` | Prescription form | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_PRESCRIPTION_PAD.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_REFERENCE_BOOK` | Formulary / reference set | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_REFERENCE_BOOK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_CASE_NOTES` | Case notes folder | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_CASE_NOTES.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_LEAFLET` | Patient information leaflet | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_LEAFLET.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_CLOCK` | Wall clock | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_CLOCK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_STATIONERY` | Stationery set | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_STATIONERY.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_STOCK_BOX` | Cardboard stock carton | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_STOCK_BOX.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_TEMP_LOG` | Temperature log sheet | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_TEMP_LOG.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_QUEUE_POST` | Queue post and belt | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_QUEUE_POST.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_MAGAZINE_RACK` | Waiting-area magazine rack | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_MAGAZINE_RACK.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_NOTICE_BOARD` | Cork notice board | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_NOTICE_BOARD.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |
| `PPS_PROP_POSTER_FRAME` | Health-poster frame | PROP | n/a — procedural Blender | PPS | `assets/prop/PPS_PROP_POSTER_FRAME.glb` | self-authored | No | Yes | none yet | 2026-12-06 | approved |

---

## 11. Lighting

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_ENV_LIGHT_SUN` | Daylight directional light | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_sun.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_CEILING` | Ceiling panel lights | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_ceiling.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_DISPENSING` | Dispensing ceiling light | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_dispensing.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_CLINICAL` | Clinical room spot | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_clinical.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_FRIDGE` | Fridge interior emissive | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_fridge.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_SCREENS` | Screen emissives | LIGHT | godotengine.org | PPS | `scenes/environment/pps_env_light_screens.tscn` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |
| `PPS_ENV_LIGHT_WORLD` | WorldEnvironment resource | LIGHT | godotengine.org | PPS | `resources/pps_env_light_world.tres` | Godot built-in | No | n/a | none yet | 2026-12-06 | pending |

---

## 12. Signs and labels

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_SIGN_EXTERIOR_FASCIA` | Exterior fascia sign | SIGN | local production | PPS | `assets/sign/PPS_SIGN_EXTERIOR_FASCIA.glb` | self-authored artwork | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_SIGN_GREEN_CROSS` | Illuminated green cross | SIGN | n/a — procedural Blender | PPS | `assets/sign/PPS_SIGN_GREEN_CROSS.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_SIGN_NHIS_PLATE` | NHIS accreditation plate | SIGN | n/a — procedural Blender | PPS | `assets/sign/PPS_SIGN_NHIS_PLATE.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_SIGN_SHELF_LABELS` | Shelf-edge category labels | SIGN | n/a — procedural Blender | PPS | `assets/sign/PPS_SIGN_SHELF_LABELS.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_SIGN_DOOR_PLATES` | Door plates | SIGN | n/a — procedural Blender | PPS | `assets/sign/PPS_SIGN_DOOR_PLATES.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |
| `PPS_SIGN_WAYFINDING` | Interior wayfinding | SIGN | n/a — procedural Blender | PPS | `assets/sign/PPS_SIGN_WAYFINDING.glb` | self-authored | No | Yes | none yet | 2026-12-06 | pending |


---

## 13. Interface icons and audio (UI layer)

All UI icons and the 38 synthesised WAV files are original works created for this
project; the three **menu music tracks are third-party commercial recordings** and are
listed separately below. The 18 SVG icons were drawn as vector art for the interface;
the initial 26 WAV files are synthesised by `tools/audio/generate_audio.py`; six
gameplay cues and six cadence voice syllables are generated by
`tools/audio/generate_pass2_cues.py` using Python standard-library deterministic synthesis. No samples or downloads are used.
Per-file provenance for audio lives in
`assets/audio/AUDIO_REGISTER.json`. Licence for everything in this section: original
to this project. Status `integrated` for the UI layer (they are referenced by the
shipped UI scenes) and `approved` for audio until the in-engine audition stage can run.

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_AUD_UI_ICONS` | Interface icon set (18 icons) | AUD | n/a — self-authored SVGs | PPS | `assets/ui/icons/` | original to project | No | Yes | n/a | 2026-12-06 | integrated |
| `PPS_AUD_ORIGINAL_SET` | Synthesised audio set (38 files) | AUD | `tools/audio/generate_audio.py` + `tools/audio/generate_pass2_cues.py` | PPS | `assets/audio/original/` | original to project | No | Yes | deterministic synthesis; no samples | 2026-12-06 / 2026-12-20 | approved |
| `PPS_AUD_MUSIC_GENZ3` | "GEN Z III" — Fameye ft. ManamePee & AlorG | AUD | supplied by project owner (Drive `arena/PPS`) | Fameye; prod. Kux | `assets/audio/music/GEN Z III.ogg` | ℗ 2026 Fameye Worldwide / ONErpm — **no redistribution licence recorded** | Yes — copyright line on Credits needed before release | No | `.m4a` → Ogg Vorbis q4, cover stream dropped | 2026-12-19 | needs clearance |
| `PPS_AUD_MUSIC_MANDY` | "Mandy" — Westlife | AUD | supplied by project owner (Drive `arena/PPS`) | Westlife; prod. Steve Mac | `assets/audio/music/MANDY.ogg` | ℗ 2003 BMG UK & Ireland Ltd. / Sony Music — **no redistribution licence recorded** | Yes | No | `.m4a` → Ogg Vorbis q4 | 2026-12-19 | needs clearance |
| `PPS_AUD_MUSIC_SOLEDAD` | "Soledad" — Westlife | AUD | supplied by project owner (Drive `arena/PPS`) | Westlife; prod. Kreuger & Magnusson | `assets/audio/music/SOLIDAD.ogg` | ℗ 2000 BMG Entertainment Intl. UK & Ireland / Sony Music — **no redistribution licence recorded** | Yes | No | `.m4a` → Ogg Vorbis q4 (cover stream dropped) | 2026-12-19 | needs clearance |

---

## Software and engine

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_SW_GODOT` | Godot Engine 4.7.2 | SW | godotengine.org | Godot Foundation | (binary) | MIT | Yes — `THIRD_PARTY_NOTICES.md` | Yes | None | 2026-12-06 | approved |
| `PPS_SW_BLENDER` | Blender | SW | blender.org | Blender Foundation | (external) | GPL-2.0+ (tool only) | No | Yes | n/a — output not GPL | 2026-12-06 | approved |

---

## Licence quick-check

| Licence | Commercial | Modify | Attribution | Verdict |
| --- | --- | --- | --- | --- |
| CC0 / Public Domain | Yes | Yes | No | ✅ **Preferred** |
| CC BY 4.0 | Yes | Yes | **Yes** | ✅ With in-game credit |
| CC BY-SA | Yes | Yes | Yes + share-alike | ⚠️ Avoid for meshes |
| MIT / Apache-2.0 | Yes | Yes | Notice | ✅ |
| OFL (fonts) | Yes | Yes | Notice | ✅ |
| CC BY-NC | **No** | Yes | Yes | ❌ Rejected |
| Mixamo (in-build use) | Yes | Yes | No | ⚠️ **Never commit raw files** |
| Meshy free tier | Yes | Yes | **Yes** | ⚠️ Public output; attribution required |
| Tripo free tier | **No** | — | — | ❌ **Rejected** |
| FreePBR free downloads | **No** | Yes | — | ❌ Rejected |
| Unknown / unstated | — | — | — | ❌ Rejected until clarified |

Full analysis with sources and dates: `TOOL_LICENSING_REGISTER.md`.

## Attribution obligations

- `PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14`: Raven67 shirt artwork — credit Raven67 and
  link to the original page when sharing or reuploading. The credit and link are recorded
  in `THIRD_PARTY_NOTICES.md` and displayed by the Credits screen; the mannequin source is
  also credited as minusdegree-cho / CGTrader item 7804935 for transparency. No other new
  attribution obligation is introduced by this integration.

## Open licensing questions

1. **AI generation plan tier** — rights attach to the plan active at generation time.
   Record plan tier and export date per asset. Owner approval required for any paid plan.
2. **Real brand packaging** — reproducing trade dress needs written permission. Default is
   neutral stand-ins.
3. **Public source release** — if the repository is ever made public, raw Mixamo files must
   be absent from history, not merely deleted in a later commit.


## UI artwork (game shell)

| asset_id | Name | Category | Source | Creator | Location | Licence | Attribution | Commercial | Modifications | Acquired | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PPS_UI_MENU_BACKDROP` | Cinematic community-pharmacy menu backdrop | UI | Manus image generator (Seedream 5.5; free tier; generated 2026-12-11) | Manus image model, directed by PPS project owner | `assets/ui/pps_menu_backdrop_cinematic.jpg` | Manus Help Center says users own generated outputs and may use them personally or commercially, subject to applicable law and third-party rights; not a Creative Commons licence | No (the cited FAQ identifies no credit requirement; no reference image was supplied) | Yes per the official FAQ, subject to law and third-party rights | AI-generated from a text brief; downscaled to 1600 × 900 and saved as quality-90 JPEG | 2026-12-11 | approved |
| `PPS_UI_TITLE_KEY_ART` | Clean wide key art for the live title screen | UI | Source/provenance not recorded in this checkout | Unknown | `assets/ui/title_key_art_clean.png` | Not recorded; usage rights unverified | Unknown | Not verified | 1344 × 756 PNG; title-screen image-layer asset | Unknown | conditional — confirm source and rights before release |
| `PPS_UI_PROFILE_PHARMACIST_PORTRAIT` | Pharmacist profile portrait | UI | Source/provenance not recorded in this checkout | Unknown | `assets/ui/profile/ghanaian_pharmacist_portrait.jpg` | Not recorded; usage rights unverified | Unknown | Not verified | JPEG avatar used by the profile picker | Unknown | conditional — confirm source and rights before release |

**Terms checked 2026-12-11.** The official Manus Help Center article [“Do I own the assets (websites/images/videos/slides) generated via Manus?”](https://help.manus.im/en/articles/13125514-do-i-own-the-assets-websites-images-videos-slides-generated-via-manus) states that users own generated content for personal or commercial use, while cautioning that AI outputs may not be unique or legally protectable and need review for copyright/legal compliance. This entry records those stated output rights, not a legal opinion; re-check the service terms before a commercial release.

**Engine check outstanding:** Godot 4.7.2's headless import cache could not be generated in this environment, so texture import and rendered appearance have not been verified; `approved` here records source/use-term clearance only.