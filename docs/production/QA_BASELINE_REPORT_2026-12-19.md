# QA baseline report — 2026-12-19 (branch `arena/66499c10-pps`)

Auditor: Integration, Performance & QA. Base commit: `937e5dc` ("Add new game
mode and career slot flow").

**Verdict: the static/Python quality gate is GREEN. The engine gate is still
CLOSED — no Godot binary has run this project yet — but a local Godot
4.7.2-stable editor build is in progress in this environment to open it.**

## 1. Evidence collected this pass

Every check below was executed in this environment on 2026-12-19. Nothing is
inferred; "PASS" means the command ran and exited 0.

| Check | Command | Result |
| --- | --- | --- |
| Scenarios | `python3 tools/patient/validate_scenarios.py` | PASS (0 errors; 1 documented warning) |
| Dialogue rules | `python3 tools/patient/test_dialogue.py` | PASS (170 checks) |
| GDScript cross-refs | `python3 tools/player/check_gdscript_refs.py` | PASS (66 scripts) |
| Player rig | `python3 tools/player/validate_player_rig.py` | PASS (0/0) |
| Environment | `python3 tools/environment/verify_environment.py` | PASS (0/0) — also refreshed stale `ENVIRONMENT_VALIDATION.json` (see §3.4) |
| Interaction | `python3 tools/interaction/validate_interaction.py` | PASS (17 action ids) |
| Medicine data | `python3 tools/medicine/validate_medicine_data.py` + `test_medicine_data.py` | PASS (67 checks) |
| Dispensing | `python3 tools/dispensing/validate_dispensing.py` + `test_dispensing.py` | PASS (192 checks) |
| UI | `python3 tools/ui/test_validate_ui.py` + `validate_ui.py` (via suite) | PASS |
| Clinical | `python3 tools/clinical/validate_clinical.py` + `test_clinical.py` | PASS (372 checks) |
| Learning | `python3 tools/learning/validate_learning.py` + `test_learning.py` | PASS (163 checks) |
| Assets | `python3 tools/validate_assets.py` | PASS (0 errors, **289 warnings**) |
| Scene graphs (NEW) | `python3 tools/qa/validate_scenes.py` | PASS (0 errors, 4 warnings, 1 note) — see §2 |

Not executed, and why: all six Godot behavioural checks listed in
`tests/README.md` (`patient_dialogue_test`, `ui_test`, `dispensing_test`, the
three `--quit-after` scene runs) require a Godot 4.7.2 binary. Release binaries
are served from `release-assets.githubusercontent.com`, which this sandbox
cannot reach (TLS reset), as documented in `QA_TEST_REPORT.md` §0.

## 2. New tool: `tools/qa/validate_scenes.py`

The existing validators were domain-scoped (UI, player, environment,
interaction); boot, medicine, test rooms, pharmacy_02/03, candidates and the
shared `.tres` files had **no** scene-graph check. The new tool validates every
`.tscn`/`.tres` outside `addons/`:

- `ext_resource` paths exist and declared types are compatible with the target
  file (exact class, with an explicit allow-list for legal base-class
  declarations such as `Material` → `StandardMaterial3D`);
- every `ExtResource(...)`/`SubResource(...)` use is declared;
- node parent paths resolve (a node whose parent never resolves is dropped by
  Godot at instantiation);
- signal connection `from=`/`to=` paths resolve and the target method exists on
  the target script (paths descending into instanced scenes are accepted and
  reported as unverifiable notes);
- every quoted `res://…` literal in scenes and first-party scripts exists
  (runtime-built paths skipped; one documented exception allow-listed);
- `.gd.uid` sidecars exist, are well-formed and unique.

**Mutation-tested**: breaking `res://scripts/ui/hud.gd` in `hud.tscn` produced
2 errors; restoring the file returned the suite to green. The tool is registered
in `tests/README.md`.

First run findings are in §3.

## 3. Findings (prioritised)

### 3.1 P1 — career slot flow writes data nothing reads (cross-system gap)

`scenes/ui/save_slot_create.tscn` creates a career slot and writes
`user://pps_career_slots.json`, then transitions to `learning_mode.tscn`.
Repository-wide search: **no reader of `pps_career_slots.json` exists** (script,
scene, test or tool). The created slot (id, name, mode) is never used by
progression, level/scenario selection, `pharmacy_play.tscn`, or any save
system. The career/LOCUM choice screen is likewise cosmetic today: LOCUM is
disabled by design until a career pharmacy is unlocked, and no pharmacy
unlocking exists (§3.2).

This continues the pattern already recorded as KNOWN_ISSUES #5–#6 (`progress.json`
has no runtime writer; `pps_encounter.cfg` has no consumer): **the front-end
menu flow and the gameplay/progression back-end are not connected.**

Owner: Gameplay/Player Experience + UI for the wiring decision; QA will verify
end-to-end once a reader exists. Acceptance: after Create, the active slot id
must be readable by the progression layer and visible in a re-entered game.

### 3.2 P1 — only one pharmacy is reachable at runtime

`pharmacy_play.tscn` → `scenes/environment/pharmacy_environment.tscn` (J & J)
is the only environment the menus can load. `pharmacy_02` (Adom) and
`pharmacy_03` (Kronum) — environments, entry scenes, director scripts,
resources, a walkthrough test — are referenced by **nothing** outside their own
directories. There is no pharmacy selection/unlocking step in the shipped flow.

Consequence: cross-pharmacy validation (my permanent responsibility D) cannot
be executed beyond static checks until a selection mechanism exists. No
pharmacy-specific hardcoding was found *inside* shared scripts (the only
`J & J` string reference lives in `scripts/candidates/`, which itself is
unreferenced — see §3.5), which is the right shape for the future wiring.

### 3.3 P2 — `save_slot_create.gd` slot id collision + non-atomic write

```gdscript
"id": "career_%d" % Time.get_unix_time_from_system(),
```

Two slots created within the same second receive the **same id**. The file is
also written in place (`FileAccess.WRITE` truncates first): a crash mid-write
loses all slots. `tools/learning/progress_store.py` already demonstrates the
project's own standard (unique keys + atomic temp-file rename). Recommend the
UI agent adopts the same pattern. Severity: low likelihood, high impact on a
feature whose whole purpose is preserving player data (priority 1 class if it
bites).

### 3.4 P3 — stale committed validation artifact

`docs/production/ENVIRONMENT_VALIDATION.json` recorded
`godot_resource_refs: 9` while `pharmacy_environment.tscn` has 10
(`scenes/medicine/medipack_display.tscn` was added later). Re-running
`verify_environment.py` refreshed it to 10; the refreshed file is part of this
change set. Lesson: generated JSON in `docs/production/` must be re-run, not
edited, and CI should diff-regenerate it.

### 3.5 P3 — four first-party scripts missing `.gd.uid` sidecars

`scripts/pharmacy_03/kronum_community_pharmacy_director.gd`,
`scripts/ui/new_game_mode.gd`, `scripts/ui/play_menu.gd`,
`scripts/ui/save_slot_create.gd` — the newest additions — have no `.gd.uid`.
Impact: none at runtime (all references are path-based), but the first editor
open will generate and dirty them. `tools/qa/validate_scenes.py` warns until
they exist. Do **not** hand-fabricate uids; let Godot 4.7.2 generate them on
first editor import, then commit.

Related: entire `scenes/candidates/` + `scripts/candidates/` tree (JJ stage-2
greybox + director) is referenced by nothing. Either wire it as a test scene or
classify it as archive — dead trees rot into false confidence.

### 3.6 P3 — asset warning backlog

`validate_assets.py`: 0 errors, **289 warnings** (primitive counts, material
counts). Prior audit recorded draw calls 83–109 vs the ≤40 aspiration with zero
performance measurements (KNOWN_ISSUES #16). These need the engine build (§4)
before any claim can be made about real frame behaviour on the Intel HD 520
target.

### 3.7 Carried-over known issues (unchanged, still true)

From `KNOWN_ISSUES.md` (PROMPT 18): no runtime `progress.json` writer;
`pps_encounter.cfg` consumed by nothing; assessment is a Python engine with no
GDScript consumer; no clinician sign-off anywhere; `export_presets.cfg` never
loaded by an engine; export templates unreachable from this environment.

## 4. Engine gate — in progress

To close the "no engine has ever run this project" blocker inside this
sandbox, Godot **4.7.2-stable is being compiled from source** (source from
`codeload.github.com`, which is reachable) as a LinuxBSD editor build with all
system-library options disabled (no X11/Wayland/ALSA/Pulse/D-Bus/fontconfig/udev
dev packages exist here; a `pkg-config` stub reports "not installed" truthfully
for `--exists`). Reproduce with:

```sh
# prerequisites: g++ 12, python3, `pip install --user scons`, .qa-tools/bin/pkg-config stub
cd .qa-tools/godot-4.7.2-stable
scons -j2 platform=linuxbsd target=editor arch=x86_64 \
  production=yes lto=none debug_symbols=no use_static_cpp=no linker=gold \
  x11=no wayland=no alsa=no pulseaudio=no dbus=no speechd=no fontconfig=no \
  udev=no touch=no libdecor=no \
  module_ogg=no module_vorbis=no module_theora=no module_mp3=no \
  module_camera=no module_csg=no module_gridmap=no module_mobile_vr=no \
  module_openxr=no module_fbx=no
```

(Trimmed modules have no consumers in this project — asset extensions are
png/jpg/svg/glb/obj/wav/json/tres/gdshader only.)

Once built, the immediate queue is the six Godot checks in `tests/README.md`
in this order: `ui_test.gd`, `patient_dialogue_test.gd`, `dispensing_test.gd`,
then the three `--quit-after` scene runs (medicine → interaction → player).
First import will also generate the missing `.gd.uid` files (§3.5) and validate
every `.tscn`/`.tres`/`.glb` for real — the class of failure no static check
sees (KNOWN_ISSUES #2/#3).

**Not claimed tested anywhere in this report:** any in-engine behaviour, any
export/build, any physical device, any performance number.

## 5. Recommended next actions

1. Finish the Godot build; run the six engine checks; file defects with
   repro steps as they appear (this is the highest-value work available).
2. Wire or explicitly defer `pps_career_slots.json` consumption (finding 3.1) —
   a decision for the owning specialists, tracked here by QA.
3. Decide the pharmacy selection mechanism so pharmacy_02/03 become reachable
   (finding 3.2); QA will then run the cross-pharmacy checklist.
4. Fix the slot-id/atomic-write defect (finding 3.3) — small, contained,
   UI agent's file.
5. First editor open → commit generated `.gd.uid` files; then re-run
   `tools/qa/validate_scenes.py` (warnings must reach zero).
