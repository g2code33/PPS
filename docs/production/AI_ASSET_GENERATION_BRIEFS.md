# AI Asset Generation Briefs

**Status:** v1.0 · production plan · **no asset has been generated from these briefs yet**
**Companion:** `MASTER_ASSET_INVENTORY.md` (what to make), `ASSET_STANDARD.md` (the rules),
`TOOL_LICENSING_REGISTER.md` (what you are allowed to use)

---

## 1. Read this before opening any generator

**The majority of PPS assets should not be AI-generated.** Of 106 unique assets:

| Method | Count | Applied to |
| --- | --- | --- |
| **B — Blender procedural** | 70 | All architecture, all furniture, all packaging, all shelving |
| **C — Manual Blender** | 22 | Hero equipment, doors, characters, sink |
| **E — Godot-native** | 8 | Lights, shell assembly, world environment |
| **D — Licensed asset** | 5 | Animations, stethoscope |
| **A — AI-generated 3D** | **0** | Reserved, see §1.1 |

That is not an accident of this document — it follows from two findings already recorded:
free-tier AI 3D output is licence-constrained (`TOOL_LICENSING_REGISTER.md` §2–3), and
pharmacy furniture is dimensioned, hard-edged and grid-aligned, which is exactly where
text-to-3D generators are weakest.

### 1.1 Where AI *is* the right tool

Method A is reserved for assets matching **all** of these: organic or irregular form,
no exact dimension requirement, low consequence if slightly wrong, and not a hero object.

| Candidate | Why AI suits it | Licence route |
| --- | --- | --- |
| Plant / greenery (if added) | Organic, no exact dims | Meshy free (CC BY 4.0) or CC0 library |
| Irregular clutter (bags, bundled paper) | Organic, forgiving | CC0 library preferred |
| **Textures** (tile, laminate, metal, fabric, cork) | **Best AI/texture-library use** | Poly Haven / ambientCG — CC0, *not* generated |
| Poster artwork and leaflet layout | 2D, easily reviewed | Self-authored in Blender/Inkscape |

**Textures are the real AI-adjacent win, and they should come from CC0 libraries rather
than generation** — the licences are cleaner and the quality is higher.

### 1.2 Hard prohibitions

1. **No clinical text or numbers from a generator.** Medicine names, strengths, doses,
   warnings and dosing instructions come from `data/medicines/` and are rendered onto
   textures. An image generator inventing "500 mg" on a carton is a clinical-safety defect.
2. **No real brand artwork.** Reproducing Ghanaian trade dress requires written permission.
3. **No faces generated to resemble real people.**
4. **No asset enters `assets/` without a cleared register row.**
5. **Never commit raw Mixamo `.fbx` files** — that is redistribution, which their licence forbids.

---

## 2. Brief format

Every brief below follows the same 11 fields, because an incomplete brief produces a
model that has to be redone:

```
SCALE / ORIENTATION / GEOMETRY / APPEARANCE / MATERIALS / TOPOLOGY
FORMAT / RESTRICTIONS / VALIDATION / DEPENDENCIES / ACCEPTANCE
```

**One asset per export.** Never generate a group as one mesh — `ASSET_STANDARD.md` §3.5
and the modular strategy in `PHARMACY_ARCHITECTURAL_MODULES.md` both depend on separable
pieces.

---

## 3. Briefs — Group A: Architectural shell

### A1 · `PPS_ENV_FLOOR`
- **Scale:** 10.0 × 7.0 m exactly. No thickness needed (single plane).
- **Orientation:** plane on XZ… *in DCS terms*: horizontal, normal +Z, origin at the
  south-west corner (0,0,0).
- **Geometry:** one quad grid subdivided at 0.6 m intervals for lightmap UV2 quality.
- **Appearance:** 600 × 600 glazed porcelain tile, warm mid-grey `#9A958C`, 3 mm grout.
- **Materials:** `PPS_MAT_TILE_FLOOR_600` — tiling albedo 512² + normal 512².
- **Topology:** 2 triangles per tile maximum; target ≤ 400 tris total.
- **Format:** GLB, single mesh.
- **Restrictions:** no displacement, no baked lighting in the albedo.
- **Validation:** UV2 present and non-overlapping; measures 10.0 × 7.0 ± 0.01 m.
- **Dependencies:** none.
- **Acceptance:** tiles read at 1 m distance without visible repetition at eye height.

### A2 · `PPS_ENV_MOD_WALL_600` / `_1200` / `_DOOR` / `_CORNER`
- **Scale:** 0.6 or 1.2 m wide × 0.115 m thick × 3.2 m high. Door module: 0.9 m with a
  0.9 × 2.1 opening plus lintel. Corner: 0.6 × 0.6 return.
- **Orientation:** origin at **base-centre of the south face**; panel occupies X ± half
  width, Y 0 → 0.115, Z 0 → 3.2.
- **Geometry:** a box with 0.005 m bevels on the vertical arrises.
- **Appearance:** painted plaster, very slight surface undulation (normal map only).
- **Materials:** `PPS_MAT_PAINT_WALL_OFFWHITE`.
- **Topology:** ≤ 60 tris per module.
- **Format:** GLB.
- **Restrictions:** no window or door cut-outs except in the `_DOOR` variant.
- **Validation:** modules abut with **zero gap and zero overlap** at 0.6 m spacing — test by
  placing three in a row and looking at the seam at 0.5 m.
- **Dependencies:** none.
- **Acceptance:** a 6 m wall run of ten modules shows no seam or z-fighting.

### A3 · `PPS_ENV_CEILING` + `PPS_ENV_CEILING_SOFFIT`
- **Scale:** ceiling 10.0 × 7.0 at Z 3.2; soffit band 5.8 × 0.6 × 0.6 at Z 2.6–3.2 over X 4.0–9.8.
- **Geometry:** ceiling as instanced 600 × 600 tiles (MultiMesh); soffit as a box shell.
- **Materials:** `PPS_MAT_CEILING_MINERAL`; soffit face in `PPS_MAT_PAINT_WALL_GREEN`.
- **Topology:** ceiling ≤ 2 tris/tile; soffit ≤ 200 tris.
- **Restrictions:** nothing may hang below Z 2.0 over a circulation path.
- **Acceptance:** no light leak at the wall-ceiling junction; soffit reads as a deliberate
  architectural band, not a mistake.

---

## 4. Briefs — Group B: Doors and windows

### B1 · `PPS_ENV_DOOR_ENTRANCE`
- **Scale:** 0.9 × 0.05 × 2.4 m leaf; frame 0.05 m section.
- **Orientation:** **origin at the hinge axis** (west jamb), not base-centre — this object
  animates.
- **Geometry:** aluminium frame + glazed infill + push bar + closer + frosted band 1.2–1.8 m.
- **Materials:** `PPS_MAT_GLASS_CLEAR`, `PPS_MAT_GLASS_FROSTED`, `PPS_MAT_METAL_BRUSHED`.
- **Topology:** ≤ 900 tris. Glass is a single quad with alpha, **not** transmission.
- **Restrictions:** no more than one material per panel; no refraction.
- **Validation:** pivot test — rotating 90° about origin swings the leaf inward correctly.
- **Acceptance:** door reads as a shopfront entrance from 3 m inside and from outside.

### B2 · `PPS_ENV_DOOR_CLINICAL` (D1)
- **Scale:** 0.9 × 0.05 × 2.1 m.
- **Geometry:** solid door with a frosted glazing panel at 1.2–2.0 m, lever handle.
- **Restrictions:** the glazing **must** be frosted, not clear — the privacy requirement in
  `PHARMACY_ZONE_SPECIFICATIONS.md` Z7 depends on it.
- **Acceptance:** a figure behind the door is visible only as a silhouette.

---

## 5. Briefs — Group C: Furniture (method B/C)

### C1 · `PPS_FURN_DISPENSING_COUNTER` — the hero asset
- **Scale:** 3.70 × 0.70 × 1.05 m main run, plus 1.17 m end return as a sibling asset.
- **Orientation:** origin at base-centre of the **public face** (convenient for interaction).
- **Geometry:**
  - 40 mm laminate top with a **rounded front edge** (6 mm radius) — this edge is the
    single strongest realism cue on the whole asset.
  - 100 mm aluminium kickplate recessed 40 mm.
  - Staff shelf at 1.45 m, 250 mm deep, along the back edge.
  - West: 3 locked drawers (450 mm wide). Centre: open shelf for bags. East: cupboard.
  - Visible fixings: drawer pulls, a discreet cable hole.
- **Materials:** `PPS_MAT_LAMINATE_COUNTER`, `PPS_MAT_PAINT_METAL_WHITE`, `PPS_MAT_METAL_BRUSHED`.
- **Topology:** 6k–10k tris (hero furniture ceiling 12k). Bevel every edge that a hand or
  eye will meet.
- **Restrictions:** no glass, no sneeze screen (deliberately omitted — see blueprint §5).
- **Validation:** 1.05 m ± 0.005 m; player standing at 1.62 m eye height sees over it comfortably.
- **Acceptance:** at 1280×720 it reads as a real, locally fabricated pharmacy counter.

### C2 · `PPS_FURN_MEDICINE_SHELF` (gondola)
- **Scale:** 0.90 × 1.60 × 1.50 m; tiers at **0.40 / 0.90 / 1.50 m**.
- **Geometry:** double-sided gondola; shelf thickness 25 mm; 20 mm label strip on the front
  edge of each tier; adjustable brackets.
- **Materials:** `PPS_MAT_PAINT_METAL_WHITE`, `PPS_MAT_METAL_BRUSHED`.
- **Topology:** 2k–5k tris.
- **Validation:** a 110 mm carton sits on a tier without clipping the tier above
  (tier spacing 500 mm / 600 mm / open above 1.50 m).
- **Acceptance:** shelf edge reads as a proper pharmacy gondola, not a bookcase.

### C3 · `PPS_FURN_WAITING_CHAIR` / `_CONSULT_CHAIR` / `_MEASURE_CHAIR`
- **Scale:** ~0.52 × 0.50 × 0.85–0.90 m; seat height 0.45 m.
- **Geometry:** shared frame + upholstered pad; arms on the consult and measure variants.
- **Topology:** 1k–3k tris each.
- **Restriction:** **one** upholstery material across all variants.
- **Acceptance:** the four chair types read as one family bought from one supplier.

---

## 6. Briefs — Group D: Clinical equipment (method C)

These are the highest-risk assets: small, detailed, and the readouts carry clinical meaning.

### D1 · `PPS_EQUIP_BP_MONITOR`
- **Scale:** 0.30 × 0.40 × 0.30 m including the coiled cuff.
- **Geometry:** body with a backlit LCD, one large button, tube port, coiled cuff, cuff band
  with a hook-and-loop closure.
- **Materials:** `PPS_MAT_PLASTIC_WHITE`, `PPS_MAT_RUBBER_BLACK`, `PPS_MAT_GLASS_SCREEN`.
- **Topology:** 4k–10k. The display bezel needs real geometry.
- ****Critical restriction:** the display is an **emissive plane with a placeholder**, never
  baked-in numbers. Values come from scenario data at runtime.
- **Acceptance:** a systolic/diastolic reading is legible at 1 m at 720p.

### D2 · `PPS_EQUIP_REFRIGERATOR`
- **Scale:** 0.65 × 0.70 × 1.70 m. Door opens **west**.
- **Geometry:** white body, glass door with a gasket, 3 wire shelves, interior light strip,
  compressor grille at the base, temperature display.
- **Materials:** `PPS_MAT_PAINT_METAL_WHITE`, `PPS_MAT_GLASS_CLEAR`, `PPS_MAT_METAL_BRUSHED`.
- **Topology:** 4k–8k.
- **Restriction:** interior light is the **only emissive** besides screens.
- **Acceptance:** reading the interior temperature display is possible at 0.6 m.

### D3 · `PPS_EQUIP_WEIGHING_SCALE` / `PPS_EQUIP_STADIOMETER`
- **Scale:** scale 0.50 × 0.60 × 0.12 m; stadiometer 0.10 × 0.10 × 2.05 m.
- **Geometry:** scale base with textured footholds and a display column; stadiometer rule with
  a **sliding headpiece as a separate node** (it animates).
- **Acceptance:** the footholds tell the player where to stand without a UI prompt.

---

## 7. Briefs — Group E: Packaging (method B, procedural)

### E1 · Packaging family — 6 shapes
- **Shapes:** carton small (75×30×110 mm), carton medium (110×40×75 mm), HDPE bottle
  (Ø45×95 mm), syrup bottle (55×55×140 mm), cream tube (45×30×130 mm), sachet (100×10×120 mm).
- **Geometry:** each ≤ 400 tris. Real cartons have folded end flaps and a visible glue seam —
  model those, they cost 20 tris and are most of the realism.
- **Materials:** `PPS_MAT_BOARD_CARTON`, `PPS_MAT_HDPE_WHITE`, `PPS_MAT_PET_AMBER`,
  `PPS_MAT_LAMINATE_TUBE`, `PPS_MAT_FOIL_LAMINATE`.
- **Restrictions:** **one shared 1024² atlas** for all artwork. Text is rendered from clinical
  data, never generated.
- **Acceptance:** a shelf of 40 mixed instances reads as a stocked pharmacy shelf from 2 m,
  with no repeated artwork visible within a single tier.

### E2 · `PPS_PROD_CARTON_ATLAS`
- **Size:** 1024 × 1024. Six families in regions; each region 512 × 341 px.
- **Content:** generic therapeutic-area artwork + a blank text zone for the rendered name.
- **Restrictions:** no real brand marks, no invented dosing text baked into the image.

---

## 8. Briefs — Group F: Characters (method C, Phase 5)

### F1 · `PPS_CHAR_RIG` + base body
- **Scale:** 1.70 m reference; 7.0–7.5 heads tall; realistic Ghanaian adult anthropometry.
- **Geometry:** 15k–20k tris, LOD at 8k. Clean quad topology at joints.
- **Rig:** humanoid, **Mixamo-compatible bone naming** so free animations retarget.
- **Restrictions:** no facial rig in v1; expression via brow/mouth texture or bones.
- **Acceptance:** no visible weight-paint collapse at shoulder, elbow or hip in the idle loop.

### F2 · Animations (`PPS_CHAR_ANIM_*`)
- **Source:** Mixamo free tier **or** Mesh2Motion (CC0). Mesh2Motion preferred — no
  raw-file restriction.
- **Restrictions:** ship the animations **inside** the build; **never commit raw `.fbx`**.
- **Acceptance:** no T-pose in any shippable state, ever.

---

## 9. Briefs — Group G: Signs (method B/C, 2D artwork)

- **All text is authored, never generated.** Spelling errors on a pharmacy sign are
  embarrassing and on a medicine label are dangerous.
- Fonts: one humanist sans (Inter or Source Sans 3, OFL). Render lettering as geometry or
  high-resolution texture, never as a tiny font atlas.
- `PPS_SIGN_SHELF_LABELS`: eight category strips, 550 × 40 mm, legible at 1 m.
- **Acceptance:** every sign read aloud correctly by a second person before it ships.

---

## 10. Prompt template (for the method-A cases only)

```
Subject: <one object>
Category: <PPS category>
Real-world size: <W × D × H in metres>  — must be exact
Style: realistic product/furniture asset, physically-based materials, clean
Geometry: hard-surface, beveled edges, single watertight shell, no interior faces
Topology: target <N> triangles, quad-dominant, no n-gons on curved surfaces
Materials: <list>, one material per object, PBR metallic-roughness
Output: GLB, +Y up, origin at base-centre, no cameras or lights
Exclusions: no text, no logos, no branding, no people, no background
```

Attach this to every generation request, and log the prompt, seed and date in
`production_assets/source_files/ai_generated/<asset_id>/prompt.txt`.

---

## 11. Unresolved

| # | Question | Blocks |
| --- | --- | --- |
| 1 | Is any AI generation to be used at all, given ADR-008's parametric recommendation? | Method A entirely |
| 2 | Mixamo (richer library, raw-file restriction) or Mesh2Motion (CC0, no restriction)? | Character animations |
| 3 | Reference photography still outstanding | Every appearance-related brief |
| 4 | Font selection (Inter vs Source Sans 3) | All signage and labels |
| 5 | Clinical reviewer availability for packaging text | E1, E2, all label artwork |
