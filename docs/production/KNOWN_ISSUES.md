# Known issues — PPS

**Last reconciled:** 2026-12-20 (Milestone C and four-pharmacy static lineup changes). The numbered audit below
originated at PROMPT 18 on 2026-12-06; unchanged dated entries remain historical unless
updated here. “Fixed” means fixed on this branch and re-validated. Nothing is hidden or
waived to improve the status.

The shared pharmacy entry adapter, J & J production entry and selected Kronum wrapper
colliders/anchors are newly authored on this branch but have **not** been imported or run
in Godot. See `FOUR_PHARMACY_PRODUCTION_LINEUP_STANDARDIZATION_2026-12-20.md`; do not mark
these runtime contracts as verified until the documented headless tests and manual camera/
collision walkthrough have run.

## Release-blocking (current checkout runtime not verified)

1. **Current-checkout Godot import/runtime is unverified in this workspace.** Godot is not
   installed here and `.godot/` is absent. Older repository evidence does document Godot
   captures/tests, including Adom/J & J walkthrough reports and the 2026-12-19 four-pharmacy
   headless smoke report (41 checks, 0 failures); those runs have not been reproduced against
   this checkout in this audit. They do not prove current import, interactive play, release
   builds, target-device performance, or all-scene correctness.
2. ~~`theme/tokens.ttheme` unloadable~~ — **fixed this pass**: renamed to
   `theme/tokens.tres`, 22 references updated. The scene-graph risk class remains:
   only engine import can prove it.
3. ~~Connection `from` path and node-path bugs~~ — **fixed this pass** (3 scripts,
   6 scenes; validator strengthened). Godot runtime connection resolution is still
   unobserved.
4. **`run/main_scene` is `scenes/boot/foundation_check.tscn`** — the self-test, not the
   game. Flipping it to `scenes/ui/splash.tscn` is a release decision for the owner;
   this audit did not flip it.
5. **No in-game Save: `user://progress.json` is never written at runtime.**
   `progress_screen.gd` reads it; `tools/learning/progress_store.py` writes it (Python,
   tested) but no GDScript consumer/writer is wired into any scene. "Save and review
   progress" (test step 18) is therefore **not delivered in the playable game**.
6. **`pps_encounter.cfg` has no consumer.** The whole menu→selection flow persists the
   choice; nothing applies it to the pharmacy scene. Selection is decorative until the
   encounter-wiring phase lands.
7. **Assessment is a Python engine.** `assessment_engine.py` is tested; no Godot
   equivalent is called by the game; `results_screen.tscn` has never been driven by a
   real run. The UI ↔ clinical engines are not connected at runtime.
8. **`progress_screen.gd` milestone rules are a hand-mirrored copy** of
   `progress_store.py`. Keys were reconciled against `data/learning/milestones.json` and
   the store's attempt schema this pass (null-`critical_failure` handling fixed), but
   the mirror has never executed; if the two ever disagree, the Python store wins.

## Content and clinical status

9. **Nothing clinical is reviewed by a clinician.** Medicine records: `needs_review:
   true`, `reviewed_by: null`, status `source_checked`. Scenarios/learning files: same.
10. **Ghana STG 7th ed. is `toc_verified` only** — contents never read. Dependent
    grading (chest pain/ACS, thunderclap headache) inherits that status and must be
    re-graded after a clinician reads the chapters.
11. **No dosing guidance exists** anywhere by design; rubric WF-09 is `not_checked`.
    Any future addition of dose rules without clinician signature is a release defect.
12. **Legal summaries are paraphrase, not law.** `data/legal/ghana/pharmacy_practice.json`
    cites Acts 489/857 and FDA/PCG guidance with URLs; it has not been re-verified by a
    lawyer and is for training context only.
13. **Patient dialogue is fact-only but unreviewed**; disclosure/adverse silences are
    deliberate and documented, yet not clinician-signed.

## Engineering gaps and debts

14. **`export_presets.cfg` authored blind** — never loaded by Godot; option names may be
    incomplete; editor will flag what it wants. No build exists. See
    `PLATFORM_COMPATIBILITY_REPORT.md`.
15. **Export templates unreachable** from the authoring environment (blocked release-asset
    host). Builds must be produced by the owner on an unrestricted machine.
16. **No current Environment 01 target-device performance sign-off exists**; see
    `PERFORMANCE_REPORT.md`. Static-only results as of 2026-12-20: 107,992 triangles;
    `verify_environment.py`'s coarse draw-call heuristic is 140 (GLB nodes + 10 lights);
    `profile_environment.py`'s primitive/frustum model is 305 calls for full-room overview
    and 21–36 for its analytic eye-level views. These are distinct structural estimates,
    not measured runtime draw calls/FPS. The ≤40 target is not considered verified.
17. **Current `tools/validate_assets.py` result: 0 errors, 289 warnings**: 257
    multi-primitive advisories, 30 material-name warnings, and 2 missing-provenance-extra
    warnings. Breakdown/action triage is in
    `ENVIRONMENT_MILESTONE_C_B_AUDIT_2026-12-20.md`; warnings are not waived.
18. **`check_assembly` reports 550 interpenetration pairs** (furniture within
    architecture tolerance). Cosmetic, recorded, not release-reviewed visually.
19. **Foundation self-test says "12 input bindings"** in the README — stale number
    (17 actions exist and the self-test itself checks 17 required ones). Documentation
    drift, not a functional defect.
20. **`.godot/` import cache is absent in the current workspace.** A 2026-12-19 smoke
    report documents a prior successful import pass after cache generation, so “never
    generated” is not a supported project-wide statement. A clean/current checkout still
    needs its own fresh import and first-import diagnostics before export.
21. **UI scale at 150%** applied at root `content_scale_factor`; per-scene breakage at
    that scale is unverified; the HUD's wide `offset_left/right = 420` anchors may clip
    on narrow windows.
22. **`results_screen.open()` without `set_assessment()`** logs a warning and shows an
    empty panel (preview behaviour) — by design, but the empty state is ugly if ever
    reached in production flow.
23. **Ambience loop re-arm** (`finished` → `play()`) has never been heard; seam behaviour
    on HD-class audio stacks is unverified.
24. **One inventory batch is at/below its reorder threshold** — deliberate training
    content, but anyone testing stock warnings for the first time will trip on it.
25. **`feedback_banner.gd` cites the reduced-motion flag** in a comment but gates no
    animation (none exists). Honesty comment, not a defect.
26. **No accessibility audit** with assistive technology; static contrast arithmetic only.
27. **Audio licence record is "author asserts synthesis"**, which is accurate but
    self-attested; no third party has audited the WAVs.
28. **Kronum raw GLB public-hosting clearance is unresolved.** The checked-in creator licence
    permits use in a packaged product only when the asset is not offered as a standalone
    file, and prohibits redistribution of raw/modified GLBs. The asset register asserts
    owner-confirmed permission for repository redistribution, but no separate creator grant
    is checked in. Treat direct public-source hosting of
    `assets/pharmacy_03/PPS_ENV_KRONUM_COMMUNITY_PHARMACY.glb` as clearance-required until
    rights-holder permission covering that distribution is documented. See the Milestone C/B
    audit report.

## Fixed during this audit (for regression memory)

- `theme/tokens.ttheme` → `tokens.tres` (would have failed all UI loads).
- `$SafeArea/Column/Back` → `$SafeArea/Column/Header/Back` (3 scripts; 6 scenes'
  connection paths likewise; `validate_ui.py` now enforces connection `from` existence).
- `footstep_tracker.gd` dropped the engine-method dynamic call (`is_on_floor`).
- (P17) `progress_screen.gd` null-critical-failure false positives.
