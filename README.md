# PPS — The Practice

**Pharmacy Practice Simulator** — a realistic 3D educational serious game for pharmacy
students, set in a Ghanaian community pharmacy.

- **Engine:** Godot 4.7.x (target `4.7.2-stable`), GL Compatibility renderer
- **3D production:** parametric Blender → glTF 2.0 (GLB) → Godot
- **Target hardware:** Intel HD 520 / 16 GB RAM / Ubuntu Linux
- **Status:** All production prompts (1–18) executed on the audit branch — audit done,
  **not release-ready**; no engine has ever executed here. See
  `docs/production/RELEASE_READINESS_REPORT.md`.

## Layout

```
project.godot          Godot project (root — unchanged, res:// paths intact)
docs/                  Documentation — start at docs/README.md
  project/ design/ technical/ production/
scenes/                Godot scenes (boot/ self-test only)
scripts/               Gameplay GDScript (empty — Phase 5)
data/                  Clinical data records (empty — awaits clinical reviewer)
assets/                Shipped runtime assets (empty — Phase 3)
theme/                 UI design tokens
tools/                 Non-runtime tooling (asset validation)
tests/                 Test scenes and headless smoke tests
production_assets/     Editable sources, OUTSIDE res:// (never imported/exported)
  source_files/blender/ ai_generated/ references/
```

## Verify the foundation

**Project self-test** — open the folder in Godot 4.7.2 and press **F5**. The window
reports engine version, renderer, all 12 input bindings, design tokens and physics
layers, and prints `RESULT: PASS` or names the failing check (exit code reflects it).

**Asset validation** — `python3 tools/validate_assets.py`
(exit 2 = nothing to validate yet, which is expected until Phase 3).

## Read before contributing

1. `docs/project/PROJECT_OVERVIEW.md` — goals, scope, constraints
2. `docs/project/DECISIONS.md` — what is already settled
3. `docs/technical/TECHNICAL_ARCHITECTURE.md` — system boundaries and conventions
4. `docs/production/ASSET_STANDARD.md` — rules for any 3D asset
5. `docs/production/TOOL_LICENSING_REGISTER.md` — read **before** generating assets
6. `docs/production/ASSET_REGISTER.md` — compulsory provenance
