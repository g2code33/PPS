# Product Production Report — Medicines, Packaging and Clinical Equipment

**Date:** 2026-12-06
**Scope:** the 32 packaged medicines, clinical instruments and counter/office
devices of Environment 01.
**No architecture was redesigned. No gameplay interaction was implemented. No
existing asset was overwritten.** The Godot main scene is untouched.

---

## 1. What was produced

| Deliverable | Location | Status |
| --- | --- | --- |
| **32 runtime GLB assets** | `assets/pack/`, `assets/equip/`, `assets/elec/` | ✅ built, validated |
| Medicine + packaging catalogue | `docs/design/diagrams/product_catalogue.png` | ✅ |
| Clinical equipment catalogue | `docs/design/diagrams/equipment_catalogue.png` | ✅ |
| Merchandised shelf-bay view | `docs/design/diagrams/product_shelf_display.png` | ✅ |
| Geometry spec (single source of truth) | `tools/products/product_spec.py` | ✅ |
| GLB producer (tested) | `tools/products/build_products_glb.py` | ✅ run |
| Blender source script | `tools/products/build_products_blender.py` | ⚠️ written, **never executed** |
| `.blend` source files | `production_assets/source_files/blender/products/` | ❌ **not produced** — see §9 |
| Per-asset validator | `tools/products/verify_products.py` | ✅ **PASS 0 errors / 0 warnings / 15 notes** |
| Size normaliser | `tools/products/_normalise.py` | ✅ run |
| Register writer | `tools/products/update_register.py` | ✅ 33 rows in 3 sections |
| Interaction notes | `docs/design/PRODUCT_INTERACTION_NOTES.md` | ✅ |
| Reports | `docs/production/PRODUCT_{BUILD,VALIDATION}_REPORT.json` | ✅ |
| Asset register | `docs/production/ASSET_REGISTER.md` §6–8 | ✅ 32 rows → `approved` |

**Total: 9,828 triangles, 811 KB, 96 nodes, of which 32 are separately movable.**

| Bucket | Assets | Tris | KB | Movable nodes |
| --- | --- | --- | --- | --- |
| `assets/pack` (PROD) | 15 | 4,520 | 349.3 | 11 |
| `assets/equip` (EQUIP) | 11 | 3,952 | 339.5 | 16 |
| `assets/elec` (ELEC) | 6 | 1,356 | 122.4 | 5 |
| **Total** | **32** | **9,828** | **811.1** | **32** |

That is 6.6 % of the 150 k-triangle room budget for every medicine on every shelf
and every device on every counter. The heaviest asset is `EQUIP_BP_MONITOR` at 860
triangles; the lightest is `EQUIP_MONITOR` at 60.

## 2. Every asset as built

Sizes are **measured from the geometry**, not nominal, to the nearest millimetre —
see §3.

| Asset | Cat | W × D × H (mm) | Tris | Movable nodes | Zones | Interaction |
| --- | --- | --- | --- | --- | --- | --- |
| `PPS_PROD_BOTTLE_A` | PROD | 44 × 45 × 110 | 488 | 1 — CAP | Z3, Z9 | IP07 pick up |
| `PPS_PROD_BOTTLE_CAPSULE` | PROD | 54 × 55 × 118 | 424 | 1 — CAP | Z3, Z9 | IP07 pick up |
| `PPS_PROD_SYRUP_BOTTLE` | PROD | 54 × 55 × 150 | 628 | 2 — CAP, MEASURING_CUP | Z3 | IP07 pick up |
| `PPS_PROD_SUSPENSION_BOTTLE` | PROD | 64 × 65 × 93 | 424 | 1 — CAP | Z3 | IP07 pick up |
| `PPS_PROD_CREAM_TUBE` | PROD | 45 × 30 × 140 | 264 | 1 — CAP | Z3 | IP07 pick up |
| `PPS_PROD_BLISTER` | PROD | 90 × 55 × 5 | 396 | 0 | behind counter | IP04 dispense |
| `PPS_PROD_CARTON_A` | PROD | 76 × 32 × 110 | 96 | 0 | Z3, Z9 | IP07 pick up |
| `PPS_PROD_CARTON_B` | PROD | 111 × 42 × 75 | 96 | 0 | Z3, Z9 | IP07 pick up |
| `PPS_PROD_SACHET` | PROD | 100 × 10 × 120 | 180 | 0 | Z3 | IP07 pick up |
| `PPS_PROD_EYEDROP` | PROD | 22 × 22 × 60 | 328 | 1 — CAP | Z3 | IP07 pick up |
| `PPS_PROD_INHALER` | PROD | 35 × 32 × 100 | 200 | 1 — MOUTHPIECE_CAP | Z3 | IP07 pick up |
| `PPS_PROD_ORAL_SYRINGE` | PROD | 30 × 30 × 95 | 360 | 1 — PLUNGER | Z5, Z7 | IP07 pick up |
| `PPS_PROD_MEASURING_SPOON` | PROD | 30 × 130 × 10 | 372 | 0 | Z5 | IP07 pick up |
| `PPS_PROD_STORAGE_CONTAINER` | PROD | 160 × 121 × 100 | 96 | 1 — FRONT_LIP | Z3, Z9 | open, pick |
| `PPS_PROD_DISPENSED_BAG` | PROD | 180 × 91 × 240 | 168 | 1 — HANDLE_NEAR | Z5, Z6 | hand over at IP04 |
| `PPS_EQUIP_BP_MONITOR` | EQUIP | 217 × 120 × 109 | 860 | 2 — SCREEN, START_BUTTON | Z7, on F14 | IP12 measure BP |
| `PPS_EQUIP_BP_MANUAL` | EQUIP | 280 × 100 × 81 | 496 | 2 — NEEDLE, VALVE_KNOB | Z7, on F14 | IP12 |
| `PPS_EQUIP_STETHOSCOPE` | EQUIP | 289 × 202 × 50 | 808 | 0 | Z8, desk | none (visual only) |
| `PPS_EQUIP_THERMOMETER` | EQUIP | 140 × 18 × 18 | 152 | 1 — PROBE_COVER | Z7, on F14 | measure temperature |
| `PPS_EQUIP_WEIGHING_SCALE` | EQUIP | 500 × 600 × 120 | 180 | 1 — DISPLAY_TILT | Z7, floor | IP13 measure weight |
| `PPS_EQUIP_STADIOMETER` | EQUIP | 100 × 100 × 2,050 | 300 | 1 — HEADPIECE | Z7, north wall | IP14 measure height |
| `PPS_EQUIP_GLUCOMETER` | EQUIP | 91 × 27 × 126 | 368 | 3 — SCREEN, TEST_STRIP, STRIP_VIAL_CAP | Z7, on F14 | measure blood glucose |
| `PPS_EQUIP_PULSE_OXIMETER` | EQUIP | 60 × 35 × 35 | 84 | 1 — UPPER_JAW | Z7, on F14 | measure SpO2 |
| `PPS_EQUIP_REFRIGERATOR` | EQUIP | 650 × 700 × 1,700 | 368 | 2 — DOOR, FAN | Z9, NE corner | IP10 cold chain |
| `PPS_EQUIP_COLD_BOX` | EQUIP | 300 × 252 × 240 | 204 | 1 — LID | Z9, on F22 | IP10 cold chain |
| `PPS_EQUIP_HAND_SANITISER` | EQUIP | 68 × 78 × 250 | 132 | 2 — MOUNT_PLATE (static), PUMP | Z7 door, Z5 | hygiene, no IP |
| `PPS_EQUIP_MONITOR` | ELEC | 440 × 166 × 420 | 60 | 1 — SCREEN | Z8, on F19 | IP06 workstation |
| `PPS_EQUIP_PC_TOWER` | ELEC | 180 × 406 × 400 | 316 | 1 — POWER_BUTTON | Z8, under desk | none |
| `PPS_EQUIP_PHONE` | ELEC | 200 × 180 × 80 | 252 | 1 — HANDSET | Z8, on F19 | answer the phone |
| `PPS_EQUIP_LABEL_PRINTER` | ELEC | 200 × 251 × 222 | 196 | 1 — COVER | counter staff side, X 7.3 | IP04 label dispense |
| `PPS_EQUIP_BARCODE_SCANNER` | ELEC | 70 × 100 × 160 | 72 | 1 — HEAD | counter staff side | IP04 scan |
| `PPS_EQUIP_AC_CASSETTE` | ELEC | 600 × 600 × 250 | 460 | 0 | soffit band Z 2.6 | none |

## 3. Decisions that shape this collection

### 3.1 Sizes are measured, not nominal

Every `size` tuple in `product_spec.py` was written by hand from the intended real
object, and every one was then re-measured from the geometry by
`tools/products/_bbox.py` and normalised by `_normalise.py`. The pass rewrote
**7 declarations**, most visibly `GLUCOMETER` (0.0912 × 0.0264 → 0.091 × 0.027)
and `BP_MONITOR`. This matters beyond tidiness: the declared size drives the
envelope check, the plan-fit check and the collision box, so a nominal size that
the mesh does not occupy is a silent collision bug.

Where a declaration and the mesh disagreed by more than a millimetre the asset was
**re-authored**, not rescaled — `BP_MANUAL` was rebuilt to its 0.280 × 0.100 × 0.080
tray (origin 0.140, 0.050, 0), and `BP_MONITOR` was rebuilt around a wide-front
housing because its screen was on the narrow 120 × 20 end face and unreadable.
Rescaling would have kept the unreadable screen; only re-authoring fixes it.

The origin rule was also corrected in this pass. The old standard said "origin is
always `size / 2`"; the collection uses the **measured footprint centre**, which
for an asymmetric object like the hand sanitiser is not the same thing. The 11
remaining deviations are reported as **notes**, not errors, because each is the
measured centre and is correct.

### 3.2 Blank labels — a clinical boundary enforced by the validator

No medicine name, strength, dose, direction, batch code or regulator mark appears
anywhere in this collection. The label is carried by **form**: a plain brand band
in one of four colourways over a white `PPS_MAT_DATA_PANEL` slot that is left
blank for runtime text from `data/medicines/*.tres`. Every LCD, dial face and
needle scale is a separate blank node; gauges and syringes carry no graduations.

The reason is not caution for its own sake. A printed pack *is* a clinical claim:
it would name a product and a dose, in a build with no pharmacist reviewer and no
cited source for that content. `verify_products.py` enforces the boundary in a
`CLINICAL` check over material names and node roles, so it cannot regress by
accident when someone adds a new pack type.

Four fictional houses carry the form language: **ZURI HEALTH**, **KANTA PHARMA**,
**BENUE LABS**, **ADWOA PHARMA**. They are invented for this project; no real
trade dress is copied.

### 3.3 Inventory category `PACK` vs geometry category `PROD`

The inventory, the register schema and the geometry spec use different words for
the same thing: the master inventory says `PACK`, `product_spec.py` says `PROD`,
and the folder is `assets/pack`. Rather than rename anything mid-phase, the
mapping is done **once**, at the top of `verify_products.py` (`INV_CAT`), and the
register writer emits `PACK` while the build report emits `PROD`. Two source-of-
truth vocabularies are tolerable; three silent renames are not.

`ELEC` maps to `assets/elec` and `EQUIP` to `assets/equip`, matching the existing
bucket convention: packaging, equipment, and powered counter/office devices.

### 3.4 `PPS_PROD_CARTON_ATLAS` was replaced, not built

The inventory listed a `PPS_PROD_CARTON_ATLAS` — an atlas-textured carton that
would have carried printed trade dress. It is **not built**. Instead there are six
material colourways across `CARTON_A`, `CARTON_B` and the bottles, which gives a
shelf the visual variety the atlas was for, with nothing printed. The register
carries the row as `n/a — not built` / `pending` with the reason, so the decision is
auditable rather than an omission.

### 3.5 Self-authored, not CC0 — the stethoscope

The master inventory had provisionally marked `PPS_EQUIP_STETHOSCOPE` as
`CC0 (verify)`. It was **modelled from scratch instead**: a CC0 stethoscope would
need its licence verified at download, its topology checked, and its binaurals re-
posed for the desk. A 808-triangle self-authored one removes the licence question
entirely. The register row was updated to `self-authored`, and the provenance
summary no longer carries a "verify at download" entry for this collection.

The stethoscope also carries a geometry lesson worth recording: its first version
drew the tubing as **16 short boxes on a circle**, which renders as a necklace of
beads, not a tube. It is now a swept `tube` primitive (§3.7).

### 3.6 Re-authored in this pass

| Asset | Was | Now | Why |
| --- | --- | --- | --- |
| `PPS_EQUIP_BP_MANUAL` | gauge on a 120 × 80 housing, parts under the gauge | 0.280 × 0.100 × 0.080 tray, gauge at (0.033, 0.050) with a `DISC` dial, bulb and valve moved clear | the gauge was buried and parts fell outside the declared depth |
| `PPS_EQUIP_BP_MONITOR` | screen on the 120 × 20 end face | wide-front 0.217 × 0.120 housing, screen and keys on the 100 mm face | an LCD on a 20 mm end is unreadable from anywhere the player stands |
| `PPS_EQUIP_STETHOSCOPE` | 30 mm chest piece on edge + beaded tubing | 11 mm flat disc with a vertical stem + swept tube | a disc standing on edge reads as a plate, and beaded tubing reads as debris |
| `PPS_EQUIP_PULSE_OXIMETER` | 44 × 31 × 30 clip, lower jaw as a solid block | full 60 × 35 × 35 clip, hinge at the closed end, finger well visible | the declared size was 60 × 35 × 35 and the mesh was a third smaller |
| `PPS_PROD_DISPENSED_BAG` | handle bar floating above the mouth | two legs on the mouth edges + grip bar; near handle folds about its foot | a bar with no legs reads as an unattached stick |
| `PPS_EQUIP_HAND_SANITISER` | one-piece unit | wall plate on its own static node + pump | the wall fixings are re-hung far more often than the pump is changed |
| `PPS_EQUIP_REFRIGERATOR` | first pass | re-authored to the F23 housing at 650 × 700 × 1,700 | it had to sit inside the approved plinth |
| `PPS_PROD_*` round bottles | flat `PPS_MAT_DATA_PANEL` boxes | curved `arc` panels | see §3.7 |

### 3.7 Two new shape primitives — and a third

The `glb_kit` shape set started with `box`, `cyl` and `prism`. Three additions,
each with the same three code paths:

| Shape | Geometry | Why it exists |
| --- | --- | --- |
| `arc` | curved annulus sector about Z, `t` = 1.2 mm thick, `a0`/`a1` in degrees (−90 = front) | **a flat box cannot lie on a round bottle.** It sinks at its edges, floats in the middle and visually detaches. The data panel had to be curved. |
| `disc` | thin closed n-gon facing −Y | a gauge face and a LCD window are flat circles; approximating them with thin boxes gave visible corner spokes |
| `tube` | swept n-gon on an elliptical path, optional arc with end caps | stethoscope tubing, and the BP cuff bundle |

**Every new shape needs three code paths, or it fails at the third stage:** the
geometry in `tools/furniture/glb_kit.py`, bbox and pivot handling in
`tools/products/_bbox.py` *and* the inline copy inside `verify_products.py`, and
the preview branch in `tools/products/render_catalogue.py#quads_for_part`. Missing
only the third gives a clean build and validator pass and then `KeyError: 'x0'` at
render time — which is exactly what happened.

Two bugs worth recording, because both are geometry-handedness traps rather than
typos:

* **Arc end-cap winding.** The first version flipped 4–8 triangles per arc. The
  correct winding is `[q0, q1, p1, p0]` at the +tangent end and `[p0, p1, q1, q0]`
  at the −tangent end. Caught by the `NORMALS` check.
* **Y-axis cylinders and y-axis side quads** both needed explicit winding reversal
  — the product spec is the first collection to place cylinders on the Y axis, so
  the cube conventions inherited from the furniture kit were wrong for them.

Also fixed: `B()` raises `ValueError: degenerate box` when a part is built inline
from `cos`/`sin` rings, so rings of boxes now go through `ring_plate()`; and `disc`
and `arc` bboxes are **not** `x0/x1/...` dicts, so any code that walks parts must
branch on `shape` before reading coordinates.

### 3.8 Interaction points: five were wrong and are corrected

`usage.interaction` in the spec named the wrong `IP-` for five assets — the
refrigerator and cold box pointed at **IP16** (the poster), the label printer and
barcode scanner at **IP06** (the computer), and the monitor at **IP18** (the sink).
They now read **IP10**, **IP04** and **IP06** respectively, matching
`PHARMACY_INTERACTION_POINT_MAP.md`. This was caught while writing
`PRODUCT_INTERACTION_NOTES.md`, which is the argument for writing the notes.

## 4. Validation

`tools/products/verify_products.py` — **PASS, 0 errors, 0 warnings, 15 notes.**

| Check | Assets | What it proves |
| --- | --- | --- |
| `STRUCTURE` | 32 | every node, pivot and part present; each movable node's pivot **lies on its own geometry** |
| `ENVELOPE` | 32 | measured bbox matches the declared `size` within 1 mm |
| `MATERIALS` | 32 | every face uses a named `PPS_MAT_*`; no orphan materials |
| `PROVENANCE` | 32 | every asset ID has a cleared row in `ASSET_REGISTER.md` |
| `NAMING` | 32 | `PPS_<CATEGORY>_<NAME>` per `ASSET_STANDARD.md` §3 |
| `CLINICAL` | 32 | no medicine identity in material names, roles or node names |
| `DISTINCT` | 32 | no two packaging types share a silhouette |
| `FIT` | 32 | shelf stock fits its zone; counter items fit their furniture footprint |
| `REGISTER` | 32 | register row and built file agree |
| `PIVOTS` | 31 | 31 assets with movable parts; the pivot sits on the moving part |

The 15 notes are the measured-centre origin deviations (§3.1) and the positive
fit confirmations for counter-top items. **There are no warnings**: the 127
warnings reported by `validate_assets.py` belong to the architecture/furniture
sweep, not to this collection.

## 5. Previews

Three images, all generated by `tools/products/render_catalogue.py` with the
furniture collection's software rasteriser — flat shading, one light, painter's
algorithm.

| Image | What it is for |
| --- | --- |
| `product_catalogue.png` | 15 packaging types, one labelled cell each, movable parts exploded |
| `equipment_catalogue.png` | 17 instruments and devices, same treatment |
| `product_shelf_display.png` | a 1.80 m shelf bay merchandised with the pack types, for size and proportion judgement |

**These are geometry checks, not renders.** They cannot be used to judge material
quality, lighting or texture, and there is deliberately nothing clinical to read
off them.

Two fixes to the shelf view worth recording, because both are painter's-algorithm
problems rather than modelling ones:

* The bay's **end panels** hid the stock behind them — an opaque long thin panel
  cannot be sorted against the objects in front of it. The end panels are dropped
  from the preview for the same reason the furniture room view drops the near
  walls.
* The **carcass and the stock are drawn in two passes**, carcass first. In one
  pass a shelf deck could paint over the packets standing on it.

## 6. Files

```
tools/products/product_spec.py              32 assets, the single source of truth
tools/products/build_products_glb.py        tested GLB producer (no dependencies)
tools/products/build_products_blender.py    .blend producer — NEVER EXECUTED
tools/products/verify_products.py           10 checks, PASS
tools/products/_bbox.py                     measures geometry → declared sizes
tools/products/_normalise.py                writes measured sizes back into the spec
tools/products/update_register.py           regenerates register §6–8
tools/products/render_catalogue.py          the three preview images

assets/pack/*.glb      15   assets/equip/*.glb      11   assets/elec/*.glb      6
```

The `arc`, `disc` and `tube` primitives live in `tools/furniture/glb_kit.py`,
which is shared with the furniture and architecture collections; changing them
re-validates against three collections, not one.

## 7. Standard compliance

| Standard | Requirement | Status |
| --- | --- | --- |
| `ASSET_STANDARD.md` §1 | metres, 1.0 scale | ✅ |
| §2 | origin at the base centre of the measured footprint; nodes at their pivots | ✅ (11 measured-centre notes) |
| §3 | `PPS_<CATEGORY>_<NAME>` naming | ✅ |
| §4 | ≤ 1,500 tris PROD, ≤ 4,000 EQUIP/ELEC | ✅ (heaviest 860) |
| §5 | one material per face, named `PPS_MAT_*` | ✅ |
| §6 | UVs on every mesh | ✅ (box-mapped; no textures in this collection) |
| §7 | licence cleared in `ASSET_REGISTER.md` | ✅ 32 rows, self-authored |
| `CLINICAL_CONTENT_SPEC.md` §2.1 | no clinical content in art | ✅ enforced by the `CLINICAL` check |

## 8. What this collection is **not**

* **No interaction implemented.** Nodes, pivots and axes are named; no
  `AnimationPlayer`, trigger, prompt or state machine exists.
* **No clinical content.** Nothing here states a medicine, strength, dose or
  reading. That is a design position, not an omission — see §3.2.
* **No textures.** All colour is material-based; the `arc`/`disc` panels are blank
  white for runtime text.
* **Not `integrated`.** The register marks these `approved`, not `integrated`,
  because the third validation stage (in-engine import) could not run: no Godot
  executable was available.

## 9. Open items

| Item | Detail |
| --- | --- |
| **`.blend` sources not produced** | `build_products_blender.py` is written, syntax-checked and API-reviewed but has never run — Blender is not installed and `bpy` cannot import here. The folder carries a README listing the API calls most likely to need adjustment on first execution. |
| **Preview images are not renders** | Judgement of materials, texture and lighting needs a real engine. |
| **In-engine import unverified** | Godot was not available; no asset has been imported into a scene. |
| **Warnings carried from the sweep** | `validate_assets.py` reports 127 warnings across the whole project, none of them from this collection; they belong to the earlier architecture and furniture passes. |
| **Owner decisions still open** | ADR-008, ADR-012 (DCS), the lowered counter section, no reference photography, frosted clinical glazing, Git LFS (ADR-006), pharmacist reviewer, language policy, F25/F26 sign-off. |
| **Hygiene has no interaction point** | `HAND_SANITISER` is placed in two zones but has no `IP-` row. If hand hygiene becomes a scored step it needs one first. |
