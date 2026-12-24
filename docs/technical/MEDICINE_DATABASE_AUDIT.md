# Medicine Database Audit — Milestone A

**Audit date:** 2026-12-19
**Branch/base:** `arena/341f5171-pps` / `937e5dc`
**Scope:** inspect the medicine catalogue, schema, loader/runtime record, shelf/package display, inventory, clinical and dispensing dependencies before any catalogue/schema implementation. This milestone makes no medicine-data or clinical-content changes.

## Executive findings

The repository has one medicine-definition store at `data/medicines/records/*.json`, loaded by `MedicineDatabase` into `MedicineRecord` Resources. Stable IDs are shared with batches, dispensing requests, clinical counselling/cases, learning scenarios and tests. Stock is correctly separate and owned by `InventoryService`; the shelf joins stock IDs to medicine records and can load a package asset by ID.

The current system is a useful, guarded foundation, not yet a Ghana-focused comprehensive catalogue. It has **5 records (2 educational, 3 demonstration), 0 clinically reviewed records**, two source-checked clinical records, and no broad therapeutic coverage. All catalogue records require review. Existing source citations are international / WHO materials rather than Ghana FDA / Ghana STG / Ghana EML product-level verification. No additional product recommendations, brands, strengths or treatment data were researched or introduced for this audit.

## Existing records and preserved IDs

| Stable `medicine_id` | Type | Current description | Category / classification | Package forms | Stocked? |
| --- | --- | --- | --- | --- | --- |
| `paracetamol_500_tablet` | educational | Paracetamol 500 mg tablet, oral; 20 tablets | `analgesic` / `otc` | `PPS_PROD_BLISTER`, `PPS_PROD_CARTON_A` | Yes |
| `oral_rehydration_salts_sachet` | educational | ORS 20.5 g per dose/sachet; oral; pack of 1 sachet | `rehydration` / `otc` | `PPS_PROD_SACHET` | Yes |
| `demo_placeholder_capsule` | demonstration | fictional 250 mg capsule; oral; 21 capsules | `demonstration` / `otc` | `PPS_PROD_BLISTER` | No |
| `demo_placeholder_syrup` | demonstration | fictional 50 mg/5 ml syrup; 100 ml | `demonstration` / `pharmacy_only` | `PPS_PROD_SYRUP_BOTTLE` | Yes |
| `demo_placeholder_tablet` | demonstration | fictional 100 mg tablet; oral; 20 tablets | `demonstration` / `otc` | `PPS_PROD_BLISTER` | Yes |

All five have `verification.needs_review: true`; the two educational records are `source_checked` but not pharmacist-approved. Demonstration records carry no clinical block and are excluded from clinical counselling. Two of the three demonstration records use an em dash (`—`) in `brand_names`, while the third uses an empty list; the empty list is the clearer canonical representation for “no brand recorded.”

**Preserve all five IDs.** They are referenced across the ledger, scenarios, clinical counselling, dispensing fixtures, learning records and tests. Do not rename or remove a demo record without migrating every reference and its dependent tests. No records were changed in this milestone.

## Current schema and data architecture

Source schema: `data/medicines/schema/medicine.schema.json` (JSON Schema draft-07). A medicine definition is separated from batches/quantities and currently includes:

- Stable ID, record type, generic name, brand-name strings, dosage form, structured strength, route(s), pack size, storage/cold-chain details, one category and prescription classification.
- Optional clinical block for indications, contraindications, warnings, adverse effects, counselling, pregnancy/lactation text and sourced interaction entries.
- Verification state, source citations/locators, reviewer/date fields, package `asset_forms`, controlled schedule and structured `dose_rules`.
- Additional properties are rejected by the schema. Clinical prose on an educational record requires citations; a demonstration record is required to be clinically empty.

This already supports multiple strength/form-specific records under separate stable IDs and multiple strings in `brand_names`. However, it does **not** normalize an active ingredient/product identity into a separate entity. Ingredient combinations are not first-class structured data. There is no ATC field, active ingredient list, pharmacological class, mechanism of action or pharmacokinetics field. `category` is a single enum that mixes therapeutic groupings (e.g. `analgesic`, `rehydration`) with pharmacological classes (e.g. `nsaid`, `antibiotic`), and cannot express orthogonal classification facets.

The request's richer clinical and product fields are not all supported by the current schema. In particular, monitoring requirements, distinct therapeutic vs pharmacological classification, structured concentration/ingredient composition, package type, unit of dispensing, shelf category, and source-linked mechanism/PK are not all represented as dedicated fields. Some package/dispensing details are approximated by strength, pack size, storage, category, classification and asset IDs; these should not be silently overloaded as the catalogue grows.

## Runtime and integration contracts

### MedicineDatabase / MedicineRecord

- `scripts/medicine/medicine_database.gd` scans and sorts JSON files; no hard-coded record list is required.
- It indexes `medicine_id -> MedicineRecord` and retains parsed source dictionaries by ID (`source_records`). Duplicate IDs are reported and the duplicate file is skipped; a bad record is logged, while other files may still load.
- It offers `get_record`, `has`, `count`, free-text `search`, `teachable`, `by_category` and `without_assets`. Search covers generic name, ID and brand strings. `by_category` is exact-match only; no dosage-form or prescription-classification filter exists yet.
- Runtime `MedicineRecord.from_dict()` constructs the commonly used display fields and clinical prose. The source dictionary is retained because dispensing rules inspect nested source JSON.
- Runtime loading does not perform full JSON-Schema validation: `from_dict` checks for a non-empty medicine ID and maps fields/defaults. The Python validator is therefore a distinct build/content QA requirement, not optional redundancy.
- The typed Resource currently omits several schema fields from its exported/runtime interface, including interactions, `dose_rules`, `controlled_schedule`, ATC and ingredient identity. `has_clinical_content()` also only considers the fields explicitly mapped there. Do not assume a schema property is available to all GDScript consumers merely because it survives in `source_records`.
- `is_teachable()` requires an educational record, `clinically_reviewed`, `needs_review == false` and a non-empty reviewer. Current count: zero. The shelf's leaflet action is consequently gated for all present records.

### InventoryService

- `InventoryService` owns batches, stock movement history, expiry, FEFO ordering and storage locations. Medicine records have no quantity or batch state.
- Inventory refers to medicine IDs by foreign key; the medicine validator checks that each batch ID resolves to an existing record and checks storage/cold-chain consistency.
- Current ledger: 6 batches, 11 movements, 6 locations; 4 distinct medicine IDs are stocked; capsule placeholder is not stocked. No ledger medicine ID is missing from the catalogue.
- Preserve `InventoryService` as the only stock authority. Catalogue extensions must not duplicate quantities or batch records.

### Shelf, package assets and pharmacy environment

- `MedicineDisplay` joins stock at a location with the medicine database; its optional `category_filter` is exact category equality. It exposes browsing, label/leaflet, stock and expiry actions.
- `MedicineShelfPanel` renders selected records and loads the first available path matching `res://assets/pack/{asset_id}.glb` from `asset_forms`; the carried package is linked to the selected medicine and batch.
- The medicine-data validator compares `asset_forms` against product asset IDs from `tools/products/product_spec.py` (73 known product IDs at audit time). Existing five records all point to recognized package forms.
- `data/medicine/medipack_visual_catalog.json` is a separate visual library with 70 product/packaging models and pharmacy availability metadata. Its own policy says it is visual-only: artwork labels must not be treated as evidence of generic, strength, brand or clinical facts. It is not a medicine-record database or a direct identity mapping.
- Physical shelf layout and placements live in environment resources (for example `resources/environment/stock_placements.tres`) and are owned by the environment workstream. This audit did not edit them.

### Clinical and dispensing consumers

- `scripts/dispensing/dispensing_rules.gd` reads `database.source_records`, not just `MedicineRecord`; the Python reference implementation reads medicine JSON records directly. The `medicine_id`, `generic_name`, `brand_names`, structured strength, route, prescription classification, dose and interaction blocks are integration-sensitive.
- The dispensing validator currently reports **0 dose rules, 0 interaction rules, 6 engine agreements and 0 clinically reviewed requests**. Missing rules must remain unresolved / `not_checked`; do not turn missing data into a pass.
- Clinical counselling files exist for exactly `paracetamol_500_tablet` and `oral_rehydration_salts_sachet`; clinical scenario and learning data also refer to those IDs. Medicine clinical fields and the separately structured 10-part counselling records are related but distinct data contracts.
- Dispensing fixture records use demo IDs for system behavior, including fictional prescription examples. These fixtures are not evidence that those demo records represent actual medicines or legal supply decisions for real products.

## Existing validation and tests

Executed on the current checkout on 2026-12-19:

| Check | Result |
| --- | --- |
| `python3 tools/medicine/validate_medicine_data.py` | **PASS**, 0 errors; 5 records, 2 educational, 3 demonstration, 0 clinically reviewed; 73 known asset IDs; inventory references valid |
| `python3 tools/medicine/test_medicine_data.py` | **PASS**, 67 checks |
| `python3 tools/dispensing/validate_dispensing.py` | **PASS**, 0 errors; confirms 0 dose and 0 interaction rules |
| `python3 tools/dispensing/test_dispensing.py` | **PASS**, 192 checks (re-run in prior audit turn; no data/code changes since) |
| `git diff --check` | **PASS** |

These results verify current data/software invariants only. They do not establish clinical accuracy, Ghana market authorization, current stock availability, package appearance correctness, or pharmacist approval. No Godot executable was found in this checkout, so GDScript loader/shelf runtime behavior was not independently re-run here.

## Gaps and opportunities for Milestones B–F

1. **Ghana-focused catalogue coverage:** only two educational medicines are present. No verified Ghana FDA product/brand records, Ghana STG/Essential Medicines List mapping, or comprehensive common community-pharmacy classes are established here.
2. **Classification normalization:** replace the single overloaded category concept only through a versioned schema proposal. Separate therapeutic category, pharmacological class, dosage form and Ghana prescription classification, and provide a stable vocabulary/identifier strategy. Preserve the existing `category` contract during migration until all consumers are identified and compatibility is tested.
3. **Ingredient and product identity:** decide whether a record represents an active ingredient, a specific formulation/strength, or a market product. A likely future design needs a stable formulation record with structured active ingredient(s), and separate optional brand/product identifiers linked to sourced product information; do not guess brand-market relationships.
4. **Field completeness vs claim safety:** add structured fields only with source and review semantics. Mechanism, PK, monitoring, interactions, dosing, pregnancy/lactation and organ-function information are clinical claims, not defaults to fill with unsourced generic prose.
5. **Runtime/data validator parity:** keep strict JSON validation in the authoring/build pipeline; decide whether runtime should reject malformed records rather than silently defaulting missing fields. Expose typed data needed by consumers without creating a second medicine store.
6. **Asset semantics:** retain `asset_forms` as packaging-model compatibility references, not proof of a specific commercial product. Align any richer package display metadata with the physical environment owner without changing their shelf/layout scope.
7. **Ghana legal classification:** existing `prescription_classification` values and dispensing rules are a shared contract. Any finer classification or controlled scheduling needs Ghana-specific primary-source verification and coordination with the dispensing owner.
8. **Database filters:** add query/filter capabilities for class/category, dosage form and classification only after taxonomy/field design is approved. Current functions support generic/ID/brand text search and exact category filtering.

## Milestone A completion / stop point

Audit complete. Existing records, stable IDs, schema/runtime differences, inventory foreign keys, package mappings and clinical/dispensing consumers are documented. **No schema, catalogue or gameplay implementation has been changed.** The appropriate next step is Milestone B: prepare a proposed versioned schema/taxonomy and migration/compatibility plan for review before adding records. Ghana clinical/product research and record population should follow that agreed schema, using explicit source metadata and `needs_review` gates; no real brand, dosage regimen or legal category should be inferred from visual assets or demonstration fixtures.
