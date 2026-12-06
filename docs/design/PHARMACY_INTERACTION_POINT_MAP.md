# Pharmacy Interaction Point Map

**Status:** v1.0 · specification only — **nothing implemented**
**Companion:** `GAME_DESIGN_DOCUMENT.md` §4 (the `WF-` workflow steps referenced below)

18 interaction points. Each is a location the player can address with the
`interact` action, with a defined approach direction and required clear space. These are
**design targets**, not built features.

> **Rule:** no interaction point may block a circulation corridor. All 18 have been
> validated by `tools/floorplan/generate_floorplan.py` as having clear approach floor.

---

## 1. Master table

| IP | Asset ID | Position (X, Y, Z) | Interaction | Approach | Clear radius | Gameplay dependency |
| --- | --- | --- | --- | --- | --- | --- |
| `IP01` | `PPS_ENV_DOOR_ENTRANCE` | 5.40, 0.10, 1.05 | open door | south | 1.20 m | WF-01 patient arrival / player egress |
| `IP02` | `PPS_FURN_DISPENSING_COUNTER` | 5.20, 3.40, 1.05 | serve counter | south | 1.40 m | WF-02 greeting, WF-03 complaint, WF-10 dispensing handover |
| `IP03` | `PPS_FURN_DISPENSING_COUNTER` | 4.10, 3.40, 1.05 | receive prescription | south | 1.20 m | WF-04 prescription intake |
| `IP04` | `PPS_EQUIP_LABEL_PRINTER` | 7.30, 4.10, 1.05 | print label | north | 1.20 m | WF-10 dispensing / labelling |
| `IP05` | `PPS_EQUIP_PHONE` | 8.00, 6.35, 0.75 | call prescriber | south | 1.00 m | WF-07 escalation to prescriber |
| `IP06` | `PPS_EQUIP_MONITOR` | 7.40, 6.55, 0.75 | use computer | south | 1.20 m | WF-12 documentation, medicine lookup |
| `IP07` | `PPS_FURN_MEDICINE_SHELF` | 7.85, 1.50, 1.20 | select medicine | west | 1.20 m | WF-08 medicine selection from OTC shelf |
| `IP08` | `PPS_FURN_SHELF_WALL` | 9.42, 1.80, 1.20 | select medicine | west | 1.20 m | WF-08 medicine selection from wall shelf |
| `IP09` | `PPS_FURN_STORAGE_SHELF` | 9.27, 5.95, 1.20 | select medicine | west | 1.00 m | WF-08 backstock retrieval (staff only) |
| `IP10` | `PPS_EQUIP_REFRIGERATOR` | 8.78, 6.30, 1.10 | open fridge | south | 1.20 m | WF-08 cold-chain products (staff only) |
| `IP11` | `PPS_FURN_CONSULT_DESK` | 1.40, 4.65, 0.75 | consult patient | east | 1.40 m | WF-04 history, WF-11 counselling |
| `IP12` | `PPS_EQUIP_BP_MONITOR` | 2.65, 6.35, 0.75 | measure bp | south | 1.20 m | WF-05 clinical assessment |
| `IP13` | `PPS_EQUIP_WEIGHING_SCALE` | 3.35, 5.80, 0.12 | measure weight | west | 1.20 m | WF-05 clinical assessment / paediatric dosing |
| `IP14` | `PPS_EQUIP_STADIOMETER` | 3.35, 6.90, 1.50 | measure height | north | 1.00 m | WF-05 clinical assessment |
| `IP15` | `PPS_FURN_WAITING_BENCH` | 0.83, 1.55, 0.50 | talk to waiting patient | east | 1.20 m | WF-01 patient arrival while queued |
| `IP16` | `PPS_PROP_POSTER_FRAME` | 0.23, 1.90, 1.60 | read poster | east | 1.00 m | guided learning / health promotion |
| `IP17` | `PPS_ENV_DOOR_STAFF` | 4.43, 7.00, 1.05 | open staff door | south | 1.20 m | staff access / stock delivery |
| `IP18` | `PPS_PROP_SINK` | 5.45, 6.45, 0.90 | wash hands | south | 1.00 m | dispensing hygiene procedure |

## 2. Positions

```
        NORTH (rear, Y = 7.0)
  ┌────────────────────────────────────────────────────────────┐
  │  IP11        IP17  IP18    IP06      IP09   IP10(8.78,6.3) │
  │  consult     door  sink    computer  stock  fridge         │
  │  (1.4,4.65)  (4.43,7.0)    (7.4,6.55)                       │
  │                                              IP05 phone    │
  │  IP14 stadiometer (3.35,6.9)                 (8.0,6.35)    │
  │  IP12 BP (2.65,6.35)   IP13 scale (3.35,5.8)                │
  ├────────────────────────────────────────────────────────────┤
  │            IP04 label printer (7.3, 4.10)                   │
  ├────────────────────────────────────────────────────────────┤
  │  IP03 receive                        IP02 serve             │
  │  (4.1, 3.40)                     (5.2, 3.40)               │
  ├────────────────────────────────────────────────────────────┤
  │  IP15 bench   IP16 poster   IP01 door      IP08 wall shelf  │
  │  (0.83,1.55)  (0.23,1.90)   (5.4, 0.1)     (9.42,1.80)     │
  │                             IP07 gondola (7.85,1.50)        │
  └────────────────────────────────────────────────────────────┘
        SOUTH (street, Y = 0)
```

Full coordinates and extents: `PHARMACY_FLOOR_PLAN.md`.

## 3. Interaction requirements per point

| IP | Space needed | Collision on the object | Player-accessible | Blocks anything? |
| --- | --- | --- | --- | --- |
| IP01 Entrance door | 1.2 m in front, 0.9 m door swing | Yes | Yes | Must not — it is the only public exit |
| IP02 Serve counter | 1.4 m of public floor in front | Yes | Yes | No |
| IP03 Receive prescription | 1.2 m of public floor | Yes | Yes | No |
| IP04 Label printer | 1.2 m of staff aisle | Yes | Staff only | No |
| IP05 Phone | 1.0 m — reachable from the desk chair | Yes | Staff only | No |
| IP06 Computer | 1.2 m — seated or standing at the desk | Yes | Staff only | No |
| IP07 OTC gondola | 1.2 m in the 1.12 m aisle | Yes | Yes | No (validated) |
| IP08 Wall shelf | 1.2 m | Yes | Yes | No (validated) |
| IP09 Storage shelf | 1.0 m into the staff aisle | Yes | Staff only | No |
| IP10 Refrigerator | 1.2 m — door swings west | Yes | Staff only | No |
| IP11 Consult desk | 1.4 m — the patient sits opposite | Yes | Yes | No |
| IP12 BP monitor | 1.2 m — seated patient + operator | Yes | Yes | No |
| IP13 Weighing scale | 1.2 m — 0.9 m approach to step on | Yes | Yes | No |
| IP14 Stadiometer | 1.0 m — player stands against the wall | Yes | Yes | No |
| IP15 Waiting bench | 1.2 m in front of the bench | Yes | Yes | No |
| IP16 Poster | 1.0 m — reading distance | No | Yes | No |
| IP17 Staff door | 1.2 m, 0.9 m swing | Yes | Staff only | No |
| IP18 Sink | 1.0 m in front | Yes | Staff only | No |

## 4. Gameplay dependencies

Mapping each point to the canonical workflow (`GAME_DESIGN_DOCUMENT.md` §4):

| Workflow step | Interaction points involved | Phase |
| --- | --- | --- |
| `WF-01` Patient arrival | IP01, IP15 | Phase 7 (M5.2) |
| `WF-02` Greeting & identification | IP02 | Phase 7 (M5.1) |
| `WF-03` Complaint identification | IP02, IP15 | Phase 7 (M5.1) |
| `WF-04` Information gathering | IP11, IP03 | Phase 7 (M5.1) |
| `WF-05` Clinical assessment | IP12, IP13, IP14 | Phase 7 (M5.4) |
| `WF-06` Danger-sign screening | IP11, IP12 | Phase 7 (M5.3) |
| `WF-07` Decision-making | IP05, IP06 | Phase 7 (M5.3) |
| `WF-08` Medicine selection | IP07, IP08, IP09, IP10 | Phase 8 (M6.6) |
| `WF-09` Dose & directions | IP04, IP06 | Phase 8 |
| `WF-10` Dispensing | IP03, IP04, IP02 | Phase 8 |
| `WF-11` Counselling | IP02, IP11 | Phase 8 (M6.7) |
| `WF-12` Documentation | IP06 | Phase 9 (M7.1) |
| `WF-13` Follow-up | IP02, IP11 | Phase 9 |

## 5. Interaction space conflicts

Checked deliberately; these are the pairs most likely to collide when two people use the
room at once:

| Pair | Conflict | Mitigation |
| --- | --- | --- |
| IP02 (serve) and IP01 (door) | A patient entering could stand in the serve pathway | The 3.0 m spine keeps them 3.4 m apart — no conflict |
| IP07 (gondola) and IP08 (wall shelf) | Both in the same 1.12 m aisle | A shopper uses one at a time; accepted as realistic |
| IP12 (BP) and IP13 (scale) | Same measurement half of the clinical room | 0.85 m apart; a patient uses them sequentially, not simultaneously — matches real workflow |
| IP04 (printer) and IP02 (serve) | Printer is directly behind the serve point | Deliberate: the pharmacist turns, prints, turns back |
| IP09 (stock) and IP10 (fridge) | Adjacent in the 1.10 m aisle | Both staff-only; sequential use |

## 6. Not yet an interaction point (deliberately)

| Candidate | Why excluded for now |
| --- | --- |
| Cash register / till | Payment is out of educational scope for v1 |
| Poster in the OTC display | Duplicate of IP16; one readable poster is enough |
| Waste bins | Hygiene is covered by IP18 (sink) |
| Individual medicine boxes on shelves | Too many points; shelf-level interaction (IP07) covers selection |

## 7. Implementation notes (for Phase 6)

- Each point needs an `Area3D` on the `Interactable` physics layer (layer 3).
- Prompt text lives in data, not in the object script, so scenarios can reword it.
- Approach direction matters: the reticle should only enable interaction when the player is
  within the radius **and** roughly facing the object.
- Staff-only points must check the player's role once roles exist (Phase 6+); until then
  they are all accessible and the gate is the only physical restriction.
