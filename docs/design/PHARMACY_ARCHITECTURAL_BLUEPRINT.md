# Pharmacy Architectural Blueprint

**Status:** v1.0 · architectural design complete · **Environment 01 geometry assembled; current runtime/import status unverified**
**Scope:** Environment 01 — Ghanaian community pharmacy interior
**Supersedes:** `PHARMACY_ENVIRONMENT_SPECIFICATION.md` (dimensions and zone logic carried
forward; that document's zone areas did not survive architectural analysis — see §2.3)
**Implementation record:** `docs/design/PHARMACY_ENVIRONMENT_AS_BUILT.md`; current static baseline:
`docs/production/ENVIRONMENT_BUILD_REPORT.json`, `ENVIRONMENT_VALIDATION.json` and
`ENVIRONMENT_PERFORMANCE_PROFILE.json` (each reports its own method).

> **This remains the normative design document, not an as-built or runtime acceptance report.**
> Environment 01 geometry and a Godot assembly scene now exist. Their presence does not prove
> current Godot import, player walkthrough, interaction reachability, navmesh bake, or target
> performance; those states are tracked separately in the implementation and production reports.

---

## 1. Design intent

A **dependable neighbourhood pharmacy in Accra**: modern, clean, well-run, and clearly
used by its community. It should read as *professional* first and *local* second — a place
a pharmacy student recognises as the kind of counter they will actually stand behind.

The spatial logic is driven by **one dominant principle**: *separation of public and
clinical functions without losing sightlines.* A pharmacist standing at the dispensing
counter must be able to see the entrance, the waiting area and the door to the
consultation room simultaneously. Real pharmacies are run by one or two people; the
layout has to work with a staff of two.

### 1.1 What this design is optimising for

| Priority | Consequence in plan |
| --- | --- |
| Safety and oversight | Counter position gives sight of entrance + waiting + clinical door; no blind corners |
| Realistic workflow | Stock → dispensing → counselling → handover follows one continuous staff loop |
| Clinical privacy | Consultation and measurement in one enclosed room, away from the counter |
| Small-footprint operations | 70 m² usable by 1–2 staff, with a defined public/staff boundary |
| Gameplay legibility | Every interaction point has ≥0.9 m clear approach; the counter is visible from the entrance |
| Buildable and reusable | Everything sits on a 0.6 m architectural grid so modules abut cleanly |

## 2. Dimensions

### 2.1 Final proposed dimensions

| Element | Value | Basis |
| --- | --- | --- |
| Interior length (X) | **10.000 m** | As directed; fits all ten zones comfortably |
| Interior width (Y) | **7.000 m** | As directed |
| Ceiling height | **3.200 m** | As directed |
| Floor area (interior) | **70.0 m²** | |
| Exterior wall thickness | 0.230 m | Ghanaian blockwork + render, typical |
| Interior partition thickness | 0.115 m | Half-brick / stud with board |
| Ceiling soffit over counter & east shelving | 2.600 m | Conceals services; forms signage band |
| Volume (interior) | 224 m³ | |

**Verdict: the directed dimensions are retained unchanged.** 70 m² comfortably
accommodates ten functional zones plus 1.0 m circulation, with 64.15 m² assigned to named
zones and the remainder taken by partitions and thresholds. No revision is recommended.

### 2.2 Openings

| ID | Element | Position | Size (W × H) | Sill |
| --- | --- | --- | --- | --- |
| O1 | Glazed shopfront entrance | South wall, X 3.900–6.900 | 3.000 × 2.400 | 0.000 |
| O2 | Shopfront window (waiting area) | South wall, X 0.600–3.300 | 2.700 × 1.500 | 0.900 |
| O3 | Rear goods/service door | North wall, X 3.980–4.880 | 0.900 × 2.100 | 0.000 |
| D1 | Clinical room door | Partition P2, X 2.600–3.500 | 0.900 × 2.100 | 0.000 |

The 3.0 m shopfront is split as a 0.9 m hinged leaf at X 4.800–5.700 with fixed glazing
either side. **Public visibility into the pharmacy is a design requirement**, not a
decoration: it is how a passer-by knows the shop is open, and it is why the counter sits
in the sightline from the street.

### 2.3 Correction to the Phase 1 document

The Phase 1 environment specification assigned zone areas of 6, 9, 12, 8, 4, 7, 5, 8, 3
and 6 m² — **a total of 68 m² of zones inside a 70 m² floor**. That is arithmetically
impossible once partitions (≈2 m²) and circulation are accounted for, and it would have
produced a room with no walkway. The zone areas in this blueprint are re-derived from a
validated plan and total **64.15 m²**, with the balance being partitions and thresholds.

This is precisely the kind of contradiction the validation step exists to catch. The
earlier figures were a first-pass allocation, not a survey.

## 3. Coordinate system

### 3.1 Design coordinate system (DCS) — used by this blueprint

```
X : 0.000 → 10.000 m   length, WEST → EAST
Y : 0.000 →  7.000 m   width/depth, SOUTH (street) → NORTH (rear)
Z : 0.000 →  3.200 m   height, floor → ceiling

Origin (0,0,0) = south-west INTERIOR corner, at finished floor level.
```

All interior coordinates are positive. The street frontage is **Y = 0 (south)**; the
rear wall is **Y = 7.0 (north)**. This makes hand-authoring in Blender at 1:1 direct —
type the numbers from the tables as-is.

### 3.2 Conversion to engine coordinates (Godot, Y-up, centred)

The Godot project uses a Y-up, floor-centred convention. Convert when importing:

| Godot | Equals | Result range |
| --- | --- | --- |
| `position.x` | `DCS_X − 5.000` | −5.000 … +5.000 |
| `position.y` | `DCS_Z` | 0.000 … 3.200 |
| `position.z` | `3.500 − DCS_Y` | +3.500 (south) … −3.500 (north) |

**Why two systems.** Designers and Blender author in X-length/Y-width/Z-up because that
is how floor plans and building work are described. Godot requires Y-up. Keeping the
conversion in one documented table, and never mixing the two in a single document, is
what prevents the classic "the room is rotated 90°" error.

> ⚠️ **Assumption requiring owner approval:** both conventions are documented and
> consistent, but the *choice* to author in DCS and convert at import is a production
> decision (ADR-012). The alternative — authoring directly in Godot coordinates — avoids
> the conversion but makes the floor plan unreadable to a human.

### 3.3 Grid

| Grid | Spacing | Applies to |
| --- | --- | --- |
| Architectural | **0.600 m** | Walls, floor tiles, shelving, counters, partitions |
| Furniture | 0.100 m | Desks, chairs, equipment |
| Props | 0.050 m | Bottles, cartons, stationery |

Nothing structural should land off the 0.6 m grid. Furniture at a 0.1 m offset is
acceptable where function demands (e.g. a desk pulled 0.1 m off a wall for cable access).

## 4. Construction and assembly logic

The room is organised as **four horizontal bands running east–west**, which is what makes
both the workflow and the sightlines work:

| Band | Y range | Depth | Function | Access |
| --- | --- | --- | --- | --- |
| **B1 Public frontage** | 0.000 – 3.400 | 3.40 m | Entrance, waiting, circulation, OTC display | Public |
| **B2 Serving line** | 3.400 – 4.100 | 0.70 m | Dispensing counter | Semi-public |
| **B3 Staff aisle** | 4.100 – 5.200 | 1.10 m | Pharmacists move, reach stock, print labels | Staff |
| **B4 Rear fixtures** | 5.200 – 7.000 | 1.80 m | Workstation, storage, cold chain, staff bench | Staff |

The clinical room occupies the **full depth of the west end** (X 0.230–3.850, Y 3.400–7.000),
carving its own private territory out of the rear bands while keeping a door onto the
public floor.

**Why banding.** It produces a single continuous 1.1 m staff aisle along the entire
serving line — the pharmacist can walk from the west end of the counter to the
refrigerator at the east without crossing the public floor or squeezing past furniture.
That single decision is what makes a two-person pharmacy function.

## 5. Zone schedule

Areas below are computed from the validated plan, not estimated.

| ID | Zone | Area (m²) | Extent (X × Y) | Access | Purpose |
| --- | --- | --- | --- | --- | --- |
| Z1 | Entrance threshold | 0.7 | 3.90–6.90 × 0.00–0.23 | Public | Door zone, arrival point |
| Z2 | Customer waiting | 9.7 | 0.23–3.40 × 0.23–3.28 | Public | 1 bench + 3 chairs, posters |
| Z3 | Medicine display (OTC) | 7.8 | 7.20–9.77 × 0.23–3.28 | Public | Gondola + wall shelving |
| Z4 | Entrance & public circulation | 12.0 | 3.40–7.20 × 0.23–3.40 | Public | Spine, queue, approach |
| Z5 | Dispensing counter | 4.0 | 4.00–9.77 × 3.40–4.10 | Semi-public | Serve, receive, hand over |
| Z6 | Dispensing back area & staff aisle | 6.4 | 3.96–9.77 × 4.10–5.20 | Staff | Label printer, dispensing prep |
| Z7 | Consultation & clinical room | 13.0 | 0.23–3.85 × 3.40–7.00 | Patient (private) | Consult + all measurements |
| Z8 | Pharmacist workstation | 3.1 | 6.60–8.30 × 5.20–7.00 | Staff | PC, phone, documentation |
| Z9 | Storage & cold chain | 2.7 | 8.30–9.77 × 5.20–7.00 | Staff | Backstock, refrigerator |
| Z10 | Staff workspace (rear) | 4.7 | 3.96–6.60 × 5.20–7.00 | Staff | Prep bench, sink, lockers, rear door |

**Why the workstation and storage are smaller than the Phase 1 allocation:** a pharmacy of
this size does not need 4 m² of desk and 8 m² of stockroom. It needs a *reachable* desk and
*reachable* stock. The reclaimed area went into the clinical room, which genuinely needs
15 m² of floor once a patient, a pharmacist, a scale and a BP station all have to coexist.

## 6. Sightline and supervision analysis

The design test: **standing at the dispensing counter (X 5.2, Y 4.1), what can be seen?**

| From the counter, looking… | Sightline | Why it matters |
| --- | --- | --- |
| → South (Y 0) | ✅ Clear to the entrance glazing | See patients arrive; deter shoplifting |
| → West-south (waiting area) | ✅ Clear over 1.05 m counter | See who is waiting |
| → West (clinical room door D1) | ✅ Clear along the frontage | Know when a patient exits the room |
| → East (OTC display) | ✅ Clear, aisle open at X 7.2–9.4 | Monitor the shoppable area |
| → North (staff behind counter) | ✅ 1.1 m aisle | Reach stock and printer without leaving the serve position |

**No blind corners exist.** The one enclosed space — the clinical room — has a glazed
upper panel in door D1 (frosted glazing 1.2–2.0 m) so an occupant is visible in silhouette
without the consultation being audible or readable. Assumed; flagged in §11.

## 7. Accessibility

| Requirement | Provision | Status |
| --- | --- | --- |
| Wheelchair turning circle 1.5 m | Clinical room C8 clear floor 2.34 × 1.70 m | ✅ |
| Wheelchair route entrance → counter | C1 spine 3.0 m wide; C4 approach 1.0 m | ✅ |
| Wheelchair route entrance → display | C3 OTC aisle 1.12 m | ⚠️ **Marginal.** 1.12 m passes a 0.90 m wheelchair but is tight for two-way; recorded as an accepted compromise for realistic shelf density |
| Threshold at entrance | Level, no step | ✅ |
| Counter height for seated/wheelchair users | Main run 1.05 m; **a 0.80 m lowered section at X 4.0–4.9** | ⚠️ **Recommended, not yet in the furniture table** — see §11 |
| Clinical room door | 0.90 m clear | ✅ |
| Reach ranges | Stock and equipment 0.4–1.8 m | ✅ |

**Honest note:** this pharmacy is a realistic small commercial premises, and real ones of
this type are rarely fully accessible. The design meets the accessible turning and route
requirements, and the *one* element that genuinely matters for educational equity — a
counter a seated patient can be served across — is recommended but not yet specified. It
should be added before blockout.

## 8. Visual and material language

Full detail in `VISUAL_DESIGN_BIBLE.md`; the architectural decisions specific to this plan:

| Element | Specification | Rationale |
| --- | --- | --- |
| Floor | 600 × 600 mm glazed porcelain tile, warm mid-grey, 3 mm grout | Local commercial standard; hides wear; one tiling material for the whole floor |
| Public walls | Warm off-white emulsion, 0.85 roughness | Bright, cheap, non-institutional |
| Dispensing feature wall (P1 east face + counter back) | Professional green `#0F6B4F` | Single brand anchor; used once |
| Clinical room walls | Pale warm neutral, slightly warmer than public | Signals "different room" without a hard colour change |
| Counter top | Pale laminate `#E8E4DA`, matte, 40 mm edge, rounded front edge | Reads modern and locally fabricated |
| Counter plinth | Brushed aluminium kickplate 100 mm | Protects against trolleys and mops |
| Shelving | Powder-coated steel uprights, white shelf faces | Standard pharmacy gondola |
| Ceiling | 600 × 600 mm mineral fibre tile, white; exposed grid in the soffit band | Cheap, realistic, no lighting cost |
| Skirting | 100 mm dark grey vinyl | Cheap realism; hides the wall-floor junction which is otherwise a visible seam |
| Signage band | Green fascia at 2.60 m over the counter, yellow accent line | Wayfinding + brand |

**Clutter policy:** the room should look *used*, not messy — a few cartons on the prep
bench, a queue post slightly out of line, one poster taped rather than framed. Excessive
props are both unrealistic and a draw-call cost.

## 9. Lighting architecture

Eight lights, **one shadow caster** (see `technical/PERFORMANCE_STRATEGY.md` §5).

| ID | Type | Position (DCS) | Aim | Colour | Shadows |
| --- | --- | --- | --- | --- | --- |
| L1 | DirectionalLight3D | (5.0, −2.0, 6.0) target (5.0, 4.0, 0.0) | Daylight through the south glazing | 5500 K warm | **Yes — only caster** |
| L2 | OmniLight3D | (2.0, 1.8, 3.00) | Waiting area fill | 5000 K | No |
| L3 | OmniLight3D | (5.4, 1.9, 3.00) | Public spine fill | 5000 K | No |
| L4 | OmniLight3D | (8.4, 1.9, 3.00) | OTC display fill | 5000 K | No |
| L5 | OmniLight3D | (6.0, 4.60, 2.50) | Dispensing — brighter, for label reading | 5200 K, energy 1.4 | No |
| L6 | SpotLight3D | (2.05, 5.20, 2.90) | Clinical room, pointing down | 4000 K warm | No |
| L7 | Emissive | Fridge interior (8.78, 6.65) | Cold chain | Cool white | — |
| L8 | Emissive | Monitor screens (7.4, 6.65) | Workstation | Dim 0.6 | — |

**Design intent:** the room is *bright and even*, because a student must read a medicine
label. The clinical room is deliberately slightly warmer and dimmer than the dispensing
area — it signals privacy — but never dark enough that equipment readouts are hard to read.

## 10. Building and planning realism

Details that make this read as a real Ghanaian premises rather than a studio set:

- **Shopfront security:** retractable grille shutter across O1, in a 300 mm head box at
  2.55 m. Nearly universal and instantly recognisable.
- **Barred window opening:** O2 has a decorative security grille on the street side.
- **Signage:** green fascia board above the shopfront, "PHARMACY" + green cross, opening
  hours, and a small "NHIS accredited" plate — very common and educationally meaningful.
- **Electrical:** surface trunking along the top of the rear band; 6 double sockets at
  bench height (prep, workstation, fridge); a distribution board by the rear door.
- **Water:** sink in the staff workspace with a tiled splashback (hygiene requirement for
  dispensing).
- **Waste:** general bin and a sharps container in the staff band.
- **Notice board** in the waiting area with malaria/antibiotic-stewardship posters, taped
  rather than framed for realism.
- **Ceiling fans** are deliberately *not* modelled; the AC cassette in the soffit band is.
  Adding fans would be charming but costs animation and draw calls for no educational gain.

## 11. Unresolved assumptions requiring owner approval

| # | Assumption | Why it matters | Default taken |
| --- | --- | --- | --- |
| A1 | 10 × 7 × 3.2 m retained unchanged | Drives every downstream asset | Retained |
| A2 | **Two-coordinate-system policy** (design in DCS, convert at import) | Affects all Blender work | DCS + conversion table |
| A3 | Clinical room spans the full west end and is fully enclosed | Major architectural feature | Adopted |
| A4 | Rear service door at the **west** end of the rear wall | Staff circulates without crossing the public floor | Adopted |
| A5 | **No lowered counter section** for wheelchair/seated patients | Accessibility and educational equity | Not yet specified — recommend adding |
| A6 | Clinical room door has **frosted glazing panel** | Privacy vs. supervision balance | Adopted, needs build detail |
| A7 | Ceiling fans omitted, AC cassette included | Realism vs. performance | AC only |
| A8 | Display shelving limited to **OTC and general sale only** | Legal/ethical correctness | No POM on open shelves |
| A9 | Single-storey, no upper floor, no exterior street | Scope control | Interior only |
| A10 | Reference photography still outstanding | Everything above is currently *plausible*, not yet *verified against real pharmacies* | Flagged |

A10 is the weakest link in the whole design. The plan is architecturally sound and
professionally sensible; it has not yet been checked against photographs of actual Accra
pharmacies. That check should happen before blockout.

## 12. Related documents

| Document | Contents |
| --- | --- |
| `PHARMACY_FLOOR_PLAN.md` | Coordinate tables, circulation, SVG references |
| `PHARMACY_ZONE_SPECIFICATIONS.md` | Per-zone detailed requirements |
| `PHARMACY_FURNITURE_PLACEMENT.md` | Every object, position, dimensions |
| `PHARMACY_INTERACTION_POINT_MAP.md` | 18 interaction points, IDs, gameplay dependencies |
| `PHARMACY_ARCHITECTURAL_MODULES.md` | Reusable kit pieces and connection points |
| `diagrams/pharmacy_floor_plan.svg` | Dimensioned drawing |
| `diagrams/pharmacy_floor_plan_zones.svg` | Zone + circulation drawing |
