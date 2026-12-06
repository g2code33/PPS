# P15 — Clinical Assessment, Reasoning & Patient Counselling

**Status:** foundation implemented and tested (Python reference). GDScript mirror is lint-only.
**Not:** a diagnostic service, a triage service, a prescribing service, or a clinical decision support
system. Every student-facing outcome is educational feedback, never a clinical verdict.

## What exists

```
data/clinical/
  schema/clinical_scenario.schema.json      scenario contract (additionalProperties: false)
  schema/counselling.schema.json            per-medicine 10-section counselling contract
  schema/reference_register.schema.json     the register every claim resolves against
  schema/red_flags.schema.json              deterministic screening rule contract
  schema/measurement_protocol.schema.json   measurement technique checklist contract
  reference_register.json                    9 entries, each with verification_status + note
  red_flags.json                             17 rules, every one sourced and needs_review
  measurement_protocols.json                 BP, axillary temperature, weight, height
  scenarios/casc_*.json                      6 scenarios (2 foundation / 2 intermediate / 2 advanced)
  counselling/completeness.json              the 10-section checklist (cc_standard_10)
  counselling/paracetamol_500_tablet.json    source-checked where a source exists
  counselling/oral_rehydration_salts_sachet.json

tools/clinical/
  clinical_engine.py       reference implementation (loading, red flags, reasoning, outcome gate)
  validate_clinical.py     schema + cross-record integrity validator (exit 0 iff clean)
  test_clinical.py         372 checks

scripts/clinical/clinical_reasoning.gd   lint-only mirror of the red-flag engine
tests/clinical_reasoning_test.gd         lint-only mirror tests
```

## The reasoning model (WHAT → WHERE → WHY → HOW → DT)

Each stage carries an `accepted_elements` rubric: id, label, lowercase `match_terms`
(case-insensitive substring matching, mirroring the dialogue engine's approach), and a
`required` flag. `evaluate_reasoning()` reports per-stage coverage — which elements a student's
free text demonstrates, which are missing — and **computes no score**. Memorised keywords do not
complete a stage; a student who writes "paracetamol" at WHAT has demonstrated no assessment, and
the feedback says so by name.

| Stage | Question | What it rewards |
| --- | --- | --- |
| WHAT | What does the patient have? | Symptoms/signs identified, absent signs noted |
| WHERE | Which system/organ? | Anatomical localisation |
| WHY | The physiological/biochemical disturbance | Mechanism of the process |
| HOW | The reasoning to the conclusion | Judgment incl. exclusion of red flags first |
| DT | Which tests/measurements are relevant | Appropriate selectivity incl. "none needed" and "nothing delays emergency care" |

## The outcome safety gate

`assess_outcome()` combines the scenario's `appropriate_outcomes`/`unsafe_outcomes` with
red-flag results. Rules:

1. Any supply-type action (`supply_with_counselling`, `home_care_with_safety_netting`) paired with
   an untreated `urgent_referral`-or-worse red flag → **unsafe**, feedback = `on_unsafe`.
2. A proposed action equal to the urgency the flags demand (e.g. `emergency_referral` against
   `rf_chest_pain_acs`) → **appropriate**, feedback = `on_referral` where authored.
3. Otherwise the scenario's accepted/unsafe outcome tables decide.
4. Feedback, never a grade: the gate explains the reasoning, mirroring the WF rubric philosophy
   in `CLINICAL_CONTENT_SPEC.md` §6 (reasoning rewarded, memorised answers not).

## Evidence policy (requirement §8)

Every clinical statement in every data file is graded:

- **`source_checked`** — the source document was read (IMCI chart booklet, IMCI fever module,
  WHO 2021 hypertension guideline, WHO/PAHO HEARTS BP guide, AHA 2019 BP statement, the two
  stocked-medicine records' cited sources).
- **`toc_verified`** — only the source's existence and section/page range were confirmed
  (Ghana STG 7th ed. 2017, via its published table of contents). **Its clinical content was NOT
  read.** Anything citing the STG at this grade must be re-checked against the chapter before
  being taught as guidance.
- **`illustrative`** — explicit teaching assumptions (scenario colour, physiological mechanisms
  not sourced in this session, refusal-to-guess statements). Never clinical guidance.

Nothing in this package is clinically reviewed. Every record carries `needs_review: true` and
`verification.reviewed_by: null`. The standing gate stands: named pharmacist/clinician + date
required before any of this may be described as reviewed.

## Equipment binding (requirement §4)

Readings are authored scenario data surfaced through existing interactive objects — the equipment
never invents a value (`equipment.gd` design rule). Bindings used:

| equipment_id | Clinical role |
| --- | --- |
| `IX_BP_MONITOR` | Resting + repeat BP in the hypertension case; deliberately **not** measured in the chest-pain case |
| `IX_ITEM_THERMOMETER` | Axillary temperature (fever threshold 37.5 °C, IMCI) |
| `IX_WEIGHING_SCALE` | Child weight (ORS case baseline) |
| `IX_STADIOMETER` | Adult/adolescent height (protocol bundled; not yet scenario-bound) |
| `IX_CONSULT_COMPUTER` | Reference terminal / timeline log in emergencies |

BP technique checklist (`mp_bp_adult`) encodes the WHO/PAHO HEARTS + AHA positioning and error
model: 5-min rest, bare arm, cuff at heart level, bladder 75–100% of arm circumference, feet
flat, legs uncrossed, back supported, no talking, empty bladder, ≥30 min without caffeine/smoking.

## Referral discipline (requirement §6)

Four of six scenarios have referral-type appropriate outcomes; two support supply with complete
counselling:

| Scenario | Level | Appropriate outcome |
| --- | --- | --- |
| casc_headache_adult | foundation | supply paracetamol + full counselling |
| casc_diarrhoea_child_ors | foundation | supply ORS + Plan A teaching |
| casc_hypertension_review_adult | intermediate | `contact_prescriber` (pharmacist cannot titrate) |
| casc_cough_child_fast_breathing | intermediate | `refer_for_review` (RR 44/min, age 24 months, IMCI ≥40) |
| casc_severe_danger_signs_child | advanced | `urgent_referral` (chest indrawing + lethargy, IMCI severe) |
| casc_adult_chest_pain_emergency | advanced | `emergency_referral` (possible ACS, nothing delays the call) |

Each carries `feedback.on_referral`/`on_appropriate`/`on_unsafe` explaining the reasoning.

## Progressive difficulty (requirement §7)

Difficulty escalates by **breadth and subtlety**, never by withheld information:

- foundation: single-finding cases, explicit red-flag screen taught;
- intermediate: threshold discipline (age bands for fast breathing), technique verification before
  acting on a reading, adherence gap in a comorbid patient;
- advanced: multiple concurrent severe findings, emergency tempo where routine steps are harmful,
  pre-referral actions.

Essential history and examination answers are disclosed freely on asking — no scenario gates
clinical facts behind willingness or persistence mechanics. (The dialogue engine's existing
`scn_cough_adult` deflection pattern remains, and is legitimate, because persistence is taught
there — it is not used to withhold red-flag answers here.)

## What is deliberately not here

- No scoring, grading, points, or XP — the WF-rubric architecture in the content spec remains a
  separate, unbuilt assessment layer.
- No dosing guidance for paracetamol or any medicine — dose rules stay empty until a named
  pharmacist signs them (`CLINICAL_CONTENT_SPEC.md` §2.2).
- No stridor/RR device integration beyond authored checks — IMCI counts are observational.
- Ghana STG content beyond its table of contents has not been read; no claim is attributed to it
  as verified treatment advice.

## Verification status of this document

Test counts and validator results quoted in the production report are real tool output.
All GDScript claims are lint-only; nothing under `scripts/` has executed.
