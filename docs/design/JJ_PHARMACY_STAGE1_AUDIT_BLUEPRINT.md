# J & J Pharmacy — Stage 1 audit and architectural blueprint

**Recommendation:** carry forward an independent concept for an **18.0 m × 14.0 m interior (252 m²)** with a **4.0 m clear-height design target**. It is a substantial, flexible community retail pharmacy brief, not a scaling of the existing room. This is a concept for review, not a construction or regulatory submission. No live game environment was regenerated, and no production scene or current architectural source was replaced.

## Decision and scope

The requested 18 × 14 m footprint is coherent for the role of the pharmacy as PPS’s entire game world. It creates distinct retail, service, private-care and staff areas while leaving enough room to stage player exploration and future NPC activity. A 4.0 m ceiling is a reasonable midpoint of the brief’s 3.6–4.2 m range. Keep both dimensions provisional until the owner supplies a site survey, the pharmacist confirms operational needs, and a Ghana-registered architect reviews the building and access requirements.

The Pharmacy Council of Ghana’s 2025 application guideline sets a 36 m² minimum for a retail pharmacy and a minimum 3.2 m ceiling. It says the floor area includes a main customer area, dispensary, office and counselling area, and calls for a washroom within or adjoining the structure. It also specifies adequate ventilation and lighting, appropriate product storage and potable water, a sink and working surface for extemporaneous preparations.[1] The guideline does not require a 252 m² footprint or approve this proposed plan. The concept includes a washroom footprint and handwashing provision, but fixture sizes, accessible turning space, plumbing, extemporaneous-work requirements and licensing details remain for professional review.

Ghana’s Persons with Disability Act requires appropriate facilities that make places open to the public accessible and available to persons with disabilities.[2] The National Building Regulations include provisions on corridors, exits, ventilation and sanitary conveniences; the retrieved text gives a 1,050 mm minimum corridor width in its corridor provision.[3] That figure is not a complete retail-accessibility specification. The plan uses more generous **design targets** for public routes, but a local architect must verify which statutory provisions apply to this specific premises and how they interact with fire, access, planning and pharmacy requirements.

## Existing PPS project audit

The current build is a real, procedural Godot environment, but its architectural baseline is the earlier 10 × 7 × 3.2 m pharmacy (70 m²), not J & J. The canonical floor-plan module declares DCS dimensions, zones, partitions, openings, fixtures, corridors and interaction points (`tools/floorplan/plan_data.py:1–20, 23–73, 75–166`). The shell builder independently restates interior extents, ceiling, wall thicknesses and opening dimensions (`tools/architecture/shell_spec.py:38–48`). This duplication currently agrees, but can drift when only one source is changed. The environment assembly module combines these upstream sources rather than owning every architectural value (`tools/environment/environment_spec.py:9–18, 35–47`).

The current zones are well-organized for a compact pharmacy: customer waiting and OTC display; public circulation; prescription counter; staff dispensing aisle; a private consultation/clinical room; workstation; storage/cold chain; and rear staff workspace. That operational taxonomy is reusable. The coordinates, capacities and small-room assumptions are not. The existing ten-zone baseline totals 70 m² gross and describes a 3.2 m ceiling. The proposed 252 m² is 3.6 times the current floor area, so multiplying old fixture coordinates or enlarging the room boundary alone would leave poor adjacencies, route widths and supervision.

The production chain is useful and should be evolved, not discarded. Environment specifications feed GLB and Blender builders, a Godot environment scene generator and a verifier; a separate player-world generator writes gameplay and test scenes. Furniture and stock placement are data-driven, and the stock layout is shared by the GLB and Godot resource writers (`tools/environment/environment_spec.py:1–23`; audit record `/tmp/pps_architecture_audit_notes/02-generation-pipeline.md:13–43,45–61`). However, the authority is layered across floorplan, shell, environment, interaction and player-world specifications. Some Godot scene presentation remains literal in the generator. Generated scene outputs are overwritten wholesale, and the environment scene lacks the generated-file banner used by the playable scene. Do not hand-edit generated scene files as the normal authoring path.

The furniture and product specifications provide reusable geometry, shared material naming, semantic pivots, and deterministic product placement against shelf geometry. Those are good building blocks. The current furniture system remains closely tied to one approved room plan. Product stock is sparse and mostly generic: the audited stock builder emits one row, and the existing product assortment is a visual simulation set rather than a full retail inventory. Labels, category wayfinding, bay-level replenishment, and merchandising density need a separate, data-driven retail pass (`/tmp/pps_architecture_audit_notes/04-furniture-retail-performance.md:11–18,23–35`).

### What the current checks establish

- **Static/source inspection:** the 10 × 7 m geometry, duplicated shell constants, four declared rectangular navigation regions, collision proxies, and direct waypoint-steering implementation were inspected. Source inspection is not an engine runtime result.
- **Python validation:** the existing plan generator and shell validator passed against the existing small-room data. They validate that source model; they do not approve this new concept. The plan generator’s docstring claims door approach-clearance checks, but its implemented checks do not fully establish door approach clearance (`/tmp/pps_architecture_audit_notes/01-architecture-source.md:57–63,87–89`; `05-validation-evidence.md:7–10,21`).
- **Executed Godot movement test:** the existing `tests/player_walk_test.gd` was run on its test room and passed 40/40 checks. It tests 12 spawn clearances and eight selected routes, plus player movement and camera cases. It does not sweep all floor space or prove NPC navigation.
- **Navigation:** `resources/environment/nav_regions.tres` is descriptive region/link data, not an active runtime navigation mesh. Source audit found no wired `NavigationRegion3D` / `NavigationAgent3D` pathfinding. Patients steer directly toward waypoints. They can collide with static world geometry but do not have robust detour or multi-agent avoidance (`/tmp/pps_architecture_audit_notes/03-movement-collision-navigation.md:5–9,37–49`).
- **Performance:** an analytic profile reported 117 mesh nodes, 107,992 triangles and an estimated 305 draw calls across exported environment GLBs. These are not measured Godot draw calls or frame times. Target-device FPS, import performance and in-engine legibility are unmeasured (`/tmp/pps_architecture_audit_notes/04-furniture-retail-performance.md:43–49,60–62`).
- **Import/startup:** a clean-clone first-open Godot import and headless main-scene boot were separately tested after commit `b5608f8`, according to this session’s recorded audit context. That establishes the startup fix for that checkout, not the proposed plan, future generated assets, or visual quality.

Historical production reports and validation JSON files contain stale statuses and conflicting counts. Treat them as dated records, not as current acceptance evidence. Refresh results after a future build and record the exact commit, command, Godot version and output. This Stage 1 plan has not been generated as a Godot scene or walked in the engine.

## Retain, refactor, replace and deprecate

| Decision | Existing item | Stage 1 direction and reason |
|---|---|---|
| **Retain** | DCS coordinates in metres, clear origin, one-metre-to-one-world-unit scale | Keep the documented west–east X, street–rear Y, up Z convention. Use one conversion adapter into Godot. Preserve the existing live convention. |
| **Retain** | Furniture/product geometry, material library, meaningful pivots, deterministic stock placement | Reuse stable asset IDs and geometry where footprints and scale fit. Treat prominent fixtures as visual review candidates, not guaranteed final quality. |
| **Retain** | Separate environment assembly from gameplay/player-world assembly | Preserve the boundary; expose a stable generated-environment interface and semantic markers rather than adding another player, camera, interaction or navigation system. |
| **Retain** | Existing 10 × 7 m scene and supporting assets | Keep as Environment 01 and rollback reference until the new plan passes review and a migration is approved. Do not mass-delete assets. |
| **Refactor** | Architectural data split between `plan_data.py` and `shell_spec.py` | In a later implementation stage, make a versioned building/plan source own dimensions, wall/partition geometry, openings, zones, fixtures, access rules and markers. Make shell/environment/player builders consume it. |
| **Refactor** | Per-room furniture and stocking plan | Separate reusable fixture templates from J & J placements. Make shelf bays, categories, shelf labels, facings, visibility batching and replenishment inputs explicit. |
| **Refactor** | Room-specific player bounds, collision proxies, point/route testing | Derive body-clearance validation and boundaries from the final walkable polygons and fixture footprints. Test routes and access rules from every required spawn. |
| **Replace when approved** | 10 × 7 m room extents, old zone/object coordinates, 0.9 m choke routes as the primary movement design | Replace only in the new environment branch after spatial review. Widen public/staff routes and rebuild the zone plan; do not scale old coordinates. |
| **Replace before simultaneous NPC play** | Direct-to-waypoint patient movement | Use Godot navigation paths with obstacle re-planning, arrival/stuck detection, local avoidance, queue slots, route priority and deadlock recovery. Validate single-agent then multiple-agent behaviour. |
| **Deprecate, preserve history** | `PHARMACY_ENVIRONMENT_SPECIFICATION.md` and conflicting old coordinate prose | Leave archived and clearly marked superseded. Route current contributors to the active DCS source. Do not use its centre-origin convention for new authoring. |
| **Deprecate as acceptance evidence** | Raster silhouette renders and unversioned historic PASS reports | Keep useful geometry previews; require in-engine walkthrough and device measurements for visual/performance sign-off. |

No assets, scripts or scenes are removed in this stage. No production source is redirected to the proposed plan.

## Proposed dimensions and planning assumptions

| Item | Stage 1 proposal | Basis / status |
|---|---:|---|
| Interior length, west–east (X) | 18.0 m | User target; retain for concept review |
| Interior depth, street–rear (Y) | 14.0 m | User target; retain for concept review |
| Gross interior floor area | 252 m² | 18 × 14 m; 3.6× the existing 70 m² |
| Clear ceiling target | 4.0 m | Midpoint of requested 3.6–4.2 m range; subject to site and services coordination |
| Exterior wall thickness | 0.23 m placeholder | Not surveyed or structurally specified; replace after site/architect review |
| Internal partitions | 0.12 m placeholder | Layout-only assumption; fire/acoustic/privacy specification pending |
| Main entrance | 3.0 m storefront opening; aim for 1.8 m clear active passage | Accessible retail frontage concept; opening/leaf design and code review pending |
| Staff/receiving door | 1.2 m nominal | Concept target for goods and staff movement; verify leaf clear width and secure egress |
| Counselling/stock access | 1.2 m nominal each | Layout targets; verify door position, swing, privacy and clear approach |

DCS origin is the south-west interior floor corner. X runs west to east from 0 to 18 m. Y runs from the south street frontage to the north rear from 0 to 14 m. Z is height from finished floor. Godot should use a single conversion function from DCS; do not repeat coordinate offsets in each generator. The plan’s dimensions are interior clear-face targets, not external building dimensions.

## Dimensioned plan and spatial schedule

The SVG and schedule are generated from `tools/architecture/jj_pharmacy_plan.py`. It is a separate Stage 1 module and is **not imported** by the current floorplan or environment builders. The drawing labels zone rectangles, furniture footprints, internal partitions, frontage and door positions, and both main dimensions. It is a planning diagram, not a construction drawing. The schedule provides the gross rectangular zone areas, door/opening list, circulation targets and furniture bounds.

| Zone | Gross allocation | Access | Main function |
|---|---:|---|---|
| Retail + customer circulation | 132.13 m² | Public | OTC departments, browsing and free circulation |
| Prescription queue / handover | 10.00 m² | Public | Multi-position customer service and queue |
| Dispensary + staff work aisle | 22.00 m² | Staff | Prescription processing, picking and preparation |
| Counselling + community screening | 23.51 m² | Private/patient | Counselling and modest screening |
| Stockroom / cold-chain | 13.61 m² | Staff | Receiving, inspection, racks, expiry control and refrigerator |
| Office + staff facilities | 27.50 m² | Staff | Admin, staff area, handwash/cleaning and washroom footprint |

The listed room-zone rectangles total **228.75 m²**. The remaining 23.25 m² within the 252 m² interior is intentionally not assigned as separate rooms in the first concept; it covers the entry/side circulation strips, internal transitions, partitions and design tolerance. The public route must remain visibly continuous from entrance to retail, service and counselling. Staff route connects behind the dispensing counter to the counselling suite, stockroom, washroom/staff facilities and rear exit. This allocation is a concept, not a validated net-area or egress calculation.

The retail arrangement uses five gondola footprints and perimeter shelving to avoid an empty showroom feel. Category groups are divided into pain/fever and respiratory; gastrointestinal and allergy; vitamins/nutrition; dermatology and first aid; eye/ear and oral care; personal/hygiene; baby/maternal; and home healthcare. Category signs should be high-contrast, repeated at aisle ends, and readable at ordinary player distances. Public shelves are OTC-facing only. Prescription-only medicine storage remains behind the service line. The exact assortment, signage hierarchy and clinical content require pharmacist approval.

The dispensing line uses a four-position customer counter, prescription intake, a separate staff bench, staff-side medicine selection shelving, label/packaging work surface, secure cabinets and an accessible handover position. The private suite accommodates desk/chairs and an assessment chair/BP station without a hospital-bed or ward aesthetic. The stockroom shows racks, a cold-chain refrigerator and inventory/expiry bench. Office/staff amenities include a manager station, lockers, break table, cleaning/handwash provision and a washroom footprint. Council-specific potable-water, sink and extemporaneous-preparation work-surface provision must be resolved with the superintendent pharmacist before detailed design.[1]

### Public and staff circulation targets

These are planning targets for later geometry tests, not code declarations or verified clearances. The main entrance route, turning aprons and counter queue aim for 1.8 m clear. Main retail aisles aim for 1.5 m, with secondary shelf aisles at least 1.2 m. Staff working routes aim for 1.5 m. Door approaches reserve 1.5 m clear turning space. Confirm every value against body dimensions, door operation, stock overhang, accessibility and local regulation. The corridor provision in L.I. 1630 is 1.05 m minimum as retrieved, but does not settle the full code analysis for a pharmacy.[3]

A public queue must not obstruct the entrance spine, aisle endcaps, counselling route or accessible turning area. Staff replenishment should enter from the rear service door and reach stock without crossing the primary queue. Cross-traffic at the counter gate, counselling door and stockroom access is a bottleneck risk. Reserve those portals and test opposing agents. The main counter remains visible from the entrance; gondola heights should stay at or below approximately 1.5 m, with lower endcaps on the central sightline. Wall shelving may be taller only where it does not hide signage or supervision.

## Openings, finishes, lighting and Ghanaian identity

The proposed shopfront has a 3.0 m central entry opening, flanked by street-facing glazing. A rear 1.2 m staff/receiving door gives a direct staff route. Counselling and stockroom doors sit in the respective staff partitions. Door positions are planning inputs; the SVG indicates their location and orientation, but final leaf swing, door hardware, glazing, security shutter, accessible threshold, emergency egress and fire rating remain unselected.

Use a contemporary Ghanaian commercial shopfront rather than an imported hospital template. The frontage should present the exact in-world name **J & J PHARMACY**, clear pharmacy identification, shade/solar control and a practical security strategy integrated with the glazing. Use restrained green and yellow accents against warm white, with locally plausible durable tile, washable finishes, clean signage and a small number of recognizable neighbourhood cues in views through the glazing. Avoid generic wards, examination beds, stainless-steel clinical corridors, oversized PPS logos and unsupported cultural decoration. Confirm the intended neighbourhood/city and local reference imagery with the owner before asset production.

Use matte, washable, slip-resistant floor finishes. Use warm-white washable walls, with a controlled pharmacy-green brand wall and yellow accents for category wayfinding. Fixtures can combine durable white/wood-tone laminates and brushed metal edges. Balance diffuse neutral high-CRI lighting with brighter task lighting at dispensing and softer private-room lighting. Use frontage daylight as a visual layer, not as the sole illumination. Coordinate ceiling services, air conditioning, ventilation and acoustics at the chosen ceiling height. The Pharmacy Council guideline calls for adequate ventilation and lighting and washable floor surfaces.[1] No lux, colour-rendering, thermal-load or energy calculation has been done at this stage.

## Movement, accessibility and validation criteria

The player controller is a useful base. The current capsule is 0.30 m radius and 1.70 m high. Current selected physics routes pass, but current runtime bounds are rectangular and room-specific. Keep the controller feel and capsule unless player-scale testing demonstrates a need to revise. Replace hand-tuned bounds with walkable-area boundaries and derive static collision proxies from the same furniture/partition polygons used by the plan. Keep dynamic doors and interactions separate from static collision geometry.

The concept gives public main circulation 1.5–1.8 m design targets, which allow two 0.30 m radius characters to pass geometrically with spare width. That does not establish comfortable mobility-device access or simultaneous NPC behaviour. Test at least player, patient, staff and mobility-device proxy widths. Validate door approach, 180-degree turns, queue spill, shelves, service counter approaches, door leaves, props and stock displays. Require every public zone and interaction point to be reachable from the entrance; every staff destination must be reachable from staff spawn; public characters must not enter staff-only areas; private counselling requires an explicit access rule.

Before simultaneous NPC flow, use `NavigationRegion3D`/`NavigationAgent3D` or an equivalent supported Godot navigation system. Derive navigable surfaces from the final walkable layout with explicit agent radius, height, climb and portal constraints. Add path re-planning, target arrival tolerance, stuck detection, local avoidance, waiting/queue slots, doorway reservation/priority, deadlock timeout and recovery. Keep decorative crowds capped or lower-cost when outside interaction range. Do not call the existing rectangular resource a runtime navmesh.

Acceptance tests for a later spatial implementation should include: 100% route connectivity to the required public/staff destinations; no blocking overlaps at all named spawns and interaction approaches; minimum clear widths measured after collision inflation; door swing/slide clearance; 0 unreachable required goals across start/goal pairs; successful opposing-agent passage through each portal; queue occupancy without blocking entry; and deterministic NPC recovery from an obstructed route. Run Godot physics tests in the production scene, not only a similar test room, and perform first-/third-person walkthroughs after import.

## Proposed Godot and procedural architecture

The future proposed scene hierarchy is illustrative and should extend the existing environment/play split rather than duplicate it:

```text
JjPharmacyEnvironment (Node3D; generated)
├── Architecture
│   ├── ShellStatic (walls, floor, ceiling, partitions, shopfront)
│   ├── Openings (doors, glazing, security elements)
│   └── InteriorZones (optional static zone markers)
├── Fixtures
│   ├── RetailBays (visibility-cell / bay-level instances)
│   ├── ServiceCounter
│   └── ClinicalAndStaffFixtures
├── Products (batched visible shelf facings + semantic placement manifest)
├── Lighting
├── Navigation (generated walkable surfaces, links, region metadata)
├── Markers (spawns, queues, service points, interaction approaches)
└── EnvironmentData (version, generated manifest, provenance)

PharmacyPlay (existing generated gameplay composition)
├── JjPharmacyEnvironment instance
├── Existing player/session/interactions/UI/audio services
└── Existing patient/staff systems consuming semantic marker identifiers
```

One versioned plan source should own shell bounds, levels/ceiling, walls and openings, zones/access tags, fixture footprints, merchandise categories, clear-route polygons, spawns and interaction positions. Derived outputs should include floor-plan SVG/schedule, shell/fixture meshes, static collision, navigation input, marker resources and a manifest with schema version, source hash and generator version. Each builder consumes that data; no consumer maintains independent coordinates. Stable semantic IDs—not scene child order—connect interactions to fixtures. `environment_spec.py` remains an assembly layer and should not grow into a second architectural database. Keep gameplay-service ownership in the existing play-scene builder.

Generation should be deterministic and staged. First validate plan topology and footprints. Then emit shell and fixtures. Then create collision and navigation geometry from the same layout. Then emit categorized stock grouped by shelf bay or visibility cell, retaining instance metadata for interactions and restocking. Finally generate Godot scene/resources and a source manifest. Every generated scene/resource should have a clear generated banner and output contract. Keep artist-authored exceptions as separate source assets rather than edits to overwritten outputs.

## Performance and asset plan

The recorded 117-node / 107,992-triangle / estimated-305-call profile is a structural baseline, not a frame-budget result. Do not use 305 as a measured Godot draw-call count. A 3.6× larger floor may increase visible geometry and lighting cost, so the next stage needs an explicit target device and renderer configuration before setting hard budgets. Profile the current game scene and establish frame-time, memory and draw-call baselines on the intended integrated GPU.

Keep repeated architecture modular and share materials. Merge static surfaces by material and visibility cell, not into one opaque all-room mesh that prevents culling. Batch shelf stock per bay/visibility cell, but preserve logical product identity through metadata. Use simplified collision shapes and separate navigation geometry from render meshes. Prefer baked/static lighting where appropriate for the GL Compatibility renderer and preserve dynamic lighting only where gameplay needs it. Bound transparent materials and shadow casters. Use texture atlases or shared textures if introduced; measure memory rather than estimating from asset count. Maintain lower-cost LODs for repeated shelf/stock content where performance testing justifies them. Retain analytic profiling as a planning tool and add engine-side captures; never label a calculated estimate as measured FPS.

## Migration path and staged implementation

1. **Review and approve the concept.** Confirm whether 18 × 14 m is acceptable, choose a real site/city reference, confirm staffing and customer capacity, resolve washroom and prep-sink requirements, review access/fire/egress, and approve the zone relationships. Record decisions in the plan source.
2. **Build the authoritative schema and validators.** Promote the separate Stage 1 source into a versioned plan contract only after review. Resolve duplicated dimensions and openings. Add plan/furniture/door/corridor validation, generated docs and deterministic snapshots. Do not rewrite the old source in this substage until rollback and dependencies are mapped.
3. **Prototype greybox shell and one representative bay.** Generate only a new isolated J & J environment candidate. Validate meters, openings, wall joins, fixture scale, public/staff boundary and in-engine camera/player feel. Keep the current environment available as rollback.
4. **Implement access, collision and navigation.** Generate collision/nav from plan data. Test target routes, accessibility proxies, capsule clearances, staff-only boundaries and NPC path recovery in Godot. Do not proceed on static validation alone.
5. **Complete retail fixtures, stock, look development and performance.** Expand category assortment and shelf-edge wayfinding; produce authored hero fixtures only where procedural geometry falls short. Profile the target integrated GPU and validate first-/third-person readability and lighting.
6. **Migration and acceptance gate.** Switch the playable scene to the new environment only after import, headless tests, manual walkthrough, performance checks, asset provenance review and owner approval. Preserve the old environment and update documentation with exact evidence. A separate explicit user decision is required before merging/publishing.

## Risks and unresolved choices

The current repository’s displayed location is a Ghanaian neighbourhood concept but does not establish a specific J & J site, survey, frontage orientation, plot, lease boundary or existing shell. Structural system, electrical/HVAC capacity, daylight, fire strategy, security, sanitary facilities and external access cannot be settled from this interior-only diagram. A 252 m² tenancy may be larger than the eventual real business requires. NPC capacities and staffing levels are not operationally validated. The exact mix of independent rooms versus open zones may affect licensing and circulation. The plan also needs confirmation of whether a dedicated extemporaneous-preparation bench is required for the intended services. Those choices are review gates, not invitations to silently modify the current game.

## Stage 1 file set and exact next stage

The new files are a separate, reproducible proposal: `tools/architecture/jj_pharmacy_plan.py` (authoritative concept data), `tools/architecture/generate_jj_pharmacy_plan.py` (deterministic SVG/schedule generator), `docs/design/diagrams/jj_pharmacy_stage1_floor_plan.svg`, and `docs/design/JJ_PHARMACY_ZONE_SCHEDULE.md`. This report is `docs/design/JJ_PHARMACY_STAGE1_AUDIT_BLUEPRINT.md`.

**Next stage:** owner/pharmacist/architect review and revision of the concept only. After approval, implement a new isolated greybox environment and derive its generated outputs from a single versioned plan source. Do not regenerate the current environment or switch the playable scene until the later acceptance gates pass.

## References

[1]: https://pcghana.org/wp-content/uploads/2025/06/GUIDELINES-ON-PHARMACY-APPLICATIONS-Pharmacy.pdf "Pharmacy Council of Ghana, Guidelines on Pharmacy Applications, 2025"
[2]: https://natlex.ilo.org/dyn/natlex2/natlex2/files/download/86287/GHA86287.pdf "Persons with Disability Act, 2006, Act 715"
[3]: https://housingfinanceafrica.org/wp-content/uploads/2025/01/NATIONAL-BUILDING-REGULATIONS-1996-LI-1630.pdf "Ghana National Building Regulations, L.I. 1630"
