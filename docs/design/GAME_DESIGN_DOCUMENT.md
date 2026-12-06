# Game Design Document

**Status:** Phase 1 baseline · v0.1
**Companion documents:** `PROJECT_OVERVIEW.md`, `CLINICAL_CONTENT_SPEC.md`, `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md`

This document describes *how PPS plays*. It is a specification, not a statement of
what is built. What is built lives in `DEVELOPMENT_LOG.md`.

---

## 1. Design pillars

1. **Practice over spectacle.** Every visual and mechanical decision is judged by
   whether it makes the student practise pharmacy better.
2. **The workflow is the curriculum.** The 13-step pharmacy workflow (§4) is the
   spine of the whole game. Scenes, dialogue and assessment all hang off it.
3. **Consequence without punishment.** Mistakes produce visible, explained
   consequences — never a red X with no reasoning.
4. **A Ghanaian counter, not a generic one.** The environment, medicines, patient
   language and referral pathways should feel like the place students actually work.

## 2. The core loop

```
        ┌──────────────────────────────────────────────────┐
        │  1. Patient arrives (approach the counter)       │
        │  2. Greet · identify the complaint               │
        │  3. Gather history  ←── dialogue choices, records│
        │  4. Assess · screen for danger signs             │
        │  5. Decide: treat · refer · escalate             │
        │  6. Select medicine · dose · form                │
        │  7. Dispense · label                             │
        │  8. Counsel · follow-up                          │
        │  9. Debrief + score + specific feedback          │
        └──────────────────────────────────────────────────┘
                            ↓
                 next, harder encounter
```

A single encounter is targeted at **8–15 minutes** of play. Short enough to repeat,
long enough to be a real consultation.

## 3. Player perspectives

Both perspectives ship.

- **First-person** — default. Maximises embodiment at the counter and around clinical
  equipment. Camera at ~1.62 m eye height.
- **Third-person** — for spatial awareness and observing the patient's body language
  during a consultation. Spring-arm camera, ~2.4 m behind, collision-aware.

Perspective is toggled at will (`toggle_perspective`) and is **not** a difficulty
setting — some learners find third-person easier to navigate. Mobile touch controls
must drive the same abstraction (`PlayerController` with swappable input), never a
separate controller.

## 4. The pharmacy workflow (canonical step list)

This is the shared vocabulary of the whole project. Every scenario, every assessment
rubric and every UI progress indicator references these IDs.

| ID | Step | What the student must demonstrate |
| --- | --- | --- |
| `WF-01` | Patient arrival | Acknowledge the patient; don't leave them waiting or ignore them |
| `WF-02` | Greeting & identification | Introduce self, confirm who the patient is, establish an opening |
| `WF-03` | Complaint identification | Elicit the presenting complaint in the patient's own words |
| `WF-04` | Information gathering | Relevant symptoms, duration, severity, PMH, medicines, allergies, social |
| `WF-05` | Clinical assessment | Interpret the information; order/perform appropriate measurements |
| `WF-06` | Danger-sign screening | Actively check red flags before treating |
| `WF-07` | Decision-making | Reach a defensible conclusion: treat, refer, or escalate |
| `WF-08` | Medicine selection | Choose agent, strength, dosage form appropriate to the patient |
| `WF-09` | Dose & directions | Correct dose, frequency, duration, route; correct for age/weight/renal |
| `WF-10` | Dispensing | Assemble the right item(s); check for contraindications/interactions |
| `WF-11` | Counselling | Explain how/when to take, what to expect, what to do if worse |
| `WF-12` | Documentation | Record the encounter appropriately |
| `WF-13` | Follow-up | Advise when to return; recognise when a review is required |

> **Note for scenario authors:** a scenario that genuinely does not require a step
> (e.g. no referral decision) marks that step `not_applicable` with a reason. It is
> never silently omitted — the assessment needs to distinguish "correctly did not
> refer" from "forgot to consider referral".

## 5. Learning modes

### 5.1 Guided learning
Intended for early students and first exposure to a scenario type.
- A persistent objective panel showing the current `WF-` step.
- Contextual hints that surface on request, and *proactively* after a stall.
- Visible checklists for history-taking (shows what has and hasn't been asked).
- Immediate feedback after each decision with a short rationale.
- Interruptions are permitted: the guide can explain a concept mid-encounter.

### 5.2 Independent practice
Intended once a scenario type is understood.
- No hints; objectives hidden after the greeting.
- Patient responses are less forthcoming — the student must probe.
- Assessment only at the end (debrief), not step-by-step.
- Timer and efficiency measured, but never at the cost of safety.

### 5.3 Progression
Difficulty rises along three independent axes, and a scenario is scored on the axes
it actually exercises:

| Axis | Easy → Hard |
| --- | --- |
| **Clinical** | Single self-limiting symptom → multi-symptom → comorbidity/red-flag interplay |
| **Patient** | Cooperative adult → anxious → elderly with polypharmacy → paediatric → limited health literacy |
| **Process** | OTC only → OTC with referral trap → prescription with a dosing error → interaction requiring prescriber contact |

Academic level maps to a *starting profile*, not a hard gate. A 200-level student can
attempt a 400-level scenario; the debrief tells them what it assumed they knew.

## 6. Patient interaction model

A patient is a **state machine with a knowledge model**, not a dialogue tree alone.

- **Facts** — what the patient knows (symptoms, history, medicines), each with a
  confidence and a willingness-to-disclose weight.
- **Disclosure** — a fact is revealed only if the student asks something that matches
  it. Emotion and rapport modulate willingness: a rushed student gets less.
- **Emotion** — calm / anxious / in pain / embarrassed / frustrated. Affects pacing,
  answer length and which concerns surface unprompted.
- **Safety rails** — the patient never volunteers information the student has not
  earned, and never confirms a diagnosis. The patient reports experience; the student
  does the reasoning.

Dialogue UI: 2–4 selectable utterances per turn, grouped by intent (open question,
closed question, empathic statement, instruction). Free-text is out of scope for v1;
if ever added it must not be the only way to progress.

## 7. Medicine selection & dispensing

- A **formulary** of medicines appropriate to Ghanaian community practice, each with
  strength, forms, licensed age ranges, dose rules, contraindications, interactions
  and counselling points — all from `CLINICAL_CONTENT_SPEC.md` data.
- Selection is by **physical interaction**: take the box from the shelf, scan/read the
  label, place it on the counter. Not a dropdown — but a searchable list is available
  as an accessibility fallback.
- The label printed is derived from the recorded dose. A wrong dose produces a wrong
  label, which the counsellor/assessor catches. That failure mode is intentional and
  pedagogically valuable.

## 8. Assessment

Scored per `WF-` step against an explicit rubric (see `CLINICAL_CONTENT_SPEC.md` §6).

- **Safety gate.** Any *critical* safety error (e.g. dispensing a contraindicated
  medicine, missing a red flag) caps the encounter score regardless of everything
  else done well. This is deliberate: safe practice is not a trade-off.
- **Feedback is specific.** "You did not ask about duration of symptoms" — not
  "History taking: 60%".
- **Traceability.** Every deducted point points to the rubric line and the reference
  behind it. A student can argue with the marking; that is a feature.

## 9. Interface

See `VISUAL_DESIGN_BIBLE.md` for the visual system. Behavioural rules:

- Diegetic where it matters (labels, packaging, equipment readouts), HUD where it
  helps (objectives, transcript, inventory).
- The patient's words are always available in a transcript panel — students should
  not fail because they forgot what was said.
- No modal dialog may trap the player; every panel closes on `pause`.
- Touch targets ≥ 44 px; text ≥ 16 px at 1280×720.

## 10. Audio direction

- Room tone and distant street sound establish place; they must be Ghanian-specific
  (a market street, not a generic city).
- UI sounds: quiet, short, non-musical.
- No background music during a consultation — it competes with dialogue.
- Voice is a Phase 4+ stretch goal, not a dependency; subtitles are always present.

## 11. What PPS will not do

- No violence, no scoring for speed over accuracy, no "lives".
- No real patient data. All patients are fictional composites.
- No drug advertising, no sponsorship in-world.
- No clinical claim without a named reference in the content data.
