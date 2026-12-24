# Player Control — movement, camera and character integration

**Phase:** PROMPT 10 · **Status:** implemented, headless-validated, **not manually playtested**
**Scope:** walking, running, both camera perspectives, collision, bounds, settings, animation sync.
**Out of scope by instruction:** patient AI, dispensing logic, clinical interaction.
**Constraint observed:** mobile touch controls are *architected for* but **not implemented and not claimed to work**.

> **Verification honesty.** Godot 4.7.2 headless import and player/UI suites pass;
> the player test drives mapped movement and sprint actions. Its headless look
> assertion verifies queued look-intent delivery to the camera, not OS mouse
> capture or real pointer motion. No human has reviewed the desktop game's look
> and feel or pointer-capture behavior.

---

## 1. Scene graph

```
Player (Node3D)                        scripts/player/player.gd
└── Body (CharacterBody3D)             scripts/player/player_controller.gd
    ├── CollisionShape3D               capsule r 0.30, h 1.70
    ├── CameraRig (Node3D)             scripts/player/camera_rig.gd
    │   └── PitchPivot (Node3D)
    │       └── Camera3D
    ├── Visual (Node3D)                scripts/player/character_visual.gd
    │   └── ModelSlot (Node3D)         ← swap the character here, one instance edit
    │       └── Model                  approved cast model, 180° yaw
    └── InputRouter (Node)             scripts/player/input_router.gd
```

Two rules the layout encodes:

1. **The player root never rotates.** `CameraRig` and `Visual` are siblings, so
   camera yaw and body yaw are independent. Parenting a camera under a body that
   turns to face travel is the standard way to get a camera that spins at twice
   the mouse rate — the body turns *and* the camera turn compounds.
2. **`ModelSlot` exists so the model is replaceable in one place.** The approved
   cast model is referenced there and nowhere else; a different character is an
   edit to one instance, not a hunt through five scripts.

## 2. Movement

`PlayerController` is a `CharacterBody3D`: collision resolution is physics, the
decision to move is the script's.

| Quantity | Value | Why |
|---|---|---|
| Walk speed | 1.45 m/s | measured indoor pace |
| Run speed | 2.8 m/s | sprint while holding Shift |
| Acceleration | 8.0 m/s² | smooth response without instant velocity snapping |
| Deceleration | 10.0 m/s² | stops promptly when movement is released |
| Turn rate | 8.0 rad/s | responsive turning while preserving a visible third-person turn |
| Gravity | 9.8 m/s² | |
| Step height | 0.30 m | tallest walkable lip; applied by `_apply_step_up`, since Godot's CharacterBody3D has no built-in step |
| Floor max angle | 45° | nothing in the pharmacy is a ramp; this rejects the odd bevelled edge |
| Floor snap | 0.25 m | keeps the capsule glued over the 5 mm floor seams |

**Input is sampled on the physics tick that moves the body.** This avoids an
extra render-frame of stale movement input at low or uneven frame rates. Body
acceleration is bounded in m/s²; camera rotation and boom smoothing use
`1 - exp(-rate * delta)` so they settle consistently across frame rates.

**Bounds.** The final safety clamp enforces x −4.69…4.69, z −3.49…3.49 and y
−0.60…2.40 in Godot space. It runs after `move_and_slide()` and custom step-up,
so the final position is clamped even after an extreme physics displacement.
Ordinary navigation still relies on collision geometry; the clamp is not a
substitute for collision-resolved movement.

## 3. Camera

### 3.1 First person

First person remains available with **V**, but the game now starts in third
person so the player can immediately see and orient the full 3D character.

| Setting | Value |
|---|---|
| FOV | 65° vertical by default; configurable from 55° to 80° |
| Near / far | 0.05 / 60 m |
| Eye height | 1.62 m |
| Pitch range | −85° … +80° |

The 65° default is a conservative starting view for a small interior, limiting
edge distortion while keeping the counter and nearby doorway legible. The
settings menu allows a personal range of 55°–80°; the persisted value applies
to both camera perspectives. The asymmetry in pitch is deliberate — people look down at a counter far more
often than they look straight up at a 3.2 m ceiling, and the clamp stops short of
the poles so yaw never gimbal-flips.

The body mesh is hidden in first person but **kept animated**. Unhiding a model
that stopped sampling clips shows a one-frame T-pose on every switch back, which
is a very visible bug for a two-line fix.

### 3.2 Third person

| Setting | Value |
|---|---|
| FOV | 65° vertical by default; configurable from 55° to 80° |
| Pivot height | 1.50 m (just below the eyes) |
| Shoulder offset | 0.42 m; **C** swaps sides smoothly |
| Boom length | 2.80 m default, 0.90–4.20 m in 0.30 m mouse-wheel steps |
| Collision probe | 0.20 m sphere, layer 1 only |
| Probe margin | 0.20 m |
| Minimum boom | 0.35 m (never collapses to zero) |
| Body hidden below | 0.60 m of boom (camera would be inside the model) |

**Reset.** Press **R** to restore parent-facing yaw, neutral pitch, the default
shoulder side and the initial boom length. Reset preserves the current first- or
third-person mode and the configured FOV. **C** is reserved for shoulder swap;
the two actions are separate and both route through `InputRouter`.

The pivot sits *below* eye level and the camera looks slightly down over the
shoulder. That is what makes a 1.7 m body readable in a 3.2 m room without
tilting the horizon — a tilted horizon is a common and avoidable source of
motion discomfort.

**The probe casts along the pivot's +Z**, i.e. behind the view direction, from
the pivot out to the desired eye position, and the boom is shortened to the hit
fraction minus the margin. Two details that were wrong first and are worth
recording:

- Casting along −Z points the probe out through the player's face and finds
  nothing; the camera then sits inside the wall behind them.
- The boom is **never** allowed to collapse to zero. A camera at the pivot is
  inside the character's head; a slightly clipped wall is strictly better.

The boom **pulls in fast (rate 6) and extends slowly (rate 2.5)**. A camera that
snaps back out the instant a chair clears will pop; one that lingers a moment
inside a wall will not.

The player capsule is on collision layer 2 and the probe mask is layer 1 only,
so the boom can never collide with the player it is following.

**When the boom is crushed, the body is hidden.** Standing with your back to a shelf
leaves 0.35 m of boom, which puts the camera inside the character: the view fills
with the inside of a head and the mode reads as broken. The rig reports it
(`boom_collapsed`) and the player hides the model below 0.60 m, so a tight aisle
gives a clean over-the-shoulder view instead of a black shape. The model comes back
the moment there is room for it.

**Renders.** `tools/player/render_player_views.py` reproduces the rig geometry
as a geometry preview and writes five views to `docs/design/diagrams/player/`:
`fp_entrance`, `fp_counter`, `tp_behind`, `tp_wall`, `tp_aisle`. The third-person
views apply the same shoulder offset and ray probe parameters as the script;
they are a composition check, not a substitute for in-engine playtesting.

## 4. Input architecture

`InputRouter` is the only place a device is read. `PlayerController` asks it to
sample movement immediately before the physics step; everything downstream
consumes *intents*:

| Intent | Producer (today) | Producer (later, no downstream change) |
|---|---|---|
| `move_intent` (Vector2) | WASD / arrows via `Input.get_vector` | left touch stick, controller left stick |
| `look_delta` (Vector2, radians) | mouse motion, or right stick × Δt | touch drag, gyro |
| `zoom` (float) | mouse wheel, triggers | pinch |
| `toggle_perspective` | key | on-screen button |
| `camera_reset_requested` | **R** / gamepad | on-screen button |
| `shoulder_swapped` | **C** | on-screen button |
| `interact_pressed` / `carry_pressed` | **E** / **Q** | on-screen buttons |
| `sprint` | key | on-screen toggle |

Sensitivity and invert-Y are applied **here and only here**. One owner means the
camera never has to know whether it is being driven by a mouse, a stick or a
finger.

Existing project input mappings were extended, not replaced. **V** changes
perspective, **C** swaps shoulder, **R** resets the camera, **E** interacts, **Q**
carries/puts down, **Shift** sprints, and the mouse wheel zooms in third person.

**Modal suppression.** `gameplay_actions_enabled` is the discrete gameplay-action
lock: it suppresses interaction, carry, perspective, shoulder, camera reset, zoom,
sprint, and gameplay mouse capture/look. Movement and look also have independent
flags for narrower use cases. Pause, settings, patient-console and medicine-shelf
modals save and restore the relevant movement, look, action and mouse-capture state;
UI controls remain available through normal GUI input handling. Locking actions
does not replace the UI's own input path.

Bindings, as shipped: **W A S D** walk, **mouse** look, **Shift** run, **wheel**
zoom, **E** use (and sit at / stand from a seat), **Q** carry, **P** patient
console, **V** first/third person, **C** swap shoulder, **R** reset the view,
**Escape** pause. The HUD legend spells **V** out as *1st/3rd* rather than "View",
and the HUD's top-right button carries the current mode ("3rd person") and switches
it — the key and the button are the same gesture, so a player who does not read
legends can still find it. `camera_reset` was originally on **C** as well, so pressing C
swapped the shoulder and then immediately recentred it — indistinguishable from
doing nothing. It is on **R** now; `Space` is bound but jump is off in this
scene, so the HUD legend omits it rather than advertising a dead key.

### 4.0.1 Cursor capture

The cursor is captured by `InputRouter.capture_mouse()` and released by whoever
opens an overlay. `mouse_captured` is re-derived from `Input.mouse_mode` every
frame instead of being trusted: a menu can release the cursor through the engine
without telling the router, and a stale `true` silently swallows look input — the
mouse moves, the camera does not. For the same reason, a left click while the
cursor is loose recaptures it instead of firing an interaction, and regaining
window focus recaptures when no overlay is open.

### 4.1 Settings

`scripts/ui/player_settings.gd` binds three controls — mouse sensitivity
(0.2–3.0×), stick sensitivity, invert Y — to `InputRouter.apply_settings()`, and
persists to `user://player_settings.cfg` (schema 1, section `[camera]`). Invert X
is supported by the router and the schema but has no control in the panel yet;
saying otherwise would be describing a UI that does not exist. Applying a
setting is idempotent; nothing is written until the player presses Save.

## 5. Jumping: deliberately absent

`jump_velocity` is 0 by default and `_physics_process` refuses to jump while it
is zero. A pharmacy is a flat, furniture-dense interior with 3.2 m ceilings and
0.9 m aisles; a jump adds a way to get on top of the shelving and a way to get
stuck under the meet-and-greet canopy, and buys nothing. The code path exists so
that a later scene which *does* want a jump is a value change, not a rewrite.

## 6. Animation

`CharacterVisual` drives the pharmacist's approved cast clips from locomotion
state:

- **Idle** below 0.10 m/s, **walk** above 0.25 m/s, and a distinct run cycle
  while sprinting, with hysteresis between —
  a single threshold at exactly walk speed makes the cycle chatter between idle
  and walk whenever the player nudges the stick.
- **Playback rate is tied to real speed** against the clip's reference speed, so
  the feet do not skate when the player walks slower than the reference. This is
  the cheapest honest substitute for root-motion foot IK.
- Clips resolve against both the authored name and the imported `AnimationPlayer`
  prefix, and a genuinely missing clip is reported loudly: a silently missing
  walk cycle is a T-pose sliding across the floor.

## 7. Test coverage

Three complementary layers: geometric and reference checks run without the
engine, while the behavioral and UI suites run in Godot headless.

**Geometric (`tools/player/validate_player_rig.py`, 27 groups).** Asserts
the scene's exported values, node hierarchy, collision shape, the eight walkable
routes and the third-person boom's maximum reach against the room's own
dimensions. Collision boxes are cross-checked against the plan.

**Behavioural (`tests/player_walk_test.gd`).** A Godot test scene that checks the
real capsule against the eight passages, counter clearance, camera collision,
perspective switching, shoulder swap and zoom, spawn resolution, walk/run
acceleration, stopping, avatar animation, modal action suppression/restoration,
camera reset and extreme-displacement bounds. Executed with Godot 4.7.2:
**64 checks, 0 failures** in the final run (`GODOT_SILENCE_ROOT_WARNING=1 godot
--headless --path . --quit-after 600 res://scenes/tests/player_test_room.tscn`,
exit 0). The shoulder/perspective checks are serialized to avoid overlapping
their frame-yielding camera updates.

**Static.** `tools/player/check_gdscript_refs.py` (66 scripts, 0 errors) catches
`call()`/`has()` targets and settings keys that do not exist on the node they are
sent to. It was itself mutation-tested: renaming `toggle_perspective`,
`apply_settings` and `invert_y` each produced a failure, including one case where
the checker originally passed and had to be tightened.

**What is *not* covered, and remains a manual-playtest item:** OS-level mouse
capture and pointer motion, input feel, animation blend quality, frame-rate
stability, and device coverage. The headless checks are not a substitute for
hands-on playtesting.

## 8. Known limitations

1. **Not manually playtested.** Headless behavior checks now pass, but interaction
   feel and visual quality still need a hands-on playtest.
2. **Mobile touch is not implemented.** The intent boundary is in place and a
   touch source would be a new branch in `InputRouter`; nothing more is claimed.
3. **Controller support is partial** — sticks are read, button prompts are not.
4. **No foot IK.** Stride is speed-matched, which is not the same thing, and
   walking into a wall at an angle will show it.
5. **No target-device pass.** `tests/player_walk_test.gd` passes in Godot 4.7.2
   headless; the target GPU, frame rate and visual presentation remain unverified.
