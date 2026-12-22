# PPS — The Practice · Gameplay & Player Experience (UX) Audit

**Date:** 2026-12-22 · **Branch:** `arena/e4d6821e-pps` · **Base:** local merge of
`arena/e4d6821e-pps` and `origin/main`@`05a8bdb` ("Merge PR #17 — Build unified
pharmacy audio and dialogue system"; upstream main was rewritten to a fresh root and
force-published since this audit was first drafted — the merge re-applied cleanly with
`-X theirs`).
**Engine posture:** Godot 4.7.2-stable · GL Compatibility · Intel HD 520 / 16 GB ·
1280×720 · no heavy shaders, no screen-space tricks, ≤150k tris/room, ≤40 draw calls.

**Scope and honesty boundary.** No Godot binary has executed this project on the
authoring machine (`/home/coded/Applications/Godot-4.7.2/` does not exist; `which godot`
is empty). Findings are read statically from the tree. Runtime claims are marked
**Unverified (no engine)**; verification output is in §7.

---

## 0. The loop as it exists today

```
splash → main_menu → play_menu ─┬─ Continue ───────────────┐
                                └─ New Game → new_game_mode │
                                     → save_slot_create     │
                                     → character_select     ▼
                                     pharmacy_play.tscn (Milestone 1A reception):
                                     PATIENT_APPROACHING → WAITING_FOR_PLAYER →
                                     INTERACTION_STARTED → DIALOGUE_ACTIVE →
                                     PRESCRIPTION_HANDOVER → PRESCRIPTION_RECEIVED →
                                     PRESCRIPTION_INSPECTION → READY_FOR_NEXT_STEP
                                → (unwired) dispensing_panel → results_screen
```

Verified by reading: `splash.gd`, `main_menu.gd`, `play_menu.gd`, `new_game_mode.gd`,
`save_slot_create.gd` (→ `character_select`), `character_select.gd` (→ `pharmacy_play`),
`scripts/gameplay/play_session.gd` (ReceptionState machine). The selection flow is
established but nothing runtime consumes `user://pps_encounter.cfg`; there is no runtime
writer of `user://progress.json`; `assessment_engine.py` is never called in-game;
`dispensing_panel.tscn` + `dispensing_panel.gd` (complete DS-01…DS-16 workflow with label
and audit trail) are built but **instantiated nowhere**; `results_screen.tscn` has never
been driven. Milestone 1A currently ends at "Prescription inspected."

**PR #17 (now main) added**: `AudioManager` autoload (`res://scripts/autoload/audio_manager.gd`)
with pooled `play_ui`/`play_world`, dialogue voices, footsteps, door chime on arrival and
on IX_DOOR_ENTRANCE open/close, `pill_bottle_clink` on shelf take, and three
workflow-mapped UI cues (DS-08 proceed → `prescription_stamp`, DS-09 → `barcode_scan`,
DS-14 → `dispense_bag`). All cues no-op under `--headless`. This materially changes the
"clinical paths are silent" finding of the first draft of this audit (see §1, §6).

---

## 1. Interaction affordances & feedback

**What exists (verified).**
- Addressed-object aiming is *not* a camera ray: `interaction_sensor` selects via
  `intersect_shape` and ranks by alignment with the view camera's forward vector — in
  third person the camera cannot select whatever is between boom and player
  (`scripts/interaction/interaction_sensor.gd:4-21`).
- Addressed object gets a single thin unshaded wireframe box (1.06× AABB, no glow, no
  blink — `interaction_prompt.gd`, deliberate teaching-tool policy).
- Panel names the object, lists its verbs, lists disabled actions **with their reason**
  ("Locked — …"), and shows a result line with a timed fade.
- `prompt_lines()` composes human lines ("Open the refrigerator door"), qualified object
  names, disabled entries kept visible deliberately.
- PR #17 wired audio on **world** interaction edges: door chime, footsteps, shelf take.

**Findings.**
1. **No key glyph** — the prompt listed full verb sentences but never said which key
   fires them. **Fixed in this pass** — see §6.1.
2. **Outcome audio gap** — even after PR #17, interaction *outcomes* (activate ok/fail,
   pick-up) and dispensing *refusals* were silent; only success paths of three steps and
   two world events had cues. **Fixed in this pass** — see §6.2, using the PR #17
   `AudioManager`, not a parallel kit (the first draft of this audit used a duplicated
   `AudioKit`; discarded when the main rewrite landed).
3. **Result text is colour+words, no motion** — good. Colour-only success/fail signal
   (green vs. orange) relies on hue; noted for a later accessibility pass (icon+hue).
4. **Small medicine boxes** — outline spans the addressed AABB (a shelf, not a single
   box). Correct answer is the existing shelf grid browser (`browse` → select → `Take`),
   which is good design and intentionally kept.
5. Two-line disabled reasons are hard to scan at 13 px; low priority.

**Verdict.** Affordance structure is sound; the two real gaps (key glyph, outcome audio)
are closed. Remaining: hue-only success/fail marker; disabled-reason scan cost.

## 2. Camera & perspective transitions (V / C / zoom)

**What exists (verified).** Toggle on **V** (pad: Y-north); shoulder swap on **C** (R1);
recentre on **R**; wheel/trigger zoom in 0.30 m steps; boom clamps 0.90–4.20 m; ±0.42 m
shoulder offset with side flip; zoom inert (not broken) in first person; third person is
the default; first person = FP 1.62 m. Aiming is direction-based, so **V does not change
what E addresses**; reticle/outline are screen-center / object-AABB respectively.

**Findings.**
1. **V is state-clean, not motion-seamless** — the rig lerps boom/shoulder; a transient
   exists with the prompt visible. Polish, not defect. **Acceptable.**
2. **Boom unclamped by collision** (only by input zoom) — corridor corners can embed the
   camera in walls in third person. **Not fixed** (cross-pharmacy collision decision, §8).
3. **Shelf AABB vs. single box** (see §1.4) — keep, by design.
4. **Wheel double-booking in inspection** — in inspection mode the wheel scales the held
   document instead of the boom (`_on_zoom_requested`); correct, currently unannounced on
   screen. Acceptable.
5. `C` is cosmetically irrelevant for frontal interactions; harmless.

**Verdict.** Perspective/aim coherence is good. Remaining: collision boom clamp (milestone
§8). No code change warranted this pass.

## 3. HUD & modal friction

**What exists (verified).** HUD: location, objective, shift clock, patient-prompt button,
Menu, perspective toggle, quick-controls strip — no clinical data (drug, strength,
contraindications, allergies) beyond the objective line. Modals and their protocols:

- `pause_menu` — release-on-open, parks router flags, `_parked` prevents second-layer
  re-snapshot, Resume recaptures if `_restore_look_enabled`, grabs Resume focus.
- `player_settings` — same pattern; restores flags + `apply_settings` on close; grabs
  Close focus on open; Escape handled by `play_session` only.
- `medicine_shelf_panel` — same pattern keyed on `router.mouse_captured`.
- `patient_console` — release-on-open; speaks via `Speech`; restores on close/dismiss.
- `play_session` inspection — park + release with a capture condition that also required
  the gameplay flag (latent defect, §6.3).
- Escape ownership is single (`play_session._route_escape()`); tests assert it stays so.

**Findings.**
1. **Settings-over-pause blank screen** — pause hides; settings' Resume closed settings
   but exposed nothing: cursor visible, camera input parked, focus nowhere. **Fixed in
   this pass** — see §6.3.
2. **Inspection recapture gated on unrelated flag** — a player who had gameplay actions
   parked before inspecting never regained the captured cursor. **Fixed in this pass.**
3. **Layer stack rests on disjoint states** — inspection (5) / shelf (7) / dispensing (8)
   vs. pause's unstated layer; no rule, no conflict today; fragile. Noted, not fixed.
4. **HUD never obstructs aim** — objective is top-anchored, prompt bottom-center. During
   consultation the console *is* the counter surface by design. Good.
5. **Focus return is approximate** — only pause re-grabs focus; all other overlays take
   their own and hand nothing back. Acceptable in mouse-first build; a focus-ring audit
   is milestone §8.
6. **No always-on clinical context during dispensing/counseling** — pedagogy decision for
   the owner, not an engineering default; noted, not changed.

**Verdict.** The two capture-trap defects are closed; the park→release→restore→recapture
protocol is now uniform across pause, settings, shelf and inspection. Layer/focus policy
remains unspecified (milestones, §8).

## 4. Educational pacing & error recovery

**What exists (verified).**
- The DS workflow enforces step order server-side (`dispensing_workflow._expect(...)`),
  refusals surface the reason verbatim (label: "missing required fields: …"; final
  checks: incomplete/failed with detail). Suggestions (`dispensing_panel.suggest()`) are
  explicitly never substitutes for looking at the pack.
- Prescription inspection is forced by the reception state machine; shelf browser requires
  explicit selection + `Take`; disabled actions are explained, never hidden.
- `results_screen.gd` renders schema-1 assessment with per-area lines, `why_it_matters`,
  sub-70 weak-area callouts — genuinely explanatory — but is driven by **nothing**; the
  "before-handoff correction" teaching moment does not exist at runtime because
  dispensing is unwired.

**Findings.**
1. **No before-handoff correction loop exists in the playable milestone** — the
   highest-impact pacing gap; architectural, not cosmetic. **Milestone item (§8).**
2. **Results explain WHY but never appear** — same milestone item.
3. **Shelf selection is correct-by-failure-resistant** — `Take` disabled until selection;
   closing discards. **Good.**
4. **No dosage "peek"** on carried items beyond inspect strings; content is
   `needs_review: true` anyway.
5. **Refusal text is present but was silent** — now sounded (§6.2).

**Verdict.** The assessment feedback model is built and explanatory; its delivery path to
the player is still missing. This is the dominant UX lesson of the project.

---

## 5. Cross-pharmacy reality (context)

`pharmacy_play.tscn` (Pharmacy 01 room, 43 collision bodies + `BARRIER_FLOOR`) is the only
walkable runtime space. Pharmacy 02 (Adom) is GLB-only, zero collision bodies, `.glb.import`
lacks `generate_physics_collision` → guaranteed fall to the −0.6 m clamp; Pharmacy 03
(Kronum) has 5 bodies and a hardcoded spawn; J&J greybox: 169 bodies and floor slabs OK.
`player.gd` hardcodes room bounds ±4.69×±3.49 for room 01 only;
`pharmacy_02_walkthrough_test.gd` is stale; DADMUM does not exist. Every verdict above is
measured on Pharmacy 01 only. New main also adds `tests/four_pharmacy_runtime_smoke_test.gd`
and `tests/milestone_1a_test.gd` (runtime coverage for this exact concern) — they could
not be run here (no binary).

## 6. Improvements implemented in this pass

### 6.1 Contextual key glyph on the interaction prompt
The **first ENABLED** action's line is prefixed with the live interact key resolved
from `InputMap` ("interact" → physical keycode → `OS.get_keycode_string`; rebinds appear
without a code change). Alternate verbs and disabled actions render indented — no fake
binding is implied. Wireframe, colour policy and timing unchanged.

### 6.2 Audio feedback on interaction outcomes and dispensing refusals
Via the PR #17 `AudioManager` (`get_node_or_null("/root/AudioManager").call("play_ui", …)`;
headless no-op; no new owned kit, no second router):
- interaction outcome — `ui_confirm` on success / `ui_error` on refusal;
- carrying/put-down — `ui_click`;
- dispensing `perform()` with non-empty refusal message — `ui_error`;
- "advance needs inputs" refusal — `ui_error`.

Success paths keep PR #17's chosen cues (`prescription_stamp` / `barcode_scan` /
`dispense_bag`) — we deliberately did not layer `ui_confirm` onto them. The audio is
diagnostic of *system response*, never of "good/bad medicine"; the reason text remains
the teaching channel.

### 6.3 Modal mouse-capture / focus-trap fixes
- `play_session._restore_inspection_controls()` — recapture keyed solely on
  `_inspection_restore_mouse` (was also gated on `_inspection_restore_gameplay`).
- `player_settings.gd` — new `closed` signal, emitted on every close route; session
  connects it and re-shows the pause menu hidden by the Settings-over-pause hand-off
  (previously: blank screen, visible cursor, parked camera, no focus). Escape remains
  single-owner; double-open is idempotent; patient-console-visible guard retained.

### 6.4 Cleanup of merge side-effects
`origin/main` deleted the legacy `learning_mode`/`level_select`/`scenario_select` screens
and root `icon.svg`; the pre-reset branch still carried them, and the `-X theirs` merge
reintroduced them. Re-removed via `git rm` (zero live references; `tests/ui_test.gd`
asserts they stay unreferenced). `high_street_chemist_godot.glb` (~9.9 MB candidate
Pharmacy-02 geometry) remains on the branch, unreferenced — owner decision pending; it
is also the sole `validate_assets.py` error (§7.2).

## 7. Verification — exact output

Mandated commands, verbatim, re-run on this tree (2026-12-22, this sandbox):

1. `/home/coded/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . res://scenes/tests/player_test_room.tscn --quit-after 900`
```
/bin/bash: line 1: /home/coded/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64: No such file or directory
EXIT:127
```
2. `/home/coded/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --script res://tests/ui_test.gd`
```
/bin/bash: line 1: /home/coded/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64: No such file or directory
EXIT:127
```
3. `python3 tools/validate_assets.py .`
```
usage: validate_assets.py [-h] [--assets ASSETS] [--strict]
validate_assets.py: error: unrecognized arguments: .
```
Exit code 2 — **the mandated command does not match this tool's CLI**; it must not be
silently re-entered. Run as documented (`python3 tools/validate_assets.py`), the tool
reports:
```
ERROR assets/pharmacy_02/high_street_chemist_godot.glb: filename 'high_street_chemist_godot' does not match PPS_<CATEGORY>_<NAME>
Result: FAIL (1 error(s), 289 warning(s))
```
Exit code 1. The error is the branch's unreferenced candidate geometry (§6.4); the 289
warnings (almost all "2 primitives per mesh") pre-exist on main.

**1 and 2 did not run. No runtime verification of logic, scenes, imports or input maps is
claimed for this tree.** Supplementary static checks (not engine execution):
`python3 tools/player/check_gdscript_refs.py .` → `Result: PASS (0 error(s))` (75 scripts);
`python3 tools/ui/validate_ui.py` → `21 scenes, 0 error(s)`. `gdparse` is unavailable on
this box, so GDScript syntax is unverified anywhere; commands 1–2 on the owner's machine
are the arbiter. New main also brings runtime smoke tests (`four_pharmacy_runtime_smoke_test.gd`,
`milestone_1a_test.gd`) which likewise await a working Godot.

## 8. Next recommended UX milestones (in order)

1. **UX-1B — Wire the counter (depends on the encounter wiring milestone):**
   `READY_FOR_NEXT_STEP` → assessment → `dispensing_panel` → results screen end-to-end;
   only then can "inspect dosage before handoff" and "results explains WHY" be
   *experienced*. Owner decision required on the assessment engine port (GDScript vs.
   headless Python subprocess); `needs_review` content stays gated.
2. **UX-2 — Collision & camera truth, all three rooms:** Adom collision model decision,
   Kronum barriers, per-scene bounds (delete hardcoded ±4.69×±3.49), retire/replace
   `pharmacy_02_walkthrough_test.gd`, collision-clamped boom (fixes §2.2).
3. **UX-3 — Modal law & focus ring:** layer-order ADR, focus-return-to-invoker, 44 px
   target pass, and the HUD clinical-context dock decision (drug/strength/allergies —
   owner pedagogy call).
4. **UX-4 — Accessibility soak:** reduce-motion for the outline, icon+hue success/fail
   markers, full keyboard audit of the shelf browser, and a capture-invariant soak test
   (every modal, every order → router flags + mouse mode return to pre-modal state).
