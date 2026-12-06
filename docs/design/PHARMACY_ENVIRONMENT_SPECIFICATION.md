# Environment Layout Specification

**Status:** ⚠️ **SUPERSEDED** by `PHARMACY_ARCHITECTURAL_BLUEPRINT.md` (v1.0)
**Retained for history.** The zone *areas* in this document did not survive architectural
analysis — they summed to 68 m² inside a 70 m² floor. See the blueprint §2.3. Use the
blueprint, the floor plan and the zone specifications instead. The dimensions and zone
*concepts* here were carried forward unchanged.
**Scope:** First environment — Ghanaian community pharmacy interior.

All dimensions in metres. Origin at the **centre of the floor**, `+Y` up, `+Z`
toward the street entrance (south), `-Z` toward the rear wall (north).

---

## 1. Shell dimensions

| Property | Value | Note |
| --- | --- | --- |
| Interior length (Z) | 10.0 | Entrance at Z = +5.0, rear wall at Z = −5.0 |
| Interior width (X) | 7.0 | From X = −3.5 to +3.5 |
| Wall height | 3.2 | Ceiling at 3.2; bulkheads below 2.6 |
| Floor area | 70 m² | Excludes wall thickness |
| Entrance | 3.0 wide × 2.4 high | Glazed shopfront, south wall, offset to west |
| Secondary door | 0.9 × 2.1 | Rear, into storage/cold chain |

> These were the directive's preliminary dimensions and are retained unchanged. They
> are plausible for a mid-sized community pharmacy. **Validate against reference
> photographs in `production_assets/source_files/references/` before Phase 2 blockout** — if the reference shops are
> narrower, revise here first, not in Blender.

## 2. Adjacency logic

The layout is organised by **public → semi-public → private → restricted**, moving
from the street inward:

```
                    NORTH (rear, -Z)
  ┌───────────────┬───────────────┬───────────────┐
  │  STORAGE      │  STAFF WORK   │  COLD CHAIN   │
  │  (restricted) │  SPACE        │  REFRIGERATOR │
  ├───────────────┴───────────────┴───────────────┤
  │  DISPENSING COUNTER  ←  PHARMACIST WORKSTATION│
  │                          + CONSULTATION AREA  │
  ├───────────────────────────────────────────────┤
  │  MEDICINE DISPLAY SHELVES    │  MEASUREMENT   │
  │  (public, shoppable)         │  (screened)    │
  │  ┌───────────────────────┐   │                │
  │  │  WAITING AREA         │   │                │
  │  └───────────────────────┘   │                │
  │        RECEPTION / WELCOME DESK               │
  └───────────── ENTRANCE (street) ───────────────┘
                    SOUTH (+Z)
```

## 3. Zones

| # | Zone | Approx. area | Position | Access | Purpose |
| --- | --- | --- | --- | --- | --- |
| Z1 | Entrance & reception | 6 m² | X −3.5..−0.5, Z +3.5..+5.0 | Public | Arrival, greeting, queue space |
| Z2 | Customer waiting | 9 m² | X −3.5..+0.2, Z +1.5..+3.5 | Public | Seating, 6 seats, health posters |
| Z3 | Medicine display shelves | 12 m² | X +0.2..+3.5, Z 0..+4.0 | Public | Shoppable OTC stock, gondolas |
| Z4 | Dispensing counter | 8 m² | X −2.5..+1.5, Z −0.5..−1.6 | Semi-public | Transaction point, 1.05 m counter |
| Z5 | Pharmacist workstation | 4 m² | X +1.5..+3.5, Z −0.5..−2.0 | Staff | PC, printer, references, phone |
| Z6 | Consultation area | 7 m² | X −3.5..−0.8, Z −1.6..−3.6 | Private (screened) | Seated consult, 2 chairs + desk |
| Z7 | Clinical measurement | 5 m² | X +0.8..+3.5, Z −2.0..−3.6 | Semi-private | BP, scales, glucometer, thermometer |
| Z8 | Medicine storage | 8 m² | X −3.5..−0.5, Z −3.6..−5.0 | Restricted | Backstock shelving, cabinets |
| Z9 | Cold chain | 3 m² | X +2.0..+3.5, Z −3.6..−5.0 | Restricted | Refrigerator, temperature log |
| Z10 | Staff working space | 6 m² | X −0.5..+2.0, Z −3.6..−5.0 | Staff | Prep bench, hand-wash, lockers, staff door |

## 4. Circulation

**Non-negotiable:** a 1.0 m clear path must exist:

1. Entrance → waiting area → dispensing counter (public).
2. Dispensing counter → consultation area (staff enters from behind the counter).
3. Counter → storage → cold chain (staff, without crossing the public floor).
4. Waiting area → measurement area (patient, without passing behind the counter).

Blocked access between any of these is a **blockout defect**, not a polish issue.

## 5. Vertical occupancy

| Height | Element |
| --- | --- |
| 0 – 0.4 | Base cabinets, floor stock, kickplates |
| 0.4 / 0.9 / 1.5 | Shelf tiers on display gondolas |
| 1.05 | Counter top, reception desk |
| 1.45 | Counter transaction surface on the staff side (raised) |
| 0.75 | Desk height (consultation, workstation) |
| 2.0 – 2.6 | Wall cabinets, signage band |
| 2.6 – 3.2 | Bulkhead zone; ceiling services |
| 2.4 | Shopfront glazing head height |

**Clearance rule:** nothing hangs below 2.0 m over a circulation path.

## 6. Lighting plan (see Visual Bible §6)

| Ref | Type | Position | Notes |
| --- | --- | --- | --- |
| L1 | Directional (daylight) | From entrance, ~35° elevation | **Only shadow caster.** Warm 5500 K |
| L2 | Ceiling panel omni ×3 | Public floor, y = 3.0 | Soft fill, no shadows |
| L3 | Ceiling panel omni ×2 | Dispensing, y = 3.0 | Slightly brighter for label reading |
| L4 | Spot | Consultation area, y = 2.9 | Warmer, cosier, no shadows |
| L5 | Spot | Measurement area, y = 2.9 | Cool 6000 K for clinical accuracy |
| L6 | Emissive | Inside refrigerator | The only real emissive |
| L7 | Emissive | Monitor screens | Dim, ~0.6 intensity |

## 7. Signage & wayfinding

- **Exterior**: green cross, "PHARMACY" / "CHEMIST", opening hours. Visible from the
  street through the glazing.
- **Interior**: category shelf labels (Pain relief / Malaria / Cough & cold / Skin /
  Vitamins / Mother & baby / First aid), a prescription-drop-off notice, and a
  "Consultation room" door plate.
- All interior text must be legible at 1.0 m in-game and spelled correctly.
  Placeholder text is not permitted in a build shown to students.

## 8. Reference-gathering list (owner action, before Phase 2)

To make this authentically Ghanaian rather than generically African, the owner should
collect — with permission, and only for `production_assets/source_files/references/`, never shipped:

1. 6–10 photos of **shopfronts** of community pharmacies in Accra (green cross styles,
   signage lettering, security grilles).
2. 4–6 photos of **interiors**: shelving types, counter finishes, floor tiles.
3. Notes on typical **counter transaction layout** (where money, medicine and the
   patient actually sit relative to each other).
4. Photos of **common OTC packaging** on shelves (for shape/brand-family reference).
5. Whether shops typically have air conditioning, ceiling fans, or open frontage in
   your target area — this changes the interior look considerably.

Until these exist, the layout above is architecturally sound but visually generic.
Flagged in `DEVELOPMENT_LOG.md` as an open item.

## 9. Blockout acceptance criteria (Phase 2 gate)

- [ ] Player can walk all public areas without clipping.
- [ ] 1.0 m clearance maintained on all four circulation routes (§4).
- [ ] Every dimension matches this document or the document is updated.
- [ ] Counter at 1.05 m; player eye height 1.62 m reads correctly against it.
- [ ] Three distinct lighting zones (public / consultation / clinical) are perceptible.
- [ ] No view in which the room reads as a featureless box.
- [ ] Scene holds budget: ≤ 150k tris, ≤ 40 draw calls in the widest view.
