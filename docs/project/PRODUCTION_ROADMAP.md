# Production Roadmap

**Status:** PROMPT 18 (final roadmap stage) executed 2026-12-06 — project audited, not
release-ready · Last updated 2026-12-06

> **2026-12-06 — read this before the phase table.** Phases 1–9 below describe the plan
> as written. The repository has since executed prompts through **PROMPT 17 (UI &
> audio)** and **PROMPT 18 (audit & release readiness)**; see `DEVELOPMENT_LOG.md` for
> what actually happened. No Godot executable has ever run in the authoring environment,
> so **no phase's "owner runs the build" exit criterion has been met**. The audit
> verdicts live in `docs/production/RELEASE_READINESS_REPORT.md` and
> `docs/production/KNOWN_ISSUES.md`. The phases below are kept for history; the de facto
> critical path to a release candidate is:
> engine-run gate → manual playthrough → encounter→assessment wiring → measurement pass →
> mobile pass → clinician sign-off → release engineering (each gated on owner approval).

Eight phases, as directed. Each phase is broken into milestones with **verifiable exit
criteria**. A milestone is not complete because code was written — it is complete when
the criterion is demonstrated (usually by the owner running the build).

Estimated effort is expressed in **focused sessions**, not calendar time, since pace
depends entirely on the owner's availability.

---

## Phase 1 — Foundation ✅ COMPLETE
*Repository audit, documentation, architecture, pipeline, visual spec, folder organisation.*

| Milestone | Exit criterion | Status |
| --- | --- | --- |
| M0.1 Repository audit | Findings reported from evidence; no invented status | ✅ |
| M0.2 Project scaffold | `project.godot` loads in 4.7.2; GL Compatibility; input map | ✅ |
| M0.3 Self-test scene | Foundation check runs and reports PASS | ✅ ¹ |
| M0.4 Documentation set | 8 required docs + supporting specs exist and agree | ✅ |
| M0.5 Decision register | ADRs recorded, open decisions flagged | ✅ |

¹ Written and statically reviewed; **runtime confirmation on the owner's machine is
pending** (Godot could not be executed in the authoring environment — see
`DEVELOPMENT_LOG.md`).

### Phase 2 — Foundation task (specifications) ✅ COMPLETE

| Milestone | Exit criterion | Status |
| --- | --- | --- |
| M0.6 Documentation reorganisation | Four-category structure; references verified | ✅ |
| M0.7 Asset standard | Naming, orientation, budgets, UV/collision/export rules | ✅ |
| M0.8 Tool licensing research | Every proposed tool's actual terms documented | ✅ |
| M0.9 Environment production plan | Per-component WBS with method + interactivity | ✅ |
| M0.10 Performance strategy | HD 520 budgets + measurement method | ✅ |
| M0.11 Asset validation tool | Runs, and correctly rejects non-compliant assets | ✅ |

---

## Phase 3 — Pharmacy Environment
*Architectural blockout → walkable shell.*

> Renumbered: the directive's "Phase 2" (foundation task) is complete; the environment
> build is the next phase and keeps its original milestone labels (M1.x).

| Milestone | Exit criterion | Est. |
| --- | --- | --- |
| M1.1 Blockout shell | 10×7×3.2 m room, floor/walls/ceiling, entrance opening, correct scale | 1–2 sessions |
| M1.2 Zone furniture blockout | 10 zones marked with simple massing, 1.0 m circulation verified | 1–2 |
| M1.3 First walkable build | Player can walk the shell (needs Phase 5's controller — see note) | 1 |
| M1.4 Lighting pass 1 | Daylight + practicals; three distinct lighting zones | 1 |
| M1.5 Performance baseline | Measured frame time on the owner's EliteBook, recorded here | 0.5 |

> **Sequencing note:** M1.3 depends on a minimal player controller (Phase 5 work).
> Recommendation: build a throwaway-worthy-but-reusable `PlayerController` at the
> start of Phase 2 rather than blockout blind. Walking a blockout is how you find
> that a corridor is 10 cm too narrow. **Owner to confirm this reordering.**

---

## Phase 4 — 3D Asset Production
*Furniture, shelving, products, equipment, props.*

| Milestone | Exit criterion |
| --- | --- |
| M2.1 Furniture kit | Counter, shelves, cabinets, chairs, desks — instanced in the shell |
| M2.2 Product packaging kit | Reusable packaging families with atlas textures |
| M2.3 Clinical equipment | BP monitor, thermometer, glucometer, scale, fridge (interactable-ready) |
| M2.4 Clutter & signage | Posters, labels, stationery, bags — the room stops looking empty |
| M2.5 Optimisation pass | Budgets met in the widest view; LODs where needed |

**Gate before starting:** resolve ADR-006 (Git LFS) and the AI-service licensing
question in `ASSET_REGISTER.md`.

---

## Phase 5 — Character Production
*The hardest phase. Scheduled alone for a reason.*

| Milestone | Exit criterion |
| --- | --- |
| M3.1 Base human mesh + rig | One realistic adult, correct Ghanaian proportions, clean rig |
| M3.2 Wardrobe system | Staff uniform + 3 patient outfits, swappable on one rig |
| M3.3 Animation set | Idle, walk, talk-gesture, sit, point, hand-over — no T-pose |
| M3.4 Cast assembly | Pharmacist + 3 patient archetypes (adult, elderly, child) |
| M3.5 Expression & fallback | At least brow/mouth variation; documented fallback if not affordable |

---

## Phase 6 — Gameplay Foundation
*Player, camera, interaction.*

| Milestone | Exit criterion |
| --- | --- |
| M4.1 PlayerController (first-person) | Smooth walk, look, collision on the real shell |
| M4.2 Third-person camera rig | Spring-arm, collision-aware, toggles cleanly with FP |
| M4.3 InputRouter abstraction | Keyboard/mouse + gamepad; touch-ready interface |
| M4.4 InteractionSystem | Reticle raycast, prompt, `Interactable` base, one working interactable |
| M4.5 Carry/inspect | Pick up an object, inspect it, put it down |

---

## Phase 7 — Pharmacy Simulation
*The educational core.*

| Milestone | Exit criterion |
| --- | --- |
| M5.1 Dialogue system | Branched dialogue with intent grouping; patient facts disclose on trigger |
| M5.2 Patient controller | Arrives, waits, responds, emotional state modulates answers |
| M5.3 Scenario director | Runs a scenario through the `WF-` steps; tracks progress |
| M5.4 Measurement system | BP/temperature/glucose interactions produce values from scenario data |
| M5.5 Medicine database + dispensing | Select from shelf, read label, dispense; wrong dose → wrong label |
| M5.6 Counselling | Structured counselling with required points; checked against data |
| M5.7 End-to-end encounter | One complete scenario playable start to debrief |

---

## Phase 8 — Educational Systems
*Guided mode, independent mode, assessment, progression.*

| Milestone | Exit criterion |
| --- | --- |
| M6.1 AssessmentEngine | Scores an encounter against a rubric; safety gate works |
| M6.2 Debrief screen | Specific, sourced feedback; no bare percentages |
| M6.3 Guided mode | Objectives, hints, checklists, immediate feedback |
| M6.4 Independent mode | No hints, end-only assessment, timer |
| M6.5 Progression | Unlocks/level mapping; performance-based difficulty |
| M6.6 Save/load | Session state persists; `schema_version` present |

---

## Phase 9 — Polish & Deployment
*Refinement, sound, performance, accessibility, builds.*

| Milestone | Exit criterion |
| --- | --- |
| M7.1 Animation & audio polish | Voice-less dialogue feels alive; ambience in place |
| M7.2 Performance sign-off | 60 fps at 1280×720 on the EliteBook in the full scene |
| M7.3 Accessibility pass | Text scaling, contrast, subtitle review |
| M7.4 Builds | Working Linux + Windows exports; Android/iOS plan documented |
| M7.5 Credits & licences | Every attribution honoured on screen |

---

## Critical path

```
M0 (done) → M1.3 walkable shell ─┬→ M2 assets ──┐
                                 │              ├→ M5 simulation → M6 education → M7 polish
              M4 player/camera ──┘   M3 characters┘
```

Characters (M3) run in parallel with assets (M2) — they share no dependencies.
Simulation cannot start until both are usable, because a dialogue system with no
patient to talk to cannot be tested.

## Standing risks
See `TECHNICAL_ARCHITECTURE.md` §10. The top three remain: integrated-GPU performance,
character art quality, and clinical content review capacity.
