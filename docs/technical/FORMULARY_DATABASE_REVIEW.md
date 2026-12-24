# Main-branch Formulary Database Review

**Review date:** 2026-12-19
**Reviewed at:** `9caa506` (fast-forwarded `main` on `arena/341f5171-pps`)
**Purpose:** assess the formulary database and its integration with the existing authoritative medicine/inventory systems. Source inspection only; no code or clinical data was changed in this review.

## Executive conclusion

The main-branch formulary is a useful **UI prototype and interaction example**, but it is not suitable as PPS's authoritative medicine database or as verified clinical decision support. It is a second, hardcoded medicine catalogue with 10 records, no per-claim sources, no jurisdiction or verification status, and student-visible adult dose/maximum-dose text. Its prominent UI disclaimer and explicit “NONE DETECTED is not proof of safety” wording are useful safeguards, but they do not resolve the missing provenance/review gate or the parallel data-store problem.

**Recommendation:** retain it as a prototype/reference surface for now; do not merge its clinical statements or brand lists into `data/medicines/records` as approved facts. Before it becomes the PPS formulary, reconcile it to the approved master schema and stable IDs, add claim-level source/review status, and ensure unreviewed clinical fields are gated or clearly quarantined. No treatment/dose information was clinically checked during this review.

## Findings by priority

### High — a separate, unsourced clinical-data store

`scripts/data/formulary_database.gd` embeds all 10 records in `_DRUGS` (lines 6–171). The data has no source citations, citation locators, source date/version, `verification_status`, `needs_review`, reviewer, or Ghana verification fields. It contains dose/max-dose statements, contraindications, adverse effects, counselling, and interactions.

The overlay renders these as a monograph, including visible **STANDARD ADULT DOSE** and **MAXIMUM DAILY DOSE** cards (`scripts/ui/formulary_overlay.gd`, `_render_monograph`). The monograph has a useful educational-use notice, but records cannot be traced or withheld individually when review is outstanding. “PPS DRUG DATABASE” also reads as authoritative, despite the data's prototype status.

**Risk:** content that has not been sourced and pharmacist-reviewed can look like a verified PPS reference. The source repository's existing medicine policy requires traceable claims and a named reviewer before clinical approval.

### High — parallel catalogue and identifier incompatibility

The 10 IDs are generic-name keys (`amoxicillin`, `lisinopril`, etc.). None overlap with the five existing stable `medicine_id`s (`paracetamol_500_tablet`, `oral_rehydration_salts_sachet`, and three demo IDs). No crosswalk connects them. Prescription fixtures and callbacks use these new IDs directly.

The existing `MedicineDatabase` loads `data/medicines/records/*.json`; `MedicineRecord` is the typed runtime contract. The formulary instead calls its own static `FormularyDatabase`. The current shelf uses the former, while the new formulary overlay and prescription-station/bottle-inspector flow use the latter.

**Risk:** two catalogs can disagree on identity, strength/form availability, review status and classifications. Do not rename legacy IDs or infer a migration from matching names; introduce explicit, versioned aliases/mappings only after product/formulation identity is agreed.

### High — not connected to the canonical inventory ledger

The new prescription station has sample medicines, strengths, batch numbers and expiry data embedded in its script as demo fixtures (`scripts/gameplay/prescription_station_controller.gd`, sample prescription/stock constants). This path does not consume `MedicineDatabase` plus `InventoryService` as the authoritative medicine-and-stock join. By contrast, the existing medicine shelf uses `MedicineDisplay`, `MedicineDatabase` and `InventoryService`.

**Risk:** demo stock/batch data may appear to be real stock and form a parallel inventory path. Keep the mock sample workflow explicitly isolated; the real inventory ledger must remain the sole stock authority.

### High — no Ghana-specific product or regulatory status

No formulary record states source jurisdiction, Ghana FDA registration status/number, Ghana-approved product name, Ghana classification, local importer/manufacturer, or verification date. The brand list mixes names associated with different markets, but the data does not state which jurisdiction any name belongs to or cite evidence for any brand-product-strength pairing. This review does not establish which listed brands are registered or marketed in Ghana.

**Risk:** the catalogue must not imply that an FDA/NDC-derived or internationally known brand is available or approved in Ghana. Until independently verified, mark products **UNVERIFIED FOR GHANA** and do not display their brands as locally verified.

### Medium — product identity and classification are too coarse for the target model

Each entry is one active-ingredient-like record with a free-text `dosage_forms` list. It has no structured ingredient entity, strength/concentration object, route field, per-formulation ID, product/labeler entity, ATC field, prescription classification, shelf category, package mapping or structured regulatory identifiers. The category is one string and combines high-level groupings; UI filters are hard-coded to five labels and omit `RESPIRATORY` and `OTHER`.

This is adequate for a small static browse screen, not enough to safely distinguish products, combination ingredients, multiple strengths/forms, routes or jurisdiction-specific regulatory classifications.

### Medium — interaction checker is bounded and correctly caveated, but not a safety screen

`check_pair_interaction()` looks up manually authored pairs by the two generic IDs. It checks the reverse direction and returns a message that an unlisted pair is not evidence of safety. The overlay repeats this caveat and labels missing pairs “NONE DETECTED”; these are good educational safeguards.

However, the 10-record table is sparse, unreferenced and has no completeness statement, evidence date or review state. It is a simple selected-pair demonstration, not comprehensive interaction screening; it cannot account for formulation, dose, duration, route, patient factors, or interacting medicines outside this catalogue. It must not be used to pass a medication safety check.

### Medium — free-text doses and warnings are not reliable product regimens

Dose, maximum dose, dosage-form lists, contraindications, adverse effects, interactions and counselling are strings rather than typed claim records tied to a specific formulation/population/source. Several dose fields explicitly say they depend on indication or product, but the UI still presents them in a dose card. Product variants that require distinct regimens cannot be safely selected from an ingredient-level row alone.

**Risk:** a reader may generalize a displayed adult regimen to a specific product, indication, patient population or Ghanaian practice when that relationship is not encoded.

## What is good and should be preserved as design work

- Defensive deep copies prevent callers mutating the static shared array (`get_all_drugs`, search, and lookup).
- Search spans generic, brand, class, category, form and ID; category/class filtering is case-insensitive.
- Pair lookup is symmetric if an interaction is declared on either member.
- The checker distinguishes listed alerts and includes the important caveat that absence from this limited dataset is not evidence of safety.
- The overlay warns users to check patient-specific factors, current product information and local guidance.
- UI test source covers required keys, search, pair symmetry, warning copy, focus, modes and pause/resume. These are behavior/UI tests, not clinical source verification.

These interaction and presentation patterns can be retained when the overlay reads from the eventual reviewed master/runtime database.

## Compatibility inventory

| Contract | Current legacy system | New main-branch formulary | Review decision |
| --- | --- | --- | --- |
| Medicine data source | JSON records -> typed `MedicineRecord` via `MedicineDatabase` | Static `_DRUGS` array in GDScript | Do not maintain as co-equal catalogs; plan one source of truth. |
| Stable identity | `medicine_id` used by ledger, dispensing, clinical and learning records | generic-name IDs used by new prescription samples/UI | Preserve all old IDs; add reviewed mapping/alias records if migration requires it. |
| Stock | `InventoryService` batches/movements by medicine ID | sample stock/batch fixtures in prescription station | Fixtures stay explicitly fictional; no second live inventory. |
| Clinical exposure | Existing shelf leaflet is gated by `MedicineRecord.is_teachable()` | Formulary displays the static monograph fields directly | Add the existing review/provenance gate or a compatible stronger gate before release as educational clinical content. |
| Package / asset | `asset_forms` maps a medicine record to shipped generic package assets | no `asset_forms` mapping; bottle fixtures carry their own display labels | Do not infer product identity from a visual package; map only after environment owner review. |
| Jurisdiction | Current medicine records source international references and remain under review | no jurisdiction metadata at all | Explicitly mark all new entries as international/unverified for Ghana until checked. |

## Review/test evidence

- Static inspection: `scripts/data/formulary_database.gd`, `scripts/ui/formulary_overlay.gd`, `scenes/ui/formulary_overlay.tscn`, `scripts/ui/shift_hud.gd`, `scripts/gameplay/prescription_station_controller.gd`, `scripts/gameplay/bottle_inspector_overlay.gd`, `scripts/medicine/*`, `scripts/interaction/medicine_display.gd`, `scripts/ui/medicine_shelf_panel.gd`, and `tests/ui_test.gd`.
- Catalogue count: 10 hardcoded drug entries; current legacy medicine IDs: 5; overlap: **0**.
- `python3 tools/ui/validate_ui.py`: **25 scenes, 0 errors, 41 warnings**. The warnings state `gdparse` is unavailable, so scripts were not syntax-checked by that validator.
- Godot executable: not found in this checkout. No GDScript runtime tests or clinical assertions were executed.
- No external clinical-source verification performed. No claim in the hardcoded formulary was certified as correct or Ghana-appropriate by this review.

## Recommended integration sequence

1. Keep the formulary prototype available only as a clearly labelled training/reference demo; preserve its existing IDs for its sample fixtures during transition.
2. In Milestone B, define normalized ingredient, formulation/product, jurisdiction, taxonomy, provenance and review records before importing any openFDA data. The current generic IDs can become aliases, but not substitutes for a formulation/product identity.
3. For each source claim, preserve the exact source jurisdiction, source record/label ID and text; store normalized interpretations separately. Do not treat openFDA/Orange Book presence as Ghana authorization.
4. Reconcile the 10 prototype entries against source archives, the existing `medicine_id`s and any authorized Ghana sources. Keep match status explicit; ambiguous or unverified records remain review-required.
5. Add a runtime adapter that supplies the overlay's read-only view from the one PPS catalogue. Keep stock/batches from `InventoryService` only and join with stable IDs.
6. Do not enable dosing, interactions, classifications, Ghana brands or treatment guidance as approved teaching content until a qualified reviewer signs the specific data and the relevant safety tests pass.

**Review outcome:** architecture review complete; **no implementation approval for clinical-data ingestion or migration** until schema, source provenance, Ghana verification and review gates are agreed. No files outside documentation were modified.
