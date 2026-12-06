# PROMPT 13 — Patient Generation, Character Behaviour & Dialogue Engine

## Production report

**Phase status: complete for the requested foundation, unverified at runtime.**

That sentence is the whole report in miniature. Everything that can be checked
without a Godot binary has been checked and is green; everything that requires
running the engine has **not** been run, and nothing here claims otherwise.

---

## 1. Deliverables against the brief

| # | Requirement | Delivered | Evidence |
| --- | --- | --- | --- |
| 1 | Inspect and reuse existing systems | Inspected player/character/animation/interaction/medicine systems; reused `CharacterBody3D`, the shared skeleton and clip names, the `CharSlot_*` placement data, the draft-07 schema subset from `tools/medicine`, and the generated-scene pipeline | Diff touches only new patient scripts plus one line-level fix in `check_gdscript_refs.py` |
| 2 | Patient profiles (identity, complaint, history, medicines, allergies, risk factors, objectives, outcomes) | `scenario.schema.json` + 2 records, 28 facts, 28 intents | `validate_scenarios.py` PASS |
| 3 | Arrival, waiting, approach, consultation, departure | `patient_actor.gd` (5 states) + `patient_session.gd` (7 phases) | Linted; GDScript lifecycle test written, **not run** |
| 4 | Selectable dialogue, contextual responses, free text where feasible, history, categories, per-patient disclosure | `dialogue_engine.gd`, `patient_console.gd` | 81 Python checks PASS |
| 5 | Greeting → complaint → symptoms → history → medication → allergy → next steps → counselling → referral | Intent categories in both records; console groups them | `validate_scenarios.py` asserts counselling reachability |
| 6 | Reusable states, controlled behaviour, no random interruption | Explicit state/phase enums; zero autonomous transitions; fixed queue order | Code review; documented in PATIENT_DIALOGUE §3 |
| 7 | Educational accuracy; no invented facts; scenario data is authoritative | No generation path exists; unmatched questions deflect; engine refuses malformed scenarios | Tests assert deflection discloses nothing |
| 8 | Testing: multiple profiles, incomplete histories, repeated questions, branching, completion | 2 profiles, a willingness-gated incomplete history, repeat handling, cross-scenario branching, completion and unwinnability | `test_dialogue.py` PASS (81 checks), 10 validator mutations caught |
| 9 | Schemas, engine, example scenarios, character integration, documentation | All five, plus staging and UI | This document, `PATIENT_DIALOGUE.md`, `data/README.md` |
| 10 | Do not implement dispensing or final assessment | Neither exists; `summary()` returns no score | Asserted by test |

---

## 2. Validation performed

Everything below was executed in this session.

| Check | Result |
| --- | --- |
| `tools/player/check_gdscript_refs.py` | **PASS** — 27 scripts, 0 errors |
| `tools/player/validate_player_rig.py` | **PASS** — 0 errors |
| `tools/environment/verify_environment.py` | **PASS** — 0 errors |
| `tools/interaction/validate_interaction.py` | **PASS** — 0 errors |
| `tools/medicine/validate_medicine_data.py` | **PASS** — 0 errors |
| `tools/medicine/test_medicine_data.py` | **PASS** — 0 failures |
| `tools/patient/validate_scenarios.py` | **PASS** — 0 errors, 2 scenarios / 28 facts / 28 intents |
| `tools/patient/test_dialogue.py` | **PASS** — 81 checks, 10 mutations |
| `tools/validate_assets.py` | **PASS** — 0 errors |
| `gdlint` over every `.gd` | **32 / 32 clean** |

**Validators: 9 / 9 green. Lint: 32 / 32 clean.**

### Not executed

- `tests/patient_dialogue_test.gd` — **never run.** No Godot binary is obtainable
  in this environment. It is written and linted so it can run on the first machine
  that has one.
- No scene has been opened. `pharmacy_play.tscn` was regenerated and its text is
  correct by inspection, not by loading.

---

## 3. Content produced

| Record | Level | Patient (fictional) | Character | Facts | Teaching point |
| --- | --- | --- | --- | --- | --- |
| `scn_headache_adult` | 100 | Kwame, 34 M | `PPS_CHAR_PATIENT_ADULT_M` | 14 | Straightforward presentation with a negative danger-sign screen; the skill is systematic questioning |
| `scn_cough_adult` | 200 | Ama, 22 F | `PPS_CHAR_PATIENT_ADULT_M` | 14 | Deliberately vague duration; requires persistence and explicit danger-sign screening before any recommendation |

Both are `status: "draft"`, `needs_review: true`, `fictional_patient: true`.
**Zero scenarios are clinically reviewed.** The review gate is identical to the
medicine database's: `clinically_reviewed` without a named reviewer and a date is
a validation error.

### Character coverage — the honest number

**1 of 8 cast members is exported.** Both shipped scenarios deliberately use the
one that exists. A child, elderly, female or mother-with-infant case cannot be
staged yet, and the system says so in three places rather than failing silently:

1. the validator rejects a scenario naming an unexported hero;
2. `PatientView` returns the reason and instancing is skipped — no stand-in model;
3. the reception panel lists the blocked slots.

---

## 4. Assets

No new art was produced in this phase. The only 3D asset used is
`PPS_CHAR_PATIENT_ADULT_M.glb`, which already has a register entry. The two new
scene nodes (`Patients`, `PatientConsole`) are nodes in a generated scene, not
assets; nothing is generated on the fly at runtime, and no `.glb`, texture or
material was introduced.

`tools/validate_assets.py` PASS confirms no unregistered asset was added.

---

## 5. Decisions worth recording

| Decision | Why |
| --- | --- |
| Patient speech is scenario facts only, with content-free deflections | The brief forbids generative dialogue inventing medical facts. A fallback that "says something sensible" is exactly that |
| Disclosure gated by question intent, not keyword luck | Teaches the skill: the *kind* of question is what elicits the history |
| Fixed queue order, no randomness | A teaching case must be repeatable and a bug report reproducible |
| No autonomous patient behaviour | The brief forbids random actions that interrupt scenarios |
| Completion pauses at `CLOSING` before departure | Otherwise the last requirement ends the encounter like a checklist |
| Patients instance their own body rather than filling `CharSlot` art | The environment is generated art; baking a cast into it means the cast changes on regeneration |
| No stand-in model for unexported characters | A 34-year-old man in the child slot is a worse lie than an empty chair |
| Free text is optional and mirrored by buttons | GDD §6: must never be the only way to progress |
| No navmesh | One open zone; a pathfinder would be a dependency solving a problem this room does not have |

---

## 6. Known limitations

1. **No runtime verification.** The single largest gap. Lint and cross-file checks
   cannot catch an engine-level runtime error.
2. **7 of 8 characters unexported.** Limits which cases can be staged.
3. **Diagnosis detection in patient speech is a heuristic.** It catches
   second-person and prescribing forms; a subtly diagnostic line could pass. The
   reviewer gate is the real control.
4. **Two implementations of the disclosure rules** (GDScript + Python test port),
   held together by parity checks — correspondence, not equivalence.
5. **`_find_anim()` is duplicated** between `patient_actor.gd` and
   `character_visual.gd`. Consolidating would have meant editing the player script
   mid-phase; recorded rather than silently tolerated.
6. **No navmesh** — straight-line steering only.
7. **No export preset** in the repository, so the "JSON must be in the non-resource
   export filter" trap is still untested (carried from P12).

---

## 7. Definition of done

- [x] Patient schema, validated and mutation-tested
- [x] Two example scenarios, both validated
- [x] Dialogue engine with intent-gated, repeat-aware, willingness-aware disclosure
- [x] Patient actor with explicit, non-autonomous states
- [x] Session phase machine covering arrival → consultation → departure
- [x] Character integration that instances a real GLB and refuses when it cannot
- [x] Consultation UI with grouped questions, transcript and optional free text
- [x] Behavioural tests that execute (81 checks) and a GDScript test ready to run
- [x] Documentation and this report
- [ ] **Run any of it in Godot** — impossible in this environment
- [ ] **Clinical review of either scenario** — pending a named pharmacist
- [x] Dispensing and assessment **not** implemented, per the brief
