# PPS — The Practice

**Pharmacy Practice Simulator** — a realistic 3D educational serious game for pharmacy
students, set in a Ghanaian community pharmacy.

- **Engine:** Godot 4.7.x (target `4.7.2-stable`), GL Compatibility renderer
- **3D production:** parametric Blender → glTF 2.0 (GLB) → Godot
- **Target hardware:** Intel HD 520 / 16 GB RAM / Ubuntu Linux
- **Status:** Playable pharmacy scene and practice flow are in place; this is an
  early educational prototype, **not release-ready**. See
  `docs/production/RELEASE_READINESS_REPORT.md`.

## Layout

```
project.godot          Godot project and launch scene
docs/                  Documentation — start at docs/README.md
  project/ design/ technical/ production/
scenes/                Menus, gameplay, pharmacy environment and test scenes
scripts/               Player, interaction, patient, learning and UI systems
data/                  Clinical, scenario, inventory and learning records
assets/                Runtime GLB, audio and UI assets
theme/                 UI design tokens
tools/                 Asset builders, validators and production tooling
tests/                 Headless gameplay checks and domain tests
production_assets/     Editable sources, outside `res://`
```

## Run and verify

**Play the game** — open this folder in Godot 4.7.2 and press **F5**. From the splash
screen, choose **Enter the pharmacy**, a learning mode, level, and scenario.

**Controls** — WASD/arrows move, mouse looks, Shift sprints, mouse wheel zooms,
C swaps the third-person shoulder, E interacts, V switches first/third person,
and Esc opens camera settings. The game starts in third person so the 3D player
is visible immediately. The in-game **Menu** button opens pause options.

**Player test** — run
`godot --headless --path . res://scenes/tests/player_test_room.tscn --quit-after 900`
to check routes, collision, camera perspective, avatar animation and modal UI. The
foundation self-test remains available by opening
`scenes/boot/foundation_check.tscn` and pressing **F6**.

**UI test** — run `godot --headless --path . --script res://tests/ui_test.gd` to
instantiate every UI scene and check the HUD, pause panel and results screen.

**Asset validation** — `python3 tools/validate_assets.py`.

## Read before contributing

1. `docs/project/PROJECT_OVERVIEW.md` — goals, scope, constraints
2. `docs/project/DECISIONS.md` — what is already settled
3. `docs/technical/TECHNICAL_ARCHITECTURE.md` — system boundaries and conventions
4. `docs/production/ASSET_STANDARD.md` — rules for any 3D asset
5. `docs/production/TOOL_LICENSING_REGISTER.md` — read **before** generating assets
6. `docs/production/ASSET_REGISTER.md` — compulsory provenance
