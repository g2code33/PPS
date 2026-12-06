# 3D Asset Pipeline

**Status:** Phase 1 baseline · v0.1
**Path:** AI GENERATION → BLENDER REFINEMENT → GODOT IMPORT → GAMEPLAY → TESTING

---

## 1. Pipeline stages

| # | Stage | Tool | Output | Gate |
| --- | --- | --- | --- | --- |
| 1 | **Brief** | this doc | one-line spec + dimensions + reference | Written down before generating |
| 2 | **Generate** | AI (free tier) | raw mesh / texture | Nothing enters the repo yet |
| 3 | **Refine** | Blender | clean, scaled, UV'd, exported | §5 checklist signed off |
| 4 | **Validate** | `tools/` + Godot import | `.glb` + `.import` | §6 checks pass |
| 5 | **Register** | `ASSET_REGISTER.md` | provenance row | Licence confirmed |
| 6 | **Integrate** | Godot | scene instance | Performance measured |
| 7 | **Test** | Godot | playtest notes | Owner approves |

**Stage 2 output never goes directly to `assets/`.** Raw generations live in
`production_assets/source_files/ai_generated/` (gitignored) until they pass stage 3.

## 2. Stage 1 — Brief

Every object begins with a written spec. Minimum:

```yaml
name: dispensing_counter
category: furniture
dimensions: {w: 2.40, d: 0.70, h: 1.05}   # metres, verified against design/PHARMACY_ENVIRONMENT_SPECIFICATION.md
material_family: laminate_top / painted_panel
triangle_budget: 8000
texture_budget: 1024x1024 x1 (atlas: counter + shelves family)
collision: box collider per panel (convex), ~6 shapes
reuse: 1 design, 3 variants (straight, corner, pharmacy-tech station)
notes: Must read as modern but locally built. Matte top. No glass front (fridge-secured drawers below).
```

Templates for each category live in `production_assets/source_files/briefs/` (created when the first
brief of that category is written).

## 3. Stage 2 — AI generation (free tier only)

**Approved free sources** (subject to licence confirmation per asset):

| Source | Typical output | Licence to verify |
| --- | --- | --- |
| Meshy / Tripo free credits | Text-to-3D meshes | Commercial use? attribution? |
| Stable Diffusion (local) | Texture and artwork | Model licence (SDXL/SD1.5 fine) |
| Kenney.nl / Poly Haven | Props, HDRIs, textures | CC0 |
| OpenGameArt / Poly Pizza | Props | Mixed — must check each |

**Hard rules**
- **No paid subscription or API** without owner approval (`DECISIONS.md`).
- **No generation of clinical facts.** Packaging artwork may be generated; the
  medicine name, strength, dose and indications come from `data/medicines/`.
  Generated text in an image is a *placeholder* until replaced with a rendered label.
- **No generation of faces that resemble real people.** Fictional patients only.
- Prompts and seeds go in `production_assets/source_files/ai_generated/<asset>/prompt.txt` so an asset can
  be reproduced or judged.

## 4. Stage 3 — Blender refinement

### 4.1 Scale and orientation
- Units: **metres**, unit scale 1.0.
- **+Y up in Godot**; Godot's glTF importer handles the Z-up→Y-up conversion. Verify
  on first import rather than fighting it.
- Origin at the base-centre of the object, so it drops onto the floor correctly.
- Front faces **-Z in Blender** (→ +Z after import is acceptable if consistent; pick
  one and document it in the object's registry row).

### 4.2 Geometry
- No n-gons in deforming meshes. Quads/tris for static.
- Remove interior faces; no duplicated overlapping shells.
- Realistic proportions checked against a 1.7 m reference human blockout.
- Bevels on hard edges (0.002–0.005 m) — this is the single biggest realism win per
  triangle on low-end hardware.

### 4.3 UVs and materials
- **One material per object** wherever possible.
- Non-overlapping valid UVs; lightmap UV2 generated for anything that receives baked
  lighting.
- PBR metallic-roughness; textures authored at final resolution (§7 of the Visual
  Bible), never downscaled after the fact.
- Naming: `MAT_<category>_<variant>` (e.g. `MAT_furniture_laminate_top`).

### 4.4 Naming and collections
- Mesh: `SM_<category>_<name>_<variant>` (e.g. `SM_furniture_counter_straight`).
- Collection per asset, so export is per-collection, not per-scene.
- Custom properties for provenance: `asset_id`, `creator`, `licence`, `source_url`.

### 4.5 Export
- Format: **`.glb`** (single file, embedded textures) unless textures are shared, in
  which case `.gltf` + external textures.
- Export selected collection only. `+Y up`, apply modifiers, no cameras/lights unless
  intended.

## 5. Refinement checklist (the gate)

A model may not leave Blender until every box is ticked:

- [ ] Correct real-world scale (measured in Blender, in metres)
- [ ] Origin at base-centre; no rogue transforms (rotation/scale applied)
- [ ] Triangle count within brief budget
- [ ] Single material, or a documented reason otherwise
- [ ] UVs valid, no stretching; UV2 present if baked-lighting eligible
- [ ] No interior/hidden geometry; no duplicate shells
- [ ] Hard edges bevelled; no razor-sharp 90° edges on contact surfaces
- [ ] Normals correct (recalculated outside); no flipped faces
- [ ] Collision proxy designed (simplified, convex where possible)
- [ ] Named per convention; custom properties populated
- [ ] Looks correct in a 1.7 m / 1.62 m eye-height test render
- [ ] Provenance recorded (`source_url`, `licence`, `creator`)

## 6. Stage 4 — Godot import validation

On import, verify and record:

| Check | Pass condition |
| --- | --- |
| Scale | Object measures as briefed in-engine |
| Orientation | Front faces the expected direction |
| Materials | Imported with correct roughness/metallic; no magenta |
| Shadows | Behaves correctly with the scene's single shadow-caster light |
| Collision | Proxy attached and behaves; player cannot clip through |
| Draw calls | Contributes ≤ 2 draw calls |
| Frametime | Scene delta unchanged beyond budget |

Import settings that differ from default are recorded in `ASSET_REGISTER.md` notes.

## 7. Texture rules

| Class | Max size | Format | Notes |
| --- | --- | --- | --- |
| Hero object (counter, hero equipment) | 1024² | WebP (lossy q85) or PNG | Normal + albedo + ORM packed |
| Standard furniture / product family | 512² | WebP | Share an atlas |
| Clutter / background props | 256² | WebP | Often vertex colour only |
| Tiling architectural surfaces | 512², tileable | WebP | Reused extensively |
| Character skin/clothing | 1024² | PNG (albedo), WebP (masks) | 1 set per character |

- Pack **occlusion / roughness / metallic** into one RGB texture.
- **No 4K textures anywhere.** No HDRIs larger than 1K for this project (bake instead).
- Textures are authored once at final size; never downscale a 2K as a "budget fix".

## 8. Modular environment strategy

The pharmacy is built from **modular kit pieces**, not one mesh:

- `SM_arch_wall_*` — wall segments (1 m, 2 m, door opening, window opening)
- `SM_arch_floor_tile_*` — floor modules matching the 600 mm tile grid
- `SM_arch_ceiling_*`
- `SM_furniture_shelf_*`, `SM_furniture_counter_*`, `SM_furniture_cabinet_*`
- `SM_prop_*`, `SM_equip_*`, `SM_product_*`

Grid: **0.6 m** for architecture and furniture; **0.1 m** snap for props.
Every kit piece must tile/abut cleanly with its neighbours — gaps and z-fighting
between modules are the most visible failure mode of modular building.

## 9. Character pipeline (Phase 4 preview)

- Base mesh: realistic proportions, ~15–20k triangles (hero), LOD at 8k.
- Rig: Godot-compatible humanoid skeleton; **Rigify or Mixamo-compatible** naming so
  free animations can be retargeted (Mixamo is free, requires an Adobe account —
  confirm with owner before depending on it).
- Wardrobe as separate mesh pieces skinned to the same rig for variation.
- No facial rig in v1; blendshape-free expression via texture swap or bone-driven brow.

## 10. Non-destructive principle

- Imported meshes are **instanced**, never edited in Godot.
- Source `.blend` files are retained for every non-trivial asset (licence permitting)
  so an asset can be fixed rather than regenerated.
- **The environment must never depend on one uneditable imported mesh.** Zones are
  separate scene instances; a shelf can be swapped without touching the room.

## 11. Provenance & licensing gate

Before an asset is committed:

1. A row exists in `ASSET_REGISTER.md`.
2. Licence permits **commercial use** and **modification**.
3. Attribution text is written (if required) and stored with the row.
4. `source_url`, `creator` and `date_acquired` are recorded.
5. Custom properties in the file mirror the register row.

If any of the above is unknown, the asset does **not** enter `assets/`.
