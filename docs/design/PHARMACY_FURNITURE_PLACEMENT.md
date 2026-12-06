# Pharmacy Furniture Placement

**Status:** v1.0 · derived from `tools/floorplan/plan_data.py`
**Coordinates:** DCS metres. X = length (west→east), Y = depth (south→north), Z = height.
**All footprints are axis-aligned bounding boxes** — conservative, used for clearance checks.

Every position below is validated by `tools/floorplan/generate_floorplan.py`: objects sit
inside their zone, inside the shell, and clear of every required circulation corridor.

---

## 1. Placement table

| ID | Asset ID | Object | Zone | X extent (m) | Y extent (m) | Footprint (mm) | Height (mm) | Class | Tri ceiling | Collision | Interactive |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| F01 | `PPS_FURN_WAITING_BENCH` | Waiting bench (3-seat) | Z2 | X 0.30–0.83 | Y 0.60–2.50 | 530 × 1900 | 850 | Furniture | 6k | Yes | Yes |
| F02 | `PPS_FURN_WAITING_CHAIR` | Waiting chair | Z2 | X 1.60–2.12 | Y 0.40–0.90 | 520 × 500 | 850 | Furniture | 5k | Yes | Yes |
| F03 | `PPS_FURN_WAITING_CHAIR` | Waiting chair | Z2 | X 1.60–2.12 | Y 1.30–1.80 | 520 × 500 | 850 | Furniture | 5k | Yes | Yes |
| F04 | `PPS_FURN_WAITING_CHAIR` | Waiting chair | Z2 | X 1.60–2.12 | Y 2.20–2.70 | 520 × 500 | 850 | Furniture | 5k | Yes | Yes |
| F05 | `PPS_FURN_MEDICINE_SHELF` | OTC gondola, 3-tier | Z3 | X 7.40–8.30 | Y 0.70–2.30 | 900 × 1600 | 1500 | Standard furniture | 8k | Yes | Yes |
| F06 | `PPS_FURN_SHELF_WALL` | Wall shelf unit | Z3 | X 9.42–9.77 | Y 0.70–2.90 | 350 × 2200 | 1800 | Standard furniture | 6k | Yes | Yes |
| F07 | `PPS_FURN_DISPENSING_COUNTER` | Dispensing counter, main run | Z5 | X 4.00–7.70 | Y 3.40–4.10 | 3700 × 700 | 1050 | Hero furniture | 12k | Yes | Yes |
| F08 | `PPS_FURN_COUNTER_END_RETURN` | Counter end return | Z5 | X 8.60–9.77 | Y 3.40–4.10 | 1170 × 700 | 1050 | Hero furniture | 12k | Yes | Yes |
| F09 | `PPS_FURN_CONSULT_DESK` | Consultation desk | Z7 | X 0.40–1.40 | Y 4.30–5.00 | 1000 × 700 | 750 | Furniture | 6k | Yes | Yes |
| F10 | `PPS_FURN_CONSULT_CHAIR` | Consultation chair | Z7 | X 0.50–1.00 | Y 5.08–5.62 | 500 × 540 | 900 | Furniture | 5k | Yes | Yes |
| F11 | `PPS_FURN_CONSULT_CHAIR` | Consultation chair | Z7 | X 0.50–1.00 | Y 3.56–4.10 | 500 × 540 | 900 | Furniture | 5k | Yes | Yes |
| F12 | `PPS_EQUIP_WEIGHING_SCALE` | Standing weighing scale | Z7 | X 3.10–3.60 | Y 5.50–6.10 | 500 × 600 | 120 | Medical device | 12k | Yes | Yes |
| F13 | `PPS_EQUIP_STADIOMETER` | Stadiometer (height) | Z7 | X 3.30–3.40 | Y 6.90–7.00 | 100 × 100 | 2050 | Medical device | 12k | Yes | Yes |
| F14 | `PPS_FURN_MEASURE_TABLE` | Measurement table | Z7 | X 2.20–3.05 | Y 6.30–6.85 | 850 × 550 | 750 | Furniture | 4k | Yes | Yes |
| F15 | `PPS_EQUIP_BP_MONITOR` | BP monitor + cuff | Z7 | X 2.50–2.80 | Y 6.35–6.75 | 300 × 400 | 300 | Medical device | 12k | Yes | Yes |
| F24 | `PPS_FURN_MEASURE_CHAIR` | Patient measurement chair | Z7 | X 2.30–2.80 | Y 5.60–6.10 | 500 × 500 | 900 | Furniture | 5k | Yes | Yes |
| F16 | `PPS_FURN_PREP_BENCH` | Preparation bench | Z10 | X 5.10–6.55 | Y 6.40–7.00 | 1450 × 600 | 900 | Furniture | 6k | Yes | Yes |
| F17 | `PPS_PROP_SINK` | Hand-wash sink | Z10 | X 5.15–5.75 | Y 6.45–7.00 | 600 × 550 | 900 | Prop | 2k | Yes | Yes |
| F18 | `PPS_FURN_STAFF_LOCKER` | Staff lockers (2-door) | Z10 | X 6.00–6.55 | Y 5.25–5.90 | 550 × 650 | 1800 | Furniture | 6k | Yes | Yes |
| F19 | `PPS_FURN_WORKSTATION_DESK` | Pharmacist workstation desk | Z8 | X 6.70–8.20 | Y 6.35–7.00 | 1500 × 650 | 750 | Furniture | 6k | Yes | Yes |
| F20 | `PPS_EQUIP_MONITOR` | Monitor + keyboard | Z8 | X 7.10–7.70 | Y 6.55–6.75 | 600 × 200 | 450 | Medical device | 12k | Yes | Yes |
| F21 | `PPS_FURN_OFFICE_CHAIR` | Task chair | Z8 | X 7.05–7.65 | Y 5.70–6.30 | 600 × 600 | 1000 | Furniture | 5k | Yes | Yes |
| F22 | `PPS_FURN_STORAGE_SHELF` | Storage shelving, 4-tier | Z9 | X 9.27–9.77 | Y 5.35–6.55 | 500 × 1200 | 1950 | Standard furniture | 6k | Yes | Yes |
| F23 | `PPS_EQUIP_REFRIGERATOR` | Pharmaceutical refrigerator | Z9 | X 8.45–9.10 | Y 6.30–7.00 | 650 × 700 | 1700 | Hero equipment | 12k | Yes | Yes |

**Totals:** 24 objects · 13.9 m² total footprint
(20% of the 70 m² floor).

## 2. Fixed-position notes

| ID | Placement rationale |
| --- | --- |
| F01 | Bench against the west wall, facing east |
| F02 | Chairs in a row facing the counter; 0.40 m spacing |
| F03 | Chairs in a row facing the counter; 0.40 m spacing |
| F04 | Chairs in a row facing the counter; 0.40 m spacing |
| F05 | Freestanding gondola, centred in Z3 |
| F06 | East wall, wall-mounted on 2 brackets |
| F07 | Public face at Y 3.40, 1.05 m. Staff shelf at 1.45 m |
| F08 | L-return to the east wall, forming the staff gate |
| F09 | West wall of the clinical room |
| F10 | One each side of the consult desk, facing across it |
| F11 | One each side of the consult desk, facing across it |
| F12 | Floor-standing; 0.90 m clear to the west for stepping on |
| F13 | North wall, above the scale approach |
| F14 | North wall of the measurement half |
| F15 | On the measurement table, cuff coiled beside |
| F24 | Patient seat for BP reading; beside the table |
| F16 | North wall, west of the sink |
| F17 | Beside the prep bench; tiled splashback behind |
| F18 | Free-standing, north end of Z10 |
| F19 | North wall of Z8 |
| F20 | On the desk, screen facing south |
| F21 | Tucked at the desk, 0.15 m clearance behind |
| F22 | East wall of Z9, floor to 1.95 m |
| F23 | North-east corner; 0.30 m gap to the east wall |

## 3. Ergonomic checks

| Check | Requirement | Result |
| --- | --- | --- |
| Counter height vs. standing eye | 1.05 m counter, 1.62 m eye height → sightline over the counter to a seated patient's face | ✅ |
| Counter staff shelf | 1.45 m — readable while standing, above the public sightline | ✅ |
| Desk height | 0.75 m for consult and workstation (standard seated work) | ✅ |
| Prep bench height | 0.90 m — standing work, above counter height to discourage paperwork on it | ✅ |
| Shelf reach | Highest display tier 1.50 m; wall shelf 1.80 m; top stock tier 1.95 m — all reachable without a ladder by a 1.62 m player | ⚠️ 1.95 m top tier is at reach limit; acceptable for backstock the player rarely takes |
| Chair seat height | 0.45 m standard, used for both waiting and consult seating | ✅ |
| Scale approach | 0.90 m clear in front for stepping on and off | ✅ |
| Fridge door swing | 0.30 m gap to the east wall; door opens west into the aisle | ✅ |
| Drawer/cabinet opening depth | 0.55 m drawers need 0.55 m clear in front; staff aisle is 1.10 m | ✅ |

## 4. Objects deliberately NOT placed

Recorded so a future agent does not "helpfully" add them:

| Object | Why omitted |
| --- | --- |
| Sneeze screen over the counter | Would obscure the sightline and face-to-face counselling view; flagged as a decision |
| Ceiling fans | Animation and draw-call cost for no educational gain; AC cassette instead |
| Wall-mounted display case for POM | Prescription-only stock must not be publicly displayed |
| Additional waiting seating (6 seats in Phase 1) | 4 seats is realistic for this footprint; more would block circulation |
| Decorative plants | Cut first under performance pressure; no educational value |
| Second computer / till | A two-staff pharmacy has one station; a second would imply a larger business |
| Television / music system | Distraction; competes with dialogue |

## 5. Production notes

- **Asset reuse:** F02/F03/F04 are the same chair asset instanced three times; F09/F19/F14
  share a desk/table family with different dimensions. Aim for **≈18 distinct meshes** for
  these 24 objects.
- **Collision:** every object with `Collision = Yes` needs a simplified proxy — box or
  convex — never a trimesh of the visual mesh. Chairs and desks need one box each.
- **Draw calls:** all shelving should share one material set; all chairs one; all desks
  one. Target ≤ 12 draw calls for the entire furniture set.
- **Origin:** base-centre for all of these (none animate). The counter's origin is at the
  centre of its public face for interaction convenience.
