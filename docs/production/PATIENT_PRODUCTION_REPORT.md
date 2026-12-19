# PROMPT 13 — Patient Generation, Character Behaviour & Dialogue Engine

## Production report

**Current status: implementation verified in headless Godot on 2026-12-14; see the dated addenda below.**

The original report body records an earlier validation snapshot. Its unverified
runtime statements are superseded by the dated addendum below.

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

### Limits during the original drafting session

The patient GDScript test and relevant scenes had not been run when this snapshot
was first written. The later headless runs are recorded in the verification
addendum. Rendered visual review remains outstanding.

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

1. **No rendered visual review.** The headless checks cannot confirm character
   appearance, animation quality, or the entrance's visual presentation.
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
- [x] **Run Godot headless behavioral checks** — see the verification addendum
- [ ] **Clinical review of either scenario** — pending a named pharmacist
- [x] Dispensing and assessment **not** implemented, per the brief


## Verification addendum — 2026-12-13

This is the current verification record. It supersedes the earlier statements that Godot was unavailable and runtime checks had not been run. The earlier report body remains a snapshot from before the final six-scenario set and Godot run.

### Godot behavioral checks

All checks below ran with Godot 4.7.2 in headless mode.

| Check | Result |
| --- | --- |
| Patient dialogue, identity binding, staging, and talk/listen animation timing | **PASS — 82 checks** |
| Splash, settings, focus, and reduced-motion UI | **PASS — 61 checks** |
| Dispensing rules and malformed-input regressions | **PASS — 109 checks** |
| Medicine runtime scene | **PASS — 37 checks** |
| Interaction runtime scene | **PASS — 36 checks** |
| Player movement and animation | **PASS — 40 checks** |
| Main scene boot | **PASS — exited successfully** |

The interaction scene also prints a shutdown cleanup message for two leaked `ObjectDB` instances and one resource still in use. Its 36 assertions pass, and it reports no missing-resource or parse error after the pharmacist texture restoration.

### Static and data checks

- Patient dialogue Python tests: **170 checks passed**.
- Dispensing Python tests: **178 checks passed**.
- Medicine data tests: **67 passed**.
- Clinical practice tests: **372 checks passed**; clinical scenario validation reports zero errors and zero warnings.
- Learning and assessment tests: **163 checks passed**; validation reports zero errors and zero warnings.
- UI validation: **19 scenes, zero errors, zero warnings**.
- GDScript cross-file checks: **55 scripts, zero errors**. GDScript lint passed for all 13 changed scripts.
- Player-rig, environment, interaction, medicine, and dispensing validators passed with zero errors. Python compilation and `git diff --check` passed.
- Scenario validation: **6 scenarios, zero errors, 5 demographic/model mismatch warnings**. Those scenarios remain blocked from staging rather than using the adult-male model as a stand-in.
- Asset validation: **zero errors, 229 existing primitive-count warnings**.

### Character assets and remaining limits

The pharmacist GLB’s three embedded images were restored as source files with Godot import sidecars. Godot reimported the pharmacist scene, and the player-animation test passed. No paid rigging was submitted.

The `PPS/MANUS/GAME PPS` Drive inventory contained no additional patient model sources. The only patient model remains `PPS_CHAR_PATIENT_ADULT_M.glb`; its source rights and export provenance are not recorded, so its approval remains conditional. No female, elderly, or child patient model was created. The five scenarios whose profiles do not match the adult-male model remain unstaged.

The pharmacist model was authorized for project use with the Tripo Starter plan and an export date of 2026-12-12. This verification was headless. No rendered visual review was performed, so the character’s appearance, the entrance’s visual appeal, and animation quality still need inspection in Godot’s rendered view. Scenario content also remains unreviewed by a named pharmacist.

## Verification addendum — 2026-12-14

This update supersedes the December 13 test counts and records the review fixes completed today.

### Review fixes

- A patient session now moves from `LEAVING` to `DONE` when its actor reaches `GONE`. The spawner releases the active counter session and emits `queue_finished` after the final departure. The regression drives the actor’s exit transition and its connected arrival signal.
- Dispensing checks now validate prescription object, line-item, nested object, and numeric field structure before legality logic can inspect it. Structurally valid prescriptions still follow legality before validity. Invalid prescriptions leave downstream checks unresolved.
- Approved-route checks now pass only when both prescription and source-record route evidence match. A mismatch blocks; missing route evidence stays unresolved. Python and GDScript tests cover all four outcomes and confirm source records remain available.
- UI resource wildcards now match nested path components. The Godot splash tests assert initial Continue focus and check the animated `Column` under reduced-motion mode.

### Verification results

All 24 documented validators, tests, test scenes, and the main-scene boot completed successfully with Godot 4.7.2.

| Check | Result |
| --- | --- |
| Patient dialogue, queue exit, identity binding, staging, and timed speech animation | **PASS — 91 checks** |
| UI scenes, splash focus, reduced motion, and settings | **PASS — 62 checks** |
| Dispensing rules and malformed-input regressions | **PASS — 111 checks** |
| Medicine runtime scene | **PASS — 37 checks** |
| Interaction runtime scene | **PASS — 36 checks** |
| Player movement and animation | **PASS — 40 checks** |
| Main-scene boot | **PASS — exited successfully** |

Patient dialogue Python tests passed 170 checks. Dispensing Python tests passed 192 checks. The new UI path test passed 3 checks. The UI validator checked 19 scenes with zero errors or warnings. The scenario validator reports zero errors; its five demographic/model mismatch warnings remain intentional blocks rather than substitutions.

GDScript lint passed on 14 changed scripts. Cross-file GDScript checks passed for 56 scripts. Python compilation and `git diff --check` passed. The scan of captured Godot logs found no parse errors or missing-resource errors. Asset validation passed with zero errors and 229 primitive-count warnings.

The interaction runtime scene prints a shutdown cleanup warning for two leaked `ObjectDB` instances and one resource still in use. Its 36 assertions pass. The player runtime scene passes all 40 checks without a shutdown cleanup warning. The mismatch warnings in patient tests are expected: the adult-male model is rejected for a female patient profile.

### Limits that remain

The Drive inventory for `PPS/MANUS/GAME PPS` contains no additional patient model sources. The only patient model is `PPS_CHAR_PATIENT_ADULT_M.glb`; its source rights and export provenance are unrecorded, so approval remains conditional. Five scenarios whose profiles do not match the adult-male model remain blocked from staging. No female, elderly, or child model was created, and no paid rigging was submitted.

No rendered visual review has been performed. The character’s appearance, entrance presentation, and animation quality still need inspection in Godot’s rendered view. Scenario content also remains unreviewed by a named pharmacist.
