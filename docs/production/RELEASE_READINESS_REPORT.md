# Release readiness report — PROMPT 18 (2026-12-06)

**Verdict: NOT READY FOR RELEASE. READY FOR ENGINE-GATED QA ONLY, AND ONLY AFTER THE
OWNER INSTALLS A GODOT 4.7.2-STABLE TOOLCHAIN. No platform build exists; no engine has
ever executed this project; no clinician has reviewed the content. Await the owner's
explicit approval before any further work, release step or distribution.**

## 1. Overall project status

Specification and implementation are complete through PROMPT 17, all machine-checkable
validation passes, and PROMPT 18's audit itself found and fixed five real defects
(including a guaranteed-fatal theme extension and a broken connection-path class). The
project has nevertheless never been run. It is a **statically coherent, unexecuted**
build, not a tested one.

## 2. Features fully implemented (statically verified, not engine-verified)

- 3D environment: shell, furniture, products, lighting, collision, spawn points
  (GLBs validated in pipeline).
- Player: controller, input router, camera rig, character visual, settings overlay.
- Interaction system + 26 anchored interactive objects; interaction prompt UI.
- Medicine database: 5 demonstration records, verification gate, ledger-backed stock
  (6 batches, 1 intentionally at reorder threshold), audit trail.
- Patient system: fact-only dialogue, disclosure rules, 6 patient scenarios, staging.
- Dispensing: 16-step workflow, three-state checks, decision policy, label render, audit.
- Clinical foundation: red-flag screening, referral discipline, 13 WF criteria.
- Learning & assessment: Guided/Independent modes, 6 difficulty-mapped levels,
  6 learning cases, `pp_wf_rubric_v1` (100-weighted, §6.2 normalisation, §6.3 safety
  cap 50), 10 competency areas, 8 milestones, Python progress store (atomic, pseudonymous).
- Professional UI: splash, menu, selection flow, settings, help, progress, pause,
  results, HUD, feedback banner, info cards — theme v2, 18 icons, disclaimers.
- Audio: 26 synthesised WAVs, buses, volumes/mute persisted, ambience + observed steps.
- Build configuration: `export_presets.cfg` for Windows/Linux/Android/iOS (never loaded).

## 3. Features partially implemented

- Save/progress: reading works in UI; **no runtime writer exists**; the Python store is
  tested but unwired; "Continue practice" re-enters the room (documented).
- Encounter orchestration: selection persists; **runtime consumes nothing of it**;
  dispensing/assessment are not driven by the playable scene end-to-end.
- Performance: configuration preset for weak GPUs in place; **zero measurements**;
  draw calls statically exceed the ≤40 aspiration (83–109).
- Accessibility: contrast math, focus-on-open, 44 px targets, UI scale, reduced-motion
  flag — **no assistive-technology audit, no device pass**.
- Mobile: landscape preset, touch emulation, targets — **zero devices, zero evidence**.
- In-game credits/attribution screen: absent (currently nothing requires it; would be
  mandatory the moment any attributed asset ships).

## 4. Features not implemented

- Any export/build of any platform (templates unreachable here; owner must build).
- Mid-encounter save/resume; session recorder; clinical-data autoloads (ADR-004 foresees).
- Any clinician sign-off artifact (`reviewed_by` is null everywhere by design).
- Encounter→assessment→progress end-to-end runtime path.
- iOS build of any kind; Apple signing anything.
- Automated in-engine test execution (no binary).

## 5. Tests that pass (static/Python)

validator coverage: assets (0 errors) · assembly (0) · cross-file GDScript refs (0) ·
interaction · medicine · patient scenarios · dispensing · clinical (0/0) · learning (0/0) ·
UI (18 scenes, 0/0) · all Python suites: 170 + 178 + 372 + 163 + medicine checks.
gdlint clean everywhere. Secret scan clean. Absolute-path scan clean.

## 6. Tests that failed (and were fixed)

- `tools/player/check_gdscript_refs.py` — 5 errors → 0 (see QA report §2).
- P17 residue `progress_screen.gd` null-`critical_failure` milestone bug → fixed.
- Theme extension defect (would have failed all UI loads) → fixed (`.tres`).
- Sanity: engine-runtime behaviour remains untestable — the class of failure no static
  check sees.

## 7. Performance measurements

None possible (see `PERFORMANCE_REPORT.md`). No frame rate, memory or CPU figure is
claimed. Static GLB budget ~65.8k tris (44 % of 150k), 24 materials, 83–109 draw calls.

## 8. Clinical content verification status

**Unverified by humans.** `toc_verified` STG; `source_checked` medicine records;
`needs_review: true` everywhere; WF-09 never checked; no dosing anywhere; disclaimers
machine-checked present. **Clinician review of the complete corpus is a hard gate before
any release claim.**

## 9. Platform export status

See `PLATFORM_COMPATIBILITY_REPORT.md`. All presets: authored, unvalidated, unbuilt,
untested. iOS: additionally Apple-toolchain-blocked. Windows/Linux: blocked on templates
download in the authoring environment; buildable by the owner.

## 10. Offline functionality status

Statically: no runtime network references exist (grep across scripts/scenes: none); all
data local (`data/`, `assets/`); saves local (`user://`); Godot needs no network to run;
WAVs local. **Execution has never occurred, so "works offline" is asserted from code
reading only — plausible, unproven.** Requires: airplane-mode launch test on the target
machine.

> **Addendum 2026-12-20 (networking scaffold).** The "no runtime network
> references" claim above is now **false as written**: `scripts/network/`
> (`OnlineManager`, `ClinicalOnlineService`, `CoopSessionManager`) and the two
> menu UI hooks exist. The offline property itself still holds *by
> construction* — the backend ships `enabled = false`, `_ready()` makes zero
> requests, and every request path is gated on that flag — but it is now a
> claim about a gate, not about absence. Verify with an airplane-mode launch
> as originally required. Contract: `docs/technical/NETWORKING_AND_ONLINE.md`.
> Nothing under `scripts/network/` has ever executed in the engine.

## 11. Remaining risks (top)

1. Engine import fails on something no validator sees (import chain, shader/material
   incompatibilities on GL Compatibility, SVG import size/settings).
2. End-to-end flow does not exist at runtime (steps 16–18 of the QA checklist).
3. HD 520 frame time exceeds budget (draw calls already suspect).
4. Clinical content is wrong in the ways unreviewed study material is always wrong.
5. Undefined-but-present runtime edge: first-open import errors on the owner's machine.
6. Export presets wrong in ways only the editor's validator surfaces.
7. Scope creep into pre-release "just one more feature" (ADR-004 exists to prevent).

## 12. Recommended next milestones (in order; each gated on owner approval)

1. **M-RC-1 Engine gate.** Owner installs Godot 4.7.2-stable + templates; project opens;
   all first-import errors fixed; `foundation_check` prints PASS; `pharmacy_play` loads;
   fix whatever surfaces (expect: theme, connections, import flags, signal signatures).
2. **M-RC-2 Scripted smoke.** Run headless scene loads; run `tests/ui_test.gd` for real;
   make it part of a pre-commit habit; flip `run/main_scene` to `splash.tscn` only on
   owner sign-off after M-RC-1.
3. **M-RC-3 Manual playthrough.** The 17-step checklist in `QA_TEST_REPORT.md` executed
   by the owner on the EliteBook, pass and fail paths, with `DEVELOPMENT_LOG.md` entries.
4. **M-RC-4 Wire the loop.** Encounter orchestration: apply `pps_encounter.cfg` in
   `pharmacy_play`, run `assessment_engine.py` logic via its GDScript gate (already
   written as `assessment_gate.gd`), write `progress.json` from the runtime (schema
   exists), drive `results_screen` from a real run.
5. **M-RC-5 Measure.** PERFORMANCE_REPORT §4 on the target machine; optimise only what
   fails; re-measure.
6. **M-RC-6 Mobile pass.** Physical Android device (one), landscape, touch, performance;
   iOS only if Apple toolchain exists; otherwise defer iOS explicitly.
7. **M-RC-7 Clinician board.** Named reviewer(s) sign or reject every record, scenario,
   counselling line, rubric and legal summary; flip `needs_review` only on signature;
   re-grade STG-dependent cells.
8. **M-RC-8 Release engineering.** Presets validated in editor; builds produced,
   checksummed, smoke-tested, licence screen added, version bumped past `0.1.0-dev`,
   release notes drafted. **Owner presses the release button, not the agent.**

Also mandatory before any distribution: `KNOWN_ISSUES.md` stays public, and no marketing
sentence may claim accreditation, university approval, or clinical efficacy.

## Stop

Per the directive, work stops here. Nothing has been published, distributed, pushed, or
tagged. Commits await owner instruction.
