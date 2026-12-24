# Clinical Systems Inventory — Phase 1 Audit

**Audit date:** 2026-12-19
**Branch/base:** `arena/341f5171-pps` / `937e5dc`
**Scope:** repository inspection and executable data/reference tests only. No clinical content was created, edited, or newly certified during this audit.

## Executive status

PPS already contains substantial clinical and pharmacy-practice foundations; this is not an empty-repository build. There are distinct data-driven layers for medicine/inventory, Ghana-law-attributed dispensing checks, patient dialogue, clinical reasoning/red flags/counselling, and learning assessment. Existing data validators and Python reference-engine tests pass in this checkout.

This is **not yet a clinically approved or end-to-end runtime clinical engine**. No medicine, patient, clinical-case, dispensing-request, or clinical-reference record is marked clinically reviewed by a named pharmacist; the source register's `source_checked` status means source text was checked, not professional approval. Dose rules and interaction data are absent. Several clinical cases have no linked dialogue patient, and the core assessment/clinical reference implementations are Python while the game-side clinical surface is partial. The repository currently has no discoverable Godot executable, so GDScript/runtime behavior was not re-run in this audit.

## Systems found

| Area | Repository implementation | Current extent / evidence | Boundary or limitation |
| --- | --- | --- | --- |
| Medicine catalogue | `data/medicines/records/*.json`, `data/medicines/schema/medicine.schema.json`; `scripts/medicine/medicine_database.gd`, `medicine_record.gd` | 5 records: 2 educational/source-checked and 3 demonstration; all 5 remain `needs_review: true`; 0 `clinically_reviewed`. Runtime record type is a typed Resource loaded from JSON. | No dose-rule catalogue; no record is pharmacist-approved. Demonstration entries are correctly prevented from carrying clinical claims. |
| Stock and availability | `data/inventory/ledger.json`; `scripts/medicine/inventory_service.gd` | Append-only movement ledger, batches/expiry, storage locations, FEFO behavior and inventory tests. Current data: 6 batches, 11 movements, 341 total units. | Inventory does not establish clinical appropriateness; keep that separation. Export of JSON requires a future packaged-build check. |
| Ghana legal/practice data | `data/legal/ghana/pharmacy_practice.json`; dispensing rule implementations | 13 legal rules, 4 legal sources, 9 label fields; records quote/cite Ghanaian law and expose partial-source caveats. | No lawyer review. Legal classification and case outcomes must not be represented as legal advice or assumed complete. |
| Prescription and dispensing | `data/dispensing/records/*.json`, schema; `scripts/dispensing/{dispensing_rules,dispensing_workflow,prescription_shape}.gd`; Python reference under `tools/dispensing/`; `scenes/ui/dispensing_panel.tscn` | 6 requests, 5 expected outcomes, 192 current Python behavioral checks. Rules report distinct pass/fail/not-checked/not-applicable findings; workflow records ordered actions, labels and audit entries. | Dose rules = 0 and interaction rules = 0. Panel exists as a scene but is not referenced by `scenes/gameplay/pharmacy_play.tscn` or `scripts/gameplay/play_session.gd`; in-game end-to-end workflow integration is therefore not established by the current scene composition. All request records are drafts. |
| Patient profiles and dialogue | `data/scenarios/records/*.json`; schema; `scripts/dialogue/dialogue_engine.gd`, `scripts/patient/*`; Python validator/tests | 6 fictional dialogue scenarios, 84 facts and 84 intents; question-intent-gated, record-only speech; 170 current Python checks. Dialogue/session/spawner and patient-console components exist. | All six are unreviewed. Validator passes with five intentional character/profile mismatch warnings; mismatched cases are blocked from staging. Patient role is owned by the dialogue system, not the clinical engine. |
| Clinical cases and reasoning | `data/clinical/scenarios/casc_*.json`, clinical schemas, red flags, measurement protocols, counselling; `tools/clinical/clinical_engine.py`; `scripts/clinical/clinical_reasoning.gd` | 6 CASC cases (2 foundation, 2 intermediate, 2 advanced), 17 authored red-flag rules, 4 measurement protocols, 2 counselling records, 9 reference-register entries (8 `source_checked`, 1 Ghana STG `toc_verified`). Reasoning includes WHAT/WHERE/WHY/HOW/DT coverage and a supply-vs-urgent-red-flag safety gate. Python tests: 372. | All records remain under review. `source_checked` is not pharmacist verification. Four of six cases have no `patient_scenario_id`; only the diarrhoea/ORS and headache cases link to dialogue records. Several scenarios cite Ghana STG material whose chapter contents were not read. The GDScript reasoning helper is a narrow hand-maintained mirror, not a demonstrated full runtime clinical service. |
| Learning and assessment | `data/learning/*`; `tools/learning/{scenario_engine,assessment_engine,progress_store}.py`; `scripts/learning/assessment_gate.gd`; learning UI | 6 wrapper scenarios, rubric, learning modes/levels, milestone/progress model; Python validation and 163 checks pass. | The assessment engine is a Python reference implementation; the GDScript helper implements safety-gate arithmetic, not the complete scoring engine. No in-game clinical assessment pipeline is proven by this audit. Dose criteria intentionally remain not checked. |
| Runtime/gameplay integration | `scripts/gameplay/play_session.gd`, `scenes/gameplay/pharmacy_play.tscn`, pharmacy UI scenes | Play session composes patient console, medicine database, inventory and medicine-shelf browsing. Independent clinical/dispensing/learning components and tests exist. | There is no single verified transaction from the live patient encounter through clinical assessment, dispensing, safe stock movement, debrief and career-facing result. Do not infer integration from modules or standalone test success. |

## Current data counts and quality gates

- Clinical CASC cases: **6**; all `needs_review: true`.
- Dialogue patient records: **6**; all drafts and `needs_review: true`.
- Medicine records: **5**; 2 educational + 3 demonstration; **0** clinically reviewed.
- Dispensing request records: **6**; all drafts; current data includes no signed dose rules or interaction rules.
- Learning case wrappers: **6**; they refer to underlying records rather than defining new clinical facts.
- Clinical source register: **9 entries**; 8 `source_checked`, 1 `toc_verified`; all remain under review. Only one source is Ghanaian national guidance, and it is table-of-contents verified only.
- No identifiable patient data was found in the inspected fictional case data.

These counts are from the current working tree and are not professional clinical validation.

## Material risks, gaps, and dependencies

1. **Clinical approval gate remains blocking.** No named pharmacist reviewer is recorded. Do not label current teaching content approved, verified for practice, or suitable as real-world advice.
2. **Ghana-local source coverage is insufficient for broad therapeutic claims.** The Ghana STG entry is `toc_verified`, not chapter-reviewed. International sources in the register need review against current Ghanaian guidance and operational scope before expanding recommendations. Confirm which Ghana STG edition target institutions use.
3. **Medication safety coverage is structural, not comprehensive.** Data-backed allergy and some contraindication checks exist in relevant rule paths, but there is no comprehensive interaction dataset, no signed dose rules, and thin patient-specific coverage of pregnancy, lactation, renal/hepatic function and paediatrics. Missing data must remain `not_checked`, never be treated as a negative check.
4. **Clinical case/patient linkage is incomplete.** Four CASC cases have no patient dialogue record. Current patient scenarios are a separate record family from CASC cases; mapping and ownership need an explicit stable interface before those cases can run as full conversations.
5. **Multiple assessment representations need a canonical contract.** Dialogue scenarios, CASC clinical cases, dispensing requests and `lern_*` wrappers are separate datasets. Existing validators catch several links, but there is no demonstrated unified encounter object/interface carrying patient facts, observations, decisions, source provenance and assessment evidence end-to-end.
6. **GDScript/runtime parity needs fresh verification.** Python validators/tests are executable and passing; no Godot executable is available in this checkout. Historical production reports mention Godot 4.7.2 runs, but those results were not reproducible here and are not counted as current audit results.
7. **Export and integration remain open.** The medicine documentation already notes the JSON non-resource export-filter requirement. No export preset/build was found in the audited paths; packaged-data inclusion and a full live-session pathway must be tested when the runtime toolchain is available.
8. **Specification drift exists.** `docs/design/CLINICAL_CONTENT_SPEC.md` still described the content as nonexistent, validation as planned, and `.tres` paths as actual storage. The current implementation uses JSON + typed runtime Resources and has Python validators. This audit updates the spec's status note but leaves its conceptual policy/schema requirements intact; implementation-specific differences are documented here and in `docs/technical/MEDICINE_DATABASE.md`.

## Integration contracts to preserve

- **Patient/dialogue:** patient dialogue owns personality and wording; clinical facts should be represented as stable, sourced facts and patient-specific state. Clinical decisions must not cause dialogue to invent contradictions.
- **Dispensing:** preserve the current `DispensingRules` assessment result and `DispensingWorkflow` audit/event model. Keep stock writes in `InventoryService`; do not add a second ledger.
- **Medicine data:** retain stable `medicine_id` identifiers, structured strength and explicit provenance/review gates. A source lookup miss is not evidence of safety.
- **Learning/assessment:** keep clinical acceptability, unsafe decisions, critical failures and not-checked criteria explicit. Assessment must not reward a guessed answer when a necessary safety check lacks data.
- **UI/gameplay:** expose structured findings/results to the existing presentation and interaction owners; do not move clinical rules into UI, dialogue, or physical interaction scripts.
- **Shared case interface (future):** agree on stable case/patient/medicine IDs, assessment result shape, source references, version and review status before wiring modules together. No competing global service or second store should be introduced.

## Verification performed in this audit

Executed from repository root on 2026-12-19:

| Command | Result |
| --- | --- |
| `python3 tools/clinical/validate_clinical.py` | PASS — 0 errors, 0 warnings |
| `python3 tools/clinical/test_clinical.py` | PASS — 372 checks |
| `python3 tools/medicine/validate_medicine_data.py` | PASS — 0 errors; 5 records, 0 reviewed |
| `python3 tools/medicine/test_medicine_data.py` | PASS — 67 checks |
| `python3 tools/dispensing/validate_dispensing.py` | PASS — 0 errors; 0 dose rules, 0 interactions, 0 clinically reviewed |
| `python3 tools/dispensing/test_dispensing.py` | PASS — 192 checks |
| `python3 tools/patient/validate_scenarios.py` | PASS — 0 errors; 5 profile/character mismatch warnings, staged cases blocked |
| `python3 tools/patient/test_dialogue.py` | PASS — 170 checks |
| `python3 tools/learning/validate_learning.py` | PASS — 0 errors, 0 warnings |
| `python3 tools/learning/test_learning.py` | PASS — 163 checks |
| Godot executable lookup (`godot`, `godot4`) | Not found; no runtime/GDScript execution performed |

**Interpretation:** software/data checks establish that the implemented tests and validators pass against the current files. They do not establish clinical correctness, professional approval, legal completeness, runtime parity, or in-game integration.

## Recommended next milestone

Begin with **clinical data contract and source/review readiness**, not a medicine-library expansion: confirm the target Ghana STG edition and obtain a named pharmacist reviewer; reconcile the conceptual content spec with the JSON schemas; choose a versioned encounter interface linking dialogue facts, CASC clinical states, dispensing requests and learning evidence; then add only a narrowly scoped, source-checked, review-gated data slice. In parallel, make the existing clinical/dispensing/assessment components executable in the target Godot runtime and verify one safe community-pharmacy pathway end-to-end before broadening content.
