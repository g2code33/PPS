# PROMPT 16 production report — Learning Modes, Scenario Management & Student Assessment

Date: 2026-12-06. Branch: `arena/e4d6821e-pps`. Status: **framework complete and tested; stop reached.**

## Deliverables vs brief

| § | Requirement | Delivered |
| --- | --- | --- |
| 1 | Inspect existing systems; integrate, do not rebuild | Done — P13 dialogue summary fields, P14 dispensing `finish()` output, P15 clinical engine/verdict evidence, P15 `CLINICAL_CONTENT_SPEC` §6 scoring model; nothing outside the learning layer was modified (git status shows only new files under `data/learning/`, `tools/learning/`, `scripts/learning/`, `tests/learning_assessment_test.gd`, docs and the README index rows) |
| 2 | Two learning modes | `modes.json` + `scenario_engine.py`: Guided Learning (step instructions, contextual explanations, hints with per-level allowance, demonstrations, immediate post-decision feedback) vs Independent Practice (zero hints, realistic encounters, independent reasoning, complete workflow, end-of-encounter evaluation). Modes differ only in scaffolding; evidence and scoring are identical |
| 3 | Progressive difficulty, configurable competency levels, never hardcoded academic level | `levels.json` — foundation/intermediate/advanced profiles with six difficulty axes (case complexity, patient communication, clinical information, medicine selection, workflow requirements, expected independence) + Guided hint allowance 6/3/1; academic levels only in `maps_to_academic_levels` for reporting |
| 4 | Scenario engine, reusable scenarios | `scenarios/*.json` + `learning_scenario.schema.json`: scenario ID, title, learning objectives, student level, patient profile, starting conditions, tasks, expected decisions, clinical reference data, evaluation criteria, completion conditions — requirements matched 1:1; 6 sample cases bundled |
| 5 | Ten assessment areas | All ten: information gathering, communication, clinical reasoning, medicine knowledge, prescription assessment, dispensing accuracy, counselling, referral decisions, professional behaviour, patient safety (`competency_scores()` + rubric WF mapping) |
| 6 | Transparent scoring; correct/safe/complete/reasoning rewarded; unsafe/red-flag/dispensing/counselling failures penalised; critical safety errors separate | `pp_wf_rubric_v1` — 13 criteria, explicit `met/partial/unmet`, §6.2 normalisation (not-checked/not-applicable excluded), weights sum 100; §6.3 safety gate: any critical failure caps at **50** with dedicated notice; ordinary mistakes never trigger the gate (tested both ways) |
| 7 | Feedback: correct, missed, why, correct approach, references, improvement areas | `build_feedback()` — did_well / missed (with why_it_matters, correct_approach, `ref_*` references, partial flag) / not_checked / safety_issue / weak_criteria / improvement_areas (<70 competency); coaching language test-enforced; never shames |
| 8 | Progress tracking: completed scenarios, scores, competency, repeated errors, improvement, milestones; reliable and privacy-conscious | `progress_store.py` — atomic save (tmp + fsync + replace), `.bak` preservation, corruption-never-overwritten, 200-attempt cap, schema-validated; pseudonymous `stu_*` ids, ≤32-char nickname, no PII fields possible; `repeated_errors`, `competency_trend`, `average_score`, 8 recognition milestones; persisted via `progress.schema.json` |
| 9 | Test both modes, difficulty settings, scoring, scenario branching, persistence | `test_learning.py` — 163 checks, all passing; full real-engine branch: clean proceed pathway → 100; supply on non-supply pathway → cap 50 via WF-10; referral decision credited; WF-09 not_checked |
| 10 | Scenario engine, assessment engine, sample cases, progression system, docs, tests | All present — see "What exists" in `docs/technical/LEARNING_MODES_AND_ASSESSMENT.md` |
| 11 | No accreditation claims; don't modify unrelated systems; stop after framework functional | Standing constraints honoured — see restrictions below |

## Test and validation results (real output, 2026-12-06)

```
validate_learning.py: 0 error(s), 0 warning(s)
test_learning.py:     PASS (163 checks, 0 failures) — incl. 10 validator mutations
validate_clinical.py: 0 error(s), 0 warning(s)          test_clinical.py:   PASS (372 checks)
validate_dispensing:  PASS (0 error(s))                 test_dispensing.py: PASS (178 checks)
validate_scenarios:   PASS (0 error(s))                 test_dialogue.py:   PASS (170 checks)
validate_medicine:    PASS (0 error(s))                 test_medicine_data: PASS (0 failure(s))
validate_interaction: PASS (0 error(s))                 validate_assets.py: historical 2026-12-06 PASS (0 errors, 220 warnings); current 2026-12-20 baseline: 0 errors, 289 warnings
check_gdscript_refs:  PASS; check_assembly: PASS (550 interpenetration pairs)
gdlint:               assessment_gate.gd + learning_assessment_test.gd clean
```

Full sweep was re-run on this branch before commit; results are recorded in
`docs/production/LEARNING_VALIDATION.json`.

## Two engine defects found and fixed by writing the tests

1. **`rule_dispensing_complete` would have capped every honest run at 50.** The dispensing
   engine logs `check_not_run` audit entries when a check cannot be performed (missing or
   unreviewed evidence — e.g. the paracetamol record is not clinically reviewed). The assessment
   engine treated any `kind: "error"` audit entry as student fault. Fixed: `check_not_run`
   entries are surfaced in the WF-10 detail as evidence gaps but excluded from judgement;
   genuine errors (wrong label, final-check failure, counselling missed) still fail WF-10 and
   trigger the gate.
2. **`progress_store._validate` leaked stale validator diagnostics.** Module-level error
   accumulation meant an error from a previous validation could be raised against a clean record.
   Fixed: slice diagnostics to this call and always restore the error list.

## Explicitly not claimed

- **No educational accreditation, university approval, professional qualification or certification**
  is offered or implied — in the rubric, milestones, docs or feedback text. Milestones recognise
  practice ("five encounters without a safety issue"), they confer nothing.
- No clinical claim in this package has been reviewed by a named clinician; every learning file
  carries `needs_review: true` and (where applicable) `reviewed_by: null`.
- The learning package cites clinical references; it does not add, strengthen or re-grade them
  (Ghana STG remains `toc_verified`; chest-pain/ACS and thunderclap rules remain as graded in P15).
- No dosing guidance exists anywhere in the package; WF-09 remains `not_checked` and is surfaced
  as such rather than silently scored.
- The simulation does not diagnose, prescribe, dispense or triage, and is not a healthcare service.
- GDScript (`scripts/learning/assessment_gate.gd`, `tests/learning_assessment_test.gd`) is
  lint-only. No Godot binary exists; nothing under `scripts/` has executed. The Python engines
  are the reference implementation.
- Persisted progress is local-file only: pseudonymous, no accounts, no server, no telemetry.

## Known gaps for later phases

- No runtime/UI binding — no Godot scene consumes the learning data yet; assessment is not visible in-game.
- No difficulty progression *within* a scenario; selection is per-level only.
- A named clinical reviewer remains the blocking requirement for any reviewed-content claim.
- Dialogue wiring for `lern_hypertension_independent_intermediate`,
  `lern_severe_child_guided_advanced` and `lern_chest_pain_independent_advanced` binds clinical
  records directly (no dialogue records exist for those cases); when dialogue exists, the
  scenarios can wrap it without schema changes.
