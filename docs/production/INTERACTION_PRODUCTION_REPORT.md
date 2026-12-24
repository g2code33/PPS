# Universal Interaction & Object Inspection — Production Report

**Phase:** PROMPT 11
**Date:** 2026-12-06
**Branch:** `arena/e4d6821e-pps`
**Status:** framework implemented · statically validated (PASS) · **not playtested**

---

## 1. What was delivered

| Deliverable | Path |
|---|---|
| Base class — verbs, consent, signals | `scripts/interaction/interactable.gd` |
| Detection and arbitration | `scripts/interaction/interaction_sensor.gd`, `interaction_system.gd` |
| Placing behaviour on the room | `scripts/interaction/interaction_director.gd` |
| Feedback HUD | `scripts/interaction/interaction_prompt.gd` |
| Object types (6) | `openable.gd`, `container.gd`, `shelf.gd`, `equipment.gd`, `seat.gd`, `carry_item.gd` |
| The object table (26 rows) | `tools/environment/interaction_layout.py` |
| Static validator | `tools/interaction/validate_interaction.py` → `docs/production/INTERACTION_VALIDATION.json` |
| Behavioural test | `tests/interaction_test.gd`, `scenes/tests/interaction_test_room.tscn` |
| Documentation | `docs/technical/INTERACTION_SYSTEM.md` |

Input: `interact` already existed (`E` / gamepad south). **Added:** `carry` (`Q` / gamepad west). No existing action was modified.

---

## 2. The architecture decision worth defending

The brief's constraint — *"avoid hardcoding every object into one large script; each
interactive object should define its available actions"* — is satisfied by four
separated responsibilities:

| Concern | Owner | Never |
|---|---|---|
| What can this object do | the object (`actions()`) | decides when it is asked |
| What is the player addressing | `InteractionSensor` | knows any object's identity |
| Who wins, and what happened | `InteractionSystem` | knows what an action means |
| How the player said it | `InputRouter` | reaches the world directly |

The proof that this is not just a diagram is that `interactable.gd` is checked to
contain no reference to a specific object, and adding the 26 objects required
**zero** edits to the sensor, the system or the player controller.

Adding an object is one row:

```python
_row("IX_FRIDGE", CONTAINER, "F23", "refrigerator",
     part="F23_DOOR", interact_range=1.70, is_cold=True, priority=2,
     contents=["PPS_PROD_SUSPENSION_BOTTLE", "PPS_PROD_EYEDROP"])
```

## 3. Objects covered (brief §4)

All twelve required categories resolve to real geometry:

| Brief item | Objects |
|---|---|
| Medicine shelves | `IX_SHELF_GONDOLA` (F05), `IX_SHELF_WALL` (F06), `IX_SHELF_BACKSTOCK` (F22) |
| Medicine containers | `IX_FRIDGE` (F23), `IX_SINK_CABINET` (F18) |
| Dispensing counter | 3 drawers + cupboard door on F07 |
| Computer | `IX_COMPUTER` (F20), `IX_CONSULT_COMPUTER` (F09) |
| Refrigerator | `IX_FRIDGE` — open, inspect, look inside, cold flag |
| Consultation desk | `IX_CONSULT_COMPUTER`, `IX_CONSULT_DRAWER` |
| Chairs | 4 seats (F02, F03, F10, F24) |
| Blood pressure monitor | `IX_BP_MONITOR` (F15) — power → measure → read |
| Weighing scale | `IX_WEIGHING_SCALE` (F12) |
| Thermometer | `IX_ITEM_THERMOMETER` — carryable |
| Doors | entrance, clinical, staff |
| Drawers | F07 ×3, F09, F19 ×2 — **slide**, not swing |

## 4. Three design decisions that came out of real constraints

### 4.1 Detection is a cylinder and a score, not a ray

A raycast demands pixel accuracy, cannot see past the nearest object, and breaks
in third person (the camera is 2.6 m behind the player, so a camera ray hits
whatever is between camera and player). The cylinder is centred on the *player*;
only the direction comes from the camera, which is why both perspectives share
one code path. Aim outweighs proximity in the score because a student who turns
to the fridge means the fridge.

### 4.2 Drawers slide; doors hinge

Assuming every opening part is a door is wrong in this room: the counter drawers'
centres are displaced **west**, not south, so "rotate away from the body" swings
them out of the counter like a gate. `openable.gd` has two explicit motions and
the slide distance is authored per row from the exported bound boxes.

### 4.3 Hinged parts are reparented onto a pivot at the hinge edge

The exported leaves have their origin wherever the modeller put them, so rotating
one about its own origin sweeps an arc offset from the frame — a cupboard door
that shuttles sideways into the counter. At load the director measures the leaf's
world bounds, inserts a `HingePivot` at the correct edge and reparents the leaf
with its world transform preserved.

## 5. What is *not* verified — read before calling this done

**No Godot binary could be obtained.** Nothing in this phase has run.

| Claim | Status |
|---|---|
| Wiring resolves (scripts, properties, parts, layers, anchors) | **verified**, statically |
| Every check can fail | **verified** by six mutations |
| Doors/drawers actually move | **not verified** |
| Detection fires at the documented range | **not verified** |
| Prompt layout, outline bounds, tween timing | **not verified** |
| Both perspectives address the same object | **not verified** |
| Mobile touch controls | **not implemented**, not claimed |

`tests/interaction_test.gd` is written and covers range, conflicts, state changes,
both perspectives, ten-cycle repeat, carry round-trip, disabled actions, debounce
and the partition case. **It has never executed.** Its own header says so.

## 6. Two real bugs found by validating rather than assuming

Neither of these was visible from reading the design; both were found by tracing
what the code would actually do.

### 6.1 The probe was measured from an empty node

`_add_probe(anchor)` measured the anchor's mesh bounds. An anchor is an empty
`Node3D`, so its bounds are empty, the early-return fired, and **no detection
probe was ever created** — every object placed correctly and none of them
detectable. The fix measures the part (or the whole instance) instead, and
`check_probe_source` now fails the build if the geometry argument disappears.

### 6.2 `seat.gd` documented behaviour it did not have

Its header claimed the camera lowers and movement suspends. It does neither — it
records occupancy and returns an eye height. The comment now says that, and the
doc's limitations section says it too. A class describing behaviour it does not
possess is worse than one with no comment at all.

## 7. Validation results — all green

| Check | Result |
|---|---|
| `tools/interaction/validate_interaction.py` | **PASS** — 0 errors |
| `tools/player/check_gdscript_refs.py` | **PASS** — 0 errors, 18 scripts |
| `tools/player/validate_player_rig.py` | **PASS** — 0 errors, 0 warnings |
| `tools/environment/verify_environment.py` | **PASS** — 0 errors, 0 warnings |
| `tools/validate_assets.py` | **Historical 2026-12-06 run:** PASS — 0 errors, 220 warnings; current baseline is 0 errors, 289 warnings (2026-12-20; see Milestone C/B audit) |
| `gdlint` | clean on all 20 project `.gd` files |

Negative testing — six mutations, all caught: property typo, missing part, wrong
probe layer, sensor reach shorter than the longest object range, a second
`interact` consumer, and the empty-anchor probe bug from §6.1.

## 8. Restrictions observed

- **No dispensing rules, clinical calculations or patient dialogue.** `equipment.gd`
  returns a *display string supplied by the scene*; it fabricates no reading. A
  simulated blood pressure would teach from a number that means nothing, and that
  is the single most damaging thing this codebase could do.
- **No new dependencies.** The system uses only Godot built-ins — `Area3D`,
  `StaticBody3D`, `Tween`, `Control`. No plugin, no addon, no autoload.
- **Existing input mappings untouched.** `interact` already existed; only `carry`
  was added.
- **Nothing committed or pushed.**

## 9. Outstanding

1. **Run `tests/interaction_test.gd`** with a real engine. Until then this
   framework is validated, not verified.
2. **Sitting needs wiring** to the camera rig and the controller's `move_enabled`.
3. **No line-of-sight test** in detection. Nothing in the current layout is close
   enough for it to matter (nearest wall-separated pair is 6.2 m), but a future
   dense layout would need one.
4. **Role enforcement absent.** `staff_only` labels the back stock; nothing stops
   a player browsing it.
5. **ADR-007 still open.** `run/main_scene` remains `foundation_check.tscn`.
