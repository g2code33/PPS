# J & J Pharmacy — Stage 1B geometry validation report

**Result:** PASS WITH WARNINGS. Static plan-geometry checks are not construction, code, accessibility, or in-engine acceptance tests.

- Authoritative source: `tools/architecture/jj_pharmacy_plan.py`
- Source SHA-256: `359fffbccb504f9194850a72a401437684c77d720ae5855cd2204f3f794eb30d`
- Validator: `tools/architecture/validate_jj_pharmacy_plan.py`
- Coordinate basis: DCS metres, 18 × 14 m, south-west origin.

## Checks

| Check | Result | Finding |
|---|---|---|
| Interior baseline | **PASS** | 18 × 14 m = 252 m²; 4.0 m clear ceiling target. |
| Unique semantic fixture IDs | **PASS** | 30 fixture IDs; all unique. |
| Fixture orientation metadata | **PASS** | All fixtures have explicit yaw and face direction. |
| Fixture footprint overlaps | **PASS** | No unintended partial footprint overlaps. |
| Fixture bounds inside interior | **PASS** | All fixture footprints are within shell. |
| Main entrance spine obstruction | **PASS** | 1.80 m entry/exit spine has no fixture overlap. |
| Main gondola aisle width | **PASS** | Inter-gondola clear gaps: F03–F04 1.80 m, F04–F05 4.60 m, F05–F06 1.80 m; minimum 1.80 m (1.50 m design target). |
| Perimeter browse aisle width | **PASS** | West/east perimeter aisle clear widths 2.28/2.28 m; target 1.50 m. |
| Counter staff work aisle | **PASS** | Clear depth between counter back and work surfaces is 1.50 m; target 1.50 m. |
| Stockroom rack aisle | **PASS** | Clear aisle between rack footprints is 1.20 m; 1.10 m nominal target. Cart turning and rack access are not swept-volume tested. |
| Stockroom door approach | **PASS** | D04 east-side 1.0 m approach rectangle clear of fixtures. |
| Opening schedule dimensions | **PASS** | Opening spans and clear widths are internally consistent. |
| Entrance active clear width | **PASS** | D01 clear target 1.80 m within 3.00 m opening; sliding mode avoids swing envelope. |
| Zone allocations non-overlapping | **PASS** | No zone rectangle overlaps. |
| Zone area accounting | **PASS** | Allocated gross rectangles sum to 236.25 m² of 252.00 m² interior; residual 15.75 m² is edge/transition/partition tolerance. |
| Declared route network links | **PASS** | Plan-level route graph connects entry, retail, service, counselling, staff work, stockroom and rear exit. This is adjacency intent only; no pathfinding/collision proof. |
| Public route raster connectivity | **PASS** | 0.30 m-radius AABB-inflated static fixture raster connects the entrance to all six sampled public goals at 0.10 m resolution; private/staff portal continuity is not included. |
| POM/service access classification | **PASS** | Prescription stock and controlled cabinet are classified staff/restricted; public retail categories are OTC/community health merchandise. |
| Staff/public boundary | **PASS** | One identified controlled passage D06; wall/gate detailing and live access control not implemented. |
| Accessible approaches | **WARN** | Public aisle and approach targets are provided, but D03/D05 clear widths, turning/transfer areas, door hardware, thresholds, lavatory clearances and effective widths are not fully dimensioned; no code-compliance finding. |
| Door swing/slide sweep | **WARN** | D01 and D04 use sliding assumptions; D02/D05/D03 leaf hardware and swept/parking volumes are not fully modelled. D05 washroom door approach is especially unresolved. |
| Route continuity | **WARN** | Static adjacency route graph is specified. Continuous walkable polygons, collision-inflated paths, actor turning envelopes and opposing-NPC flow are not proven by this 2D check. |
| Operational connections | **PASS** | Dispensary behind counter; D03 links customer service to private counselling; D04 links stockroom to staff side; D02 is rear receiving; D05 serves staff washroom. Plumbing and workflow remain review items. |

## Important limitations

- Door leaves are not represented as detailed swept solids. Sliding and pocket-door assumptions need supplier and architect review.
- The validator uses plan rectangles. It does not model shelf overhang, product spill, handles, people, mobility devices, or furniture animation.
- The sampled public raster checks six destinations with fixtures expanded by a 0.30 m actor clearance. It does not check every public goal, staff/private routes, portals, turning envelopes, dynamic obstacles or NPC avoidance. The live PPS project has no runtime pathfinding proof for this candidate.
- D05 washroom door approach, WC transfer zone, turning circle, hand basin approach, and accessible sanitary layout remain unresolved.
- Stockroom rack gap is measured from footprints. Delivery-cart turning, refrigerator door opening, cold-chain service access, and receiving staging need detailed testing.
- Extemporaneous preparation bench/sink location is drawn, but potable water, drainage, separation, cleaning, storage and pharmacist workflow are not approved.
- No Ghanaian statutory compliance conclusion is made. Final review requires a Ghana-registered architect, superintendent pharmacist, accessibility and fire/building review.
