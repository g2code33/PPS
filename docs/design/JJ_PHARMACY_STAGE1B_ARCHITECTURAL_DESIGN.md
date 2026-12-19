# J & J Pharmacy — Stage 1B architectural design

**Recommendation:** approve this isolated candidate for a **limited 3D greybox milestone**, subject to resolving the marked door, washroom, accessible-turning and operational review items before detailed fit-out. The automated plan checks found no unintended fixture overlap, an unobstructed entry spine, clear retail aisles and the specified counter work aisle. They do not establish legal accessibility, door-sweep feasibility, runtime route continuity or licensed-pharmacy compliance.

## Design basis

The plan uses an 18.00 × 14.00 m interior baseline, equal to 252.00 m², and a provisional 4.00 m clear height. Coordinates use the repository’s DCS convention: X west to east, Y street to rear, Z up, with the origin at the south-west interior floor corner. The design is a retail-first Ghanaian community pharmacy with green, yellow and warm-white brand cues.

The customer enters through a central 3.00 m storefront opening. A target 1.80 m automatic sliding passage feeds a reserved central spine. The welcome point sits west of the spine, so its footprint no longer blocks the entry. Four low gondolas and perimeter shelves organize pharmacy and home-health merchandise. OTC categories remain on the public side. Prescription-only and controlled stock sit behind the service boundary.

## Zone schedule and area

The six non-overlapping rectangular planning allocations total 236.25 m². The remaining 15.75 m² within the gross interior is not assigned as a separate zone; it allows for edge strips, internal transitions, partition thickness and layout tolerance. These figures are gross allocations, not measured net usable room areas.

| ID | Zone | Gross area | Access |
|---|---|---:|---|
| Z01 | Premium OTC retail and browsing | 140.000 m² | Public |
| Z02 | Prescription queue and handover | 12.480 m² | Public |
| Z03 | Dispensary and preparation | 18.200 m² | Staff |
| Z04 | Counselling and screening | 25.025 m² | Private patient |
| Z05 | Stockroom and cold chain | 14.025 m² | Staff |
| Z06 | Office and staff amenities | 26.520 m² | Staff |
| **Allocated total** |  | **236.250 m²** |  |

## Retail and customer experience

The public floor is arranged as a premium healthcare retail environment rather than a grocery store or institutional dispensary. Four central gondolas carry pain and fever relief, respiratory and allergy products, vitamins and nutrition, gastrointestinal care, oral and dental products, eye and ear care, skin and wound care, baby and maternal care, and personal hygiene. Perimeter shelves provide OTC dermatology, first aid and home-health devices. Two low endcaps and a small promotional table provide focused seasonal health merchandising.

Aisle-end category headers and shelf-edge pricing are part of the fixture specification. Content and product assortment need pharmacist approval. Gondola height is capped at 1.45 m in the concept to retain sightlines. The welcome point is deliberately small and outside the entry path.

## Service and operational spaces

The dispensing counter provides four nominal service bays for prescription intake, queue interaction and handover. Its staff face is separated from public merchandise. A 1.50 m work aisle is reserved behind it. Separate work surfaces are planned for prescription processing, picking, labelling, packaging and pharmacist verification. Secure medicine shelving and a lockable cabinet remain staff/restricted access.

The private counselling room supports seated medication review, blood pressure measurement and basic community screening. Its furniture is intentionally retail-pharmacy scale, not a hospital bed or examination-room arrangement. Its privacy, sink/equipment needs and actual clear turning area require pharmacist and architect review.

The stockroom has two rack footprints separated by a 1.20 m clear aisle, cold-chain refrigeration, and a receiving/expiry bench. A 1.00 m target staff/receiving opening is provided at the rear. The layout avoids the former narrow gap between the racks and reserves the stockroom door approach. Cart turning, fridge-door operation, quarantine stock and receiving workflow still need a detailed mock-up.

The office/staff zone includes a manager desk, lockers, staff rest point, handwashing basin and a separately enclosed staff washroom. A dedicated extemporaneous preparation bench and sink are shown behind the counter. This resolves the planning provision, not the regulatory question. Potable water, drainage, surface material, workflow separation, cleaning, storage and service requirements must be confirmed by the superintendent pharmacist and architect.

## Openings and partitions

The drawing identifies the south storefront, central entry, rear staff/receiving door, counselling door, stockroom door, washroom door and controlled dispensary gate. D01 and D04 are shown with sliding assumptions to avoid a door leaf consuming critical route width. D03 and D05 operating mode, clear opening, hardware and privacy detail remain unresolved. D02’s outward-swing concept needs an exterior landing and egress review. No door is represented by a fully dimensioned swept-solid envelope.

## Circulation, accessibility and navigation

Plan targets include a 1.80 m entry spine; 1.50 m main aisle widths; 1.20 m secondary route targets; a 1.80 m queue depth; a 1.50 m counter work aisle; a 1.20 m staff route; and a 1.20 m nominal stockroom aisle. The smallest inter-gondola gaps are 1.80 m. West and east perimeter browsing gaps are each 2.28 m.

These values are design targets. They are not code findings and do not establish mobility-device access. The washroom’s accessible turning/transfer areas, lavatory clearances, door clear width, threshold, hardware and fixture set-out are not adequately resolved. The plan should not be called accessibility compliant.

The source defines access classes for public, service-boundary, private-patient, staff and restricted-staff fixtures. D06 is a planned controlled passage. Future 3D work should use these identifiers for collision layers, interaction prompts, NPC permissions and room portals. The green route markings on the SVG are planning corridors, not generated navigation polygons.

The current production game uses declarative navigation regions but has no demonstrated active navigation mesh/pathfinding for this candidate. Greybox implementation must generate navigable surfaces from final clear geometry and test capsule-inflated routes, turning, service queues, doors, opposing NPCs, stuck recovery and staff-only boundaries. Do not infer runtime navigation success from this plan.

## Ghanaian regulatory and professional review

The Stage 1 audit references the Pharmacy Council of Ghana’s 2025 application guideline, the Persons with Disability Act 715, and National Building Regulations L.I. 1630. The Council guideline describes a 36 m² retail-pharmacy minimum, a 3.2 m ceiling minimum and operational facilities including customer area, dispensary, office, counselling, washroom, ventilation, lighting, storage and a sink/work surface with potable water for extemporaneous preparations. Those references do not approve this 252 m² layout or establish that its detailed facilities comply.

A Ghana-registered architect should review the site survey, applicable planning/building rules, accessibility, fire and egress, sanitary facilities, structure, services and door requirements. A superintendent pharmacist should review service workflow, staffing, POM/controlled-stock security, cold-chain, counselling/screening and extemporaneous preparation. The owner should confirm the actual location, site frontage and commercial brief before asset production.

References retained from the Stage 1 audit:

- [Pharmacy Council of Ghana, Guidelines on Pharmacy Applications (2025)](https://pcghana.org/wp-content/uploads/2025/06/GUIDELINES-ON-PHARMACY-APPLICATIONS-Pharmacy.pdf)
- [Persons with Disability Act, 2006 (Act 715)](https://natlex.ilo.org/dyn/natlex2/natlex2/files/download/86287/GHA86287.pdf)
- [National Building Regulations, 1996 (L.I. 1630)](https://housingfinanceafrica.org/wp-content/uploads/2025/01/NATIONAL-BUILDING-REGULATIONS-1996-LI-1630.pdf)

## Greybox acceptance recommendation

The layout is ready for **isolated greybox production with review gates**. The strongest evidence is the clear entrance spine, minimum 1.80 m inter-gondola gaps, 2.28 m perimeter gaps, 1.50 m counter work aisle, unobstructed stockroom door approach, explicit access classes and operational connections. The automated validator reports zero failed checks and three warnings.

The greybox should model the sliding assumptions and partition/gate locations while keeping washroom and exterior door conditions visibly provisional. Before detailed environment production, verify the washroom and door approach with a qualified reviewer; before claiming accessible routes, run clearance tests using suitable mobility-device proxies; before NPC integration, run Godot collision and navigation tests. No production game file or scene is connected to this source.
