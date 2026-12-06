# Dispensing Workflow

**Status:** the rules engine and the workflow are complete, and the Python
reference implementation is **executed and passing**. The GDScript that ships in
the game has **never run** — there is no Godot binary in this build environment.
Every claim below is either a Python-executed result, a static-analysis result, or
an explicit non-claim.

> **This is an educational simulation.** It is not a pharmacy system, it does not
> replace professional supervision, and passing a case in it is not evidence of
> competence or of legal compliance. Every patient, prescriber and prescription in
> it is fictional. Legal content is quoted from named Ghanaian sources with
> citations and has **not** been reviewed by a lawyer.

---

## 1. What was built

| Layer | File | Responsibility |
| --- | --- | --- |
| Data contract | `data/dispensing/schema/dispensing_request.schema.json` | Shape of a request: what was presented, what the patient context is, what the case expects |
| Legal reference | `data/legal/ghana/pharmacy_practice.json` | 13 rules, each with a verbatim quote, a citation and a source id |
| Cases | `data/dispensing/records/*.json` | Six requests covering the five failure modes in the brief plus a control |
| Rules (ref) | `tools/dispensing/dispensing_rules.py` | The decision engine, executable, with `evidence()`/`gaps()` |
| Rules (game) | `scripts/dispensing/dispensing_rules.gd` | The same engine for Godot; **never executed** |
| Workflow (ref) | `tools/dispensing/workflow.py` | The sixteen-step phase machine and the label builder |
| Workflow (game) | `scripts/dispensing/dispensing_workflow.gd` | Same machine for Godot; **never executed** |
| Counter UI | `scripts/ui/dispensing_panel.gd`, `scenes/ui/dispensing_panel.tscn` | Shows the steps, the checks, the label and the audit; **never executed** |
| Presentation | `scripts/ui/dispensing_presenter.gd` | Turns workflow state into display data; holds no rules |
| Validation | `tools/dispensing/validate_dispensing.py` | Schema, legal integrity, clinical integrity, engine/record agreement |
| Tests | `tools/dispensing/test_dispensing.py` | 178 checks including 11 mutation tests |
| Tests (game) | `tests/dispensing_test.gd` | The GDScript side of the same behaviour; **never executed** |

Commands:

```
python3 tools/dispensing/validate_dispensing.py
python3 tools/dispensing/test_dispensing.py
godot --headless --script tests/dispensing_test.gd      # when a binary exists
```

`validate_dispensing.py` also writes `docs/production/DISPENSING_VALIDATION.json`.

---

## 2. The design centre: three states, never two

> A check that could not be run is not a check that passed.

Every finding is `ok`, `fail`, `not_checked` or `not_applicable`. This is the
single most important decision in the phase, because the alternative — treating
missing data as a clean result — produces a student who is confidently wrong and
has no way to find out.

Worked example, from the shipped data. Every medicine record is `draft`,
`needs_review: true`, and **no dose rule exists for any of them**. So `dose_check`
is `not_checked` on all six cases, *by design*. The engine never prints "dose
appropriate". What it does enforce is `quantity_matches_course`: written quantity
versus dose × frequency × duration, which is pure arithmetic and needs no clinical
authority. That check is what catches the codeine case.

`evidence()` returns `complete`, `partial` or `insufficient`; `gaps()` lists what
could not be established. `resolve()` deliberately ignores `not_checked` when
picking the worst finding, so an unverified check cannot silently decide a case —
but `gaps()` and the UI both surface it. Do not merge these two behaviours.

### The two statutory gaps this repository cannot close

Act 857 s.97(b)–(c) delegate the label particulars to the Pharmacy Council and do
not list them. The educational label field list therefore comes from the NHIS
Medicines List, which is a **payer standard, not a statute**, and
`label_fields.source` says so. s.98(2)(a)–(b) (the Restricted Medicines Record Book
particulars) are unreadable in both available copies of the Act, so the rule that
depends on them is marked `completeness: partial` with an explicit `limitation`.
The validator fails any partial rule that does not explain itself.

---

## 3. The decision policy

Order: **legality → validity → clinical → availability → outcome.** Worst wins.

| Category | Outcome |
| --- | --- |
| `legality` | `decline` |
| `validity` | `request_clarification` |
| `clinical_contraindication` | `decline` |
| `clinical_interaction` | `contact_prescriber` |
| `clinical_dose` | `contact_prescriber` |
| `clinical_indication` | `refer` |
| `allergy` | `decline` |
| `availability_stock` | `alternative_pathway` |
| `availability_expiry` | `decline` |
| `documentation` | `request_clarification` |

Two ordering decisions worth keeping:

- **A legally invalid prescription short-circuits everything downstream to
  `not_checked`.** Running clinical checks on a prescription that cannot lawfully
  be dispensed buries the real defect under a pile of secondary findings.
- **`presented.batch_id` must reach the availability check.** It did not, at first:
  the field was only read on the spoken-request branch, so "the patient points at
  the expired box" was silently dropped for prescriptions and the case wrongly
  proceeded. Fixed at the call site, and the expired-stock test is what holds it.

### The cases

| Request | Level | Outcome | What it teaches |
| --- | --- | --- | --- |
| `req_otc_headache_paracetamol` | 100 | `proceed` | The control. Nothing wrong, and the workflow still has to be walked |
| `req_rx_incomplete_amoxicillin` | 200 | `request_clarification` | §103 particulars missing; 11 gaps recorded |
| `req_rx_codeine_quantity_mismatch` | 300 | `contact_prescriber` | 10 ml × 3 × 5 days = 150 ml, but 100 ml written |
| `req_otc_ors_out_of_stock` | 200 | `alternative_pathway` | 6 sachets against 10 requested; third-party request |
| `req_rx_expired_stock_only` | 300 | `decline` | The only stock is an expired batch |
| `req_otc_antibiotic_without_prescription` | 400 | `decline` | Prescription-only medicine, no prescription |

Six cases, five distinct outcomes. `refer` is reachable through
`clinical_indication` but no shipped case reaches it, and the test suite asserts
that rather than pretending otherwise.

Each request is paired with its own scenario record. The validator fails if the
link is one-way — a scenario promising a handoff to a request that does not exist
is a broken scene, and a request nothing can start is dead content.

---

## 4. The sixteen steps

| Step | What happens | Refuses when |
| --- | --- | --- |
| DS-01 | Patient approaches | owned by P13, not by this machine |
| DS-02 | Receive the request or prescription | not first |
| DS-03 | Identify the medicine or service | out of turn |
| DS-04 | Gather patient information | out of turn |
| DS-05 | Assess the prescription or request | out of turn |
| DS-06 | Check availability | out of turn |
| DS-07 | Clinical and legal checks | out of turn |
| DS-08 | Decide | out of turn; non-`proceed` sets `STOPPED` |
| DS-09 | Select the medicine | `STOPPED` |
| DS-10 | Confirm quantity and directions | out of turn |
| DS-11 | Prepare the label | missing required field |
| DS-12 | Final check | blank confirmation, or pack ≠ label |
| DS-13 | Counsel | required counselling not delivered |
| DS-14 | Hand over | decision ≠ `proceed`, or no label |
| DS-15 | Update inventory | out of turn |
| DS-16 | Record the transaction | out of turn |

Different cases take different pathways: the decision at DS-08 determines whether
DS-09…DS-16 run at all, and `OUTCOME_PATH` maps each outcome to
`dispense` / `query` / `alternative` / `refer` / `decline`.

`finish()` reports what happened, not how good it was: `complete` means the
pathway reached its end, **not** that the encounter was correct. It flags a stop
mid-step, an incomplete proceed path, and anything dispensed on a non-proceed
decision. Scoring is explicitly out of scope for this phase.

---

## 5. The label

Built from structured fields only, and required to be visually distinct from a
prescription:

- **Required:** patient name, medicine name, strength, dosage form, directions,
  quantity, date supplied, supplier name, supplier address.
- **Prohibited, enforced:** prescriber signature, prescription number, diagnosis.
  A label carrying a signature is a forged prescription that a student was taught to
  make.
- It prints `Not a prescription. Educational use only.` on its face, plus the
  simulation notice.

For an OTC request there is no prescription to take the name from, so the label
falls back to `patient_context.name`. The label test is what caught that; it was
failing on `patient_name` for the control case.

---

## 6. The audit trail

Append-only, sequenced, and never edited — a correction is a further entry. Kinds:
`step`, `decision`, `stock`, `error`, `label`, `counselling`. Each entry carries
what was done, at which step, by whom, and — for a finding that rests on a rule —
the `rule_id` and `citation`. That is what makes the record answerable for
assessment later: not a score, but "what was done, in what order, and on what
basis".

Tests assert the sequence is contiguous (`1..n` with no gaps) and that all four
kinds named in the brief actually appear in a full run.

---

## 7. How drift is caught

The Python engine is evidence about *the rules*, not about the GDScript. Three
mechanisms narrow the gap, and none of them is equivalence:

1. `check_parity()` greps `dispensing_rules.gd` and `dispensing_workflow.gd` for
   the decision table, the down-stream list, every `DS-` step id and the required
   step set, and fails if either implementation has drifted.
2. `tests/dispensing_test.gd` re-runs the same behavioural checks in GDScript, so
   the moment a binary exists the two implementations can be compared directly.
3. The validator cross-checks the *records* against the *engine*: each case's
   `expected.correct_outcome` must equal what the engine decides. A record edited
   to make the engine look right fails.

---

## 8. Refusals, and why the UI cannot bypass them

`hand_over()` refuses when the decision is not `proceed` or there is no label.
`final_check()` refuses blanks and mismatches. Every step returns
`"expected DS-nn, not DS-mm"` out of turn. The panel calls the workflow through one
dispatcher and shows refusals verbatim; it holds no rules of its own, and it cannot
construct a call that skips a step.

---

## 9. What is not done

- **No clinical review.** Zero records are `clinically_reviewed`; every one is
  `draft` with `needs_review: true`. No interaction data, no dose rules.
- **No legal review.** Quotes are recorded and attributed; nobody with standing has
  confirmed them.
- **No GDScript run.** Nothing in `scripts/dispensing/` or `scripts/ui/` has
  executed.
- **No scoring.** Final assessment is excluded from this phase by the brief.
- **`refer` is untested against a shipped case.** Reachable, not exercised.
