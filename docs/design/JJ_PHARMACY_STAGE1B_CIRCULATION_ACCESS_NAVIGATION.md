# J & J Pharmacy — Stage 1B circulation, access and navigation

## Coordinate and route basis

The candidate uses DCS metres with X west–east, Y street–rear, Z up. The south-west inside floor corner is (0,0,0). The 18 × 14 m footprint and 4 m clear height are provisional planning values.

The primary public route begins at D01 and follows P01, a clear 1.80 m wide spine from the south storefront to the retail cross-aisle. The wide central opening between Gondolas B and C distributes customers across the browsing floor. Wider west/east side aisles permit circulation around the gondola rows. The counter queue sits north of retail. Queue positions must not spill back into P01.

Staff circulation begins behind the service boundary at D06. P05 reserves a 1.50 m counter work aisle. P08 links dispensary and staff facilities to stockroom access D04 and receiving door D02. The stockroom rack gap is 1.20 m nominal. D03 links the service/public side to the private counselling room. D05 serves the staff washroom.

The routes are plan-level intentions. The SVG’s bands do not represent calculated navigation surfaces.

## Clearance targets and measurements

| Route | Target | Plan result / qualification |
|---|---:|---|
| D01 entry spine (P01) | 1.80 m | 1.80 m clear rectangular reservation; no fixture footprint intersects it |
| Main gondola aisles (P02) | 1.50 m | Minimum measured inter-gondola gap is 1.80 m |
| West/east perimeter browse aisles | 1.50 m | 2.28 m each between shelf and nearest gondola |
| Counter-to-workbench work aisle (P05) | 1.50 m | 1.50 m between counter back and first work surface |
| Stockroom rack aisle (P06) | 1.10 m | 1.20 m between rack footprints |
| Queue clear depth (P04) | 1.80 m | Reserved area; queue capacity and spill not simulated |
| Secondary aisle/turning targets | 1.20–1.50 m | Targets only; clear dimensions around all door furniture and display stock are not proven |
| D01 active clear opening | 1.80 m | Sliding entrance assumed within a 3.00 m opening |
| D03/D04/D05 active openings | 0.80–0.90 m | Concept clear-width assumptions; frames, hardware and access requirements need review |
| D02 receiving opening | 1.00 m | Concept target; nominal 1.20 m wall span, external landing unverified |

All values are design inputs, not a code-compliance schedule. Product stock, shelf lips, handles, door frames and people can reduce effective clear width.

## Access classes

| Class | Intended users | Plan elements |
|---|---|---|
| Public | Customers, patient NPCs and player in public mode | Z01 retail, Z02 queue, F01–F10 public merchandising, D01 |
| Service boundary | Customers face the public side; staff face the work side | F11 four-bay dispensing counter |
| Private patient | Patient and authorized pharmacist/staff | Z04 counselling/screening, F17–F20, D03 |
| Staff | Pharmacy staff only | Z03 dispensing/preparation, Z06 office/staff amenities, F12/F15–F16, F21/F22/F24–F29, D02/D04/D05 |
| Restricted staff | Authorized staff only | F14 secure cabinet, F23 cold-chain refrigerator, D06 access-controlled passage |

The categories express design intent. They need a corresponding Godot access-control implementation. A semantic label alone does not prevent entry.

## Interaction and collision design

The fixture schedule assigns stable IDs, footprints, heights, access tags, product group and interaction cue. Future greybox collision should derive from these footprints in the same source. Gondolas, counters, racks and cabinets should have simple, stable static collision. Shelf stock should not expand the floor collision envelope unless physical overhang is intentionally modelled.

Interaction anchors should be generated separately from fixture collision. Counter anchors should face south toward customer queue positions. Shelf selection anchors should face the appropriate gondola face. Staff picking, preparation, refrigerator and receiving interactions must be restricted to staff actors. Counselling and screening anchors should remain inside Z04 and require a patient-private interaction state.

Any animated door, drawer, cupboard, fridge or gate needs an explicit operating volume and approach reservation. The current plan does not provide a swept polygon for all moving parts. Avoid hand placing collision extents independently from the plan.

## Navigation requirements for a later Godot milestone

The current Stage 1B package contains no runtime navigation object. It does not modify the live patient movement code. For greybox production:

1. Build walkable surfaces from floor polygons after subtracting furniture and wall collision, then apply agent-radius clearance.
2. Model portals at D01–D06 and the controlled dispensary boundary. Staff, patient and public actor profiles must have different permissions.
3. Add path replanning, stuck detection, arrival tolerance, local avoidance, waiting/queue slots and doorway reservation or priority.
4. Verify route pairs from entrance to every public retail department, queue bay, counselling approach and exit. Verify staff start-to-counter, dispensary, prep, office, cold chain, stock racks, receiving and washroom.
5. Test mobility-device turning/circulation independently of the standard character capsule. Use architect-verified dimensions for accessibility acceptance.
6. Test queues at realistic simultaneous occupancy and confirm they never block P01 or shelf access.
7. Record engine version, source commit, agent radii, collision layer settings, test coordinates and every failure. A successful static Python report is not a Godot runtime test.

## Review items before detailed production

- D05 washroom clear width, leaf/swing or slider, WC transfer space, accessible turning, hand basin reach and sanitary set-out.
- D03 privacy, approach, door operation and verified accessible clear width.
- D02 rear landing, receiving path, weather/security details, fire and egress conditions.
- D04 rack-side turning and refrigerator-door service envelope.
- D06 gate control, staff queue/work sequence and customer/staff separation.
- NPC queue capacity, passing behaviour and capsule-inflated paths in engine.
- Local pharmacist validation of product categories, POM separation, cold-chain and preparation workflow.
