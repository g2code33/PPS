# The Interaction Framework

**Phase:** PROMPT 11 · **Status:** implemented; headless behavior and static checks run; **not visually playtested**
**Scope:** detection, prompts, activation, carrying, open/close, equipment use, seats.
**Out of scope by instruction:** dispensing rules, clinical calculations, patient dialogue.

> **Verification honesty.** Godot 4.7.2 headless behavioral rooms and the static
> validators have been run; their exact current results are recorded in §9.
> These runs do not constitute visual or hands-on playtesting.

---

## 1. The shape of the system

```
Body/InteractionSystem            (interaction_system.gd)     arbitration, carrying, log
└── InteractionSensor             (interaction_sensor.gd)     what is the player addressing
    └── Area3D + CylinderShape3D                              detection volume
└── CarryAnchor                                               where a carried object goes

PharmacyPlay/Interaction          (interaction_director.gd)   places behaviour on the room
PharmacyPlay/InteractionPrompt    (interaction_prompt.gd)     HUD

interactable.gd                   base class: declares verbs, no knowledge of objects
├── openable.gd                   doors, drawers (hinge and slide)
├── container.gd                  fridge, locker: open, look inside
├── shelf.gd                      gondola, wall shelf, back-stock
├── equipment.gd                  computer, BP monitor, scale, stadiometer
├── seat.gd                       chairs and benches
└── carry_item.gd                 thermometer, dispensing tray
```

**The rule the whole design rests on:** an object declares *what it can do*; it
never decides when it is asked, how, or by whom. Detection is the sensor's job,
arbitration is the system's, presentation is the prompt's, input is the router's.
A new interactive object is a row in a table, not a branch in a controller.

## 2. Adding an object

One row in `tools/environment/interaction_layout.py`, then
`python3 tools/environment/build_player_world.py`:

```python
_row("IX_FRIDGE", CONTAINER, "F23", "refrigerator",
     part="F23_DOOR", interact_range=1.70, is_cold=True, priority=2,
     contents=["PPS_PROD_SUSPENSION_BOTTLE", "PPS_PROD_EYEDROP"])
```

The row names a script, an instance the *plan already places*, an optional
sub-part, and any exported property of that script. The director anchors the
behaviour to the object at runtime, builds a detection probe from its real mesh
bounds, and reparents hinged parts onto a pivot at the correct edge.

Adding a genuinely new *kind* of object is one new subclass of `interactable.gd`.
That is the extensibility claim, and it is the only claim this document makes
about extensibility.

## 3. Detection: why not a raycast

A raycast is the usual answer and it is wrong for this room in three ways:

1. **It demands pixel accuracy.** A shelf bay at 1.6 m is a small target; a ray
   makes a student aim like a sniper to open a fridge.
2. **It cannot see past the nearest thing.** Between two counters, the ray
   reports only the one it hit.
3. **It breaks in third person.** The camera is 2.6 m behind the player; a ray
   from the camera hits whatever is between camera and player, which is not what
   the player is addressing.

So detection is a **cylinder around the player** (2.60 m wide, 2.20 m tall,
layer 3), and the addressed object is chosen by scoring:

```
score = aim(0..1) × 0.62  +  closeness(0..1) × 0.23  +  priority × 0.05
```

Aim is worth more than distance on purpose: a student who turns to face the
fridge means the fridge, even if the chair beside them is 20 cm nearer. Both
perspectives use the *same* code, because distance is measured from the player
and only the direction comes from the camera.

A cylinder, not a sphere: a sphere at the feet detects the floor and nothing at
chest height; a sphere at the head changes the interaction distance when you look
up.

The area query is followed by a **world-geometry line-of-sight check** from the
active camera toward each candidate's focus point. `world_occlusion_mask` defaults
to the World physics layer. The player and target-owned collision objects are
excluded; because the environment's generated collision can be separate from its
visual anchor, the ray stops 0.45 m before the adjusted sight point to avoid
mistaking the target's own hull for an intervening wall. Floor-level anchors raise
the sight point to at least 0.25 m above the player's floor plane, avoiding a
ground hit at the endpoint. Other world geometry earlier along the segment still
filters the candidate. The ray only filters candidates; it does not choose one.
Reach and aim scoring continue to use the authored focus point.

`InteractionSystem.reach_scale` multiplies each object's nominal `interact_range`
before scoring. It is clamped to 0.25–4.0; 1.0 is the unchanged default.
The sensor's broadphase cylinder scales with it as well, so a larger authored
reach is not clipped by a smaller fixed detection volume. Activation and pickup
revalidate the current target through the same sensor reach, aim, and occlusion
rules used for target selection; a stale prompt or direct activation cannot bypass
reach.

## 4. Feedback policy

This is a teaching tool, so feedback is **words, not effects**:

- **No glow, no pulse, no blink.** The prompt is a static panel. Motion pulls the
  eye away from the object the student is supposed to be looking at.
- **One thin outline** — a plain unshaded box around the addressed object's real
  bounds. No post-process, no outline shader, no per-frame allocation.
- **Disabled actions are listed with their reason** ("Take a reading — power it
  on first"). Hiding the button teaches nothing and invites repeated pressing.
- **Prompts are verbs**, so the student learns the vocabulary: Inspect, Browse,
  Open, Take a reading, Look inside.

The prompt panel is screen-anchored rather than world-anchored, precisely so it
cannot end up behind the character in third person.

## 5. Actions and state

Every action is a dictionary: `id`, `label`, `prompt`, `enabled`, `reason`,
`verb`, `category`. Objects return their list from `actions()`; the system shows
the list and calls `activate()` with the chosen id.

| Object | Verbs |
|---|---|
| `openable` | Open / Close (toggle), Inspect |
| `container` | Open / Close, Inspect, Look inside (only while open) |
| `shelf` | Browse, Select a shelf, Finish browsing, Inspect |
| `equipment` | Power on/off, Take a reading, Read the display, Inspect, Pick up |
| `seat` | Sit down, Stand up, Inspect |
| `carry_item` | Pick up / Put down, Inspect |

State lives on the object (`is_open`, `is_on`, `is_occupied`) and is only changed
when the visual actually moved — a door that reports itself open while standing
still is worse than one that will not open.

For cycling equipment, **Power on** begins the initial cycle and **Power off**
cancels any pending cycle immediately and clears a completed reading. Once a
cycle has completed, **Take a reading** starts another cycle; it is disabled while
off or while a measurement is already running. The lifecycle changes do not alter
measurement values or clinical interpretation.

## 6. Carrying

`InteractionSystem` owns carrying; the object only consents (`is_carryable()`).
On pick-up the object is reparented to `CarryAnchor`, moved to the `HeldObject`
layer with a zero mask (so it cannot collide with the player or be re-targeted
while in hand), and its original parent is remembered. Put-down restores the
parent and, for a `carry_item`, the exact home transform.

One key (`Q`) does both: empty hands mean *take this*, full hands mean *put it
back*.

## 7. Input separation, and what mobile would need

`InputRouter` emits `interact_pressed` and `carry_pressed`. Nothing in the world
reads the `interact` action directly, and the validator **fails the build** if
anything starts to — a second consumer is how every object ends up activating
twice the day a touch button is added.

A mobile build needs: two `TouchScreenButton` nodes (or an on-screen pad) that
emit those two signals, and a drag-to-look branch in the router. No object, no
sensor and no system code changes. **None of this is implemented**, and none of
it is claimed to work.

## 8. Physics layers

| Layer | Name | Used here |
|---|---|---|
| 1 | World | room collision; the player walks into it |
| 2 | Player | the capsule |
| 3 | Interactable | **detection probes** — mask 4, layer 4, no collision mask |
| 6 | HeldObject | a carried object, mask 0 |

The probes are on layer 3 with `collision_mask = 0`: they are detection targets,
not surfaces. Putting them on layer 1 would make the player physically bump into
every interactable, which is the kind of mistake that looks like "the room got
smaller". The validator asserts the layer numbers match on both sides.

## 9. What is verified, and how

The latest Godot 4.7.2 headless interaction-room run completed **54 checks, 0
failures**, using `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path .
--quit-after 5000 res://scenes/tests/interaction_test_room.tscn`. Coverage includes
the equipment power/cycle/restart/cancellation lifecycle and target reach
revalidation. The action/range fixtures disable world occlusion while they teleport
the player through room geometry; the dedicated partition test restores the
World-layer mask and checks that an in-range target behind the partition is
rejected. Thus the run separately exercises interaction actions and one blocked
line-of-sight case; it is not an open-ended visual visibility survey.

`tools/interaction/validate_interaction.py` — **PASS, 0 errors**.

The final headless room run exited 0 with **54 passed, 0 failed**. It emitted two
known setup warnings: the staged 22-year-old female patient is paired with the
adult-male-only model, and the test session falls back to room-default scenario
configuration. Neither warning changes the interaction assertions; the patient
model/content mismatch still needs its owner to supply or approve a compatible
asset/selection policy.

| Check | Result |
|---|---|
| Interactable subclasses | 6 |
| Row properties verified against declared `@export`s (inheritance included) | 133 |
| GLB nodes available | 121 |
| Instances resolved to shipped geometry | 25 |
| Parts resolved (drawers, leaves, tray) | 12 |
| Anchors present in the generated play scene | 26 |
| Anchor values matching the table | 26 |
| Detection layer agreement (sensor mask / probe layer / export) | 4 / 4 / 4 |
| `detect_radius` vs longest `interact_range` | 2.60 ≥ 2.20 |
| Direct `interact` input consumers outside the router | 0 |
| Brief categories covered | 12 / 12 |

Negative tests — each of these mutations was applied and **caught**:

| Mutation | Detected by |
|---|---|
| `is_cold` → `is_coldd` in a row | exported-property check |
| A `part` that is not in any GLB | part-resolution check |
| Probe layer 4 → 8 | detection-layer agreement |
| `detect_radius` 2.60 → 1.20 | reach vs longest range |
| A second `Input.is_action_pressed("interact")` | single-consumer check |
| `_add_probe(anchor)` without geometry | probe-source check |

The last two exist because they were **real bugs found during this phase**, not
hypotheticals: the single-consumer rule was written after noticing that
`InputRouter` and a hover check would both have fired, and the probe-source check
was written after tracing that an anchor is an empty `Node3D` — so measuring it
yields an empty box and the probe is silently never created. Every object would
then have been placed correctly and none of them detectable.

## 10. What is *not* verified

1. **Visual behavior.** Tween behavior, prompt layout, outline bounds, and the
   perceived usability of the LOS cutoff have not been assessed in an interactive
   window.
2. **Hinge sides are authored, not derived.** `swing_sign` is set per row because
   guessing a hinge from geometry opens doors into walls.
3. **Sitting is a state change only.** `seat.gd` records occupancy and returns
   an eye height; it does **not** move the camera or suspend movement, and the
   character keeps its idle pose. Wiring that to the rig is a small, testable job
   for whoever can watch it on screen.
4. **No sound.** None is claimed.
5. **No role enforcement.** `staff_only` labels a shelf; nothing stops a student
   browsing the back stock. That belongs to the staff/patient phase.
