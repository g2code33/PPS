# Player Movement, Camera and Character Control — Production Report

**Phase:** PROMPT 10
**Updated:** 2026-12-10
**Status:** implemented · Godot 4.7.2 headless checks pass · **not manually playtested**

---

## 1. What was delivered

| Deliverable | Path |
|---|---|
| Player scene | `scenes/player/player.tscn` |
| Player assembly | `scripts/player/player.gd` |
| Movement controller | `scripts/player/player_controller.gd` |
| Camera rig | `scripts/player/camera_rig.gd` |
| Input router (intent boundary) | `scripts/player/input_router.gd` |
| Character animation binding | `scripts/player/character_visual.gd` |
| Settings panel | `scenes/ui/player_settings.tscn`, `scripts/ui/player_settings.gd` |
| Play scene / session | `scenes/gameplay/pharmacy_play.tscn`, `scripts/gameplay/play_session.gd` |
| Test room | `scenes/tests/player_test_room.tscn` |
| Behavioural test | `tests/player_walk_test.gd` |
| Technical documentation | `docs/technical/PLAYER_CONTROL.md` |
| Renders | `docs/design/diagrams/player/*.png` (5 views) |
| Frame verification | `tools/environment/verify_glb_frame.py`, `docs/production/ENVIRONMENT_GLB_FRAME.json` |
| View renderer | `tools/player/render_player_views.py` |

Input configuration: `project.godot` includes `jump`, `zoom_in`, `zoom_out`,
`camera_reset`, `camera_shoulder`. **No pre-existing action was modified.**

---

## 2. Three genuine defects found and fixed

The important part of this phase is not the player code — that is a well-trodden
shape. It is that building the player forced the environment's **export path** to
be exercised for the first time, and that path was wrong in three separate ways.
Every one of them produced a GLB that loaded without error, reported the correct
triangle count, and rendered — and was still wrong.

### 2.1 Per-mesh `bufferView` offsets restarted at zero

`build_environment_glb.py` wrote every mesh's buffer view starting at byte 0 of
the binary chunk. Blender's importer hit `IndexError: index 2621 is out of bounds
for axis 0 with size 96`. Decoding the index buffers against their POSITION
counts showed **232 out-of-range primitives across the four GLBs** (STATIC 14,
FURNITURE 163, PROPS 50, STOCK 5).

Fixed by rebasing each mesh's offsets by the accumulated `blob_base`. All four
GLBs now verify clean, and a permanent check (`check_glb_indices`) was added to
`verify_environment.py` that walks the GLB chunk table — the JSON chunk length
varies, so reading a fixed byte offset is itself a bug that had already produced
263 false failures once.

### 2.2 Node translations exported in DCS coordinates

Vertices were converted to glTF space; node translations were not. The entire
room was rotated 90° and lifted. Fixed with a `node_translation()` helper that
runs translations through the same `to_gltf()` mapping as the vertices.

This one survived a full validation sweep because the Blender master scene reads
the DCS builders directly and **never uses the export path**. The lesson is in
`docs/README.md` conventions now: verify the *shipped* file, not the authoring
path.

### 2.3 Movable part nodes were not translated, and then were translated twice

`_furniture_mesh` emits geometry already in the asset's frame and already
re-centred on the part's pivot. The part's node therefore needs `at + pivot`, and
nothing else.

First it emitted `at` alone, which put all three drawers of the dispensing
counter, the monitor screens and the fridge fan on the floor at the origin. Then
— during this session — the origin was subtracted as well, which shifted **every
body 1.85 m west and 0.35 m south**. A uniformly displaced room still looks like
a plausible room, which is exactly why it took a measurement rather than an eye.

Both are now caught by `furniture_footprints_matched`, which compares each
instance's measured bounds against its plan footprint: currently **24/24**.

### 2.4 Bonus: the stock merge lost the instance transforms

`stock_batches()` merged 196 cartons into two batch meshes for draw-call reasons
and dropped the per-instance placement on the floor. All 196 products landed in a
15 cm pile at the world origin. On a render this reads as *empty shelves*; no
counter noticed, because the triangle count was correct.

Fixed by baking yaw and translation into the merged vertices. `verify_glb_frame`
now asserts the stock's spatial extent (`stock_span` 2.34 × 5.81 × 1.87 m) and
its height band.

Each of these four checks was **mutation-tested** (see §5). A check that has
never failed is indistinguishable from a check that cannot fail.

---

## 3. Player implementation

Full detail in `docs/technical/PLAYER_CONTROL.md`. Summary of the decisions worth
defending:

- **Both perspectives, one switch.** The player starts in third person so the
  full avatar is visible; first person remains available at 75° FOV and 1.62 m eye height.
  Third person uses 72° on a 2.80 m boom (0.90–4.20 m adjustable) with a 0.42 m
  shoulder offset, smoothly swappable with **C**.
- **The correct role is visible.** The player uses the fully rigged, self-authored
  pharmacist character and a distinct sprint cycle, rather than a patient stand-in.
- **The player root never rotates.** Camera yaw and body yaw are siblings, not
  parent/child. The classic bug this avoids is a camera that turns at twice the
  mouse rate in third person.
- **The camera boom probes and never collapses.** It casts along the pivot's +Z
  (behind the view direction — casting along −Z looks out through the player's
  face and finds nothing), pulls in fast and extends slowly, and floors at 0.35 m
  because a camera at the pivot is inside the character's head.
- **Exponential smoothing, not lerp.** `1 - exp(-rate·delta)` behaves the same at
  30 and 144 fps; a raw lerp does not.
- **Step-up had to be written.** Godot's `CharacterBody3D` has no built-in step
  handling; the spec's 0.30 m step height was a number with no code behind it. It
  is now a candidate-and-test rise/slide/settle loop that restores the exact
  previous transform on any failure, so a refused step is indistinguishable from
  having tried nothing.
- **Jump is off and the hook is real.** `jump_velocity` is 0; the handler had
  been written *after a `return`* inside `_is_first_person()`, i.e. unreachable
  dead code. It is now `_apply_jump()` and actually called.
- **Animation is speed-matched with hysteresis.** Idle below 0.10 m/s, walk above
  0.25 m/s, playback rate tied to actual speed so feet do not skate.

---

## 4. Validation results — all green

| Check | Result |
|---|---|
| Godot 4.7.2 player suite | **PASS** — 37 checks, 0 failures; mapped movement, sprint, run animation, zoom, shoulder swap, collision and UI |
| Godot 4.7.2 UI suite | **PASS** — 32 checks, 0 failures |
| Environment profile | 130 nodes, 107 992 tris, ~140 draw calls (budget 150 000 tris) |
| Imported world bounds | 10.0 × 7.09 × 3.2 m |

---

## 5. Negative testing — proving the checks bite

| Mutation | Expected | Observed |
|---|---|---|
| Shift every part pivot 0.5 m west in the exporter | footprint check fails | **24/24 mismatched**, plus 14 standing points blocked |
| Drop the instance transform in the stock merge | stock extent fails | **stock_span 0.2 × 0.2 × 0.15 m**, both extent errors |
| Rename `toggle_perspective` in `camera_rig.gd` | ref check fails | **2 errors**, including the `play_session.gd` `call()` |
| Rename `apply_settings` | ref check fails | **caught** |
| Rename `invert_y` in `input_router.gd` | ref check fails | **initially missed** → checker tightened to require the assignment target be a declared variable → now caught |

That last row is the useful one: the checker passed a mutation it should have
caught, and the fix was to the checker rather than to the test.

---

## 6. What is *not* verified — read before claiming this phase is done

**No manual playtest or frame-rate measurement has been done.** The automated
Godot suites verify the actual input actions and player physics, but do not
replace a human review of feel and visuals in a desktop window. The following
remain unverified:

1. Frame-rate stability on the target Intel HD 520 and animation blend quality.
2. The feel of keyboard, mouse and controller input on the owner's machine.
3. Visual presentation and camera comfort during a human playtest.

**Mobile touch controls are not implemented.** The intent boundary in
`InputRouter` is the extension point and nothing more is claimed.

---

## 7. Renders

`docs/design/diagrams/player/` — five views produced with `render_player_views.py`
(Cycles, CPU):

- `fp_entrance` — first person at the entrance looking at the counter
- `fp_counter` — first person at the counter, over the transaction shelf
- `tp_behind` — third person behind the player at the counter
- `tp_wall` — third person with the boom shortened against the gondola (the
  collision case)
- `tp_aisle` — third person along the staff aisle toward the rear door

The renderer applies the rig's shoulder offset and its ray probe, so the
third-person frames are evidence about the boom rather than an idealised orbit.
Three iterations were needed to get there: the first double-converted
coordinates (camera outside the shopfront), the second omitted the shoulder
offset (back of the head filling the frame), and the third let the probe hit the
character itself (black frame).

---

## 8. Outstanding

1. **Manually playtest the pharmacy** on the target PC to tune movement, lighting
   and camera comfort.
2. **ADR-007 is unresolved:** `run/main_scene` is still
   `res://scenes/boot/foundation_check.tscn`. `pharmacy_play.tscn` exists and is
   wired, but switching the project's entry scene is a product decision, not a
   build artifact.
3. **Invert X has no UI control** (supported in the router and schema).
4. Controller button prompts, and touch entirely.
