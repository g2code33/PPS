# PPS Documentation Index

Four categories, matching who reads what. Every document is a living specification —
update it in the same change that alters the thing it describes.

---

## `project/` — orientation and governance

| Document | Read it when |
| --- | --- |
| [`project/PROJECT_OVERVIEW.md`](project/PROJECT_OVERVIEW.md) | **First.** Identity, vision, users, scope, constraints, platforms |
| [`project/DECISIONS.md`](project/DECISIONS.md) | Before proposing anything architectural. 11 ADRs, including open ones |
| [`project/PRODUCTION_ROADMAP.md`](project/PRODUCTION_ROADMAP.md) | Planning a milestone; checking dependencies |
| [`project/arena-agent-prompt-template.md`](project/arena-agent-prompt-template.md) | Standing handoff rules for agents in this repo (branch fixed, push/PR/tag policy, verification commands, honesty rules) |
| [`project/DEVELOPMENT_LOG.md`](project/DEVELOPMENT_LOG.md) | Knowing what was *actually* done and verified |

## `design/` — what the game is

| Document | Contents |
| --- | --- |
| [`design/GAME_DESIGN_DOCUMENT.md`](design/GAME_DESIGN_DOCUMENT.md) | Core loop, the 13-step workflow (`WF-01…13`), modes, patient model, assessment philosophy |
| [`design/VISUAL_DESIGN_BIBLE.md`](design/VISUAL_DESIGN_BIBLE.md) | Visual thesis, palette, materials, lighting, realism rules, UI layout |
| [`design/UI_AUDIO_DESIGN.md`](design/UI_AUDIO_DESIGN.md) | **UI & audio system: palette, typography, screen inventory, overlay rules, audio buses & inventory, accessibility, mobile status — every claim labelled verified or not** |
| [`design/PHARMACY_ARCHITECTURAL_BLUEPRINT.md`](design/PHARMACY_ARCHITECTURAL_BLUEPRINT.md) | **Start here for the building.** Final dimensions, banding logic, sightlines, lighting, materials, open assumptions |
| [`design/PHARMACY_FLOOR_PLAN.md`](design/PHARMACY_FLOOR_PLAN.md) | Coordinate tables (generated), zones, partitions, openings, circulation corridors |
| [`design/PHARMACY_ZONE_SPECIFICATIONS.md`](design/PHARMACY_ZONE_SPECIFICATIONS.md) | Per-zone functional requirements, Z1–Z10 |
| [`design/PHARMACY_FURNITURE_PLACEMENT.md`](design/PHARMACY_FURNITURE_PLACEMENT.md) | All 24 objects with extents, heights, budgets, collision flags |
| [`design/PHARMACY_INTERACTION_POINT_MAP.md`](design/PHARMACY_INTERACTION_POINT_MAP.md) | 18 interaction points and their `WF-` dependencies |
| [`design/PHARMACY_ARCHITECTURAL_MODULES.md`](design/PHARMACY_ARCHITECTURAL_MODULES.md) | Reusable kit pieces, connection contracts, material set |
| [`design/PHARMACY_ENVIRONMENT_SPECIFICATION.md`](design/PHARMACY_ENVIRONMENT_SPECIFICATION.md) | Superseded first-pass spec — retained for history; superseded by the blueprint |
| [`design/PRODUCT_INTERACTION_NOTES.md`](design/PRODUCT_INTERACTION_NOTES.md) | Per-asset notes for the 32 products and devices: movable part, action kind, axis, intent |
| [`design/CLINICAL_CONTENT_SPEC.md`](design/CLINICAL_CONTENT_SPEC.md) | Clinical data schemas, sourcing standard, review workflow, rubric + safety gate |

## `technical/` — how it is built

| Document | Contents |
| --- | --- |
| [`technical/TECHNICAL_ARCHITECTURE.md`](technical/TECHNICAL_ARCHITECTURE.md) | System boundaries, directory layout, conventions, physics layers, input, testing |
| [`technical/PLAYER_CONTROL.md`](technical/PLAYER_CONTROL.md) | **Player movement, camera rig, input intents, animation sync, settings — and what is not yet verified** |
| [`technical/INTERACTION_SYSTEM.md`](technical/INTERACTION_SYSTEM.md) | **Interaction framework: detection, verbs, prompts, carrying, input separation, verification status** |
| [`technical/MEDICINE_DATABASE.md`](technical/MEDICINE_DATABASE.md) | **Medicine records, stock ledger, verification gate, what is and is not validated** |
| [`technical/MEDICINE_DATABASE_AUDIT.md`](technical/MEDICINE_DATABASE_AUDIT.md) | **Milestone A audit:** current catalogue/schema, stable IDs, runtime and inventory contracts, asset mapping, gaps and next-step boundary |
| [`technical/FORMULARY_DATABASE_REVIEW.md`](technical/FORMULARY_DATABASE_REVIEW.md) | Review of the main-branch formulary prototype: provenance, Ghana applicability, duplicated IDs/data stores, inventory and runtime integration, and recommendations |
| [`technical/PERFORMANCE_STRATEGY.md`](technical/PERFORMANCE_STRATEGY.md) | HD 520 budgets: geometry, draw calls, lighting, textures, measurement method |

## `production/` — how content is made

| Document | Contents |
| --- | --- |
| [`production/3D_ASSET_PIPELINE.md`](production/3D_ASSET_PIPELINE.md) | The 7-stage workflow: generation → Blender → validation → export → import → integration → testing |
| [`production/ASSET_STANDARD.md`](production/ASSET_STANDARD.md) | **Normative.** Naming, orientation, budgets, UVs, collision, export settings, validation gate |
| [`production/ENVIRONMENT_PRODUCTION_PLAN.md`](production/ENVIRONMENT_PRODUCTION_PLAN.md) | Work breakdown for Environment 01: every component, method, interactivity, build order |
| [`production/TOOL_LICENSING_REGISTER.md`](production/TOOL_LICENSING_REGISTER.md) | Researched licence status of every production tool — **read before generating any asset** |
| [`production/MASTER_ASSET_INVENTORY.md`](production/MASTER_ASSET_INVENTORY.md) | **All 106 assets** with dimensions, materials, interaction, collision, method, licence |
| [`production/ASSET_PRODUCTION_ORDER.md`](production/ASSET_PRODUCTION_ORDER.md) | 10 batches in dependency order, each with a demonstrable gate |
| [`production/ASSET_DEPENDENCY_MAP.md`](production/ASSET_DEPENDENCY_MAP.md) | What blocks what; critical path; external dependencies |
| [`production/AI_ASSET_GENERATION_BRIEFS.md`](production/AI_ASSET_GENERATION_BRIEFS.md) | Per-asset briefs, and where AI generation is *not* appropriate |
| [`production/ASSET_QUALITY_CHECKLIST.md`](production/ASSET_QUALITY_CHECKLIST.md) | The three-stage gate every asset must pass |
| [`production/ARCHITECTURE_PRODUCTION_REPORT.md`](production/ARCHITECTURE_PRODUCTION_REPORT.md) | The architectural shell: what was built, validation results, limitations, next stage |
| [`production/FURNITURE_PRODUCTION_REPORT.md`](production/FURNITURE_PRODUCTION_REPORT.md) | **The furniture collection: all 27 assets, dimensions, placement, validation, limitations** |
| [`production/PRODUCT_PRODUCTION_REPORT.md`](production/PRODUCT_PRODUCTION_REPORT.md) | **Medicines, packaging and clinical equipment: all 32 assets, sizing decisions, blank-label policy, validation** |
| [`production/ENVIRONMENT_PRODUCTION_REPORT.md`](production/ENVIRONMENT_PRODUCTION_REPORT.md) | **The assembled room: completeness, import status, performance findings, navigation readiness, outstanding work** |
| [`production/FOUR_PHARMACY_PRODUCTION_LINEUP_STANDARDIZATION_2026-12-20.md`](production/FOUR_PHARMACY_PRODUCTION_LINEUP_STANDARDIZATION_2026-12-20.md) | **Shared four-pharmacy entry contract, J & J promoted entry, static anchors/collision changes, licensing and runtime gaps** |
| [`production/PLAYER_PRODUCTION_REPORT.md`](production/PLAYER_PRODUCTION_REPORT.md) | **PROMPT 10 report: player system, four asset-export defects found and fixed, negative-test evidence, unverified claims** |
| [`production/INTERACTION_PRODUCTION_REPORT.md`](production/INTERACTION_PRODUCTION_REPORT.md) | **PROMPT 11 report: 26 interactive objects, six negative tests, two real bugs found by validating** |
| [`production/MEDICINE_PRODUCTION_REPORT.md`](production/MEDICINE_PRODUCTION_REPORT.md) | **PROMPT 12 report: medicine records, ledger-based stock, verification gate, five negative tests** |
| [`technical/PATIENT_DIALOGUE.md`](technical/PATIENT_DIALOGUE.md) | **Patient simulation: fact-only dialogue, disclosure rules, arrival/consultation phases, character integration, what it cannot do** |
| [`production/PATIENT_PRODUCTION_REPORT.md`](production/PATIENT_PRODUCTION_REPORT.md) | **PROMPT 13 report: deliverables vs brief, 9/9 validators, 32/32 lint, unexported cast, runtime gap** |
| [`production/DISPENSING_PRODUCTION_REPORT.md`](production/DISPENSING_PRODUCTION_REPORT.md) | **PROMPT 14 report: dispensing workflow, 178 tests, 12 validators, 36/36 lint, no runtime** |
| [`production/CLINICAL_PRODUCTION_REPORT.md`](production/CLINICAL_PRODUCTION_REPORT.md) | **PROMPT 15 report: clinical practice foundation, 372 tests, 0/0 validator, referral-correct scenarios, no runtime** |
| [`technical/CLINICAL_PRACTICE_FOUNDATION.md`](technical/CLINICAL_PRACTICE_FOUNDATION.md) | The clinical layer: reasoning model, safety gate, evidence grading, equipment binding, referral discipline |
| [`technical/CLINICAL_SYSTEMS_INVENTORY.md`](technical/CLINICAL_SYSTEMS_INVENTORY.md) | **Phase 1 audit:** current clinical systems, data counts, integration gaps, clinical-review limitations and tests reproduced on the current checkout |
| [`production/LEARNING_AND_ASSESSMENT_PRODUCTION_REPORT.md`](production/LEARNING_AND_ASSESSMENT_PRODUCTION_REPORT.md) | **PROMPT 16 report: learning modes, scenario engine, pp_wf_rubric_v1, safety gate, 163 tests, no runtime** |
| [`production/LEARNING_VALIDATION.json`](production/LEARNING_VALIDATION.json) | Machine-readable validation record for PROMPT 16 |
| [`production/UI_AUDIO_PRODUCTION_REPORT.md`](production/UI_AUDIO_PRODUCTION_REPORT.md) | **PROMPT 17 report: professional UI, audio kit, overlay layer, 0 validator errors, no engine run — not render/device verified** |
| [`production/UI_AUDIO_VALIDATION.json`](production/UI_AUDIO_VALIDATION.json) | Machine-readable validation record for PROMPT 17 |
| [`production/QA_TEST_REPORT.md`](production/QA_TEST_REPORT.md) | **PROMPT 18 QA: audit, 17-step checklist vs reality, defects found/fixed, full regression evidence** |
| [`production/PERFORMANCE_REPORT.md`](production/PERFORMANCE_REPORT.md) | **PROMPT 18: no measurements possible; static evidence and required measurement plan; no target claimed** |
| [`production/PLATFORM_COMPATIBILITY_REPORT.md`](production/PLATFORM_COMPATIBILITY_REPORT.md) | **PROMPT 18: presets authored for Win/Linux/Android/iOS; nothing built or tested; iOS toolchain absent** |
| [`production/KNOWN_ISSUES.md`](production/KNOWN_ISSUES.md) | **PROMPT 18: every known defect, fixed or not, with severity and disposition** |
| [`production/RELEASE_READINESS_REPORT.md`](production/RELEASE_READINESS_REPORT.md) | **PROMPT 18 verdict: NOT READY FOR RELEASE; milestone-gated path to a release candidate** |
| [`technical/LEARNING_MODES_AND_ASSESSMENT.md`](technical/LEARNING_MODES_AND_ASSESSMENT.md) | Learning & assessment: Guided vs Independent, competency levels, scoring model, milestones, privacy-conscious persistence |
| [`technical/DISPENSING_WORKFLOW.md`](technical/DISPENSING_WORKFLOW.md) | The dispensing engine: three-state checks, decision policy, sixteen steps, label, audit |
| [`design/PHARMACY_ENVIRONMENT_AS_BUILT.md`](design/PHARMACY_ENVIRONMENT_AS_BUILT.md) | The room as built: zone table, lighting values, known limitations |
| [`production/ASSET_REGISTER.md`](production/ASSET_REGISTER.md) | Per-asset provenance. Compulsory, and machine-checked |

## Tooling

| Path | Purpose |
| --- | --- |
| `tools/ui/validate_ui.py` | P17: scene structure, resource refs, connection targets, audio-register bytes/duration, disclaimers, 44 px button floor |
| `tools/audio/generate_audio.py` | P17: synthesises the 26 original WAVs; writes `AUDIO_REGISTER.json` |
| `tools/validate_assets.py` | Enforces `ASSET_STANDARD.md` §8.1 on every `.glb`; cross-checks the register. Accepts `.` as an optional project-root argument |
| `tools/environment/validate_pharmacy_contract.py` | Static text-level checks for the four pharmacy entry IDs, resource paths, spawn markers and preserved J & J candidate compatibility; not a Godot parser |
| `tools/floorplan/generate_floorplan.py` | Generates the floor-plan SVGs and **validates** zone/furniture/corridor geometry |
| `tools/floorplan/plan_data.py` | Single source of truth for every coordinate in the design docs |
| `tools/assets/asset_inventory_data.py` | Single source of truth for the 106-asset inventory |
| `tools/assets/generate_asset_docs.py` | Regenerates the inventory, dependency and order documents |
| `scenes/boot/foundation_check.tscn` | Project self-test: engine, renderer, inputs, theme, physics layers |

---

## Conventions, one line each

- Clinical facts never live in scripts — they live in `data/` with a `source` field.
- No autoload until a second consumer needs it.
- No asset is committed without a row in `ASSET_REGISTER.md`.
- No claim that something works without it having been run.
- Measure performance; never estimate it into a report.
- Match the existing system, or supersede it with an ADR — never duplicate it.
