# Development Log

Newest entry first. One entry per working session. Record what was **actually done and
verified** — never what was intended.

---

## 2026-12-11 — Game-centered cinematic UI follow-up

**Goal.** Give the practice flow a stronger game identity, clearer choices and more immediate interaction feedback.

**Done.** Added a generated pharmacy backdrop (`assets/ui/pps_menu_backdrop_cinematic.jpg`) to the shared cinematic screen shell and tuned its dark grade; refreshed common panels, gold focus/hover states, pointer cues, short button scaling and UI hover/confirm/back sounds; rewrote the title, mode, level and encounter-selection prompts and descriptions; made the level hint allowance reflect Guided versus Independent mode; rebuilt scenario cards as brief-led case files with a `BEGIN CASE` action and first-action focus; carried the game shell and palette into Help and Progress. Recorded the artwork generator, free-tier/date provenance and the official Manus Help Center use-rights statement in `production/ASSET_REGISTER.md`. Added UI smoke assertions for the game-first prompt, backdrop reference, mode-specific hints, case actions and initial focus.

**Verified.** `godot --headless --path . --script res://tests/ui_test.gd` ran under Godot 4.7.2 and reported **57 checks, 0 failed**; the new guided/independent hint and case-focus assertions passed. `tools/validate_assets.py` → **PASS, 0 errors, 229 warnings** (the existing primitive-count warnings). `git diff --check` was clean at review.

**Not verified.** Godot's headless `--import` did not populate the empty `.godot/imported/` cache, even after a clean-cache retry. The UI test run therefore logged missing imported `.ctex` resources for existing icons and could not load the new JPEG as a `Texture2D`; the 57 assertion passes are not an image-import or rendered-appearance sign-off. No screenshot, visual layout/contrast check, audio playback check, full game launch, input-device test or gameplay/performance validation was completed. The static UI validator still reports its known false positive for `res://assets/pack/%s.glb` and parser-unavailable warnings; `gdlint` is not installed. The editor's import scan also reports that Blender is not configured.

**Measured.** Backdrop: **1600 × 900**, **315,500 bytes**. No frame-time, rendering or performance measurement.

**Next.** Import and preview the branch in Godot 4.7.2 with a populated resource cache; visually inspect the 1280 × 720 menu flow and confirm keyboard/controller focus, hover/click feedback and readability before calling the artwork integrated.

---

## 2026-12-11 — Gameplay presentation and real settings uplift

**Goal.** Make player-facing graphics and camera options functional, and simplify the pharmacy light rig to improve material definition within the Compatibility-renderer budget.

**Done.** Created branch `manus/pps-visual-settings-uplift`. Added live graphics-quality, fullscreen/windowed, and window-resolution controls to the display menu; fixed the misleading “Ultra 4K” preset label (display resolution is now independent) and aligned Low's cap with the documented 60 fps target; preserved unrelated saved UI/display preferences when changing UI scale or reduced motion; added persisted, live first-/third-person default and field-of-view controls to the gameplay camera overlay; connected the overlay to the camera rig; disabled seven redundant hand-placed lights so the scene uses its five fixture emitters, two focused clinical/consultation accents, and one directional sun; extended UI regression assertions.

**Verified.** `tests/ui_test.gd` → **49 checks, 0 failed**, including runtime tier selection and presence of the new display/camera controls. `tools/validate_assets.py` → **PASS, 0 errors, 229 existing warnings**.

**Not verified.** The headless engine has an empty `.godot/imported/` cache, so resource/scene errors occur despite the source assets being present; the editor import also reports no Blender executable. The player walk test therefore cannot establish gameplay/render correctness in this environment. `tools/ui/validate_ui.py` reports one existing false-positive on the dynamic medicine path `res://assets/pack/%s.glb` plus parser-unavailable warnings. No in-engine visual review, owner-hardware frame-time measurement, or performance claim was made. The light balance requires a manual visual check after opening the project in Godot with its assets imported.

**Measured.** No GPU measurements. No frame rate or draw-call improvement is claimed.

**Next.** Open the branch in Godot 4.7.2 with Blender configured; inspect the public aisle, dispensing counter, and consultation zone; confirm the light balance and window controls; then profile on Intel HD 520 and iterate the 3D asset/material pass based on those captures.

---

## 2026-12-06 — Phase 1: Repository audit & foundation establishment

### A. Repository audit

**Method.** Inspected the working tree, git history, branch state and all files,
rather than relying on assumptions.

**Findings — the repository was effectively empty:**

| Item | Finding |
| --- | --- |
| Commits | 1 (`3c7965a` "Initial commit") |
| Files tracked | 1 — `README.md`, containing a single line: `# PPS` |
| `project.godot` | **Absent.** No Godot project existed. |
| Scenes / scripts | **None.** |
| Assets | **None.** No `.glb`, `.blend`, texture or audio files. |
| Addons | **None.** |
| Input map | **None.** |
| Export presets | **None.** |
| Documentation | **None** beyond the one-line README. |
| Playable scene | **None.** Nothing could be run. |
| `.gitignore` | **Absent** — `.godot/` would have been committed as soon as the project opened. |
| Git LFS | Not configured. |
| Branch | `arena/e4d6821e-pps` from `main` @ `3c7965a` |

**Conclusion.** There was **nothing to preserve**. This is a greenfield start, not an
ongoing implementation. Every claim in the master directive about "existing scenes,
scripts, resources" had no corresponding artefact in the repository. No technical risk
arises from overwriting anything, because there was nothing to overwrite.

### B. Project assessment

- **Completed before this session:** nothing functional.
- **Working:** nothing (nothing was runnable).
- **Incomplete / missing:** everything — project config, gameplay, assets, docs,
  toolchain conventions.
- **Must be preserved:** only the repository name and intent.
- **Risks identified:** godot binary not available in the authoring environment
  (see *Verification limits* below); git binary-asset strategy undecided (ADR-006);
  clinical content has no named reviewer yet.

### C. Work performed

**Toolchain verification**
- Confirmed **Godot 4.7.2-stable** is a real, published release
  (`github.com/godotengine/godot/releases/tag/4.7.2-stable`, published 2026-08-18).
  The requested version is valid.
- Attempted to download the Linux editor binary to run a real validation. The release
  assets are served from `release-assets.githubusercontent.com`, which this environment
  cannot reach (`SSL_ERROR_SYSCALL`). No Godot runtime was available. See *Verification
  limits*.

**Created — project scaffold**

| File | Purpose |
| --- | --- |
| `project.godot` | Godot 4.7 config: name/version, GL Compatibility renderer, 1280×720, `canvas_items` stretch, 6 named 3D physics layers, 12 input actions with gamepad + touch emulation settings |
| `icon.svg` | Vector app icon in the project palette (mortar & pestle, green/yellow) |
| `theme/tokens.tres` | Design-token theme — the single source of truth for UI colours/type, matching Visual Bible §4.2 |
| `scenes/boot/foundation_check.gd` | Self-test: verifies engine version, renderer, input actions, theme load, physics layer names; prints PASS/FAIL; exit code reflects result |
| `scenes/boot/foundation_check.tscn` | Minimal themed UI hosting the self-test |
| `.gitignore` | Godot, Blender and engine cache exclusions |
| `.gitattributes` | LF normalisation; binary asset marking; note on LFS |
| `README.md` | Rewritten: project summary, directory map, how to verify, reading order |

**Created — documentation (8 required + 2 supporting)**

`PROJECT_OVERVIEW.md`, `GAME_DESIGN_DOCUMENT.md`, `VISUAL_DESIGN_BIBLE.md`,
`TECHNICAL_ARCHITECTURE.md`, `3D_ASSET_PIPELINE.md`, `ASSET_REGISTER.md`,
`PRODUCTION_ROADMAP.md`, `DEVELOPMENT_LOG.md` (this file), plus
`design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` and `CLINICAL_CONTENT_SPEC.md` (both directly required by the
directive's content, and too large to bury inside the GDD), and `DECISIONS.md`.

**Deliberately NOT created**
- No gameplay scripts (no player, camera, interaction, dialogue).
- No empty asset category folders (ADR-005).
- No autoloads (ADR-004 — zero singletons introduced).
- No placeholder scenes beyond the single self-test.
- No clinical data records (schema defined; content awaits a reviewer).
- No 3D assets.

### D. Validation performed

| Check | Result |
| --- | --- |
| `project.godot` syntax | Statically reviewed; uses Godot 4 `config_version=5` and 4.x input schema |
| `tokens.tres` format | Statically reviewed; `gd_resource` header, valid `StyleBoxFlat` sub-resource |
| Input `keycode` values | Verified numerically: `KEY_SHIFT` = 4194325, `KEY_ESCAPE` = 4194305, `KEY_UP/DOWN/LEFT/RIGHT` = 4194320/22/19/21 |
| Self-test logic | Reviewed; guards `ResourceLoader.exists` before theme load |
| Broken resource references | Checked by hand — `foundation_check.tscn` references only existing files |
| Cross-document consistency | Dimensions (10×7×3.2 m, 1.05 m counter, 1.62 m eye height), workflow IDs (`WF-01…13`), palette hexes and layer names agree across GDD, Visual Bible, Environment Layout and Architecture |
| Dependencies added | **None.** No addons, no packages, no external services. |

### Verification limits — read this

**I could not run Godot, so I have not claimed the project "runs".** What is verified
is that the files are internally consistent and follow the Godot 4 schema; what is not
verified is runtime behaviour in 4.7.2. The existing baseline rules forbid claiming an
untested feature works, so this is stated plainly rather than glossed.

**Action for the owner (2 minutes):** open the folder in Godot 4.7.2 and press F5. The
self-test window will confirm or deny the foundation. If anything fails, the label says
which check failed — send it back and it will be fixed before Phase 2.

### E. Open items carried forward

| # | Item | Owner action? |
| --- | --- | --- |
| 1 | Runtime-verify the scaffold in Godot 4.7.2 | ✅ Owner |
| 2 | Reference photography of real Ghanaian pharmacies (§8 of `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md`) | ✅ Owner |
| 3 | Approve or revise the 10×7 m layout before blockout | ✅ Owner |
| 4 | Decide Git LFS strategy (ADR-006) before Phase 3 | ✅ Owner |
| 5 | Confirm AI-generation service licence terms before Phase 3 | ✅ Owner |
| 6 | Identify a pharmacist reviewer for clinical content | ✅ Owner |
| 7 | Decide English-only vs. code-switched dialogue before scenario authoring | ✅ Owner |
| 8 | Confirm the M1.3 reordering (player controller before full blockout) | ✅ Owner |

---

## 2026-12-06 — Phase 2 foundation task: production readiness

**Goal.** Make PPS technically and organisationally ready for its first 3D environment.
Specification and tooling only — no geometry, no gameplay.

**Done.**
- Re-audited the repository from evidence; findings unchanged from Phase 1 (1 scene,
  1 script, 0 assets, 0 addons, 0 presets, 0 autoloads). No duplicates, no broken refs.
- Confirmed Godot 4.7.2-stable exists; **re-attempted and again failed** to obtain an
  executable (release host unreachable from this sandbox).
- Reorganised `docs/` into `project/ design/ technical/ production/`; renamed
  `ENVIRONMENT_LAYOUT.md` → `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md`; updated and
  verified every cross-reference.
- Moved editable sources to `production_assets/source_files/{blender,ai_generated,references}/`.
- Wrote `ASSET_STANDARD.md` (normative), `TOOL_LICENSING_REGISTER.md` (researched),
  `ENVIRONMENT_PRODUCTION_PLAN.md`, `PERFORMANCE_STRATEGY.md`.
- Wrote and **tested** `tools/validate_assets.py`.
- Added ADR-008 (proposed) through ADR-011; updated roadmap and README.
- Produced `PHASE2_FOUNDATION_REPORT.md`.

**Verified (actually tested this session).**
- `python3 tools/validate_assets.py` → exit 2, "nothing to validate" (correct for an
  empty `assets/`).
- Validator on a compliant synthetic GLB → **PASS, exit 0**.
- Validator on a deliberately bad GLB → **FAIL**, catching triangle-ceiling violation
  (9000 > 800 for `PROD`), 3 primitives, Blender-default node name `Cube`, and an
  unregistered asset ID.
- Validator on a malformed filename → **FAIL** with the naming rule quoted.
- Found and fixed a real bug during that testing: `--assets` outside the repo crashed on
  `Path.relative_to`. Re-tested after the fix.
- All documentation links resolve; zero stale `source_assets`/`reference/`/
  `ENVIRONMENT_LAYOUT` references remain.

**Not verified.**
- **Godot was never executed.** The project has still never been opened in an engine.
  Nothing in this log should be read as "the project runs".

**Measured.** Nothing. No frame times, triangle counts or draw calls exist, because no
scene exists. Every performance number in the documentation is a budget, not a reading.

**Major finding.** Free-tier AI 3D generation does not clearly fit GHS 0 + commercial
shipping: Tripo free tier does not grant commercial use; Meshy free tier is CC BY 4.0 with
public output and untextured downloads only; Mixamo forbids redistributing raw files. This
inverts the assumed pipeline — see `TOOL_LICENSING_REGISTER.md` §6 and ADR-008.

**Next.** Owner decisions: ADR-008 method, layout dimension approval, Git LFS strategy.
Then M1.1 — parametric architectural blockout of the shell.

---

## 2026-12-06 — Asset production master plan

**Goal.** Convert the approved architectural blueprint into a complete, organised 3D asset
production plan. Planning only — **no asset generated**.

**Done.**
- Built `tools/assets/asset_inventory_data.py`: 106 unique assets, 401 instances, across 12
  categories, each with all 15 fields the directive requires.
- Generated `MASTER_ASSET_INVENTORY.md` (1,462 lines), `ASSET_DEPENDENCY_MAP.md`,
  `ASSET_PRODUCTION_ORDER.md` from that single data source.
- Wrote `AI_ASSET_GENERATION_BRIEFS.md` and `ASSET_QUALITY_CHECKLIST.md`.
- Pre-seeded `ASSET_REGISTER.md` with all 106 rows as `pending`, so licence provenance is
  decided before an asset exists.
- Updated `docs/README.md`.

**Verified (actually tested).**
- Data integrity: 0 duplicate IDs, 0 prefix/category mismatches, 0 malformed rows.
- Counts: 106 unique / 401 instances; methods B=70, C=22, E=8, D=5, A=0.
- `validate_assets.py` re-tested against the seeded register:
  - a planned asset ID (`PPS_FURN_MEDICINE_SHELF`, 500 tris) → **PASS, exit 0**
  - an unplanned ID → **FAIL** with "no row … licence unrecorded"
- Found and fixed two defects in my own data during generation: a broken string literal,
  and a category-prefix mismatch (`PPS_ENV_WORLD` → `PPS_ENV_LIGHT_WORLD`).

**Not verified.** Nothing has been modelled. No frame times or triangle counts exist.

**Key finding.** Zero assets are planned as AI-generated 3D models (method A). 70 of 106
are procedural Blender. This follows from the licence research in the previous phase, not
from a preference — free-tier AI 3D output is either non-commercial (Tripo) or
attribution-bound and public (Meshy), and pharmacy furniture is dimension-aligned work
that generators handle poorly.

**Next.** Awaiting approval of ADR-008 and the dimension decisions before batch G1
(architectural shell) begins.

---

## 2026-12-06 — Architectural shell production (batch G1, geometry)

**Goal.** Produce the architectural shell of the pharmacy: floor, four walls, two
partitions, ceiling, soffit, doors, glazing, shutter, skirting, trims.

**Done.**
- `tools/architecture/shell_spec.py` — all shell geometry in one data file (both producers read it).
- `build_shell_glb.py` — pure-Python glTF 2.0 producer. **Ran successfully.**
- `build_shell_blender.py` — Blender/bpy producer for `.blend` sources + bevels + UV2. **Not run** (§ below).
- `verify_shell.py` — per-asset validator. `check_assembly.py` — assembled-room validator.
- **23 GLB assets** written to `assets/{architecture,floor,doors}/`, 864 triangles, 33 draw calls.
- Preview render `docs/design/diagrams/render_shell_overview.png` (software rasteriser).
- Register: 23 assets moved `pending` → `approved`. Report: `ARCHITECTURE_PRODUCTION_REPORT.md`.

**Verified (all three suites pass, 0 errors).**
- `verify_shell.py`: GLB structure, local bbox vs spec, unit normals, triangle winding
  agrees with normals, UVs present, material names/PBR ranges, provenance extras,
  register rows, hinge origins — **PASS**.
- `check_assembly.py`: floor 10.00 × 7.00, four walls enclose at 0.230 m, all four
  openings exist, window sill solid below 0.9 m, ceiling at 3.20 m, partitions placed,
  **550 interpenetration pairs** — **PASS**.
- `validate_assets.py`: 23 files, naming and register checks — **PASS** (7 accepted
  multi-material warnings).

**Defects found and fixed (8 classes, 13 individual fixes).** Five door/window assets were
authored in local rather than DCS coordinates (would have placed doors at the wrong end of
the building); wall corners interpenetrated; walls passed through the ceiling slab; soffit
30 mm inside the east wall; the security shutter was fully buried inside the south wall
(present but invisible, and unopenable in a wall); the wall kit modules were written to
`assets/floor/`; plus **two bugs in my own validators** (local-vs-world bbox comparison,
and ignoring asset origins when assembling) which had produced 49 false failures.

**Not verified — stated plainly.**
- **Blender never ran.** Not installed; `pip install bpy` fails on `libXrender.so.1` and
  `apt` mirrors are unreachable. **No `.blend` files exist.**
- **Godot never opened the GLBs.** Import is verified structurally, not by the engine.
  Assets are `approved`, not `integrated`.
- **No real render, no textures, no UV2.** Materials are flat PBR factors only.

**Measured.** 864 triangles, 33 draw calls, 226 KB total across 23 files — 0.6 % of the
150k-triangle room budget. No frame times: nothing has been rendered by a GPU.

**Next.** Blender hand-off → Godot import and walk test (the G1 gate) → texture pass.

---

## 2026-12-06 — Furniture and interior fixtures (batch G1, furniture)

**Goal.** Produce the furniture, shelving and fixed interior fixtures for the
approved pharmacy, at the approved positions and dimensions.

**Done.**
- `tools/furniture/furniture_spec.py` — one data file for all furniture geometry.
- `tools/furniture/glb_kit.py` — multi-node GLB writer (movable parts stay separate).
- `build_furniture_glb.py` — **ran**: **27 assets, 7,540 triangles, 101 nodes
  (47 movable), 712 KB** into `assets/furn`, `assets/shelf`, `assets/prop`.
- `verify_furniture.py` — per-asset validator — **PASS 0 errors**.
- `check_placement.py` — room-level checker: coverage, footprint, containment,
  headroom, 231 clash pairs, 9 corridors, 3 door approaches, 47 pivots —
  **PASS 0 errors**.
- `build_furniture_blender.py` — `.blend` + bevel + smart UV + UV2. **Never run.**
- `render_furniture.py` — software rasteriser → labelled preview sheet and a
  furniture-in-shell view.
- Register: 27 rows → `approved`. Report: `FURNITURE_PRODUCTION_REPORT.md`.

**Verified.** Envelope, unit normals, winding vs normals, non-degenerate UVs,
material library membership, provenance extras, node naming, pivots inside the
envelope with declared axes, register rows, triangle budgets; and against the
approved plan: every row placed once, footprints to the millimetre, no clashes,
corridors and door approaches clear.

**Defects found and fixed (10 classes).** Each GLB node's accessors pointed at the
first node's buffer (movable parts were exporting the body's vertices); Z-up was
never converted to glTF Y-up for vertices; drawers were built outward from their
face so closed drawers stuck 0.5 m into the room; the sink was a solid block with
the basin sealed inside; locker and cabinet doors stood in front of their
carcasses; a duplicated seat shell; the wall cabinet hung inside the walking band;
the lockable cabinet had no clear floor in Z9; prism normals were not unit length;
two origins were not base-centre.

**Findings about the approved plan (not defects).**
- Wall-backed furniture is dimensioned to the STRUCTURAL wall line, 0.23 m behind
  the finished inner face — 7 assets rely on this.
- Z9 has almost no free floor: the fridge, backstock rack and a lockable cabinet
  nearly fill it, and only one cabinet position clears everything.
- Prep bench and sink overlap by design (the sink is set into the bench run).

**Not verified.** No `.blend` files (Blender unavailable and `bpy` unimportable).
Godot has not opened the GLBs — assets are `approved`, not `integrated`. No
textures and no UV2. The preview sheet is a rasteriser, not a render.

**Next.** Blender hand-off → Godot import and walk test (G1 gate) → texture pass
→ equipment batch.

---

## 2026-12-06 — Medicines, packaging and clinical equipment (batch G1, products)

**Goal.** Produce the 32 medicine packages, clinical instruments and counter
devices the approved layout needs, sized from real objects and with nothing
clinical printed into the art.

**Done.**
- `tools/products/product_spec.py` — one data file for all 32 assets, including
  the four fictional houses (ZURI, KANTA, BENUE, ADWOA) and a blank data panel on
  every label.
- `glb_kit.py` gained three shape primitives: **`arc`** (curved panel),
  **`disc`** (gauge face / LCD window) and **`tube`** (swept tubing).
- `build_products_glb.py` — **ran**: **32 assets, 9,828 triangles, 96 nodes
  (32 movable), 811 KB** into `assets/pack`, `assets/equip`, `assets/elec`.
- `verify_products.py` — ten checks including a **CLINICAL** boundary check and a
  **DISTINCT** silhouette check — **PASS 0 errors / 0 warnings / 15 notes**.
- `_bbox.py` + `_normalise.py` — measured every mesh and wrote 7 corrected size
  declarations back into the spec.
- `build_products_blender.py` — `.blend` + bevel + smart UV + UV2. **Never run.**
- `render_catalogue.py` — three preview images: packaging, equipment, and a
  merchandised shelf bay.
- `update_register.py` — 33 register rows across §6–8. Report:
  `PRODUCT_PRODUCTION_REPORT.md`. Notes: `PRODUCT_INTERACTION_NOTES.md`.

**Verified.** Envelope from geometry, unit normals, winding vs normals, material
library membership, provenance against the register, naming, node pivots on their
own geometry, plan fit for counter-top items, triangle budgets; plus the clinical
boundary (no medicine identity in any material, role or node name) and the
distinctness check (no two pack types share a silhouette).

**Defects found and fixed (11 classes).** Flat data panels sank into round bottles
(replaced with curved `arc` panels); arc end caps wound backwards (4–8 flipped
triangles per arc); y-axis cylinder and side-quad winding were inverted; `disc`
and `arc` bboxes are not box dicts, so every bbox walker had to branch on `shape`;
the BP monitor's LCD was on a 120 × 20 end face and unreadable (housing re-authored
to a wide front); the manual BP gauge buried its own parts (asset re-authored to
its 0.280 × 0.100 × 0.080 tray); the stethoscope drew tubing as 16 boxes on a circle
(beaded necklace — now a swept tube) and its chest piece stood on edge; the pulse
oximeter was a third smaller than its declared size; the dispensed bag's handle
floated; three `usage.interaction` strings named the wrong `IP-` (fridge/cold box
→ IP10, printer/scanner → IP04, monitor → IP06).

**Findings (not defects).**
- Counter-top items are not in the furniture footprint, so a FIT check against
  `FURNITURE` rectangles can never pass for them; they need `on: surface` instead.
- The origin convention was corrected: origin is the **measured footprint centre**,
  not `size / 2`. The 11 deviations are reported as notes.

**Not verified.** No `.blend` files (Blender unavailable, `bpy` unimportable). Godot
has not opened these GLBs — assets are `approved`, not `integrated`. No textures,
no UV2. The preview images are a rasteriser, not a render.

**Next.** Equipment textures → Godot import and walk test (G1 gate) → interaction
clips against `PRODUCT_INTERACTION_NOTES.md`.

## 2026-12-06 — Pharmacy environment assembly (phase 9)

**Goal.** Assemble every approved asset into the first complete pharmacy room, with an
editable Blender master, a Godot scene, navigation preparation and a performance verdict.

**Done.** `tools/environment/`: `environment_spec.py` (assembly truth),
`build_props_glb.py` (16 assets the plan required and nothing had built), `build_environment_glb.py`
(4 GLBs), `build_master_blender.py` (`.blend`), `render_environment.py` (8 views),
`build_environment_godot.py` (scene + 5 resources), `profile_environment.py`,
`verify_environment.py`. Scene: `scenes/environment/pharmacy_environment.tscn`. Reports:
`ENVIRONMENT_PRODUCTION_REPORT.md`, `docs/design/PHARMACY_ENVIRONMENT_AS_BUILT.md`.

**Verified.** 12 structural checks PASS: GLB registration, node-name uniqueness, triangle
budget, stock-on-board placement (196/196 on a real shelf board read back from the
furniture geometry), 276 footprint pairs with an allow-list for legitimate nesting, 9
corridors clear, zone coverage by nav regions, wall-prop mounting, door zones,
interaction reachability, Godot resource references. `validate_assets.py` PASS.

**Defects found and fixed.** Stock nodes omitted the shelf row, so the two faces of a
gondola board collided on one name — Godot renames duplicates, which would have broken
name-based picking later; names now come from one shared function. The stock GLB shipped
196 duplicate meshes (3.8 MB); sharing 12 meshes cut it to 288 KB, then merging by facing
cut draw calls from ~250 to 83–109 per view. Plan-roll 180 degrees, exposure blowout, a
camera inside the counter, a camera behind the lockers and a square-on seated camera
framing nothing were all fixed by render review.

**Not verified.** No Godot binary was reachable (release assets 302 to a blocked host), so
nothing was imported, nothing was baked, and **no frame time was measured**. Performance
is a frustum-culled cost model over the shipped GLBs, stated as such. All environment
rows stay `approved`, not `integrated`.

**Historical static estimate (2026-12-06; superseded by the 2026-12-20 Milestone C baseline).**
The initial assembly snapshot recorded 65 800 tris (44% of 150 000), 24 materials,
~4.3 MB across four GLBs, one shadow caster and 83–109 structural draw-call estimates in
eye-level views. These were GLB/frustum estimates, not runtime measurements; current
figures and methods are in `ENVIRONMENT_MILESTONE_C_B_AUDIT_2026-12-20.md`.

**Next at that phase.** Open the project in Godot, confirm import and node paths, then bake
the navigation mesh and add shell collision.

## 2026-12-06 — PROMPT 17 (Professional UI, audio & user experience)

**Goal.** Ship the interface and audio layer without rebuilding any working system.
**Done.** `theme/tokens.tres` v2; 18 original SVG icons; 26 original synthesised WAVs
(`tools/audio/generate_audio.py`, register `AUDIO_REGISTER.json`); `audio_kit.gd`,
`ui_settings.gd`, `footstep_tracker.gd`; screens splash → main menu → learning mode →
level → scenario → settings → help → progress → pause → results; HUD, feedback banner,
medicine-info, inventory, measurements cards; overlay layer added to `pharmacy_play.tscn`
by the generator; `tools/ui/validate_ui.py`; asset register §13; UI/UX production report
and validation record.
**Verified.** `validate_ui.py` PASS (18 scenes, 0/0); `gdlint` clean; audio register
byte/duration cross-check PASS.
**Not verified.** No Godot binary; nothing rendered or heard; mobile untested; theme
never loaded; `tests/ui_test.gd` never executed.

## 2026-12-06 — PROMPT 18 (Optimisation, QA & platform preparation audit)

**Goal.** Establish what works, what is broken, what remains before release.
**Done.** Full audit executed; four defects found by audit and fixed (three `$` node
paths in menu scripts + six scene connection `from` paths pointing at
`SafeArea/Column/Back` instead of `SafeArea/Column/Header/Back`; one dynamic-call
engine/built-in misuse in `footstep_tracker.gd`); `tools/ui/validate_ui.py` strengthened
to check connection `from` nodes; `export_presets.cfg` authored for Windows/Linux/Android/iOS
(unexecuted); `PROJECT_OVERVIEW`, `TECHNICAL_ARCHITECTURE`, `PRODUCTION_ROADMAP`,
`DEVELOPMENT_LOG`, `ASSET_REGISTER` updated; new reports: QA_TEST_REPORT,
PERFORMANCE_REPORT, PLATFORM_COMPATIBILITY_REPORT, KNOWN_ISSUES, RELEASE_READINESS_REPORT.
**Verified.** Every Python validator and test suite in the repo PASS (validate_assets,
check_assembly, check_gdscript_refs, interaction/medicine/patient/dispensing/clinical/
learning/ui validators; dialogue 170, dispensing 178, clinical 372, learning 163 checks);
`gdlint` clean across all scripts and tests.
**Not verified.** Everything requiring an engine: launch, all 18 functional steps, both
pass/fail paths, performance measurement, any export build, any device. Godot 4.7.2-stable
exists but its binary/templates download is unreachable from this environment (release
assets redirect to an unallowlisted host; TLS reset at the redirect).
**Historical carry-forward at that date (2026-12-06; superseded).** The report copied the
then-current static snapshot (65 800 tris, ~44% of 150 k, 24 materials, 83–109 estimated
calls, ~4.3 MB). These figures are not current and were never target-hardware runtime
measurements.
**Next at that phase.** Await owner approval; first gated step is an engine-run gate on real
hardware.

## 2026-12-20 — Environment system Milestone C static reconciliation

**Goal.** Reconcile Environment 01 export/validation figures and prepare the Adom/Kronum
physical-readiness review without editing geometry or claiming a runtime pass.

**Done.** Ran `python3 tools/environment/verify_environment.py` and
`python3 tools/validate_assets.py`; regenerated the analytic GLB profile; updated the
Environment 01 as-built/status, current performance/known-issue baselines, asset register,
licence caveat and Milestone C/B audit table. No scenes, assets, or executable script
behavior changed; the environment generator docstring was updated to identify its old stock
count as historical.

**Verified (static only).** Environment validator PASS (0 errors, 0 warnings): 107,992
triangles, 326 stock placements, 130 total GLB nodes (117 mesh-bearing), largest GLB has
25 material definitions, 140 node-plus-light heuristic calls. Analytic primitive/frustum
profile: 305 overview calls and 21–36 eye-level structural estimates. Asset validation PASS
(0 errors, 289 warnings: 257 multi-primitive, 30 material-name, 2 missing-provenance).

**Not verified.** No Godot/Blender binary in this workspace; no current import, movement,
collision, interaction, navmesh or runtime performance test was run. Static estimates are not
FPS or Godot draw-call measurements. Kronum public raw-GLB hosting remains clearance-required
under the checked-in licence unless a separate rights-holder grant is documented.

**Next.** Milestone B engine-backed collider/interaction walkthrough when Godot is available;
no room redesign or geometry changes are authorized by this static audit.

## 2026-12-20 — Four-pharmacy production entry contract (static implementation)

**Goal.** Provide a common entry/discovery/spawn/transition surface for the four pharmacy compositions, promote J & J to a production-line entry while retaining its Stage 2 harness, and address Kronum's visibly incomplete wrapper collider/interaction layer without editing its GLB.

**Done.** Added `scripts/environment/pharmacy_environment_director.gd` and inspect-only fixture anchors; attached the common director to DADMUM, Adom, Kronum and the new `scenes/pharmacy_04/jj_pharmacy_entry.tscn`. Declared patient-spawn markers; moved Adom's entry placement to its named marker; added a J & J station adapter, three review-limited fixture anchors, and prompt wiring. Kronum now builds selected fixture AABB colliders, two fixed front-glazing boxes and five inspect-only layer-4 anchors at runtime. J & J has a separate production-directory environment and gate/station scripts; the old candidate scene/harness remains. Added a text-level contract validator and documented the licensing/runtime boundary. The asset-validator CLI now accepts the requested project-root form `python3 tools/validate_assets.py .`.

**Verified (static only).** `python3 tools/validate_assets.py .` → **PASS, 0 errors, 289 warnings**. `python3 tools/environment/verify_environment.py` → **PASS, 0 errors, 0 warnings** for Environment 01. `python3 tools/environment/validate_pharmacy_contract.py` → **63 checks, 0 errors**. `python3 tools/architecture/validate_jj_pharmacy_plan.py` → **23 checks, 0 failures, 3 warnings**. Python compile check, `gdlint` on the changed GDScript/test files, and `git diff --check` passed.

**Not verified.** Godot is absent. The required `player_test_room` and four-pharmacy smoke commands both returned shell exit 127 (`godot: command not found`); no scene import, script parse, movement, reachability, first-/third-person clearance or performance measurement is claimed. Kronum AABB positions and frontage remain engine-review risks. The separate rights-holder clearance for public raw-GLB hosting of Kronum remains open.

**Measured.** No runtime draw calls, FPS, memory or device result. The Environment 01 verifier remains a separate static check and does not validate the other three pharmacies.

**Next.** Run the documented Godot 4.7.2 import/tests and manual four-room camera/collision walkthrough; resolve Kronum raw-GLB clearance before any public source release.

## Template for future entries

```markdown
## YYYY-MM-DD — <phase / milestone>

**Goal.** <one line>
**Done.** <files created/modified, with purpose>
**Verified.** <what was actually tested, and how>
**Not verified.** <anything claimed-but-untested — be honest>
**Measured.** <frame times, triangle counts, draw calls — numbers only if real>
**Next.** <the single next smallest step>
```
