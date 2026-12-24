# PROMPT 14 — Community Pharmacy Dispensing Workflow

## Production report

**Phase status: the workflow is functional and tested in its reference
implementation; nothing has been run in Godot.**

That sentence is the whole report in miniature. The rules engine, the sixteen-step
phase machine, the label builder and the audit trail are implemented twice — once in
executable Python and once in GDScript — and the Python side is executed and green.
There is no Godot binary in this build environment, so `scripts/dispensing/*.gd` and
`scripts/ui/dispensing_*.gd` have **never run**, and nothing here claims otherwise.

> **Educational simulation only.** Not a pharmacy system, not a substitute for
> professional supervision, and passing a case is not evidence of competence or of
> legal compliance. Every patient, prescriber and prescription is fictional. Legal
> content is quoted from named Ghanaian sources and has **not** been reviewed by a
> lawyer.

---

## 1. Deliverables against the brief

| # | Requirement | Delivered | Evidence |
| --- | --- | --- | --- |
| 1 | Inspect existing systems; no duplicate medicine DB, inventory manager or dialogue engine | The engine reads `MedicineDatabase`, `InventoryService` and the P13 patient system; it owns no medicine records and writes no stock. A test greps the project for a second `records`/`batches` store and fails if one appears | `tests/dispensing_test.gd::_test_no_duplicate_services` (written, not run); `tools/dispensing/*.py` import the existing loaders |
| 2 | The sixteen steps, with different pathways per case | `STEPS` in both implementations, `DS-02`…`DS-16`; DS-08 sets `STOPPED` on any non-proceed outcome, and `OUTCOME_PATH` maps each outcome to dispense / query / alternative / refer / decline | `test_dispensing.py` — full pathway completes, 15 steps; decline stops at DS-08 |
| 3 | Prescription assessment: patient details, identity, strength, form, route, dose, frequency, duration, quantity, allergies, contraindications, interactions **where verified data exists**, validity **where relevant** | `_check_legality` (§103(1)(a)–(e) + §103(2)), `_check_clinical`, `_check_dispensing_requirements`, `quantity_matches_course` | 6/6 cases match their expected outcome; each validity particular has its own finding id |
| 4 | Six decision outcomes | `OUTCOMES`, `CATEGORY_OUTCOME`; five reachable from shipped cases, `refer` reachable by rule and asserted as such | `test_all_six_outcomes_reachable` |
| 5 | Labels from structured fields, visually distinct from a prescription | `Label` / `render_label` with 9 required fields, 3 prohibited fields, and two disclaimer lines printed on its face | `test_label_rejects_prohibited_fields` |
| 6 | Case-specific counselling requirements | `expected.counselling_points` per case, checked against the medicine record's own counselling text; a missed point is an audit entry | `test_counselling_gap_recorded` |
| 7 | Audit trail of actions, decisions, stock changes, errors | `entries`, append-only, sequenced, with kinds `step`/`decision`/`stock`/`error`/`label`/`counselling` | contiguity and kind-coverage asserted |
| 8 | Tests: normal, incomplete, unavailable, expired, wrong quantity, clinically inappropriate | Six records, one per failure mode plus a control, each in its own scenario | `test_dispensing.py` PASS (178 checks) |
| 9 | Workflow engine, scenarios, audit records, validation tests, documentation | All five, plus the counter UI | This document, `DISPENSING_WORKFLOW.md` |
| 10 | Stop after the workflow is functional and tested | No scoring, no assessment, no export | `finish()` returns facts, never a score |

---

## 2. Validation performed

Everything below was **executed in this session**.

| Check | Result |
| --- | --- |
| `tools/dispensing/validate_dispensing.py` | **PASS** — 0 errors, 6 requests, 13 legal rules, 6 engine agreements |
| `tools/dispensing/test_dispensing.py` | **PASS** — 178 checks, 11 mutation tests caught |
| `tools/medicine/validate_medicine_data.py` | **PASS** — 0 errors |
| `tools/medicine/test_medicine_data.py` | **PASS** — 0 failures |
| `tools/interaction/validate_interaction.py` | **PASS** — 0 errors |
| `tools/patient/validate_scenarios.py` | **PASS** — 6 scenarios, 0 errors |
| `tools/patient/test_dialogue.py` | **PASS** — 169 checks, 10 mutations |
| `tools/player/validate_player_rig.py` | **PASS** — 0 errors |
| `tools/player/check_gdscript_refs.py` | **PASS** — 31 scripts, 0 errors |
| `tools/architecture/check_assembly.py` | **PASS** — 0 errors |
| `tools/validate_assets.py` | **Historical 2026-12-06 run:** PASS — 0 errors, 220 warnings; current baseline is 0 errors, 289 warnings (2026-12-20; see `KNOWN_ISSUES.md`) |
| `tools/environment/build_player_world.py` | ran clean; 42 collision boxes |
| `gdlint` across `scripts/` + `tests/` | **36/36 clean** |

Twelve validators, one linter, one build step, all green.

**Not run:** anything under Godot. `tests/dispensing_test.gd` is written and linted
against the real APIs and has never executed.

---

## 3. What the validator is for

`validate_dispensing.py` is not a schema check with extra steps. It gates the four
things that go wrong silently in a project like this:

1. **Legal integrity.** Every rule must carry a verbatim quote of at least 20
   characters, a citation, and a `quote_source` that exists in the same file. A rule
   with no quote is a legal claim with nothing behind it, which the brief forbids.
   The validator cannot check that a quote is *accurate* — only that it is present,
   attributed and locatable — and the module says so rather than implying more.
2. **Clinical integrity.** No dose rule and no interaction may exist on a record
   that is not `clinically_reviewed` with a named reviewer and a date. A dose is the
   most dangerous number in the repository; an unreviewed one is a hazard with a
   citation attached. Currently zero such rules exist, and that is the intended
   state.
3. **Engine/record agreement.** Each case's `expected.correct_outcome` must equal
   what the engine actually decides. Editing a record to make the engine look right
   fails the build.
4. **Counselling provenance.** Every counselling point a case requires must appear
   in some medicine record. A case that invents clinical content fails.

Eleven mutations break shipped data in specific ways and require the validator to
notice: a rule stripped of its quote, a rule citing a source that does not exist, a
fake clinical review, an unfictionalised patient, an expectation that disagrees with
the engine, an orphaned scenario, a safety question recorded as never asked, a
counselling point invented by the request, a legal class with no basis, and an
unasked medicines history.

Two of those eleven **did not fail at first**, and both were real gaps rather than
test bugs: a record could require an allergy check while its own data said the
question was never asked. The validator now refuses that, and the code says why —
the contradiction would teach a student that not asking is acceptable.

---

## 4. Bugs this phase found and fixed

Recorded because each is a design lesson, not just a diff.

| Bug | Why it mattered |
| --- | --- |
| `presented.batch_id` was only read on the spoken-request branch | The expired-stock case proceeded when the patient pointed at the expired box. Test now holds it |
| OTC requests ran no clinical checks at all | Nobody else has looked at an OTC supply, so it needs the checks *more*, not less. Now run against a pseudo line built from the record |
| An OTC label had no name to print | `build_label()` failed on `patient_name`; now falls back to `patient_context.name` |
| Four dispensing cases shared two scenarios | Four different teaching points presented as the same patient with the same complaint. Each case now has its own scenario, and both validators enforce a two-way link |
| `check_gdscript_refs.py` did not recognise `static func` | Every static helper read as undefined, so callers of working code were reported as broken |
| The workflow passed the 20-public-method lint limit when the UI asked it for display data | The lint rule was right: the class had two jobs. Presentation moved to `dispensing_presenter.gd` |

---

## 5. Honest limitations

- **Zero records are clinically reviewed.** Every request and medicine is `draft`
  with `needs_review: true`. No dose rules, no interaction entries, no reviewer.
- **Zero legal review.** Quotes are recorded with citations to Act 857, the FDA
  controlled-drugs guideline, the Pharmacy Council classification guideline and the
  NHIS Medicines List. Nobody with standing has confirmed them. Act 857 s.97(b)–(c)
  delegates the label particulars and never lists them, and s.98(2)(a)–(b) are
  unreadable in both available copies — both gaps are recorded in the data as
  `completeness: partial` with a `limitation`, not papered over.
- **No GDScript has run.** Parity is enforced by grepping both implementations for
  the same constants and decision table, which is correspondence checking, not
  equivalence.
- **`refer` is reachable but unexercised** by any shipped case.
- **No scoring.** Deliberately out of scope for this phase.

---

## 6. Where to look

| Question | File |
| --- | --- |
| How does the engine decide? | `docs/technical/DISPENSING_WORKFLOW.md` §3 |
| Why three states instead of pass/fail? | `docs/technical/DISPENSING_WORKFLOW.md` §2 |
| What does each of the sixteen steps refuse? | `docs/technical/DISPENSING_WORKFLOW.md` §4 |
| What does the validator check? | `tools/dispensing/validate_dispensing.py` docstring |
| What is actually asserted? | `tools/dispensing/test_dispensing.py` |
| What does a case contain? | `data/dispensing/records/*.json` |
| Where do the legal quotes come from? | `data/legal/ghana/pharmacy_practice.json` |
