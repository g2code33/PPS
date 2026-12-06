# Medicines, Packaging and Clinical Equipment — Interaction Notes

**Status:** v1.0 · asset-side notes only — **no gameplay was implemented**
**Companion:** `docs/design/PHARMACY_INTERACTION_POINT_MAP.md` (the 18 `IP-` points),
`docs/production/PRODUCT_PRODUCTION_REPORT.md` (what was built and how)

32 assets, 96 nodes, **32 of them movable** — every asset except `EQUIP_AC_CASSETTE`
has at least one animated part. These notes exist so the person who animates these in Godot does not have
to reverse-engineer intent from a pivot coordinate: every row states the part,
the kind of action, the authored axis, and what the action is *for*.

> **The clinical boundary is not negotiable.** No medicine name, strength, dose or
> regulator mark is modelled anywhere in this collection. Every label is a plain
> material band; every screen, dial and data panel is blank. Text comes from
> `data/medicines/*.tres` at runtime. An interaction that needs to show a value
> should write it into the blank surface, never into a texture.

---

## 1. Conventions these notes assume

* **Assets are authored front = −Y**, base-centre at the floor (or at the shelf
  surface the object stands on). The Godot DCS conversion is
  `x = X − 5.0`, `y = Z`, `z = 3.5 − Y` (ADR-012).
* **Every movable node's origin sits on its own pivot**, so an action is one
  transform: a rotation about the hinge line, a translation along the slide axis.
  `HAND_SANITISER/MOUNT_PLATE` is the one non-BODY node that is `static` on
  purpose — it is the wall fixings, authored separately so the pump can be
  re-rigged without touching the plate.
* **`rotate_axis` / `slide_axis` are in the asset's local frame**, not Godot's.
  A `[0, 0, 1]` cap axis is the bottle's own vertical.
* Units are metres, sizes below are millimetres `W × D × H` as measured from
  geometry (`PPS_*` sizes are measured, not nominal — see the production report).
* Shelf stock is **instanced**. Animate the instance the player holds; never
  animate a shelved copy, or 30 bottles turn their caps at once.

## 2. Action kinds used by this collection

| `kind` | Nodes | Authored axis | Meaning |
| --- | --- | --- | --- |
| `flex_handle` | 1 | `(1, 0, 0)` | The twisted-paper handle folds down about the bag's front edge |
| `gauge_needle` | 1 | `(0, 0, 1)` | The aneroid pointer swings in the dial plane; the face is blank |
| `hinged_door` | 1 | `(0, 0, 1)` | The fridge door swings on its own knuckle line |
| `hinged_lid` | 2 | `(1, 0, 0)` | A lid or lip hinged on one long edge |
| `inserted_consumable` | 1 | `(0, 0, 1)` | A test strip that seats into the meter |
| `lift_off_handset` | 1 | `—` | The handset lifts straight off the cradle, no rotation |
| `lift_off_lid` | 4 | `—` | A cap, cover or cup that lifts straight off along +Z |
| `push_button` | 2 | `(0, -1, 0)` | Pressed in along its own −Y, springing back |
| `push_pump` | 1 | `(0, 0, -1)` | The soap pump strokes down −Z |
| `rotary_fan` | 1 | `(0, 1, 0)` | The condenser fan turns continuously behind the grille |
| `rotary_valve` | 1 | `(0, 0, 1)` | The cuff valve knob turns to vent and closes |
| `screen_surface` | 3 | `—` | A node whose blank face is written at runtime; it does not move |
| `screw_cap` | 7 | `(0, 0, 1)` | Pressed and turned about the bottle's own vertical, then lifted |
| `sliding_headpiece` | 1 | `(0, 0, -1)` | The stadiometer arm slides down its rule |
| `sliding_plunger` | 1 | `(0, 0, -1)` | The plunger travels down the barrel axis |
| `spring_clip` | 1 | `(0, 1, 0)` | A spring jaw opening about a pin; returns under its own spring |
| `static` | 1 | `—` | Authored as a separate node but never moves (wall fixings) |
| `tilt_display` | 1 | `(1, 0, 0)` | The scale head tilts so the reading faces the patient |
| `tilt_head` | 1 | `(1, 0, 0)` | The scanner head tilts on its post |


The vocabulary is deliberately small. A new kind of node should be a new *word*
only when the motion is genuinely different — not because the asset is new.

## 3. Per-asset notes

| Asset | Cat | W × D × H (mm) | Movable part(s) | Zone(s) | Notes |
| --- | --- | --- | --- | --- | --- |
| `PROD_BOTTLE_A` | PROD | 44 × 45 × 110 | CAP — `screw_cap` `[0, 0, 1]` | Z3, Z9 | Press down and turn; the cap lifts away on release and the label stays with the body. Stock on Z3 is instanced, so only the held copy ever animates. |
| `PROD_BOTTLE_CAPSULE` | PROD | 54 × 55 × 118 | CAP — `screw_cap` `[0, 0, 1]` | Z3, Z9 | Same cap action as BOTTLE_A. The taller body is what distinguishes it on the shelf; nothing about the silhouette implies contents. |
| `PROD_SYRUP_BOTTLE` | PROD | 54 × 55 × 150 | CAP — `screw_cap` `[0, 0, 1]`<br>MEASURING_CUP — `lift_off_lid` | Z3 | Two movable parts on purpose: the cup lifts off first, then the cap turns. A cup-shaped cap that unscrews reads as one object and hides the dosing-cup gesture the workflow depends on. |
| `PROD_SUSPENSION_BOTTLE` | PROD | 64 × 65 × 93 | CAP — `screw_cap` `[0, 0, 1]` | Z3 | Cap only; the bottle is short and wide so it does not read as a twin of SYRUP_BOTTLE at shelf distance. |
| `PROD_CREAM_TUBE` | PROD | 45 × 30 × 140 | CAP — `screw_cap` `[0, 0, 1]` | Z3 | Cap turns off the crimped tube; the tube itself has no squash animation, since a deforming laminate would need bones the gameplay never shows. |
| `PROD_BLISTER` | PROD | 90 × 55 × 5 | — (single node) | behind counter | No movable part. A pocket is a printed effect, not geometry: the blister is picked up and shaken as one rigid card. |
| `PROD_CARTON_A` | PROD | 76 × 32 × 110 | — (single node) | Z3, Z9 | Single-node carton. The flap is drawn as a seam, not a hinged part, because every dispense animation opens the pack off-camera. |
| `PROD_CARTON_B` | PROD | 111 × 42 × 75 | — (single node) | Z3, Z9 | As CARTON_A, laid on its side. The two cartons share a material set, so a full shelf of both is one draw call per material. |
| `PROD_SACHET` | PROD | 100 × 10 × 120 | — (single node) | Z3 | Rigid card standing on edge in a shelf divider. No flex: a soft sachet needs skinning for a gesture the player never performs. |
| `PROD_EYEDROP` | PROD | 22 × 22 × 60 | CAP — `screw_cap` `[0, 0, 1]` | Z3 | Small screw cap on a tall narrow bottle. On a shelf at eye height the data panel is the only readable face, which is why the panel wraps 104 degrees. |
| `PROD_INHALER` | PROD | 35 × 32 × 100 | MOUTHPIECE_CAP — `lift_off_lid` | Z3 | The mouthpiece cover lifts straight off +Y. This is the one packaging item whose opening is part of the counselling beat, so the cap is a node, not detail. |
| `PROD_ORAL_SYRINGE` | PROD | 30 × 30 × 95 | PLUNGER — `sliding_plunger` `[0, 0, -1]` | Z5, Z7 | The plunger slides down the barrel axis; the barrel body is static. No graduations are modelled - the drawn volume is scenario data, not art. |
| `PROD_MEASURING_SPOON` | PROD | 30 × 130 × 10 | — (single node) | Z5 | Single node; the spoon is handed over and set down as one rigid object. |
| `EQUIP_BP_MONITOR` | EQUIP | 217 × 120 × 109 | SCREEN — `screen_surface`<br>START_BUTTON — `push_button` `[0, -1, 0]` | Z7, on F14 | The LCD is its own node with a blank face: the reading is written into the material at runtime. START presses in -Y; the two setting keys beside the screen are static detail. |
| `EQUIP_BP_MANUAL` | EQUIP | 280 × 100 × 81 | NEEDLE — `gauge_needle` `[0, 0, 1]`<br>VALVE_KNOB — `rotary_valve` `[0, 0, 1]` | Z7, on F14 | Gauge needle rotates in the dial plane; the valve knob turns to vent. Both are blank-scaled - no graduations, because a printed scale would be a clinical claim. |
| `EQUIP_STETHOSCOPE` | EQUIP | 289 × 202 × 50 | — (single node) | Z8, desk | Static. It is a visual prop on the desk; no audio or auscultation behaviour exists in the build. |
| `EQUIP_THERMOMETER` | EQUIP | 140 × 18 × 18 | PROBE_COVER — `lift_off_lid` | Z7, on F14 | Probe cover lifts off +X. No displayed temperature: the figure comes from the scenario, never from the mesh. |
| `EQUIP_WEIGHING_SCALE` | EQUIP | 500 × 600 × 120 | DISPLAY_TILT — `tilt_display` `[1, 0, 0]` | Z7, floor | The display head tilts about X so the reading faces the patient. The platform is static and does not depress. |
| `EQUIP_STADIOMETER` | EQUIP | 100 × 100 × 2050 | HEADPIECE — `sliding_headpiece` `[0, 0, -1]` | Z7, north wall | The headpiece slides down its own rule to the patient's height. One part, one axis - a real stadiometer's arm also folds, which is detail the room never shows. |
| `EQUIP_GLUCOMETER` | EQUIP | 91 × 27 × 126 | SCREEN — `screen_surface`<br>TEST_STRIP — `inserted_consumable` `[0, 0, 1]`<br>STRIP_VIAL_CAP — `screw_cap` `[0, 0, 1]` | Z7, on F14 | Three parts: blank screen, a test strip that inserts, and the strip-vial cap. The strip is the only consumable here, so it is the only part whose visibility changes. |
| `EQUIP_PULSE_OXIMETER` | EQUIP | 60 × 35 × 35 | UPPER_JAW — `spring_clip` `[0, 1, 0]` | Z7, on F14 | The jaw springs open about the hinge at the closed end and the finger well shows. The clip only opens a shallow angle - enough to read as open, not enough to break the silhouette. |
| `PROD_STORAGE_CONTAINER` | PROD | 160 × 121 × 100 | FRONT_LIP — `hinged_lid` `[1, 0, 0]` | Z3, Z9 | The front lip hinges down so a hand can reach in. The bin is stackable, so the lid must never be a raised part that fouls the bin above. |
| `PROD_DISPENSED_BAG` | PROD | 180 × 91 × 240 | HANDLE_NEAR — `flex_handle` `[1, 0, 0]` | Z5, Z6 | The near twisted handle folds about the X axis through its front foot; the far handle is static. The bag stands open, so the counter handing-over beat needs no cloth simulation. |
| `EQUIP_REFRIGERATOR` | EQUIP | 650 × 700 × 1700 | DOOR — `hinged_door` `[0, 0, 1]`<br>FAN — `rotary_fan` `[0, 1, 0]` | Z9, NE corner | The door swings on its own hinge and the circulation fan turns behind the grille. The door is the interaction; the fan is the reason the asset has a movable part at all. |
| `EQUIP_COLD_BOX` | EQUIP | 300 × 252 × 240 | LID — `lift_off_lid` | Z9, on F22 | The lid lifts straight up. The box sits on F22, so the lid must never hinge past vertical or it fouls whatever is behind. |
| `EQUIP_HAND_SANITISER` | EQUIP | 68 × 78 × 250 | MOUNT_PLATE — `static`<br>PUMP — `push_pump` `[0, 0, -1]` | Z7 door, Z5 | The wall plate is a separate static node so the unit can be re-hung without re-authoring the pump; the pump depresses -Z on use. |
| `EQUIP_MONITOR` | ELEC | 440 × 166 × 420 | SCREEN — `screen_surface` | Z8, on F19 | The screen is a node with a blank face for the same reason as the BP monitor: text arrives at runtime. |
| `EQUIP_PC_TOWER` | ELEC | 180 × 406 × 400 | POWER_BUTTON — `push_button` `[0, -1, 0]` | Z8, under desk | Power button presses in -Y on the front fascia. Nothing else moves; the tower sits under the desk and is seen from one angle. |
| `EQUIP_PHONE` | ELEC | 200 × 180 × 80 | HANDSET — `lift_off_handset` | Z8, on F19 | The handset lifts off the cradle as one part. No cord: a cord would need a curve solver for an object the player never watches closely. |
| `EQUIP_LABEL_PRINTER` | ELEC | 200 × 251 × 222 | COVER — `hinged_lid` `[1, 0, 0]` | counter staff side, X 7.3 | The cover hinges back to load the label roll. The output slot is a recess, not a moving part - labels are spawned, not extruded. |
| `EQUIP_BARCODE_SCANNER` | ELEC | 70 × 100 × 160 | HEAD — `tilt_head` `[1, 0, 0]` | counter staff side | The head tilts on its post. Scanning is a pose, not a laser: no beam geometry is drawn. |
| `EQUIP_AC_CASSETTE` | ELEC | 600 × 600 × 250 | — (single node) | soffit band Z 2.6 | Fully static, hung at Z 2.350 in the soffit band. Nothing above eye level needs to animate. |

## 4. Things that are deliberately *not* animated

| Not modelled | Why |
| --- | --- |
| Carton flaps | Every dispense opens the pack off-camera; a hinged flap is 8 triangles and a rig that is never seen. |
| Soft sachet flex, bag cloth | Would need skinning/simulation for a gesture the player never performs at a distance. |
| A cord on the phone | A hanging cord needs a curve solver; the handset pose alone reads correctly. |
| Blister pocket press | A popped pocket is a printed effect, not geometry. |
| Syringe and gauge graduations | A printed scale is a clinical claim made by art. The value is written at runtime or not at all. |
| A real laser from the scanner | Scanning is a pose and a sound, not beam geometry. |
| Fridge fan blades stopping | The fan is one rotary node; there is no per-blade state. |

## 5. Open items for the interaction phase

1. **Animation clips do not exist yet.** These notes name the part and the axis;
   no `AnimationPlayer` track, curve or timing is authored in this phase.
2. **IP mapping was corrected during this pass.** Five `usage` strings in
   `product_spec.py` named the wrong interaction point: the refrigerator and cold
   box pointed at IP16 (the poster) and now read IP10; the label printer and
   barcode scanner pointed at IP06 (the computer) and now read IP04; the monitor
   pointed at IP18 (the sink) and now reads IP06. Re-check them against
   `PHARMACY_INTERACTION_POINT_MAP.md` before wiring triggers.
3. **HAND_SANITISER has no interaction point of its own** — it is placed at Z7 door
   and Z5 with `interaction: "hygiene, no IP"`. If hygiene becomes a scored step,
   it needs an IP row first.
4. **Spring clip angle is not specified.** `PULSE_OXIMETER/UPPER_JAW` will open
   from 0 to some angle; pick it against the finger well, not to a round number.
