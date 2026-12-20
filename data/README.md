# Clinical data

Typed records, never hard-coded in gameplay scripts (ADR-003). Schema and review
process: [`docs/design/CLINICAL_CONTENT_SPEC.md`](../docs/design/CLINICAL_CONTENT_SPEC.md).
Implementation notes: [`docs/technical/MEDICINE_DATABASE.md`](../docs/technical/MEDICINE_DATABASE.md).

| Path | What it holds |
| --- | --- |
| `medicines/schema/medicine.schema.json` | JSON Schema for a medicine *definition* |
| `medicines/records/*.json` | One file per medicine, filename == `medicine_id` |
| `inventory/schema/inventory.schema.json` | JSON Schema for the stock ledger |
| `inventory/ledger.json` | Batches, storage locations and the append-only movement log |

## Two rules that are enforced, not requested

**1. Nothing here is clinically validated.** Every record ships with
`needs_review: true`. `clinically_reviewed` requires a named pharmacist in
`reviewed_by` and a `date_checked`, and the validator rejects that status without
either. There are zero reviewed records in this repository and the game refuses
to show clinical text for anything else.

**2. Demonstration data cannot carry clinical claims.** `record_type:
"demonstration"` forces `category: "demonstration"` and an empty `clinical` block.
That is what stops filler from becoming teaching material.

## Format note

JSON rather than `.tres`, for the reason ADR-003 allows: the review workflow is a
pharmacist editing a diff, and JSON diffs line by line where a binary-ish Resource
does not. The runtime loads them into typed `MedicineRecord` resources, so gameplay
code never handles a raw dictionary.

> **Before the first export preset is created:** JSON under `res://` must be
> added to the export's "Filters to export non-resource files" list (`*.json`), or
> a packaged build ships with an empty medicine database. There is no export
> preset in the repository yet, so this cannot be tested — it is recorded here
> and in the technical doc so the trap is not discovered in a build.

---

## Scenarios (patients)

`data/scenarios/records/*.json` define patients and the facts they can disclose.
Schema: `data/scenarios/schema/scenario.schema.json`. Validator:
`python3 tools/patient/validate_scenarios.py`; behavioural tests:
`python3 tools/patient/test_dialogue.py`.

Three rules make these files different from ordinary content:

**1. A patient may only say what is in the record.** There is no generation path.
A question the scenario has no fact for gets a content-free deflection. This is
what allows a transcript to be trusted later: every patient sentence traces to a
`fact_id`.

**2. Facts are gated by the question asked.** Each fact lists `triggers` — the
intent ids that unlock it. Nothing is volunteered. `willingness < 1` models a
patient who deflects once, which is how `scn_cough_adult` makes persistence
necessary rather than optional.

**3. `hero_character` must be an exported, accepted GLB.** The staging catalog
contains the existing adult-male patient and the explicitly approved V14 customer.
Other cast IDs remain blocked rather than substituting the wrong body in the slot.
Preserved provisional customer files are not accepted staging assets.

Patients are fictional by contract: `verification.fictional_patient` is `const true`
in the schema. Both records here are `draft` with `needs_review: true`; there are
**zero** clinically reviewed scenarios, and `clinically_reviewed` requires a named
reviewer and a date exactly as a medicine record does.

---

## Dispensing requests

`data/dispensing/records/*.json` are counter cases: what was presented, by whom, and
what the case is for. Schema: `data/dispensing/schema/dispensing_request.schema.json`.
Validator: `python3 tools/dispensing/validate_dispensing.py`; behavioural tests:
`python3 tools/dispensing/test_dispensing.py`.

**The `expected` block is a teaching target, not an input.** Nothing in the engine
reads it. It records what the case is supposed to demonstrate and what "right" looks
like, so the validator can check the engine agrees — and so a future assessment layer
has something to compare against. If the two ever disagree, the build fails rather
than the case quietly teaching the wrong answer.

**Three states, not two.** Every check reports `ok`, `fail`, `not_checked` or
`not_applicable`. `not_checked` means the data needed to judge did not exist — no
dose rule, no interaction data, an unrun check because the prescription was already
invalid. It is never rendered as a pass. Every medicine record here is `draft` with
no dose rules, so `dose_check` is `not_checked` on all six cases **by design**; what
is enforced instead is `quantity_matches_course`, which is arithmetic and needs no
clinical authority.

**Each case has its own scenario.** `scenario_id` and the scenario's
`dispensing_request_id` must point at each other. Four of the six cases originally
shared two scenarios, which meant four different teaching points presented as the
same patient saying the same thing; the two validators now refuse one-way or missing
links.

Six cases, five distinct outcomes. All are `draft` with `needs_review: true`, all are
`verification.fictional: true`, and `patient_context` is required so a label always
has a name to print — an OTC request has no prescription to take it from.

Legal content lives next door in `data/legal/ghana/pharmacy_practice.json`, where
every rule carries a verbatim quote, a citation and a source id. Where the statute
delegates a detail instead of stating it (Act 857 s.97(b)–(c) on label particulars)
or the text is unreadable (s.98(2)(a)–(b)), the rule is marked
`completeness: partial` with an explicit `limitation`. Nothing there has been reviewed
by a lawyer, and the file says so.

---

## `clinical/` — P15 clinical assessment package (2026-12-06)

`schema/` holds the contracts for the clinical practice layer: `clinical_scenario` (the full
WHAT/WHERE/WHY/HOW/DT reasoning rubric, red-flag and protocol references, equipment bindings,
graded differentials, outcome tables and feedback), `counselling` (the ten standard sections per
stocked medicine), `reference_register`, `red_flags` and `measurement_protocol`.

`reference_register.json` is the **only** place a clinical source id may be defined — nine entries,
each carrying `verification_status` (`source_checked` where the document was read this session,
`toc_verified` where only existence and page ranges were confirmed from the Ghana STG's published
contents). Every claim in scenarios, protocols, rules and counselling records resolves to one of
these ids, and `tools/clinical/validate_clinical.py` fails the build otherwise.

`red_flags.json` is deterministic and sourced per rule; the IMCI fast-breathing bands
(≥50/min at 2–12 months, ≥40/min at 12 months–5 years) and the axillary fever threshold
(≥37.5 °C) are pinned by regression tests in the validator and must never drift silently.
`measurement_protocols.json` covers BP, axillary temperature, weight and height technique —
readings themselves are always authored scenario data; the equipment never generates a value.

Counselling exists for exactly the two real medicine records (`paracetamol_500_tablet`,
`oral_rehydration_salts_sachet`). The demonstration placeholder products are validator-enforced to
stay out of counselling. Nothing here carries dosing guidance, nothing is clinically reviewed
(`needs_review: true`, `reviewed_by: null` everywhere), and the whole package is explicitly not a
diagnostic, triage or prescribing service. See `docs/technical/CLINICAL_PRACTICE_FOUNDATION.md`.

---

## `learning/` — P16 learning modes, scenario management & student assessment (2026-12-06)

`schema/` holds the contracts for the learning layer: `level` (competency profiles — foundation,
intermediate, advanced — with six difficulty axes plus a Guided-mode hint allowance; academic levels
appear only in `maps_to_academic_levels` for reporting and are never used by gameplay), `modes`
(Guided Learning vs Independent Practice definitions), `learning_scenario` (`lern_*` records),
`rubric` (`pp_wf_rubric_v1` — one criterion per WF step, weights summing to 100, three critical
criteria and the CLINICAL_CONTENT_SPEC §6.3 safety gate that caps an encounter at 50 on any critical
failure), `progress` (pseudonymous persistence, `additionalProperties: false` at every level, UTC
timestamps, schema version 1) and `milestone` (recognition rules only).

`levels.json`, `modes.json`, `milestones.json` and `rubric.json` are data, not code — adding a
level or a milestone means adding a record. `scenarios/` carries six sample cases covering both
modes at all three levels; each wraps existing dialogue (`scn_*`), clinical (`casc_*`) and
dispensing (`req_*`) records **by id only** and contributes nothing clinical itself.

`tools/learning/validate_learning.py` checks schemas, weight sums, WF coverage, gate configuration,
register resolution for every reference and cross-record consistency;
`tools/learning/test_learning.py` runs 163 checks including ten validator mutations and a clean
end-to-end proceed pathway through the real dispensing engine. Feedback names what was earned, what
was missed, why it matters, the correct approach and a `ref_*` reference — never blame. Persisted
progress is pseudonymous (`stu_*` ids), locally stored, schema-enforced to reject PII and unknown
keys. Milestones recognise practice; they confer no accreditation, qualification or certification,
and nothing here has been reviewed by a clinician. See `docs/technical/LEARNING_MODES_AND_ASSESSMENT.md`.
