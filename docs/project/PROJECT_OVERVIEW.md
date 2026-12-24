# PPS — The Practice · Project Overview

**Full identity:** Pharmacy Practice Simulator (PPS)
**Category:** Realistic 3D educational serious game
**Primary audience:** Pharmacy students at all academic levels
**Initial environment:** DADMUM PHARMACY — a Ghanaian community pharmacy
**Document status:** Phase 1 — baseline. Owner-approved decisions from the master directive.

---

## 1. What PPS is

PPS lets a pharmacy student walk into a realistic virtual community pharmacy, meet a
patient, take a history, assess the problem, decide whether to treat or refer,
select and dispense a medicine, counsel the patient — and be assessed on how well
they did it.

It is **not** an arcade game and **not** a quiz with a 3D background. The educational
value sits in the *workflow*: the sequence of safe professional practice, reproduced
faithfully enough that practising it transfers to a real counter.

**The one-sentence test of success:** a student who has used PPS should be better at
a real OTC consultation than one who only read about it.

## 2. Why it exists

Pharmacy students in Ghana often cannot practise consultations outside a limited
number of placement hours, and placement exposure varies widely between schools.
A simulator gives every student unlimited, repeatable, private practice with
consistent feedback — and can be paused, rewound and explained in a way a real
counter never allows.

## 3. Scope

### In scope
- A complete, walkable Ghanaian community pharmacy interior (~10 m × 7 m × 3.2 m).
- First-person **and** third-person player perspectives.
- OTC consultation workflow *and* the architecture for prescription dispensing.
- Patient dialogue with history-taking, including danger-sign screening.
- Clinical equipment interactions (BP, temperature, blood glucose, weight).
- Medicine selection, dispensing and counselling with an assessment layer.
- Guided learning mode and independent practice mode.
- Progressive difficulty keyed to academic level.

### Explicitly out of scope (for now)
- Hospital / ward pharmacy, industrial pharmacy, clinical trials simulation.
- Multiplayer or networked play.
- Photoreal cinematic cutscenes.
- Paid services, subscriptions or asset purchases.
- Native mobile builds (architected for, not built, until Phase 8).

## 4. Non-negotiable constraints

| Constraint | Consequence for design |
| --- | --- |
| **Zero-GHS AI budget** | Free generation allowances, open-source tools, procedural modelling, CC0/CC-BY assets only. No paid API may become a mandatory dependency. |
| **Intel HD 520 integrated GPU, 16 GB RAM** | GL Compatibility renderer, baked/static lighting, modest texture sizes, aggressive mesh reuse, LOD where it pays. Performance is a design input, not a polish step. |
| **Ubuntu Linux primary dev machine** | Tooling must be Linux-first. Windows support is a requirement but not the daily path. |
| **Clinical accuracy** | No invented medical facts. Clinical content lives in reviewable data files, separate from art and code, and anything uncertain is flagged, not guessed. |
| **Safety-first pedagogy** | The simulation must never reward an unsafe dispensing decision. |
| **Cross-platform intent** | Windows, Ubuntu, Android, iOS. Desktop first; no desktop-only assumptions baked into core gameplay architecture. |

## 5. Production model

```
AI GENERATION → BLENDER REFINEMENT → GODOT IMPORT → GAMEPLAY INTEGRATION → TESTING
```

AI produces raw material. Blender makes it game-ready. Godot makes it playable.
Nothing reaches gameplay without inspection. Details: `3D_ASSET_PIPELINE.md`.

## 6. Documentation map

| Document | Answers |
| --- | --- |
| `PROJECT_OVERVIEW.md` (this) | What are we building and within what constraints? |
| `GAME_DESIGN_DOCUMENT.md` | How does it play? What are the systems? |
| `VISUAL_DESIGN_BIBLE.md` | What does it look and feel like? |
| `TECHNICAL_ARCHITECTURE.md` | How is the code organised? |
| `3D_ASSET_PIPELINE.md` | How are 3D assets produced and imported? |
| `ASSET_REGISTER.md` | What assets exist and what are their licences? |
| `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` | Where is everything in the pharmacy? |
| `CLINICAL_CONTENT_SPEC.md` | How is clinical data structured and reviewed? |
| `PRODUCTION_ROADMAP.md` | What happens in what order? |
| `DEVELOPMENT_LOG.md` | What has actually been done? |
| `DECISIONS.md` | What was decided, why, by whom |

## 7. Current status

**Every production prompt through PROMPT 18 has been executed; nothing has been run in an
engine.** What exists: the full 3D pharmacy (environment, furniture, products, characters,
player), the medicine database with a ledger-backed stock model, the dialogue and
dispensing systems, the clinical foundation, the learning/assessment framework, the
professional UI and audio layer, and the PROMPT 18 audit. What does not exist: a single
Godot execution — no import, no render, no frame time, no build, no device test. The
release-readiness verdict is therefore **not ready for release**; the machine-checked
record and the honest gaps live in `docs/production/QA_TEST_REPORT.md`,
`docs/production/RELEASE_READINESS_REPORT.md` and `docs/production/KNOWN_ISSUES.md`.
See `DEVELOPMENT_LOG.md` for the dated entries and `PRODUCTION_ROADMAP.md` for what
remains before a release candidate.


## 8. Pharmacy environments

PPS currently exposes four pharmacy entry paths: **DADMUM PHARMACY** (`scenes/gameplay/pharmacy_play.tscn`), **Adom Community Pharmacy** (`scenes/pharmacy_02/pharmacy_02_entry.tscn`), **KRONUM COMMUNITY PHARMACY** (`scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn`), and a promoted **J & J PHARMACY** entry (`scenes/pharmacy_04/jj_pharmacy_entry.tscn`) reusing the Stage 2 greybox. The original J & J candidate scene and harness remain for compatibility; the new entry does not imply finished art or architectural approval. All four now expose the shared static entry contract, but Godot runtime and collision walkthrough verification remain outstanding. See `docs/production/FOUR_PHARMACY_PRODUCTION_LINEUP_STANDARDIZATION_2026-12-20.md`.
