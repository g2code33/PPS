# J & J Pharmacy — prescription department redesign

**Scope:** isolated Stage 2 candidate only. The production pharmacy, Stage 1B plan, and other pharmacy environments are unchanged.

## Design intent

The previous candidate represented the prescription department as a counter, workbench, secure shelving, preparation bench, and staff gate, but it did not teach the student how those pieces connect. The redesign makes the staff-side route legible and sequential without changing the authoritative 18 × 14 m plan.

The public side remains a four-bay prescription queue and handover counter. Behind the counter, the 1.50 m work aisle now presents five numbered interaction stations in a left-to-right operational sequence. The handover station returns to the public face of the counter so counselling and supply remain visibly distinct from preparation and verification.

## Playable sequence

1. **Prescription intake** — receive and read the prescription before touching stock.
2. **Clinical and legal checks** — record patient information, validity and safety findings.
3. **Pick and prepare** — select stock, confirm quantity and prepare the label.
4. **Pharmacist final check** — check product, label and directions before handover.
5. **Prescription handover** — counsel the patient and hand over only after final check.

The candidate director owns the encounter phase. A station refuses out-of-order use and tells the student which station is next. The HUD shows progress as `RX n/5` and the current station hint. This is a teaching scaffold around the existing dispensing workflow; it does not replace `DispensingWorkflow`, `DispensingRules`, or the reviewed prescription data.

## Spatial placement

The first four stations sit behind the service counter in the staff work aisle, aligned with the processing and picking fixtures. The fifth station is placed at the east end of the service counter on the public-side handover edge. Each station has a visible low work surface, a numbered 3D label, an interaction area, and a stable interaction ID for later scenario wiring.

The controlled D06 gate remains the staff boundary. The station route is candidate-only and does not claim accessibility, pharmacy licensing, regulatory approval, refrigerator door-sweep clearance, NPC navigation, or final casework suitability.

## Verification

- Stage 1B geometry validator: 23 checks, 0 failures, 3 existing warnings.
- J & J candidate player/movement harness: 62 checks, 0 failures.
- Dispensing Python validation: 192 checks, 0 failures.
- Candidate scene load: parses successfully after regeneration; the sandbox still reports known missing import-cache/audio warnings for existing assets.
