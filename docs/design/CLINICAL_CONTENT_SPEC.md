# Clinical Content Specification

**Status:** Normative clinical content policy · v0.2 (implementation audit: [`CLINICAL_SYSTEMS_INVENTORY.md`](../technical/CLINICAL_SYSTEMS_INVENTORY.md))
**Implementation note:** This document's schemas and `.tres` path examples are conceptual, not a description of the current on-disk format. The implementation uses JSON records and typed runtime Resources; see the audit and [`MEDICINE_DATABASE.md`](../technical/MEDICINE_DATABASE.md) for actual paths and deviations.
**Why this document exists:** clinical correctness is the project's highest risk and
its entire educational value. This document defines how clinical data is structured,
sourced, reviewed and marked — so that correctness is a *process*, not a hope.

---

## 1. Ground rules

1. **No fabricated clinical facts.** If a value is uncertain, it is flagged
   `needs_review = true` and excluded from scored assessment until a named reviewer
   clears it.
2. **Every record names its source.** `source` is a required field: a standard
   reference, guideline, or formulary with an edition/year.
3. **Clinical data is separate from art and code.** It lives in `data/` as typed
   Resources (ADR-003) and can be reviewed by a pharmacist without reading GDScript.
4. **The simulator never rewards unsafe practice.** A critical safety error caps the
   score (see §6.3).
5. **Human review is mandatory before any content is shown to students.** An AI agent
   may draft structure and flag gaps; it may not certify correctness.

## 2. Data model

### 2.1 `MedicineDef` (`data/medicines/*.tres`)

| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `id` | String | ✅ | Stable slug, e.g. `paracetamol_500_tab` |
| `generic_name` | String | ✅ | INN |
| `brand_names` | Array[String] | ✅ | Plausible Ghanaian market names; may be empty |
| `strength` | String | ✅ | e.g. `500 mg` |
| `dosage_form` | String | ✅ | tablet / capsule / syrup / cream / … |
| `pack_size` | String | ✅ | e.g. `20 tablets` |
| `routes` | Array[String] | ✅ | |
| `indications` | Array[String] | ✅ | Link to condition IDs |
| `dose_rules` | Array[DoseRule] | ✅ | See 2.2 |
| `contraindications` | Array[String] | ✅ | |
| `cautions` | Array[String] | ✅ | |
| `interactions` | Array[String] | ✅ | |
| `counselling_points` | Array[String] | ✅ | What must be said (§WF-11) |
| `pregnancy_lactation` | String | ✅ | Explicit, even if "avoid" |
| `otc_status` | enum | ✅ | `otc` / `pharmacy_only` / `prescription` |
| `storage` | String | ✅ | e.g. `below 25 °C, dry`; cold-chain flag |
| `source` | String | ✅ | Reference + edition |
| `needs_review` | bool | ✅ | Default `true` until reviewed |
| `reviewed_by` | String | — | Name/initials + date when cleared |

### 2.2 `DoseRule`

| Field | Notes |
| --- | --- |
| `population` | adult / child / elderly / renal-impaired / pregnant |
| `age_min`, `age_max` | Years; null = unbounded |
| `weight_based` | bool + mg/kg if true |
| `dose`, `frequency`, `max_daily` | Explicit numbers, never "as directed" |
| `duration` | e.g. `3 days`; `max_duration` where relevant |
| `source` | Must match record source unless overridden |

### 2.3 `ClinicalScenario` (`data/scenarios/*.tres`)

| Field | Notes |
| --- | --- |
| `id`, `title` | |
| `academic_level` | 100 / 200 / 300 / 400 — the level this is designed for |
| `difficulty_axes` | `{clinical, patient, process}` per GDD §5.3 |
| `presenting_complaint` | Patient's words, not a diagnosis |
| `patient_profile` | Age, sex, weight, PMH, meds, allergies, social, literacy |
| `true_condition` | What is actually going on (hidden from student) |
| `danger_signs` | Array of red flags that must be screened for |
| `required_history` | Facts the student must elicit (maps to patient facts) |
| `appropriate_outcomes` | Acceptable decisions (treat X / refer / escalate) |
| `unsafe_outcomes` | Decisions that must be penalised or blocked |
| `workflow_steps` | Which `WF-` steps apply; `not_applicable` with reason |
| `rubric` | Reference to `data/rubrics/<id>.tres` |
| `source` | Clinical reference(s) |
| `needs_review` | ✅ |

### 2.4 `PatientFact`

| Field | Notes |
| --- | --- |
| `id` | |
| `content` | What the patient says |
| `disclosure_triggers` | Which question intents unlock it |
| `willingness` | 0–1; modulated by rapport and emotion |
| `is_danger_sign` | bool |
| `is_required` | bool — counts against history-taking score |

## 3. Sourcing standard

Acceptable sources, in preference order:

1. **Ghanaian national guidance** — Ghana National Drugs Programme / Standard
   Treatment Guidelines, Ghana FDA labelling.
2. **WHO** — Model Formulary, essential medicines list, IMCI.
3. **Recognised international references** — BNF (current edition), Martindale,
   Stockley's interactions.
4. **Peer-reviewed literature** where the above are silent.

**Record format:** `"Ghana STG 7th ed. (2023), §Malaria, p.xx"` — specific enough
that a reviewer can check it in under a minute. "BNF" alone is not acceptable.

**Flagged-uncertain pattern:** if sources disagree, record both and set
`needs_review = true` with a `notes` field explaining the conflict. Do not silently
pick one.

## 4. Scope boundary for v1

In scope: common community-pharmacy presentations managed at the counter, e.g.
uncomplicated malaria referral pathways, pain/fever, upper respiratory symptoms,
simple GI complaints, skin conditions, minor wounds, contraception advice,
anthelmintic requests, hypertension/hypertension-medication adherence, and
prescription error detection.

Out of scope for v1: emergency resuscitation, injectables, controlled substances
beyond a referral scenario, paediatric dosing below 1 year, oncology, HIV/ART
initiation (referral scenarios only, pending specialist review).

## 5. Authoring workflow

```
DRAFT (AI-assisted structure) → SOURCE CHECK (every fact cited) →
CLINICAL REVIEW (named reviewer) → needs_review = false →
CONTENT TEST (in-engine, unscored) → RELEASE
```

**Who may mark content reviewed:** a pharmacist. Not the coding agent. Not the
project owner acting alone unless they are clinically qualified. This is recorded
in `reviewed_by`.

## 6. Assessment model

### 6.1 Rubric structure

Each rubric scores per `WF-` step with weighted criteria:

| Field | Notes |
| --- | --- |
| `step_id` | `WF-01` … `WF-13` |
| `criterion` | Plain-language statement of what is being judged |
| `weight` | Relative importance |
| `evidence` | What the engine observes (e.g. "dialogue intent `ask_duration` used") |
| `critical` | If true, failure caps total score (§6.3) |
| `feedback_pass` / `feedback_fail` | Student-facing text, specific and actionable |

### 6.2 Scoring
- Total = weighted sum of step scores, normalised to 100.
- A **safety gate** is applied after normalisation.
- `not_applicable` steps are excluded from the denominator, never scored as 0.

### 6.3 Safety gate
Any `critical` criterion failure caps the final score at **50** and produces a
dedicated, unmissable "Safety issue" panel in the debrief naming the specific error
and the reason. Rationale: a student who dispensed a contraindicated medicine has not
passed the encounter, regardless of history-taking quality.

### 6.4 Feedback rules
- Always name the missed step and what would have been done.
- Never show a bare percentage without the list of contributing items.
- Never show a "correct answer" that has no rubric line and no source behind it.
- Never shame the student. Framing is coaching, not grading language.

## 7. Validation

The original planned validator was not implemented as described above. Current validators are Python tools under `tools/clinical/`, `tools/medicine/`, `tools/dispensing/`, `tools/patient/` and `tools/learning/`; they validate schemas and selected cross-record constraints. Their current behavior and reproducible results are recorded in [`CLINICAL_SYSTEMS_INVENTORY.md`](../technical/CLINICAL_SYSTEMS_INVENTORY.md). Validation passing is a data/software check, not professional clinical review.

## 8. Current status

Clinical data and software foundations now exist; the original statement that no data had been authored is superseded. See the systems inventory for actual counts, links, limitations and current test results. No clinical or medicine record is professionally approved: all relevant records remain under review, medicine dose rules and drug-interaction rules are absent, and game-runtime integration is incomplete. Expand only after source/reviewer readiness and preserve the review gate. A small, well-sourced set is preferred to broad, thinly verified content.

## 9. Open decisions

1. **Which Ghanaian STG edition is authoritative?** Owner to confirm the version in
   use at the target institutions.
2. **Named clinical reviewer(s).** A pharmacist must be identified before any content
   ships to students.
3. **Language.** English only for v1; Twi/Ga/Ewe code-switching in dialogue is a
   meaningful authenticity question for the owner — it affects dialogue authoring
   significantly and should be decided before scenario writing, not after.
