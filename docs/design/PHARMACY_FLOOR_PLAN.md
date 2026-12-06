# Pharmacy Floor Plan

**Status:** v1.0 · validated by `tools/floorplan/generate_floorplan.py`
**Source of truth:** `tools/floorplan/plan_data.py`
**Drawings:** [`diagrams/pharmacy_floor_plan.svg`](diagrams/pharmacy_floor_plan.svg) ·
[`diagrams/pharmacy_floor_plan_zones.svg`](diagrams/pharmacy_floor_plan_zones.svg)

> Every table in this document is generated from `plan_data.py` and the geometry it
> describes is machine-validated. If the data changes, regenerate:
> `python3 tools/floorplan/generate_floorplan.py`
> Tables and drawings cannot drift from each other because they share one source.

---

## 1. Coordinate system

```
X : 0.000 → 10.000 m   length, WEST → EAST
Y : 0.000 →  7.000 m   depth,  SOUTH (street) → NORTH (rear)
Z : 0.000 →  3.200 m   height, floor → ceiling
Origin: south-west interior corner, finished floor level.
```

Engine conversion (Godot): `x = DCS_X − 5.0`, `y = DCS_Z`, `z = 3.5 − DCS_Y`.

## 2. Plan overview

```
                        NORTH (rear, Y = 7.0)
  ┌──────────────────────┬──────────────┬───────────────┬────────┐
  │  Z7 CLINICAL ROOM    │ Z10 STAFF    │ Z8 WORKSTATION│ Z9     │
  │  consultation (S half)│ WORKSPACE   │  desk + PC    │STORAGE │
  │  measurement (N half)│ bench/sink   │               │ +FRIDGE│
  │                      ├──────────────┴───────────────┴────────┤
  │  door D1 ────────┐   │  Z6  STAFF AISLE  (1.1 m, full width)  │
  ├──────────────────┴───┼────────────────────────────────────────┤
  │                      │  Z5  DISPENSING COUNTER (1.05 m)       │
  │  Z2                  ├─────────── gate ──────────────────────┤
  │  WAITING   Z4 PUBLIC │  Z4 spine        │  Z3 OTC DISPLAY    │
  │  bench +  │ SPINE +  │                 │  gondola + wall    │
  │  3 chairs │ QUEUE    │                 │  shelf             │
  └───────────┴──────────┴─────────────────┴────────────────────┘
                        SOUTH (street, Y = 0)
                     [ O1 glazed entrance 3.0 m ]
```

## 3. Zones (validated, non-overlapping)

| ID | Zone | X extent (m) | Y extent (m) | Area (m²) | Access |
| --- | --- | --- | --- | --- | --- |
| Z1 | Entrance threshold | 3.90 – 6.90 | 0.00 – 0.23 | 0.7 | public |
| Z2 | Customer waiting | 0.23 – 3.40 | 0.23 – 3.28 | 9.7 | public |
| Z3 | Medicine display (OTC) | 7.20 – 9.77 | 0.23 – 3.28 | 7.8 | public |
| Z4 | Entrance & public circulation | 3.40 – 7.20 | 0.23 – 3.40 | 12.0 | public |
| Z5 | Dispensing counter | 4.00 – 9.77 | 3.40 – 4.10 | 4.0 | semi-public |
| Z6 | Dispensing back area & staff aisle | 3.96 – 9.77 | 4.10 – 5.20 | 6.4 | staff |
| Z7 | Consultation & clinical room | 0.23 – 3.85 | 3.40 – 7.00 | 13.0 | patient (private) |
| Z8 | Pharmacist workstation | 6.60 – 8.30 | 5.20 – 7.00 | 3.1 | staff |
| Z9 | Storage & cold chain | 8.30 – 9.77 | 5.20 – 7.00 | 2.6 | staff |
| Z10 | Staff workspace (rear) | 3.96 – 6.60 | 5.20 – 7.00 | 4.7 | staff |

**Total assigned zone area: 64.1 m²** of the 70.0 m² interior. The
remaining 5.9 m² is partitions, wall thickness setbacks and the
entrance threshold.

## 4. Partitions

| ID | X extent | Y extent | Thickness / run | Openings |
| --- | --- | --- | --- | --- |
| P1 | X 3.85 – 3.96 | Y 3.40 – 7.00 | 115 × 3600 mm | solid |
| P2 | X 0.23 – 3.96 | Y 3.29 – 3.40 | 3735 × 115 mm | opening X 2.60–3.50 |

Partition **P1** is the clinical room's east wall — the only full-height internal wall in
the building. Partition **P2** separates the clinical room from the public floor and
carries door D1. Everything else is open plan, which is what preserves supervision.

## 5. Wall openings

| ID | Wall | X extent (m) | Z extent (m) | Type | Note |
| --- | --- | --- | --- | --- | --- |
| O1 | south wall | X 3.90 – 6.90 | 0.00 – 2.40 | glazed frontage | 3.0 m opening; 1.8 m door leaf + fixed glazing |
| O2 | south wall | X 0.60 – 3.30 | 0.90 – 2.40 | window | shopfront window over waiting area |
| O3 | north wall | X 3.98 – 4.88 | 0.00 – 2.10 | service door | rear goods/service door, 0.90 x 2.10 m |

## 6. Circulation corridors (validated clear)

Each corridor below is **verified empty of furniture** by the validator. Width is measured
perpendicular to the direction of travel.

| ID | Corridor | X extent | Y extent | Clear width | Travel axis |
| --- | --- | --- | --- | --- | --- |
| C1 | Entrance spine (public) | X 3.90 – 6.90 | Y 0.00 – 3.40 | 3.00 m | y |
| C2 | Waiting area approach | X 2.12 – 3.60 | Y 0.40 – 3.40 | 1.48 m | y |
| C3 | OTC browse aisle | X 8.30 – 9.42 | Y 0.70 – 2.90 | 1.12 m | y |
| C4 | Counter approach queue | X 4.00 – 7.70 | Y 2.40 – 3.40 | 1.00 m | x |
| C5 | Clinical room door approach | X 2.60 – 3.50 | Y 2.30 – 3.40 | 0.90 m | y |
| C6 | Staff circulation aisle | X 3.96 – 9.77 | Y 4.10 – 5.20 | 1.10 m | x |
| C7 | Staff gate passage | X 7.70 – 8.60 | Y 3.40 – 4.10 | 0.90 m | y |
| C8 | Clinical room clear floor | X 1.45 – 3.79 | Y 3.45 – 5.15 | 1.50 m | both |
| C9 | Rear service door approach | X 3.98 – 4.88 | Y 5.20 – 7.00 | 0.90 m | y |

### 6.1 Circulation summary

| Route | Path | Clear width | Verdict |
| --- | --- | --- | --- |
| Customer enters → counter | O1 → Z4 spine → Z5 | 3.0 m then 1.0 m at the queue | ✅ |
| Customer → waiting seat | O1 → Z4 → Z2 | 1.48 m | ✅ |
| Customer → OTC display | Z4 → Z3 aisle | 1.12 m | ⚠️ tight for two-way, acceptable for one person browsing |
| Customer → clinical room | Z4 → D1 → Z7 | 0.90 m door, 1.5 m turning space inside | ✅ |
| Pharmacist behind counter | Z6 aisle, west ↔ east | 1.10 m | ✅ continuous, no crossing of public floor |
| Pharmacist → stock / fridge | Z6 → Z9 | via gate 0.90 m at X 7.70–8.60 | ✅ |
| Pharmacist → workstation | Z6 → Z8 | open, 1.1 m | ✅ |
| Staff enters from rear | O3 → Z10 → Z6 | 0.90 m door, 1.8 m deep band | ✅ |

### 6.2 The staff gate

The counter runs X 4.00–7.70 with an end return at X 8.60–9.77, leaving a **0.90 m
gap at X 7.70–8.60**. This is the only way between the public floor and the staff zone,
and it is deliberately:

- **positioned east**, so a patient at the main serve point (X 5.2) never blocks staff
  movement;
- **not a door** — real pharmacies of this size use an open gate or a hinged flap, because
  a door would be opened fifty times a day;
- **within the pharmacist's sightline** from the counter.

## 7. Dimensioned summary

| Dimension | Value |
| --- | --- |
| Interior length | 10.000 m |
| Interior width | 7.000 m |
| Interior height | 3.200 m |
| Interior floor area | 70.0 m² |
| Public floor area (Z1–Z4) | 30.2 m² |
| Staff-only floor area (Z6, Z8, Z9, Z10) | 16.8 m² |
| Clinical room (Z7) | 13.0 m² |
| Counter run length | 3.700 m + 1.170 m end return |
| Counter height (public) | 1.050 m |
| Staff aisle width | 1.100 m |
| Total furniture footprint | 13.9 m² |

## 8. How to use this document

1. **Blender authoring:** read X/Y/Z directly from §3–§5 and
   `PHARMACY_FURNITURE_PLACEMENT.md`. Do not convert; author in DCS at 1:1.
2. **Godot integration:** apply the conversion in §1 once, at the scene root, and keep
   child transforms in DCS. Or bake the conversion per module — but never mix the two
   conventions inside one scene.
3. **Validation:** after any change to the plan, re-run the generator. A red result means
   the drawing and the tables no longer describe a buildable room.

## 9. Known limitations of the plan

- The plan is **2D**. Ceiling services, signage band and soffit geometry are described in
  `PHARMACY_ARCHITECTURAL_BLUEPRINT.md` §4 but not drawn.
- The door swing arcs are shown for D1 only; shopfront leaves are shown as a single swing.
- Furniture footprints are **axis-aligned bounding boxes**, not true forms. A chair is a
  box here; its actual mesh will be smaller. This is deliberate — clearance is computed
  conservatively from the box.
- No reference photography has yet been used to verify the layout (see blueprint §11, A10).
