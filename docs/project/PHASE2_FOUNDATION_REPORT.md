# Phase 2 Task — Repository Audit, Technical Foundation & 3D Production Pipeline

**Date:** 2026-12-06
**Scope:** inspection, documentation and production readiness only. **No 3D geometry was
created. No gameplay systems were implemented. The Godot project was not restructured.**

---

## 1. Repository audit (re-run, not assumed)

Re-audited from evidence at the start of the task. Findings were **unchanged from the
Phase 1 audit**, which is itself the important finding: nothing had been added between
sessions, so there was still nothing to preserve and nothing to reconcile.

| Item | Finding |
| --- | --- |
| Commits | 1 (`3c7965a`) |
| Godot project config | `project.godot` present — created in Phase 1 |
| Main scene | `res://scenes/boot/foundation_check.tscn` — **exists** |
| Scenes | 1 (self-test) |
| Scripts | 1 (`foundation_check.gd`) |
| Assets | **0** — no `.glb`, `.blend`, texture or audio |
| UI | Theme + self-test panel only |
| Input mappings | 12 actions (`project.godot`) |
| Autoloads | **0** (deliberate, ADR-004) |
| Plugins / addons | **0** |
| Export presets | **0** (`export_presets.cfg` absent) |
| Build automation | **0** |
| Gameplay functionality | **None** |

**Incomplete / broken / duplicated implementations: none found.** There is only one
scene and one script; no duplicates exist and no broken resource references were present
(verified by path resolution before and after the reorganisation).

## 2. Project health assessment

| Check | Result |
| --- | --- |
| `project.godot` parses as Godot 4 config | ✅ Static review; `config_version=5`, 4.x input schema |
| Main scene path resolves | ✅ File exists at the configured path |
| Resource references valid | ✅ Both `ext_resource` paths in the self-test scene resolve; re-verified after the directory reorganisation |
| Script syntax | ✅ Reviewed; no API misuse found on inspection |
| Scene hierarchy sensible | ✅ Control → Background / Margin → VBox, standard for a UI screen |
| Rendering settings appropriate for HD 520 | ✅ GL Compatibility, MSAA off, 2048 shadow map |
| Engine version | ✅ `4.7.2-stable` confirmed as a real published release |
| **Headless Godot validation** | ❌ **Not performed — no Godot executable obtainable in this environment** (details in §2.1) |

### 2.1 The validation limitation, stated plainly

I attempted to download the Linux editor (`Godot_v4.7.2-stable_linux.x86_64.zip`) and
every route failed: `github.com` release downloads redirect to
`release-assets.githubusercontent.com`, which this sandbox cannot reach
(`curl: (35) OpenSSL SSL_connect: SSL_ERROR_SYSCALL`). Re-checked at the start of this
task: no `godot`/`godot4` binary is installed.

**Therefore no claim is made that the project opens or runs.** What *is* established is
that the files are internally consistent with Godot 4's schema and that every referenced
path exists. Runtime truth requires the owner's machine — a single F5.

This is reported as an unresolved item, not glossed over. It is also the reason the
remaining tasks in this phase were chosen to be *specification and tooling* work, which
can be validated without the engine.

## 3. Existing functionality preserved

| Preserved | Note |
| --- | --- |
| Godot project root | **Unchanged.** `project.godot` stays at the repository root; no `res://` path moved |
| Main scene setting | **Unchanged** — still the foundation self-test |
| Self-test scene + script | **Unchanged in behaviour**; no edits this task |
| Theme tokens | **Unchanged** |
| Input map, physics layers | **Unchanged** |
| Rendering settings | **Unchanged** — no renderer, MSAA or shadow settings altered |
| Engine version | **Unchanged** — 4.7.x, not upgraded |

The only structural change affecting existing files was moving *documentation* between
`docs/` subfolders, and moving editable sources from `source_assets/`+`reference/` into
`production_assets/source_files/`. Neither is referenced by the Godot project.

## 4. Technical risks identified

| # | Risk | Severity | Status |
| --- | --- | --- | --- |
| R1 | **No engine execution available for validation** | High | Mitigated by owner F5; unresolved until then |
| R2 | **Free-tier AI 3D licences do not clearly permit commercial use** (Tripo = no; Meshy = CC BY + public + untextured) | High | Analysed and resolved by recommendation (ADR-008) |
| R3 | Mixamo raw-file redistribution is prohibited — a public asset repo invites exactly that mistake | High | Rule encoded in tool register + `.gitignore` |
| R4 | HD 520 fill-rate and draw-call limits may not reach 60 fps with the full room | High | Budgets set; must be measured at M1.5 |
| R5 | GL Compatibility lacks features (PCSS, projectors, HDR) the lighting plan might assume | Medium | Lighting plan restricted to supported features |
| R6 | 15 W dual-core CPU thermally throttles; "plugged-in" numbers may not hold | Medium | Measurement method requires sustained, worst-viewpoint values |
| R7 | Binary asset bloat in git (ADR-006 still open) | Medium | Decide before first import |
| R8 | Character realism is the hardest asset class and has no approved path yet | High | Deferred to its own phase; not pretended to be solved |

## 5. Documentation created or updated

### Reorganised into the required four categories

`docs/project/` · `docs/design/` · `docs/technical/` · `docs/production/`
All 12 documents moved; **all cross-references updated and machine-verified**
(zero dangling `file.md` links at time of completion). `docs/README.md` rewritten as the
index with quick-verify commands.

`ENVIRONMENT_LAYOUT.md` → `design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` — **renamed, not
duplicated**, to match the required document set (ADR-009).

### New documents

| Document | Why |
| --- | --- |
| `production/ASSET_STANDARD.md` | The normative naming/orientation/budget/UV/collision/export rulebook the directive asked for in Step 5. Separate from the pipeline because process and rules change for different reasons |
| `production/TOOL_LICENSING_REGISTER.md` | Step 6 requires each tool's *actual* licensing. This is researched from vendor terms with dates and quotes, not assumed |
| `production/ENVIRONMENT_PRODUCTION_PLAN.md` | Step 7's technical breakdown: every component, construction method, interactivity, build order |
| `technical/PERFORMANCE_STRATEGY.md` | Step 8: HD 520–specific budgets, settings justification, and a mandatory measurement procedure |
| `tools/validate_assets.py` | Step 9's validation procedure made executable rather than aspirational |
| `docs/README.md` | Index for the new four-category structure |

### Updated documents

| Document | Change |
| --- | --- |
| `project/DECISIONS.md` | Added ADR-008 (parametric modelling, **proposed**), ADR-009 (doc structure), ADR-010 (asset ID standard), ADR-011 (root layout) |
| `project/PRODUCTION_ROADMAP.md` | Recorded the completed Phase 2 foundation milestones; renumbered subsequent phases so "Phase 2" is not ambiguous |
| `README.md` | Rewritten for the new layout, with both verification commands |
| `3D_ASSET_PIPELINE.md`, `TECHNICAL_ARCHITECTURE.md`, `VISUAL_DESIGN_BIBLE.md`, `PHARMACY_ENVIRONMENT_SPECIFICATION.md`, `GAME_DESIGN_DOCUMENT.md`, `PROJECT_OVERVIEW.md` | Path references updated to the new locations |

## 6. Directory changes

```
docs/{project,design,technical,production}/     NEW subfolders (documents moved into them)
production_assets/source_files/blender/         NEW — .blend sources
production_assets/source_files/ai_generated/    NEW — raw AI output (gitignored)
production_assets/source_files/references/      MOVED from reference/
tools/validate_assets.py                        NEW
```

**Removed:** top-level `source_assets/` and `reference/` (contents relocated, not
deleted). `.gitignore` updated for the new paths.

**Deliberately NOT created:** `production_assets/{environments,architecture,furniture,
characters,medicines,clinical_equipment,props,textures,audio}`. This is a deviation from
the directive's reference tree, made *because the directive said it was a logical
reference, not permission to create placeholders*. Nine empty directories would rot and
would duplicate the category ownership already documented in `ASSET_REGISTER.md`. Each is
created when its first real asset lands (ADR-005, ADR-011). **Say the word and they can be
created as empty folders in one command — but I recommend against it.**

The Godot project root was **not** moved into a `game_project/` folder. Doing so would
break every `res://` path for no gain; the directive explicitly warned against this.

## 7. Asset pipeline established

Seven stages, each with an owner and a gate (`3D_ASSET_PIPELINE.md`):

```
AI GENERATION → BLENDER REFINEMENT → ASSET VALIDATION → GLB EXPORT
   → GODOT IMPORT → SCENE INTEGRATION → PERFORMANCE TESTING
```

**The most consequential finding of this task** (full reasoning in
`TOOL_LICENSING_REGISTER.md` §6):

The directive's assumed method — generate with Meshy/Tripo, refine in Blender — **does
not survive licence scrutiny at GHS 0**:

- **Tripo free tier** explicitly does not grant commercial use and retains IP; outputs are
  public. Three of its own pages disagree with each other. → **rejected**.
- **Meshy free tier** grants CC BY 4.0 (commercial *with attribution*), outputs are
  public, and free downloads are limited to **untextured** Lite meshes.
- **Mixamo** is usable in a shipped build but its **raw files may not be redistributed** —
  which means they must not be committed to a public repository.

**Recommendation (ADR-008, awaiting approval):** build architecture, furniture and
product packaging with **parametric Blender Python scripts**, use AI generation only for
organic/irregular props, and take textures from **CC0 libraries (Poly Haven, ambientCG,
Kenney)**. This is licence-clean, dimensionally exact, editable when the layout changes,
and cheaper in polygons — it is strictly better for this project than generated furniture.

## 8. Pharmacy environment production specification

Summarised in `production/ENVIRONMENT_PRODUCTION_PLAN.md`; the room itself is specified in
`design/PHARMACY_ENVIRONMENT_SPECIFICATION.md` (10 × 7 × 3.2 m, 10 zones, 1.0 m
circulation, dimensions marked adjustable).

| Breakdown | Result |
| --- | --- |
| Distinct meshes | **≈ 55** (before instancing) |
| Modular kit pieces | 22 |
| Unique hero assets | 9 |
| Instanced packaging shapes | 6, instanced 20–60× each |
| **Interactive objects** | **38** — pick up, read, open, use, place, give |
| In-engine only (lights, triggers) | 10 |
| Construction method split | Scripted 33 · Manual 18 · CC0/AI 4 · In-engine 10 |

Build order is dependency-correct with **one hard gate**: no detail work begins until the
owner has walked the blockout and approved scale and circulation.

## 9. Validation results

| Check | Result |
| --- | --- |
| Documentation cross-references | ✅ All `*.md` links resolve; verified by script |
| Stale path references (`source_assets`, `reference/`, `ENVIRONMENT_LAYOUT`) | ✅ Zero remaining |
| Godot scene resource paths | ✅ Both resolve |
| Input actions in script vs `project.godot` | ✅ 12/12 match |
| Physics layer names | ✅ 6/6 defined |
| Theme colour tokens | ✅ 12 present, correct `Colors/colors/*` serialisation |
| **`tools/validate_assets.py` on repository** | ✅ Runs; exit 2 (nothing to validate, expected) |
| **Validator against a compliant synthetic GLB** | ✅ **PASS**, exit 0 |
| **Validator against a non-compliant GLB** | ✅ **FAILS** with specific reasons: 9000 tris over the 800 ceiling, 3 primitives, Blender-default node name, unregistered asset ID |
| **Validator against a bad filename** | ✅ FAILS with the naming rule stated |
| Unnecessary dependencies introduced | ✅ **None** — no addons, no packages, no external services |
| Existing functionality intact | ✅ No scene, script, setting or scene path altered |

> One defect was found **by testing** and fixed: the validator crashed on `--assets`
> pointing outside the repository (`Path.relative_to` ValueError). Fixed with a
> `relative_label()` helper and re-tested.

## 10. Remaining issues

1. **Godot runtime validation is still outstanding** — one F5 on your machine closes it.
2. **ADR-008 needs your decision** — parametric modelling vs. AI generation. This is the
   single most consequential open question; the whole environment production plan is
   written around the parametric recommendation.
3. **ADR-006 (Git LFS)** — decide before the first binary asset.
4. **Reference photography** — the layout is architecturally sound but visually generic
   until real Ghanaian pharmacy photographs exist.
5. **Layout dimensions unapproved** — 10 × 7 × 3.2 m is retained from the directive and
   marked adjustable; confirm or revise before blockout.
6. **No clinical reviewer named**, and the English-only vs. code-switched dialogue question
   is still open.
7. **Performance is entirely unmeasured** — all budgets are predictions until M1.5.

## 11. Recommended next implementation task

**Milestone M1.1 — Architectural blockout of the shell.**

Specifically: a parametric Blender script producing floor, four walls, ceiling and the two
door openings at exactly the specified dimensions, exported as separate GLB kit pieces
per `ASSET_STANDARD.md`, plus a `pharmacy_shell.tscn` that instances them — **no furniture,
no products, no lighting polish.**

This is deliberately small and it tests the riskiest assumptions all at once: that the
pipeline works end to end, that scale reads correctly, that the asset validator gates real
files, and that the room is the right shape. It also cannot be wasted work — everything
after it depends on the shell being correct.

**But it is blocked on two decisions**: ADR-008 (method) and approval of the dimensions.
Neither should be guessed at.
