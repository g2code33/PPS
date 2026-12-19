# PPS clinical review register

**Status:** Open — no clinical sign-off has been fabricated.

This register is an evidence and handoff artifact for Milestone 0. Machine validation confirms that the records are structurally loadable and contain the project-required safety/disclaimer fields where applicable. It does **not** establish clinical correctness, Ghana regulatory suitability, dosing approval, or permission to release. A qualified reviewer must complete the blank fields and record acceptance or rejection per item.

## Review fields

| Field | Meaning |
|---|---|
| Machine validation | Result from repository validators/static checks only |
| `needs_review` | Source-data flag; remains true until a qualified reviewer signs off |
| Outstanding concerns | Questions requiring human clinical/legal review |
| Reviewer / date / decision | Intentionally blank until an authorised reviewer completes review |

## Patient scenarios

| Record | Machine validation | `needs_review` | Outstanding concerns | Reviewer | Date | Decision / signature |
|---|---|---:|---|---|---|---|
| `scn_antibiotic_request_adult.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm antibiotic stewardship wording, referral thresholds, prescription/legal assumptions, and Ghana practice applicability |  |  |  |
| `scn_cough_adult.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm red-flag screening, self-care boundaries, referral language, and counselling accuracy |  |  |  |
| `scn_expired_stock_adult.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm expired-stock quarantine/disposal procedure, patient communication, and operational/legal wording |  |  |  |
| `scn_headache_adult.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm differential/red-flag prompts, OTC suitability, contraindication prompts, and referral criteria |  |  |  |
| `scn_incomplete_rx_adult.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm incomplete-prescription handling, prescriber clarification, supply restrictions, and documentation expectations |  |  |  |
| `scn_ors_carer.json` | Loaded by patient/scenario validators; schema and safety fields machine-checked | true | Confirm dehydration red flags, age/weight assumptions, preparation counselling, and escalation language |  |  |  |

## Medicine records

| Record | Machine validation | `needs_review` | Outstanding concerns | Reviewer | Date | Decision / signature |
|---|---|---:|---|---|---|---|
| `demo_placeholder_capsule.json` | Loaded by medicine validator; schema and provenance fields machine-checked | true | Placeholder content must not be interpreted as a real medicine; confirm safe display and training-only labelling |  |  |  |
| `demo_placeholder_syrup.json` | Loaded by medicine validator; schema and provenance fields machine-checked | true | Placeholder content must not be interpreted as a real medicine; confirm safe display and training-only labelling |  |  |  |
| `demo_placeholder_tablet.json` | Loaded by medicine validator; schema and provenance fields machine-checked | true | Placeholder content must not be interpreted as a real medicine; confirm safe display and training-only labelling |  |  |  |
| `oral_rehydration_salts_sachet.json` | Loaded by medicine validator; schema and provenance fields machine-checked | true | Confirm formulation, preparation instructions, age/use boundaries, storage, and source currency |  |  |  |
| `paracetamol_500_tablet.json` | Loaded by medicine validator; schema and provenance fields machine-checked | true | Confirm strength, adult-use boundaries, maximum-dose wording, contraindications, interactions, and Ghana source currency |  |  |  |

## Required completion gate

Before any release or clinical-learning claim, reviewers must complete each row and attach evidence for the rubric, counselling lines, scenario outcomes, medicine data, and legal/regulatory assumptions. Until then, `needs_review: true` remains the authoritative status and the project remains **not clinically approved**.
