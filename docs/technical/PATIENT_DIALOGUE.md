# Patient Simulation — Generation, Behaviour and Dialogue

**Status:** foundation complete and validated; **nothing has been run in Godot.**
There is no Godot binary in this build environment. Every claim below is either a
static-analysis result, a Python-executed test, or an explicit non-claim.

Scope for this phase (per the brief): patients exist, they can be asked about,
they answer only from reviewed scenario data, they can be walked through an
arrival → consultation → departure loop, and all of it is tested. The **dispensing
workflow and the final assessment are deliberately absent.**

---

## 1. What was built

| Layer | File | Responsibility |
| --- | --- | --- |
| Data contract | `data/scenarios/schema/scenario.schema.json` | Shape of a patient, a fact, a question intent, and a completion rule |
| Data | `data/scenarios/records/scn_headache_adult.json` | Adult headache case, 14 facts, negative danger-sign screen |
| Data | `data/scenarios/records/scn_cough_adult.json` | Young adult cough case, 14 facts, deliberately vague history |
| Words | `scripts/dialogue/dialogue_engine.gd` | Decides what a patient says; nothing else |
| Body | `scripts/patient/patient_actor.gd` | Waiting / approaching / at counter / leaving; no autonomous behaviour |
| Body binding | `scripts/patient/patient_view.gd` | Instances the exported GLB for a cast id, or refuses loudly |
| Encounter | `scripts/patient/patient_session.gd` | Phase machine around one patient; owns the "when" |
| Staging | `scripts/patient/patient_spawner.gd` | Reads `CharSlot_*`, stages who can be staged, runs the queue |
| World interaction | `scripts/patient/patient_interactable.gd` | Live-patient layer-4 probe and explicit talk action for the existing sensor/arbiter |
| Conversation UI | `scripts/ui/patient_console.gd` | Transcript, grouped questions, optional free text, reception |

Tests and validators:

| Command | Covers | Executed? |
| --- | --- | --- |
| `python3 tools/patient/validate_scenarios.py` | Schema + 10 semantic rules + 10 mutation cases | **Yes — PASS** |
| `python3 tools/patient/test_dialogue.py` | 81 checks: disclosure, repeats, willingness, branching, completion, `.gd` parity, validator mutations | **Yes — PASS** |
| `godot --headless --script tests/patient_dialogue_test.gd` | The GDScript side of the same rules | **No — never run** |

The GDScript test is written, linted and referenced, and it has **never
executed**. It is not evidence of anything until someone runs it. The Python port
is evidence about *the rules*, not about *the GDScript that implements them*; §7
explains how drift is caught.

---

## 2. The central rule: a patient cannot invent anything

> Patient speech is drawn from the scenario record and nowhere else.

- There is no model call, no generator, no template that fills a slot with new
  clinical content.
- If the student asks something the scenario has no fact for, the reply is a
  content-free deflection from a fixed list (`"I'm not sure what you mean"`).
- Free text is **keyword matched** against the scenario's own intents. Unmatched
  text deflects. It can never produce a fact the scenario did not define.
- The engine refuses to load a scenario with an unreachable fact or an unknown
  trigger, rather than half-loading it. A patient with a partial history is worse
  than no patient.

This is what makes the transcript trustworthy: every sentence a patient says in a
consultation can be traced to a `fact_id` in a JSON file with a reviewer field.

### Patients do not volunteer

Facts are gated by `triggers` — the question intents that unlock them — so:

- nothing is disclosed before it is asked for (asserted by test);
- the *kind* of question is the skill: a closed question about fever does not
  elicit the fact unlocked by "ask about other symptoms";
- `willingness < 1` models a patient who deflects once and answers on a second
  attempt. `scn_cough_adult.f_duration_ask_again` is 0.5 precisely so a student who
  accepts the first vague answer cannot finish the case.

### Repeats are handled, not ignored

Asking the same thing again returns the fact's `follow_up` line, then a neutral
"I already told you" line from a cycling list. Never the identical sentence
forever, which reads as a bug rather than as a patient.

---

## 3. Encounter lifecycle

```
IDLE → QUEUED → ARRIVING → CONSULTING → CLOSING → LEAVING → DONE
```

- `QUEUED` — staged and waiting. `ask()` returns `spoken: false`.
- `ARRIVING` — walking to the counter waypoint (`walk_to`). Arrival starts the
  consultation. A patient is called from the shopfront doorway marker
  (`PlayerSpawn_SP01`), so the first thing the student sees is a customer
  walking in from the street and coming to the counter, not a body appearing at
  it. The first customer is called by the shop (`auto_greet`), not by the
  student; the student calls the next one once the conversation is over.
- `CONSULTING` — dialogue is live; the actor plays Listening while the student
  speaks and Talking while the patient does.
- `CLOSING` — requirements met. The patient does **not** walk out the instant the
  last requirement lands; they leave after `close_delay`, so the conversation ends
  as a conversation rather than as a checklist.
- `LEAVING` → `DONE` — walks to the exit; the spawner then calls the next patient.

`request_close()` is refused while requirements are unmet, so a student cannot
skip the history and call it a consultation. Completion is never scored — see §6.

**No random behaviour.** `PatientActor` has no wander, no idle curiosity, no
timer-driven events. Every transition is either requested by the session or caused
by arriving at a waypoint. The brief forbids anything that interrupts the
educational arc; a patient who wanders off mid-history teaches that the simulator
is unreliable.

---

## 4. Character integration

### The gap that existed

`scenes/environment/pharmacy_environment.tscn` contains eight `CharSlot_*`
markers, each carrying `metadata/character` and `metadata/role`. **All eight were
empty** — no model was ever instanced. Opening the room showed an empty pharmacy,
and no patient system could be attached to anything.

`PatientView.bind(cast_id)` closes that: it looks up the cast id in the catalog,
instances the GLB, applies the 180° forward correction, and returns `""` on
success or a reason on failure.

### The gap that remains, stated plainly

The staging catalog contains the existing `PPS_CHAR_PATIENT_ADULT_M` and the explicitly
approved `PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14` customer. V14 has the same
adult-male (18–64) profile gate as the original patient;
it does not fill female, elderly, or child roles. Other cast IDs remain specifications
in `tools/characters/character_spec.py` until matching models are accepted.

The V14 production GLB is a **9,999-triangle LOD** derived from the preserved
high-detail V14 authoring blend. The print patch, 23-joint skin, UVs, embedded
texture, and all 14 patient clips are retained; the high-detail source is not a
second staging candidate.

Consequences, all enforced rather than hoped for:

1. A scenario whose `hero_character` has no GLB is **rejected by the validator**
   (`hero_character '…' has no GLB in production_assets/exports/characters`).
2. `PatientView` emits `push_error` and returns a reason instead of instancing a
   stand-in. Substituting the adult male model for the child slot would put a
   34-year-old man where the room says "child", which is a worse lie than an empty
   chair.
3. The spawner's `blocked_slots()` reports every unstageable slot, and the
   reception panel shows them, so the missing artwork is visible in the product and
   not only in a log.

The headache scenario now renders through the explicit V14 customer binding. The
other five scenarios retain their demographic/model mismatch warnings until matching
models exist; no provisional Ivan or pharmacist duplicate is substituted. The
pharmacist is not accepted as a substitute patient model.

### Why the actor does not reuse `character_visual.gd`

The player's visual script binds idle/walk/turn and selects them from locomotion
speed. A patient needs Greeting, Talking and Listening — clips it does not bind —
and switches on *conversation state*, not velocity. Reusing it would have meant
editing the player script to serve a different purpose mid-project.
`patient_actor.gd` therefore has its own small `_play()`. The duplication is one
20-line helper; the report records it rather than hiding it (§8).

### Movement

Straight-line steering toward a waypoint, **no navmesh**. The doorway, the
waiting area and the counter are one open zone (`world_spec.TEST_PASSAGES`, route C1), so a pathfinder
would add a dependency to solve a problem this room does not have. If a patient
ever has to cross the gondola, this must be replaced — recorded, not discovered
later.

---

## 5. Dialogue UI

`PatientConsole` has two states.

**Reception** — nobody at the counter: how many are waiting, a *Call the next
patient* button, and any blocked slots. This is what makes the loop reachable
without guessing an unlisted key.

Both states are one **card**, 384 px wide, vertically centred on the right edge and
as tall as its content — ink glass, one gold hairline, a gold spine on the leading
edge, 18 px corners and a soft shadow, with a faint ink vignette behind it so pale
shelving cannot wash the text out. It is a card, not a wall: the patient stays
visible while the history is read. Painting the reception never opens the panel —
an event from the queue must not throw a card over a student who did not ask for
one. `P` remains the explicit reception/patient-menu route (or closes the current
card); patient readiness only arms the action. The world `E`/HUD route opens a
consultation through the existing `InteractionSystem`, so range, aim and
arbitration still decide whether the addressed patient can be talked to.

**Consultation** — the patient's name and opening line, the transcript (student
lines in one tint, patient lines in another, newly disclosed facts tinted briefly,
never scored), then the available questions grouped by category: GREETING,
OPENING, SYMPTOMS, HISTORY, MEDICINES, ALLERGIES, LIFESTYLE, NEXT STEPS,
COUNSELLING, REFERRAL, CLOSING.

Free text is a `LineEdit` with the hint *"Every question below is enough to finish
the consultation. Typing is optional…"*. The GDD (§6) makes free text out of scope
for v1 and forbids it ever being the only route; here every typed-reachable
question is also a button, and the engine treats a selected intent as
authoritative when both are supplied.

Input handling lives in the console, not on the patient, so the patient object has
no knowledge of the player and touch input can be added to one place later.

### The lines are spoken as well as printed

`Speech` (autoload, `scripts/audio/speech.gd`, ADR-015) gives each line a voice
through the operating system's synthesiser. The console speaks on three events and
nowhere else:

| Event | Voice | Interrupts |
| --- | --- | --- |
| `open()` — the card arrives | patient, reading `opening_line` | yes |
| `ask()` — a question is chosen | pharmacist, reading the question's `utterance` (or the typed text) | yes |
| the answer that `ask()` returns | patient, reading the turn's `text` | no — it must follow the question |
| *Call the next patient* | pharmacist, "Next patient, please." | yes |

`close()`, `dismiss()` and `_exit_tree()` call `Speech.stop()`, so the talking ends
with the card and with the scene. The transcript is painted from the same strings,
in the same order, in the same frame: what is heard and what is read cannot drift
apart, and a machine with no synthesiser loses only the audio.

---

## 6. What is deliberately not here

| Not implemented | Why |
| --- | --- |
| Dispensing workflow | Excluded by the brief for this phase |
| Final assessment / scoring | Excluded by the brief for this phase |
| `summary()` returning a score | `summary()` returns bookkeeping only — facts disclosed, required facts missing, danger signs screened, rapport. No score, no grade. Asserted by test |
| Generative dialogue | Forbidden: it could invent a medical fact or override reviewed data |
| Recorded voice acting | No fixed script exists to record — the lines come from scenario data — and a voice corpus is a licence and a large delivery. OS voices instead (ADR-015) |
| Autonomous patient behaviour | Forbidden: random actions interrupt teaching |
| Navmesh pathfinding | Not needed for this room; would be a dependency for no gain |

---

## 7. How the rules are verified without an engine

The disclosure rules are implemented twice:

- **`scripts/dialogue/dialogue_engine.gd`** — what the game runs.
- **`tools/patient/test_dialogue.py`** — a Python re-implementation used by the
  tests that actually execute.

That is a real limitation and it is treated as one:

- `parity_checks()` asserts the `.gd` source still contains the constants and
  branch shapes the Python port encodes (`0.4` rapport weight, `0.25` attempt
  weight, `0.75` deterministic threshold, the exact `_willing` expressions,
  the function names). Change one side and the test fails.
- The same table is duplicated in `tests/patient_dialogue_test.gd` so a divergence
  is caught from the other direction once Godot is available.

Parity checks are a smoke test of correspondence, **not a proof of equivalence.**

### What the 81 executed checks actually assert

- No fact is disclosed before a question; unmatched free text discloses nothing
  and produces a deflection.
- A closing question never reveals clinical history.
- Repeating an intent never re-discloses a fact as new and never emits one fixed
  sentence forever.
- A `willingness: 0.5` fact is withheld on the first ask and released on the second.
- Keyword matching reaches the right intent for five realistic sentences.
- A selected intent wins over typed text.
- A short keyword does not match inside a longer word (see §8, defect 1).
- Every scenario can be completed by asking everything, and cannot be completed by
  greeting alone, or without counselling.
- The two scenarios answer the same question differently.
- The transcript is ordered and complete.
- `summary()` exposes no `score` and no `grade`.

### Validator mutation tests (10, all caught)

The scenario validator is tested by breaking a good record and requiring a
failure: unreachable fact, unknown trigger, unwinnable completion, a dose in
patient speech, a diagnosis in patient speech, a claimed clinical review with no
reviewer, `fictional_patient` turned off, an unexported `hero_character`, a
declared danger sign with no fact behind it, a fact with no triggers, and a
`scenario_id` that no longer matches its filename.

---

## 8. Defects found and fixed during this phase

1. **Free-text matcher matched keywords inside words.** `"hi"` matched
   "are you allergic to any**thi**ng" and stole the allergy question — the student
   asked about allergies and the patient said hello. Fixed with a word-boundary
   rule in `_text_has()` (long words and multi-word phrases keep the cheap
   substring test). A regression test now asserts
   `match_free_text("are you allergic to anything") == "q_allergy"`.
2. **The scenario validator's diagnosis pattern was too broad** — it flagged
   "Nothing diagnosed" and "It's a cough" as clinical assertions by the patient.
   Narrowed to second-person and prescribing verbs. The residual limitation is
   documented in the code: it cannot catch *"it's just a chest infection"* without
   also rejecting ordinary speech, and it does not claim to.
3. **`_process_closing()` was never called**, so a patient whose requirements were
   met would have stood at the counter forever. Fixed in `_process`.
4. **Completion walked the patient out of the door** the moment the last
   requirement landed, with no closing exchange. Now completion moves to `CLOSING`
   and the departure is a separate step.
5. **`check_gdscript_refs.py` could not see `@export var x` on one line.** Its
   regex only matched `@export` on its own line, so most exported properties in the
   project — including the rig's — were invisible to its `set()`/`get()` checks,
   and its `set("…")` rule was silently passing on almost everything. Fixed; the
   property count on `patient_actor.gd` went from 6 to 19. Re-verified with two
   mutation tests that a typo'd `set()` and a typo'd `call()` are still caught.

---

## 9. Adding a patient

1. Copy an existing record in `data/scenarios/records/`.
2. Change `scenario_id` to match the filename and `patient.patient_id`.
3. Write facts as **what the patient experienced**, never a dose or a diagnosis.
   `fact.content` is the utterance.
4. Give every fact at least one `triggers` entry naming an existing intent.
5. Set `completion.required_facts` to the facts a competent consultation must
   elicit, and make sure each is reachable.
6. Set `hero_character` to a cast id **that is exported**.
7. Run `python3 tools/patient/validate_scenarios.py` and
   `python3 tools/patient/test_dialogue.py`.
8. Add the id to `PatientSpawner.scenarios` (or the generated scene's list).
9. Leave `verification.status` at `"draft"` and `needs_review: true` until a
   named pharmacist has reviewed it. `clinically_reviewed` requires a named
   reviewer and a date; there are currently **zero** reviewed scenarios.

---

## 10. Risks carried forward

| Risk | Impact | Mitigation |
| --- | --- | --- |
| No Godot run | GDScript may have runtime errors the linters cannot see | Python tests cover the rules; `tests/patient_dialogue_test.gd` is ready to run; no runtime claim is made anywhere |
| 7 of 8 cast members unexported | Only adult-M patients can be staged | Validator rejects unexported heroes; spawner reports blocked slots; reception shows them |
| No navmesh | A patient cannot route around furniture | Only matters if patients cross the gondola; documented in `patient_actor.gd` and here |
| No export preset | Packaged builds would omit `*.json` | Recorded in `data/README.md` and the production report |
| Two implementations of the disclosure rules | Silent divergence | Parity checks in both test suites |
| Diagnosis detection is heuristic | A subtly diagnostic patient line could pass | Reviewer gate; the check is a tripwire, not a guarantee |
