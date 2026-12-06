# PROMPT 15 production report — Clinical Assessment, Reasoning & Patient Counselling

Date: 2026-12-06. Branch: `arena/e4d6821e-pps`. Status: **foundation complete and tested; stop reached.**

## Deliverables vs brief

| § | Requirement | Delivered |
| --- | --- | --- |
| 1 | Inspect patient system, dialogue engine, medicine DB, dispensing workflow, assessment architecture | Done — see session notes; key constraints honoured (equipment never fabricates values; clinical facts in `data/` with sources; no scripts carry clinical claims) |
| 2 | Clinical assessment: complaints, histories, red flags, risk factors, measurements, differentials, referrals | `data/clinical/scenarios/*.json` — every scenario carries presenting complaint, symptom/medical/medication/allergy history, risk factors, red-flag screen, graded differentials, measurements |
| 3 | WHAT/WHERE/WHY/HOW/DT rewarding reasoning | `reasoning` blocks in all 6 scenarios + `evaluate_reasoning()` (element coverage, **no score**) + tests proving memorised keywords fail and competent free text passes |
| 4 | 3D equipment binding | `equipment_bindings` per scenario; protocols for BP (IX_BP_MONITOR), axillary temperature (IX_ITEM_THERMOMETER), weight (IX_WEIGHING_SCALE), height (IX_STADIOMETER) |
| 5 | Ten-section counselling, evidence-checked | `completeness.json` (cc_standard_10) + full records for `paracetamol_500_tablet` and `oral_rehydration_salts_sachet`; demo placeholders excluded and validator-enforced |
| 6 | Referral-correct scenarios with feedback | 4 of 6 scenarios carry referral-type appropriate outcomes; `feedback.on_referral/on_unsafe/on_appropriate` on every scenario |
| 7 | Progressive difficulty, no unfair gating | 2/2/2 foundation/intermediate/advanced; audit test asserts every history statement is graded+sourced and nothing is marked withheld; difficulty from breadth (age-band thresholds, technique verification, emergency tempo) |
| 8 | Sources + review status; verified vs illustrative | `reference_register.json` — 9 entries with `verification_status` (7 `source_checked`, 2 `toc_verified`); every claim graded; Ghana STG honestly marked toc_verified with "content not read" note; `needs_review: true` + `reviewed_by: null` everywhere |
| 9 | Test red flags, referral decisions, measurements, counselling completeness, incorrect decisions | `test_clinical.py` — 372 checks, all passing |
| 10 | Schemas, assessment logic, counselling content, reference register, test cases | All present (see "What exists" in `docs/technical/CLINICAL_PRACTICE_FOUNDATION.md`) |
| 11 | No unverified claims; not a real service; stop at foundation | Standing constraints honoured — see restrictions below |

## Test and validation results (real output)

```
validate_clinical.py: 0 error(s), 0 warning(s)
test_clinical.py:     PASS (372 checks, 0 failures)
gdlint:               clinical_reasoning.gd + clinical_reasoning_test.gd clean
check_gdscript_refs:  PASS (32 scripts)
check_assembly:       PASS (550 interpenetration pairs)
```

Full sweep across the pre-existing suite is re-run before commit; results are appended in the
commit message and `docs/production/CLINICAL_VALIDATION.json`.

## Verified clinical content (read in full this session, 2026-12-06)

- WHO IMCI Chart Booklet (March 2014): general danger signs and their urgent-referral mandate;
  chest indrawing and stridor-in-calm-child as severe classifications; cough >14 days referral.
- WHO/UNICEF IMCI fever module: fever = axillary ≥37.5 °C; young-infant fever = urgent referral.
- IMCI fast-breathing thresholds (≥50/min at 2–12 months; ≥40/min at 12 months–5 years),
  corroborated by the fetched chart booklet and the peer-reviewed Dhaka validation study cited in
  session notes; pinned as validator regression values (`rf_imci_fast_breathing_*`).
- WHO Guideline for pharmacological treatment of hypertension in adults (2021): ≥140/90 confirmed
  threshold; 130–139 with CVD; target <140/90 (<130 with CVD); ≥160/100 act without delay.
- WHO/PAHO HEARTS BP measurement guide + AHA scientific statement (2019): HEARTS prep/positioning
  and error magnitudes; AHA bladder sizing (75–100% arm circumference; width 37–50%).
- Medicine DB records (`paracetamol_500_tablet`, `oral_rehydration_salts_sachet`): indications,
  paracetamol combination-product warning and uncommon-adverse-effects wording, ORS
  reconstitution principle — all `source_checked`, none reviewed.

## Verified as existing only (NOT read at chapter level)

- Ghana Standard Treatment Guidelines, 7th ed. (2017): full table of contents fetched; chapter
  existence and page ranges verified (chest pain §41 pp.113–115; hypertension §51 pp.146–151;
  asthma §60 pp.175–180; headache §65 pp.193–196; diarrhoea §1 pp.11–18; fever §182 pp.468–471;
  malaria §186–190 pp.482–494). **No clinical claim is attributed to the STG as verified content.**

## Explicitly not claimed

- No dosing guidance exists anywhere in this package; dose rules remain empty repository-wide.
- No statement here has been reviewed by a clinician; `needs_review: true` and
  `reviewed_by: null` are load-bearing in every file.
- The chest-pain and headache red-flag patterns rest on `toc_verified` STG citations plus
  general teaching simplification, and are marked as such; they are negative-predictive teaching
  prompts, not diagnostic criteria.
- GDScript (`scripts/clinical/clinical_reasoning.gd`, `tests/clinical_reasoning_test.gd`) is
  lint-only. No Godot binary exists; nothing under `scripts/` has executed.
- The simulation does not diagnose, prescribe, dispense or triage. Outcomes are educational
  feedback with an explicit unsafe-decision pathway.

## Known gaps for later phases

- No dialogue wiring for the four `patient_scenario_id: null` scenarios (dialogue records do not
  exist for them; authoring dialogue would require the same verification discipline).
- `IX_STADIOMETER` protocol bundled but not scenario-bound; height is measured, not yet needed.
- No stridor/wheeze discrimination beyond the IMCI referral prompts.
- Ghana STG chapter content (e.g. §41 chest pain) should be read and re-graded before any
  student-facing rendering of these scenarios outside this simulation.
- A named clinical reviewer remains the blocking requirement for any "clinically reviewed" claim
  (`CLINICAL_CONTENT_SPEC.md` §9, open decision).
