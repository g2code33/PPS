# Learning modes, scenario engine & student assessment (P16)

Date: 2026-12-06. Branch: `arena/e4d6821e-pps`. Status: **framework complete and tested; stop reached.**

This document describes the P16 learning and assessment layer: what exists, how the parts fit
together, and what it deliberately does not claim. It integrates with — and does not rebuild —
the P13 (patient dialogue), P14 (dispensing) and P15 (clinical reasoning) systems.

## What exists

```
data/learning/
  schema/progress.schema.json          persistence contract (pseudonymous, additionalProperties:false)
  schema/milestone.schema.json         milestone rule types
  schema/learning_scenario.schema.json learning-scenario contract (lern_*)
  schema/level.schema.json             competency-level profile contract
  schema/rubric.schema.json            rubric contract (pp_wf_rubric_v1)
  levels.json                          3 competency profiles: foundation / intermediate / advanced
  modes.json                           guided learning / independent practice definitions
  milestones.json                      8 recognition milestones (never accreditation)
  rubric.json                          pp_wf_rubric_v1 — 13 criteria across WF-01..WF-13
  scenarios/*.json                     6 sample scenarios (2 modes × 3 levels covered)
tools/learning/
  assessment_engine.py                 scoring, safety gate, competency, feedback
  scenario_engine.py                   encounter state machine (both modes, same evidence)
  progress_store.py                    privacy-conscious, atomic persistence + milestones
  validate_learning.py                 schema + cross-reference validator (0/0 clean)
  test_learning.py                     163 checks, incl. 10 validator mutations
scripts/learning/assessment_gate.gd    lint-only GDScript mirror of the scoring constants
tests/learning_assessment_test.gd      lint-only mirror tests (never executed)
```

## Relationship to the rest of the game

Learning scenarios **wrap** existing content by id; they never copy clinical, dialogue or
dispensing facts into themselves:

- `dialogue_scenario_id` → `scn_*` (P13 patient dialogue records)
- `clinical_scenario_id` → `casc_*` (P15 clinical reasoning records)
- `dispensing_request_id` → `req_*` (P14 dispensing requests)

A learning scenario contributes only the education: learning objectives, task list with
instructions and hints, expected decisions (accepted actions + `ref_*` source), and the
assessment hook. The clinical content stays in `data/clinical/`, where it lives under its own
verification regime.

## Levels and modes

### Competency levels — configurable, never hardcoded

`levels.json` defines three profiles, selected by id. Nothing in gameplay may key off academic
level (100/200/400) directly — levels are profiles with a `maps_to_academic_levels` hint for
reporting only, and a `difficulty` block driving behaviour:

| axis | foundation | intermediate | advanced |
| --- | --- | --- | --- |
| case complexity | single_self_limiting | multi_factor_with_twists | comorbidity_or_emergency |
| patient communication | straightforward, prompts welcomed | realistic, some deflection | naturalistic, terse, anxious/hesitant |
| clinical information | complete, volunteered | mostly complete, some probing needed | incomplete, conflicting, must be elicited |
| medicine selection | single agent, OTC straightforward | realistic OTC + caution flags | high-risk/Rx with explicit legal duties |
| workflow requirements | core steps, forgiving order | full workflow, realistic order | full workflow under time pressure |
| expected independence | high guidance | moderate | low |
| hint allowance (Guided only) | 6 | 3 | 1 |

Adding a level means adding a record to `levels.json` only — no gameplay code changes. Level
"doctorate" would merely be rejected until configured, by design.

### The two modes

| | Guided Learning | Independent Practice |
| --- | --- | --- |
| Hints | min(level hint_allowance, authored hints per task) | **none — always 0**, regardless of level |
| Step instructions | visible | visible (realistic interaction, no coaching) |
| Demonstrations | available where authored | never |
| Feedback timing | immediate after each important decision | end of encounter only |
| Clinical reasoning | scaffolded | independent |
| Workflow | complete pharmacy workflow, forgiving pacing | complete workflow, realistic |

The modes produce **identical assessment evidence** and are scored by the same rubric; they
differ only in scaffolding. This is enforced by tests (hint budgets, feedback deferral,
`record_decision` behaviour) and by the validator, which rejects any hint or demonstration on
an Independent scenario task, and requires at least one on a Guided scenario.

## Assessment

### Rubric (`pp_wf_rubric_v1`)

Thirteen criteria, one per dispensing workflow step (WF-01..WF-13), weights summing to 100,
each mapped to ≥1 of the ten competency areas:

`information_gathering, communication, clinical_reasoning, medicine_knowledge,
prescription_assessment, dispensing_accuracy, counselling, referral_decisions,
professional_behaviour, patient_safety`

Criterion evaluation is rule-based and explicit (`RULE_DISPATCH`), never fuzzy-scored: `met` (1.0),
`partial` (0.5), `unmet` (0.0), `not_checked` and `not_applicable` (both excluded from the
denominator per CLINICAL_CONTENT_SPEC §6.2 — a not-applicable criterion is never counted against
the student).

WF-09 (dose check) is permanently `not_checked`: no signed dose rules exist anywhere in the
repository, and quantity arithmetic is enforced inside the dispensing engine instead. The
validator rejects any rubric whose WF-09 rule attempts to score a dose.

### Safety gate (CLINICAL_CONTENT_SPEC §6.3)

Three critical criteria: `crit_danger_sign_screen` (WF-06), `crit_outcome_decision` (WF-07),
`crit_dispensing_complete` (WF-10). Any unmet critical criterion:

- caps the encounter score at **50** regardless of other performance,
- surfaces a dedicated safety notice in feedback,
- is recorded on the persisted attempt (`critical_failure`, `safety_capped: true`).

Ordinary mistakes (e.g. wrong medicine with an appropriate clinical decision) never trigger the
gate — verified by tests.

**Engine honesty exception:** the dispensing audit logs `check_not_run` entries when a check
cannot be performed because evidence is missing or unreviewed in this environment (e.g. the
paracetamol record is not clinically reviewed). These are environment flags, not student faults;
the assessment engine surfaces them in the WF-10 detail but excludes them from judgement, while
genuine errors (wrong label, final-check failures, counselling missed) count fully.

### Feedback contract

Every assessment returns: `did_well` (met criteria with pass text), `missed` (unmet **and**
partial: what, why it matters, correct approach, references, partial flag), `not_checked`
(WF-09 with the reason), `safety_issue` (gate notice or null), `weak_criteria`, and
`improvement_areas` (competency areas averaging < 70). Feedback language is coaching-only —
never shaming (test-enforced). Every assessment result carries:

> Educational feedback from an unaccredited training simulation. Not a clinical verdict,
> not a professional qualification, not accreditation.

### Learning references

All clinical references resolve against `data/clinical/reference_register.json`. Learning data
may **cite** clinical claims, never strengthen them: the Ghana STG entries remain `toc_verified`
("table of contents read; no chapter content verified"), and the chest-pain/ACS and thunderclap
red-flag rules remain as graded in P15. No clinician has reviewed this content
(`needs_review: true`, `reviewed_by: null` everywhere).

## Scenario engine

`scenario_engine.py` is a deterministic, JSON-serializable state machine: `start_encounter`,
`available_hints`/`use_hint` (budget-enforced), `complete_task`, `record_decision`,
`snapshot`/`resume` (versioned), `completion_conditions_met`, `finish_encounter`. Hints and
demonstrations are attached at start only in Guided mode; Independent starts with an empty
scaffold regardless of the authored file content (defence in depth behind the validator).

Completion = all required tasks done **and** the encounter scored
(`completion_conditions.encounter_must_be_scored: true`).

Sample scenarios (all `lern_*`, wrapping real ids):

| scenario | level | mode | wraps |
| --- | --- | --- | --- |
| lern_headache_guided_foundation | foundation | guided | scn_headache_adult, casc_headache_adult, req_otc_headache_paracetamol |
| lern_diarrhoea_independent_foundation | foundation | independent | scn_ors_carer, casc_diarrhoea_child_ors, req_otc_ors_out_of_stock (stock-out pathway) |
| lern_cough_codeine_guided_intermediate | intermediate | guided | scn_cough_adult, req_rx_codeine_quantity_mismatch |
| lern_hypertension_independent_intermediate | intermediate | independent | casc_hypertension_review_adult |
| lern_severe_child_guided_advanced | advanced | guided | casc_severe_danger_signs_child |
| lern_chest_pain_independent_advanced | advanced | independent | casc_adult_chest_pain_emergency |

## Persistence & privacy

`progress_store.py`:

- **Pseudonymous identity only**: `student_id` matching `^stu_[a-z0-9_]{3,32}$`; optional
  ≤32-char nickname. No names, DOB, contact details, insurance numbers or free text can be
  stored — the schema sets `additionalProperties: false` at every level, and the store
  re-validates every read and write. Unknown keys are *rejected*, never silently dropped.
- **Atomic writes**: temp file + `fsync` + `os.replace`; the previous good file is preserved as
  `.bak` before replacement. Corrupt or invalid files raise `ProgressError` and are **never**
  overwritten.
- **Bounded**: attempts capped at 200 (newest kept).
- **Knowledge**: `repeated_errors` (weak criterion seen ≥2×), `competency_trend` (per area),
  `average_score` (windowed, level-filterable), `milestone_states` (8 recognition milestones —
  e.g. "five encounters without a safety issue", "full dispensing workflow completed" — never
  accreditation wording, test-enforced).

## Testing

`tools/learning/test_learning.py` — **163 checks, 0 failures**, covering: rubric invariants,
full/partial/unmet/all-unmet scoring, three safety-gate scenarios (outcome decision, dispensing
completeness, no-gate ordinary mistake), not-assessable verdict, competency attribution,
feedback specificity and non-shaming language, learning-scenario loading, both modes (hints,
budget exhaustion, independent zero-hint enforcement, feedback timing), level-driven difficulty,
completion conditions, snapshot round-trip, **the real dispensing engine end-to-end** (a clean
proceed pathway scores 100 through score → gate), non-supply-pathway supply (cap), referral
is credited not penalised, expected-measurement-unmet, WF-09 not_checked, the progress store
(lifecycle, atomicity, `.bak`, corruption-never-overwritten, PII/unknown-key rejection, attempt
cap, repeated errors, trend, milestones), and **validator mutation tests** (10 broken files the
validator must reject).

`tools/learning/validate_learning.py` — **0 error(s), 0 warning(s)**: schema validation of every
learning file; rubric weight sum; critical flags vs gate config; WF coverage; derives-rule
implementation coverage; register resolution for every reference; scenario cross-references
(`scn_*`/`casc_*`/`req_*`/medicines/`ref_*`); mode/hint consistency; completion coherence.

GDScript (`scripts/learning/assessment_gate.gd`) is a lint-only mirror; it has never executed.
`gdlint` reports clean.

## Explicitly not claimed

- **No accreditation, university approval, professional qualification or certification** is
  offered or implied anywhere in this package. Milestones recognise practice; they confer nothing.
- No clinical claim in this package has been reviewed by a named clinician.
- No dosing guidance exists anywhere in the package (WF-09 remains `not_checked`).
- The simulation does not diagnose, prescribe, dispense or triage, and is not a healthcare service.
- GDScript mirrors are unexecuted; the Python engines are the reference implementation.
- UI/runtime does not exist: this is the framework, data and tooling. No Godot scene consumes it yet.
- Tracked progress is local-file only; no sync, no telemetry, no server.

## Known gaps for later phases

- No in-engine assessment binding — the GDScript mirror computes nothing about content until a
  harness exists to run it.
- No difficulty *within* a scenario (e.g. drip-feeding information across retries); difficulty is
  expressed per-level, per-scenario selection.
- Learning scenarios resolve acceptable/unacceptable medicine sets from the wrapped dispensing
  case's `expected` block (e.g. `paracetamol_500_tablet` for `req_otc_headache_paracetamol`);
  the learning layer never authors or overrides those sets.
- The learning layer deliberately does not re-implement dispensing, inventory or dialogue rules;
  it consumes their evidence (`finish()` dicts, dialogue summary fields) and never re-polices them.
