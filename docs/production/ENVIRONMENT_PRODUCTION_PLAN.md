# Environment Production Plan — Pharmacy (Environment 01)

**Status:** Phase 2 · specification only. **No geometry has been created.**
**Companion:** `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` (what the room *is*),
`production/ASSET_STANDARD.md` (how assets are built).
**This document:** the work breakdown — what gets made, in what order, by what method,
and what has to be interactive.

---

## 1. Production method per component

Three construction methods, chosen per component:

| Method | Code | Use when |
| --- | --- | --- |
| **Parametric script** | `S` | Repetitive, dimensioned, grid-aligned (walls, shelves, counters) |
| **Manual Blender** | `M` | Needs art direction or irregular form (hero counter detail, signage) |
| **AI generation** | `AI` | Organic/irregular form where a generator beats a script (plants, clutter) |
| **CC0 asset** | `CC0` | Poly Haven / ambientCG / Kenney library asset fits |
| **In-engine** | `E` | Built from Godot primitives (lights, triggers, UI) |

Rationale for the heavy `S` weighting: see `TOOL_LICENSING_REGISTER.md` §6. A scripted
2.4 m counter is exact, editable and licence-free; a generated one is none of those.

## 2. Work breakdown

### 2.1 Architectural shell

| ID | Component | Method | Modular? | Notes |
| --- | --- | --- | --- | --- |
| `PPS_ENV_PHARMACY_MAIN` | Room shell container scene | `E` | — | Owns floor, ceiling, 4 walls as instances; no geometry itself |
| `PPS_ENV_FLOOR` | Floor, 600 mm tile grid | `S` | ✅ 0.6 m modules | One tiling material; grout via normal map |
| `PPS_ENV_WALL_NORTH` | Rear wall | `S` | ✅ | Includes storage doorway opening |
| `PPS_ENV_WALL_SOUTH` | Entrance wall | `S` | ✅ | 3.0 × 2.4 m glazed opening |
| `PPS_ENV_WALL_EAST` / `_WEST` | Side walls | `S` | ✅ | |
| `PPS_ENV_CEILING` | Ceiling plane + bulkhead band | `S` | ✅ | Bulkheads at 2.6 m carry signage |
| `PPS_ENV_DOOR_ENTRANCE` | Glazed shopfront door | `M` | — | Hinged pivot origin; interactable later |
| `PPS_ENV_DOOR_STAFF` | Rear staff door | `M` | — | Pivot origin |
| `PPS_ENV_WINDOW_*` | Glazing panels | `S` | ✅ | Alpha or transmission depending on budget |
| `PPS_ENV_SKIRTING` | Skirting board | `S` | ✅ | Cheap realism win on every wall |
| `PPS_ENV_BULKHEAD` | Signage band | `S` | ✅ | Holds wayfinding graphics |

**Modular wall strategy:** wall segments are authored in 1 m and 2 m lengths with
opening variants (door 0.9 m, window, glazed frontage). Every segment must abut its
neighbours with no gap and no z-fighting. Walls carry **UV2** for baked lighting.

### 2.2 Customer area

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_WAITING_BENCH` | 3-seat bench | `S` | ✅ | no |
| `PPS_FURN_WAITING_CHAIR` | Single chair | `S` | ✅ (instanced ×4) | no |
| `PPS_FURN_RECEPTION_DESK` | Welcome/reception desk | `M` | — | no |
| `PPS_PROP_QUEUE_POST` | Queue post + belt | `S` | ✅ | no |
| `PPS_PROP_POSTER_FRAME` | Wall poster frame | `S` | ✅ | **yes** (read) |
| `PPS_PROP_MAGAZINE_RACK` | Reading material | `CC0`/`S` | — | no |
| `PPS_PROP_NOTICE_BOARD` | Community notice board | `S` | — | **yes** (read) |

### 2.3 Medicine shelving

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_MEDICINE_SHELF` | Gondola unit, 3 tiers | `S` | ✅ | **yes** (reach/select) |
| `PPS_FURN_SHELF_UPRIGHT` | Upright + bracket | `S` | ✅ | no |
| `PPS_FURN_WALL_CABINET` | Wall-mounted glass cabinet | `S` + `M` | ✅ | **yes** (open) |
| `PPS_PROP_SHELF_LABEL` | Category shelf-edge label | `E` (texture) | ✅ | no |
| `PPS_PROD_CARTON_A/B/C` | Carton packaging family | `S` (procedural) | instanced | **yes** (pick up) |
| `PPS_PROD_BOTTLE_A/B` | HDPE bottle family | `S` | instanced | **yes** (pick up) |
| `PPS_PROD_BLISTER` | Blister pack | `S` | instanced | **yes** |
| `PPS_PROD_SYRUP_BOTTLE` | 100 ml syrup bottle + carton | `S` | instanced | **yes** |
| `PPS_PROD_CREAM_TUBE` | Tube | `S` | instanced | **yes** |

**Product strategy:** ~6 packaging *shapes*, each instanced 20–60 times with different
atlas regions for artwork. **Never one model per product.** Shelf density is what
sells a pharmacy, and shelf density is an instancing problem, not a modelling problem.

### 2.4 Dispensing area

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_DISPENSING_COUNTER` | Counter, 1.05 m public / 1.45 m staff | `M` | ✅ variants (straight, corner) | **yes** (place objects) |
| `PPS_FURN_COUNTER_DRAWER` | Locked drawer bank | `S` | ✅ | **yes** (open/lock) |
| `PPS_PROP_CASH_TRAY` | Cash tray / till | `S` | — | **yes** |
| `PPS_EQUIP_LABEL_PRINTER` | Label printer | `M` | — | **yes** (print label) |
| `PPS_EQUIP_BARCODE_SCANNER` | Handheld scanner | `M` | — | **yes** (scan) |
| `PPS_PROP_DISPENSING_TRAY` | Counting tray + spatula | `S` | — | **yes** |
| `PPS_PROP_PRESCRIPTION_PAD` | Prescription form | `S` | — | **yes** (read) |
| `PPS_PROP_REFERENCE_BOOK` | Formulary on counter | `S` | — | **yes** (read) |

### 2.5 Pharmacist workstation

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_WORKSTATION_DESK` | Desk 1.5 × 0.75 m | `S` | ✅ | no |
| `PPS_EQUIP_MONITOR` | Display | `S` | ✅ | **yes** (UI surface) |
| `PPS_EQUIP_KEYBOARD_MOUSE` | Input peripherals | `S` | ✅ | **yes** |
| `PPS_EQUIP_PC_TOWER` | Tower unit | `S` | — | no |
| `PPS_EQUIP_PHONE` | Desk phone | `M` | — | **yes** (call prescriber) |
| `PPS_FURN_OFFICE_CHAIR` | Task chair | `CC0` + `S` | — | no |

### 2.6 Consultation area

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_CONSULT_DESK` | Desk 1.2 × 0.75 m | `S` | ✅ | no |
| `PPS_FURN_CONSULT_CHAIR` | Patient + pharmacist chairs | `S` | ✅ | no |
| `PPS_ENV_PARTITION_SCREEN` | Privacy screen / partial partition | `S` | ✅ | **yes** (open/close) |
| `PPS_PROP_CASE_NOTES` | Notes folder | `S` | — | **yes** (read/write) |
| `PPS_PROP_EDUCATION_LEAFLET` | Patient information leaflet | `E` (texture) | ✅ | **yes** (give) |

### 2.7 Clinical measurement area

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_EQUIP_BP_MONITOR` | Sphygmomanometer + cuff | `M` | — | **yes** (measure) |
| `PPS_EQUIP_THERMOMETER` | Digital thermometer | `S` | — | **yes** (measure) |
| `PPS_EQUIP_GLUCOMETER` | Glucometer + strips | `M` | — | **yes** (measure) |
| `PPS_EQUIP_WEIGHING_SCALE` | Standing scale | `M` | — | **yes** (measure) |
| `PPS_FURN_MEASURE_CHAIR` | Examination chair | `S` | — | no |
| `PPS_PROP_HAND_SANITISER` | Wall dispenser | `S` | ✅ | **yes** |
| `PPS_EQUIP_STETHOSCOPE` | Stethoscope | `CC0`/`S` | — | **yes** |

**These five devices are the most gameplay-critical objects in the room.** Each needs a
readout that the player can actually read at 1 m, and each produces a *value* supplied by
scenario data — never a randomly generated one (see `design/CLINICAL_CONTENT_SPEC.md`).

### 2.8 Storage & cold chain

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_STORAGE_SHELF` | Backstock shelving | `S` | ✅ | **yes** |
| `PPS_FURN_STORAGE_CABINET` | Lockable cabinet | `S` | ✅ | **yes** (lock) |
| `PPS_EQUIP_REFRIGERATOR` | Glass-door fridge | `M` | — | **yes** (open, read temp) |
| `PPS_PROP_TEMP_LOG` | Temperature log sheet | `E` | — | **yes** (read/record) |
| `PPS_PROP_STOCK_BOX` | Cardboard stock carton | `S` | instanced | **yes** |
| `PPS_PROP_COLD_BOX` | Vaccine carrier | `S` | — | **yes** |

### 2.9 Staff workspace

| ID | Component | Method | Modular? | Interactive |
| --- | --- | --- | --- | --- |
| `PPS_FURN_PREP_BENCH` | Prep bench | `S` | ✅ | no |
| `PPS_PROP_SINK` | Hand-wash sink + tap | `M` | — | **yes** |
| `PPS_FURN_STAFF_LOCKER` | Lockers (2-door) | `S` | ✅ | **yes** |
| `PPS_PROP_WALL_CLOCK` | Clock | `S` | — | no |
| `PPS_PROP_BIN_SHARPS` | Sharps container | `S` | — | **yes** |
| `PPS_PROP_BIN_GENERAL` | Waste bin | `S` | — | no |

### 2.10 Lighting & environment (in-engine)

| ID | Component | Method | Notes |
| --- | --- | --- | --- |
| `PPS_ENV_LIGHT_SUN` | Directional light | `E` | **The only real-time shadow caster** |
| `PPS_ENV_LIGHT_CEILING_01..05` | Omni ceiling panels | `E` | No shadows |
| `PPS_ENV_LIGHT_CONSULT` | Spot, warm | `E` | No shadows |
| `PPS_ENV_LIGHT_CLINICAL` | Spot, cool | `E` | No shadows |
| `PPS_ENV_LIGHT_FRIDGE` | Emissive | `E` | Interior only |
| `PPS_ENV_WORLD_BATHROOM`* | `WorldEnvironment` | `E` | Ambient + fog off; tonemap only |

*Naming slip to avoid: the environment resource is `PPS_ENV_WORLD_PHARMACY`.

## 3. Component classification summary

| Classification | Count | Examples |
| --- | --- | --- |
| **Modular, reusable kit pieces** | 22 | Walls, floor modules, shelf units, chairs, cabinets |
| **Unique hero assets** | 9 | Dispensing counter, fridge, BP monitor, glucometer, entrance door |
| **Instanced product packaging** | 6 shapes | Cartons, bottles, blisters, tubes, syrups, sachets |
| **Interactive / collision-bearing** | 38 | Everything marked **yes** above |
| **In-engine only (no mesh)** | 10 | Lights, triggers, spawn points, UI anchors |
| **Total distinct meshes** | ≈ 55 | Before instancing |

55 meshes to furnish 70 m² is a realistic, achievable target for this project — and it
is deliberately small. The density comes from instancing products and props, which is
cheap.

## 4. Interaction inventory

Objects that must be interactive, grouped by interaction type:

| Interaction | Objects |
| --- | --- |
| **Pick up / carry** | Product packaging, dispensing tray, stock boxes, leaflet, notes |
| **Read** | Prescription, shelf labels, posters, notice board, formulary, temperature log, monitor |
| **Open / close** | Entrance door, staff door, wall cabinet, drawer bank, fridge, privacy screen |
| **Use (produces a value)** | BP monitor, thermometer, glucometer, scale, scanner |
| **Place / operate** | Dispensing counter transaction area, label printer, phone |
| **Give to patient** | Medicine box, leaflet |

Every one of these needs a collision proxy and an `Interactable` implementation
(`technical/TECHNICAL_ARCHITECTURE.md` §4.1). 38 interactive objects is a large but
manageable surface — and it is the reason the interaction system must be data-driven
rather than one bespoke script per object.

## 5. Build order (dependency-correct)

```
Stage A  Shell            floor → walls → ceiling → openings → skirting
Stage B  Lighting v1      directional + ceiling omnis; verify scale in-game
Stage C  Large furniture  counters, shelves, cabinets, desks (blockout quality)
Stage D  Walk test        ← GATE: circulation + scale verified by owner
Stage E  Detail pass      hero counter, fridge, equipment
Stage F  Product fill     instanced packaging on every shelf
Stage G  Props & signage  posters, labels, clutter, stationery
Stage H  Lighting v2      bake/finalise per-zone contrast
Stage I  Optimisation     draw calls, LODs, occlusion
```

**Stage D is a hard gate.** No detail work begins until the owner has walked the
blockout and confirmed that the room feels right and the circulation works. Detail
applied to a mis-scaled room is wasted work.

## 6. Explicitly out of scope for Environment 01

To prevent scope creep:

- Exterior street/building facade (a shopfront *wall* is in scope; the street is not).
- Upper floors, roof structure.
- Second pharmacy layout or variants.
- Character models (Phase 4, separate track).
- Any animated product (pills rattling, liquid pouring) — Phase 8 polish at earliest.

## 7. Acceptance criteria for Environment 01

- [ ] All 10 zones present and visually distinct
- [ ] 1.0 m circulation maintained on all four routes
- [ ] Counter at 1.05 m; reads correctly at 1.62 m eye height
- [ ] Three perceptible lighting zones (public / consultation / clinical)
- [ ] Shelves stocked with instanced packaging — no empty shelf reads as abandoned
- [ ] ≤ 150k visible triangles, ≤ 40 draw calls in the widest view
- [ ] All 38 interactive objects respond to the interaction system
- [ ] No T-pose, no missing asset, no magenta material, no placeholder text
- [ ] Owner has walked it and approved it
