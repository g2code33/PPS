# PPS 3D Asset Standard

**Status:** Phase 2 task · normative
**Companion:** `3D_ASSET_PIPELINE.md` (workflow) — this document is the **rulebook**;
that document is the **process**.
**Applies to:** every mesh, material, texture and collision shape that enters `assets/`
or the accepted `production_assets/exports/` staging inventory.

Anything that violates this standard is rejected at validation, not fixed later.

---

## 1. World and measurement conventions

| Property | Standard | Rationale |
| --- | --- | --- |
| Unit | **metres**, Blender unit scale 1.0 | Godot's default; 1 unit = 1 m |
| Up axis (engine) | **+Y** | Godot convention |
| Up axis (Blender) | +Z, converted by the glTF exporter | Do not rotate objects to compensate manually |
| Forward (engine) | **−Z** | Godot's convention for "facing forward" |
| Grid (architecture) | **0.6 m** | Matches 600 mm floor tiles and standard shelving |
| Grid (furniture) | 0.1 m | |
| Grid (props) | 0.05 m | |
| Coordinate origin | Pharmacy centre of floor; entrance at +Z | Per Environment Specification |
| Snap | Never leave a transform un-applied at export | Applied rotation/scale only |

**Verify in engine, not in Blender.** Blender's viewport scale lies at a glance; a
2 m counter that is secretly 2.06 m will only be caught against the player capsule.

### 1.1 Reference dimensions (locked)

| Thing | Value | Notes |
| --- | --- | --- |
| Player eye height | 1.62 m | First-person camera |
| Counter height | 1.05 m | Public side |
| Dispensing counter staff side | 1.45 m | Raised transaction surface |
| Desk height | 0.75 m | Consultation, workstation |
| Shelf tiers | 0.40 / 0.90 / 1.50 m | Display gondolas |
| Doorway (interior) | 0.90 × 2.10 m | |
| Entrance glazing | 3.00 × 2.40 m | |
| Ceiling | 3.20 m | Bulkheads below 2.60 m |
| Circulation clearance | 1.00 m min, nothing below 2.00 m | |

## 2. Object orientation and origin

- **Origin at the base-centre** of the object for furniture, props and equipment.
  This lets an object be dropped onto the floor by setting `y = 0`.
- **Origin at the pivot** for doors, drawers, hinged cabinet doors and anything that
  animates — placed at the hinge axis, not the base.
- **Origin at the centre** for hand-held items and anything that will be carried
  (the carry system assumes a centred pivot).
- **Front faces −Z in the engine.** Author in Blender with the front facing +Y
  (Blender's "forward-away from viewer"), which the glTF exporter maps to −Z in Godot.
  Test one asset and record the result before committing to a convention.

## 3. Naming conventions

### 3.1 Asset ID format

```
PPS_<CATEGORY>_<NAME>[_<VARIANT>][_<NN>]
```

- `UPPER_SNAKE_CASE`, ASCII only, no spaces.
- `<VARIANT>` optional: `A`, `B`, `C` for visual variants; `N/S/E/W` for walls.
- `_<NN>` optional two-digit index where a numbered sequence exists.

### 3.2 Category codes

| Code | Category | Example |
| --- | --- | --- |
| `ENV` | Environment shell / architecture | `PPS_ENV_PHARMACY_MAIN` |
| `FURN` | Furniture | `PPS_FURN_DISPENSING_COUNTER` |
| `EQUIP` | Clinical equipment | `PPS_EQUIP_BP_MONITOR` |
| `PROD` | Pharmaceutical products / packaging | `PPS_PROD_CARTON_A` |
| `CHAR` | Characters | `PPS_CHAR_PATIENT_ADULT_01` |
| `CUSTOMER` | Customer/NPC variants | `PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14` |
| `PROP` | Environmental props | `PPS_PROP_MEDICINE_BOTTLE` |
| `TEX` | Textures | `PPS_TEX_TILE_FLOOR_600` |
| `MAT` | Materials | `PPS_MAT_LAMINATE_COUNTER` |

### 3.3 Reference set (the canonical examples)

These names are now fixed. Future assets follow the same shape.

```
PPS_ENV_PHARMACY_MAIN
PPS_ENV_FLOOR
PPS_ENV_WALL_NORTH
PPS_ENV_WALL_SOUTH
PPS_ENV_CEILING
PPS_ENV_DOOR_ENTRANCE
PPS_FURN_DISPENSING_COUNTER
PPS_FURN_MEDICINE_SHELF
PPS_FURN_CONSULT_DESK
PPS_FURN_STAFF_LOCKER
PPS_EQUIP_BP_MONITOR
PPS_EQUIP_THERMOMETER
PPS_EQUIP_GLUCOMETER
PPS_EQUIP_WEIGHING_SCALE
PPS_EQUIP_REFRIGERATOR
PPS_PROP_MEDICINE_BOTTLE
PPS_PROP_MEDICINE_CARTON
PPS_PROP_PRESCRIPTION_PAD
```

### 3.4 Node / mesh / file names

| Artefact | Pattern | Example |
| --- | --- | --- |
| Blender mesh object | `SM_<asset_id>` | `SM_PPS_FURN_DISPENSING_COUNTER` |
| Collision mesh | `UCX_<asset_id>` | `UCX_PPS_FURN_DISPENSING_COUNTER` |
| Blender collection | `<asset_id>` | `PPS_FURN_DISPENSING_COUNTER` |
| `.blend` file | `<asset_id>.blend` | `PPS_FURN_DISPENSING_COUNTER.blend` |
| Exported model | `<asset_id>.glb` | `PPS_FURN_DISPENSING_COUNTER.glb` |
| Godot scene | `snake_case.tscn` (engine convention) | `dispensing_counter.tscn` |
| Godot scene root node | PascalCase | `DispensingCounter` |

**Why the divergence:** asset IDs are for asset management and must be stable and
searchable; Godot scenes follow engine/GDScript convention. The mapping between them
is recorded in the asset register row.

### 3.5 Material naming

```
PPS_MAT_<FAMILY>_<VARIANT>[_<DETAIL>]
```

Examples: `PPS_MAT_LAMINATE_COUNTER`, `PPS_MAT_PAINT_WALL_OFFWHITE`,
`PPS_MAT_METAL_BRUSHED_ALUMINIUM`, `PPS_MAT_BOARD_CARTON_COATED`.

Never leave a default name (`Material`, `Material.001`) in an exported file.

### 3.6 Texture naming

```
T_<ASSETID_or_FAMILY>_<MAP>_<SIZE>.<ext>
```

| `<MAP>` | Meaning |
| --- | --- |
| `ALB` | albedo / base colour (sRGB) |
| `NRM` | normal |
| `ORM` | packed occlusion/roughness/metallic (R/G/B, linear) |
| `EMI` | emission |
| `MSK` | masks (linear) |

Examples: `T_PPS_FURN_DISPENSING_COUNTER_ALB_1024.webp`,
`T_PPS_TEX_TILE_FLOOR_600_NRM_512.webp`.

Colour space is part of the standard: **ALB and EMI are sRGB; NRM, ORM and MSK are
linear.** Getting this wrong is the single most common import defect.

## 4. Polygon and texture budgets

Budgets are **recommendations with a hard ceiling**, tuned to the Intel HD 520. They
exist to keep the room inside the frame; they are not an instruction to under-model.
Where a hero object genuinely needs more, it gets more and the exception is recorded.

### 4.1 Geometry

| Class | Recommended | Hard ceiling | Notes |
| --- | --- | --- | --- |
| Wall / floor / ceiling module | 50–300 tris | 800 | Flat planes; no subdivision |
| Standard furniture | 1.5k–6k | 8k | Bevels yes, sculpted detail no |
| Hero furniture (dispensing counter) | 6k–10k | 12k | |
| Medical device (hero) | 4k–10k | 12k | Readout and buttons need geometry or normal map |
| Medical device (simple) | 500–2k | 3k | |
| Product carton / bottle | 100–400 | 800 | Instanced dozens of times — count matters |
| Environmental prop | 150–1.5k | 3k | |
| Character (hero, Phase 4) | 15k–20k | 25k | Plus LOD at ~8k |
| Character (crowd/background) | 5k–8k | 10k | |
| Customer/NPC (staged background) | 5k–8k | 10k | Production LOD required; a hero close-up needs a reviewed exception |

**Whole-room target:** ≤ 150k visible triangles in the widest view. If a single view
exceeds it, reduce instance counts and prop detail before touching hero assets.

### 4.2 Textures

| Class | Size | Format |
| --- | --- | --- |
| Hero object | 1024² | WebP q85 (PNG if alpha needed) |
| Standard furniture / product family | 512² | WebP |
| Clutter / background | 256² | WebP |
| Tiling architectural surface | 512², seamless | WebP |
| Character (one set) | 1024² | PNG |

- **Hard ceiling: 1024² per object.** No 2K or 4K textures anywhere in this project.
- **One texture set per object**, one material per object. Atlas wherever two objects
  share a family.
- Pack ORM into a single RGB texture; do not ship three separate greyscale maps.
- Use vertex colour instead of a texture for flat-coloured clutter.

### 4.3 Materials / draw calls

- **1 material per object.** Two materials on a furniture piece means two draw calls
  and usually a missed atlas.
- Whole-room target: **≤ 40 draw calls per view.**
- Reuse the same material instance across many objects — an unused duplicate
  material still costs a state change.

## 5. UV expectations

- **Lightmap UV2 required** for anything that receives baked lighting (all static
  architecture and furniture). UV2 must be non-overlapping and generated with a
  margin of at least 4 px at 512².
- **UV1** must be non-overlapping unless the object deliberately tiles; tiling objects
  use a scale that survives mipmapping.
- No stretched texels: aim for near-uniform texel density per object class
  (a counter should not have one face at 100 texels/m and another at 10).
- Keep seams on hidden or low-visibility edges.

## 6. Collision conventions

**Visual mesh and collision mesh are separate files/nodes.** Never let Godot
auto-generate a trimesh collider for furniture.

| Object class | Collision type | Notes |
| --- | --- | --- |
| Architecture (walls, floor) | Box / static trimesh with few faces | One box per wall segment |
| Furniture | Simplified convex boxes, 1 per major volume | A counter = 1–3 boxes, not a hull of the bevel |
| Shelves | Box per shelf plane + 2 side uprights | Player cannot walk through |
| Medical device | Single box or convex hull | Detail is irrelevant to collision |
| Product / prop | Box, or none if decorative | Only interactive items need one |
| Character | Capsule (physics) + hitboxes (interaction) | Capsule never matches the mesh |
| Doors | Box matching the opening, animated separately | |

Naming: `UCX_<asset_id>` for convex, `UBX_<asset_id>` for box, `USP_<asset_id>` for
sphere. Godot's importer recognises `-col`/`-colonly` suffixes on node names; either
mechanism is acceptable but must be used consistently and recorded per asset.

**Physics layers:** see `technical/TECHNICAL_ARCHITECTURE.md` §4.2. Architecture goes
on `World` (layer 1), interactables on `Interactable` (layer 3).

## 7. Export settings (glTF 2.0 / GLB)

Blender exporter settings — deviate only with a recorded reason:

| Setting | Value |
| --- | --- |
| Format | **glTF Binary (.glb)** |
| Include | **Selected collection only** |
| Transform | `+Y up` ✔ (exporter default), apply modifiers ✔ |
| Data | Apply modifiers; **no** skinning unless a character; **no** cameras/lights |
| Normals | Exported, with tangents **only** if a normal map with tangents is used |
| Materials | Export; `Principled BSDF` only — no exotic node trees |
| Images | Automatic, but verify the embedded size matches the budget |
| Compression | Draco **off** by default (Godot 4 handles it, but it slows import and can distort low-poly); enable per asset only if file size demands |
| Animation | Only for characters; one action per clip, named per clip |

**Why GLB and not `.blend` import:** a `.blend` in the project couples the runtime
asset to Blender's file format and to the owner's installed Blender version. GLB is
the interchange contract; `.blend` stays in `production_assets/` as the editable source.

## 8. Validation gate

Before an asset is committed, it must pass. Validate both the normal `assets/`
inventory and accepted production exports explicitly:

```sh
python3 tools/validate_assets.py
python3 tools/validate_assets.py --assets production_assets/exports/characters
```

The two preserved provisional customer exports are reported as excluded, not
accepted as staging assets. Legacy non-customer provenance warnings remain
warnings; customer provenance and the customer triangle ceiling are enforced.

### 8.1 Automated (`tools/validate_assets.py`, run on every `assets/` change)

- [ ] File is `.glb`; parses without error
- [ ] Exactly one material per mesh (warn if > 1)
- [ ] Every material has a non-default name matching `PPS_MAT_*`
- [ ] Every texture ≤ 1024 px on its longest side
- [ ] Triangle count within the class ceiling (§4.1)
- [ ] Bounding box dimensions within ±2% of the briefed dimensions
- [ ] Origin within tolerance of the specified placement (base-centre or pivot)
- [ ] No node names matching Blender defaults (`Cube`, `Object.001`, `Material`)
- [ ] Custom properties present: `asset_id`, `licence`, `source_url`, `creator`;
  `CUSTOMER` assets are strict about missing or mismatched provenance

### 8.2 Manual (Blender, per the pipeline checklist)

- [ ] Scale reads correctly against a 1.7 m reference
- [ ] Normals correct; no inverted faces visible from the room
- [ ] Bevels present on contact edges
- [ ] Collision proxy designed and named
- [ ] Looks acceptable at 1280×720 with the scene's actual lighting

### 8.3 In-engine (Godot)

- [ ] Imports with no errors or warnings
- [ ] Materials render with correct roughness/metallic (no magenta, no plastic sheen)
- [ ] Adds ≤ 2 draw calls
- [ ] Frame time unchanged beyond budget
- [ ] Collision blocks the player correctly

## 9. File locations

| Artefact | Location |
| --- | --- |
| Editable source | `production_assets/source_files/blender/<asset_id>.blend` |
| Raw generation + prompts | `production_assets/source_files/ai_generated/<asset_id>/` (gitignored) |
| Shipped model | `assets/<category>/<asset_id>.glb` |
| Shipped textures (if external) | `assets/textures/<family>/` |
| Godot scene wrapper | `scenes/<area>/<snake_case>.tscn` |
| Register row | `docs/production/ASSET_REGISTER.md` |

## 10. Exceptions

Every departure from this standard gets a one-line entry in the asset register's
`notes` column, stating the rule broken and why. Standards that are silently broken
are worse than no standard, because they make the register untrustworthy.
