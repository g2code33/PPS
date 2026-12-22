# Technical Architecture

**Status:** Phase 1 baseline · v0.1
**Engine:** Godot 4.7.x · GL Compatibility renderer

---

## 1. Principles

1. **Inspect before extending.** The repository had nothing to preserve at Phase 1;
   from now on, extend rather than duplicate.
2. **Scenes are objects, scripts are behaviour, Resources are data.** No exceptions
   without an entry in `DECISIONS.md`.
3. **Signals over singletons.** A direct reference or a signal is always preferable
   to a global.
4. **No empty abstractions.** A module exists when it has a consumer.
5. **Gameplay never hard-codes clinical facts.** Those live in `data/` (ADR-003).
6. **Desktop first, mobile-ready by construction.** Input goes through an abstraction
   layer; nothing in gameplay reads keyboard/mouse directly.

## 2. Component map

The systems below are the *planned* boundaries. **Only the bolded item exists today.**

```
┌──────────────────────────────────────────────────────────────────┐
│  BOOT                                                             │
│  foundation_check.tscn  (Phase 1 — verified scaffolding)          │
└──────────────────────────────────────────────────────────────────┘
                              ↓ M1
┌──────────────────────────────────────────────────────────────────┐
│  GAMEPLAY CORE                                                    │
│  PlayerController ─ InputRouter ─ CameraRig ─ InteractionSystem    │
└──────────────────────────────────────────────────────────────────┘
                              ↓ M2
┌──────────────────────────────────────────────────────────────────┐
│  SIMULATION                                                       │
│  PatientController ─ DialogueSystem ─ ClinicalScenarioDirector     │
│  MeasurementSystem                                                │
└──────────────────────────────────────────────────────────────────┘
                              ↓ M3
┌──────────────────────────────────────────────────────────────────┐
│  PHARMACY OPERATIONS                                              │
│  MedicineDatabase ─ DispensingSystem ─ CounsellingSystem           │
└──────────────────────────────────────────────────────────────────┘
                              ↓ M4
┌──────────────────────────────────────────────────────────────────┐
│  EDUCATION                                                        │
│  AssessmentEngine ─ ProgressionService ─ SessionRecorder          │
└──────────────────────────────────────────────────────────────────┘
                              ↓ M5 (scaffold exists)
┌──────────────────────────────────────────────────────────────────┐
│  ONLINE & LAN                                                     │
│  OnlineManager ─ ClinicalOnlineService ─ CoopSessionManager       │
│  (offline-first; contract: technical/NETWORKING_AND_ONLINE.md)    │
└──────────────────────────────────────────────────────────────────┘
```

Each layer may depend on the layers above it, never downward. `AssessmentEngine`
observes the encounter; the encounter does not know it is being assessed.

The ONLINE & LAN block ships as a scaffold: connectivity state, an offline
sync queue, deterministic challenge seeds and a 2-player ENet session. It
adds no GPU work, no mandatory sockets, and no single-player dependency —
the contract and verification status live in
[`NETWORKING_AND_ONLINE.md`](NETWORKING_AND_ONLINE.md).

## 3. Planned directory layout

```
res://
  scenes/
    boot/          boot + self-test scenes
    player/        player rig, camera rig
    environment/   pharmacy shell and zones
    characters/    pharmacist, patient, staff
    props/         reusable interactable objects
    ui/            HUD, panels, debrief screens
  scripts/
    player/        PlayerController, InputRouter, CameraRig
    interaction/   InteractionSystem, Interactable base
    simulation/    dialogue, patient, measurement
    pharmacy/      dispensing, medicine database
    education/     assessment, progression
    network/       OnlineManager, clinical online services, LAN co-op session
    ui/            panel controllers
  data/
    medicines/     MedicineDef .tres records
    scenarios/     ClinicalScenario .tres records
    dialogue/      dialogue graphs
    rubrics/       assessment rubrics
    network_config.json  backend endpoints + LAN port (no secrets; backend
                         disabled by default — see technical/NETWORKING_AND_ONLINE.md)
  resources/
    schemas/       typed Resource class definitions (class_name)
  assets/
    architecture/ furniture/ products/ equipment/ characters/ props/
    textures/ audio/ materials/
  theme/           tokens.tres, fonts
  tools/           non-runtime validation scripts
  tests/           headless smoke tests
production_assets/source_files/blender/      .blend sources        (NOT res://)
production_assets/source_files/ai_generated/ raw AI output          (NOT res://, gitignored)
production_assets/source_files/references/    non-shipping reference (NOT res://)
docs/              this documentation set
```

**Why `production_assets/source_files/` is outside `res://`:** Godot imports everything under
`res://` into `.godot/` and generates `.import` sidecars. Blender source files and
AI prompt logs should not be imported or shipped. Keeping them outside the resource
root prevents accidental export bloat.

## 4. Core conventions

### 4.1 Scene composition
- Every reusable object is a `.tscn` with a root node whose `class_name` matches its
  purpose (`MedicineBox`, `ShelfUnit`, `Counter`).
- Interactables extend `Interactable` (a `Node3D` + `Area3D` + `CollisionShape3D`
  pattern) and expose `prompt_text`, `can_interact(player)` and `interact(player)`.
- Nothing in a scene reaches "up" with `get_parent().get_parent()`. It emits a signal
  or uses an exported reference.

### 4.2 Physics layers
Defined in `project.godot` and asserted by the self-test:

| Layer | Name | Purpose |
| --- | --- | --- |
| 1 | `World` | Static architecture, furniture collision |
| 2 | `Player` | Player capsule |
| 3 | `Interactable` | Raycast/area hit targets |
| 4 | `Characters` | NPC bodies |
| 5 | `Trigger` | Zone volumes, non-blocking |
| 6 | `HeldObject` | Objects carried by the player |

### 4.3 Input
`InputRouter` (M1) maps raw input to **intent actions** (`move`, `look`, `interact`,
`point`). Gameplay consumes intents, never key events. Touch support is a second
router, not a second controller. Actions already bound: see §6.

### 4.4 Signals
Naming: `<subject>_<event>` in past tense — `patient_arrived`, `dialogue_turn_ended`,
`dispense_completed`. Signals carry a payload dictionary typed by documentation, not
by `Dictionary` abuse.

### 4.5 Resources
Every typed data record is a `Resource` with `class_name`, `@export` fields and a
`source` string. Validation (see `tools/validate_clinical_data.gd`, M3) rejects any
record missing a source or carrying `needs_review = true` into scored content.

### 4.6 Save data
JSON via `FileAccess`, versioned with a `schema_version` field, written to
`user://saves/`. Never `ConfigFile` for large structured state.

## 5. Autoloads

**Current: four.** `Music` (ADR-014), `Speech` (ADR-015), `GraphicsQuality`,
and `OnlineManager` (ADR-017).

`Music` is the menu theme: it has to outlive every scene change, and every screen
reads the same bed, which is the "second independent consumer" ADR-004 asks for.
It is silent in the pharmacy by rule (GDD §10). `GraphicsQuality` is documented
with the rendering settings. `Speech` persists across pause by design (ADR-015).
`OnlineManager` holds connectivity state and the offline sync queue — consumers
reach it through the guarded `/root/OnlineManager` path lookup (the `Speech`
pattern), never a bare identifier, so a stale editor session degrades to
"offline" instead of failing to parse; contract in
[`NETWORKING_AND_ONLINE.md`](NETWORKING_AND_ONLINE.md).

Everything else stays a scene node. Candidates for the next autoload, in order
of likelihood: `SessionRecorder` (encounter logging), then `ClinicalData`
(medicine/scenario index). Any addition needs an ADR entry.

## 6. Input map (as configured in `project.godot`)

| Action | Keyboard | Gamepad | Notes |
| --- | --- | --- | --- |
| `move_forward/back/left/right` | W/S/A/D, arrows | Left stick | Deadzone 0.2 |
| `look_up/down/left/right` | mouse (M1) | Right stick | Mouse handled by `InputRouter` |
| `interact` | E | A / south | |
| `toggle_perspective` | V | Y / north | |
| `sprint` | Shift | B / east | Shift = `KEY_SHIFT` (4194325) |
| `carry` | Q | X / west | Pick up, or put back what is carried |
| `patient_console` | P | — | Reception / dialogue console |
| `zoom_in` / `zoom_out` | wheel | triggers | Camera boom, 0.30 m steps |
| `camera_shoulder` | C | R1 | Swap the over-shoulder side |
| `camera_reset` | R | L1 | Recentre pitch and yaw. Was also on C, which is why it never fired: one key cannot swap a shoulder and reset the view |
| `pause` | Escape | Start | PlaySession routes it: opens the pause menu, closes the top overlay |

Mouse look is added in M1 when the camera rig exists; it is not an `InputEventKey`
binding, so it does not appear in the project file.

## 7. Rendering & performance budget

| Metric | Budget | Enforcement |
| --- | --- | --- |
| Renderer | GL Compatibility | Asserted by self-test |
| Target | 1280×720, 60 fps on Intel HD 520 | Measured in M1 |
| Visible triangles / room view | ≤ 150k | Checked per scene |
| Draw calls / room view | ≤ 40 | Checked per scene |
| Real-time shadow casters | 1 (directional) | Review |
| Texture max | 1024² hero / 512² prop / 256² clutter | Pipeline gate |
| Materials per object | 1 | Pipeline gate |
| MSAA | off | project.godot |
| Screen-space AA | off | project.godot |

Performance is measured, not assumed. Every milestone adds a measured frame time on
the target machine to `DEVELOPMENT_LOG.md`. **Do not claim a frame rate without a
measurement.**

## 8. Testing

| Level | What | When |
| --- | --- | --- |
| **Foundation self-test** | Project config, inputs, theme, layers | Now (exists) |
| **Headless smoke test** | `godot --headless --quit-after N` loads every scene without error | Per milestone |
| **Data validation** | Clinical records: required fields, sources | M3 |
| **Encounter regression** | Scripted scenario runs produce expected score | M4 |
| **Manual playtest** | Owner runs the build on target hardware | Every milestone |

Automated tests do not replace the owner playing the build. Educational correctness
cannot be unit-tested into existence.

## 9. Export targets & licensing

Planned presets: Linux x86_64 (primary dev), Windows x86_64, Android (arm64), iOS.

- Godot's MIT licence requires no attribution in the game but the notice ships in
  `THIRD_PARTY_NOTICES.md` if any third-party code is added.
- Every imported asset's licence is recorded in `ASSET_REGISTER.md` **before** it is
  committed. CC-BY assets require on-screen attribution (an in-game Credits screen,
  planned for Phase 8); until that screen exists, **prefer CC0 / self-authored assets**.

## Export presets — the PROMPT 18 reality check

`export_presets.cfg` was authored in PROMPT 18 for Windows x86_64, Linux x86_64,
Android and iOS. **It has never been loaded by Godot, and no build of any kind has
ever been produced.** Export templates could not be fetched (GitHub release assets are
unreachable from the build environment), and the editor was unavailable. Treat the
file as a reviewable starting point: open Project → Export, let the editor validate
and fill defaults, fix what it reports, then build. Expected template for a release:
`Godot_v4.7.2-stable_export_templates.tpz` from the official 4.7.2-stable release.
Builds must output to `build/` (git-ignored). An iOS build additionally requires macOS,
Xcode and an Apple Developer signing identity; none of those exists in this
environment, and no iOS build is claimed to exist.

## 10. Known risks

| Risk | Severity | Mitigation |
| --- | --- | --- |
| Integrated GPU can't hold 60 fps in the full pharmacy | High | Budget from day one; measure at M1; reduce real-time lights first, then props |
| Realistic character art is the hardest asset class | High | Phase 4 is scheduled as its own phase; fall back to a small, high-quality cast over a large poor one |
| Clinical content drifts from sources | High | ADR-003 + validation tool + explicit review status per record |
| Scope creep (systems built before needed) | Medium | Only build what the current milestone needs; ADR-004 |
| Binary asset bloat in git | Medium | ADR-006 (open); decide before Phase 3 |
| AI-generated meshes are unusable (bad topology/scale) | Medium | Mandatory Blender refinement gate with a checklist (`3D_ASSET_PIPELINE.md` §5) |
