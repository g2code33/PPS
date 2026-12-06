# Pharmacy Zone Specifications

**Status:** v1.0 · design specification · no geometry built
**Companion:** `PHARMACY_FLOOR_PLAN.md` (coordinates), `PHARMACY_FURNITURE_PLACEMENT.md` (objects)

Per-zone requirements for Environment 01. Each zone states what it must *functionally*
achieve, what it contains, and what a builder must not get wrong. Coordinates are in
DCS (X length, Y depth, Z height) — see the floor plan.

---

## Z1 — Entrance threshold

**Extent:** 3.90–6.90, Y 0.00–0.23 · 0.7 m² · Public

**Function.** The arrival moment. In gameplay this is where a patient appears and where
the player's first impression of the pharmacy is formed. It must read as a front door,
not an opening in a box.

**Must contain**
- 3.0 m glazed shopfront opening, 2.4 m high, split into a 0.9 m hinged leaf plus fixed
  glazing either side.
- Retractable security shutter in a 300 mm head box at 2.55 m (very common locally).
- Exterior signage above the opening: green fascia, "PHARMACY", green cross, opening
  hours.
- A threshold mat inside (cheap, and it stops the floor looking vacuum-clean).
- A small "NHIS accredited" plate beside the door.

**Must not**
- Have a step or raised threshold — level access matters and it reads as modern.
- Be narrower than 3.0 m; a single 0.9 m door would make the pharmacy feel like a kiosk.

**Builder notes.** The door leaf pivots on its west jamb. Frosted band 1.2–1.8 m on the
leaf so people outside cannot read the counter. Glazing is the most expensive transparent
surface in the room — use alpha-blended glass, not transmission, on HD 520.

---

## Z2 — Customer waiting area

**Extent:** X 0.23–3.40, Y 0.23–3.28 · 9.7 m² · Public

**Function.** Where patients wait, and where the *social* part of the pharmacy happens.
In gameplay, waiting patients stand or sit here; the player may approach and greet them.

**Must contain**
- One 3-seat bench against the west wall (F01, 0.53 × 1.90 m).
- Three individual chairs facing east toward the counter (F02–F04).
- Health posters on the west and south walls: malaria awareness, antibiotic stewardship,
  hypertension. Correctly spelled; taped, not framed.
- A small bin and a magazine rack (optional; cut first if budget is tight).

**Must not**
- Block the route from the entrance to the counter (C2, 1.48 m clear).
- Face chairs away from the counter. Waiting patients should be able to see when it is
  their turn — that is how real queues work.

**Builder notes.** Seating faces east, toward the counter and the entrance. The bench
against the west wall is the "long wait" seat; the chairs are the "called next" seats.
This arrangement lets a scenario place a patient in either position meaningfully.

---

## Z3 — Medicine display area

**Extent:** X 7.20–9.77, Y 0.23–3.28 · 7.8 m² · Public

**Function.** Where a customer browses and picks OTC products — and where a student first
practises *finding* a medicine rather than selecting it from a list.

**Must contain**
- One freestanding gondola (F05, 0.90 × 1.60 m, 1.50 m high, 3 tiers at 0.40 / 0.90 / 1.50 m).
- Wall shelving on the east wall (F06, 0.35 × 2.20 m, 1.80 m high).
- Category shelf-edge labels: Pain & fever · Malaria · Cough & cold · Skin · Vitamins ·
  Mother & baby · First aid · Digestive.
- Instanced product packaging on every tier — **no empty shelves**.

**Must not**
- **Display prescription-only medicines on open shelving.** This is a clinical and legal
  requirement, and a student learning from this environment must not see POM stock
  openly shoppable. POM and pharmacy-only stock lives behind the counter (Z6) and in
  storage (Z9).

**Builder notes.** The aisle between gondola and wall shelf is 1.12 m (C3) — deliberately
tight because real shops are. Products are instanced from ~6 packaging shapes with atlas
variation; the density is what sells the zone, and density is cheap when instanced.

---

## Z4 — Entrance & public circulation

**Extent:** X 3.40–7.20, Y 0.23–3.40 · 12.0 m² · Public

**Function.** The spine. Every customer route passes through it, and it is the space that
makes the plan readable at a glance.

**Must contain**
- Clear 3.0 m wide spine from the entrance to the counter (C1).
- A queue approach 1.0 m deep at the counter (C4), marked with one queue post.
- Clear floor to the clinical room door (C5).
- Nothing else. This is the zone most likely to be filled with decorative clutter, and
  it must not be.

**Must not**
- Contain any furniture that is not a queue post. A display table here would break both
  the sightline and the circulation.

**Builder notes.** Sightline from the counter through this zone to the entrance glazing is
a hard requirement (see blueprint §6). Do not place a tall display in it.

---

## Z5 — Dispensing counter

**Extent:** X 4.00–9.77, Y 3.40–4.10 · 4.0 m² · Semi-public

**Function.** The heart of the simulation. Everything the student does professionally
happens across this 0.70 m deep surface.

**Must contain**
- Main counter run F07: X 4.00–7.70 (3.70 m), 1.05 m high, 0.70 m deep.
- End return F08: X 8.60–9.77 (1.17 m), forming an L with the gate between.
- Public face at Y 3.40; staff working surface at 1.45 m (raised transaction shelf at the
  back edge, so paperwork is not on the customer's side).
- Prescription receiving point (IP03) at the west end — deliberately separate from the
  handover point so a student physically distinguishes intake from dispensing.
- Medicine handover / serve point (IP02) centred at X 5.20.
- Under-counter: 3 locked drawers (west), open shelf for bags (centre), cupboard (east).
- Cash tray (optional prop) behind the counter.
- A 1.05 m glass sneeze screen over the main run is **deliberately omitted** — very
  common post-2020, but it would obscure the sightline and the label-reading view. Flagged
  as a decision in the blueprint.

**Must not**
- Be higher than 1.05 m on the public side. A student must be able to see a patient's face
  and hands while counselling without leaning.
- Have the gate in the middle of the run; it would put staff movement through the serve point.

**Gameplay notes.** This counter must support: placing objects down, receiving a
prescription, reading it, selecting stock from behind, printing a label, and handing over.
Every one of those is an interaction point or a counter-adjacent station.

---

## Z6 — Dispensing back area & staff aisle

**Extent:** X 3.96–9.77, Y 4.10–5.20 · 6.4 m² · Staff

**Function.** The working heart behind the counter: counting, labelling, and moving between
the counter and stock.

**Must contain**
- A continuous 1.10 m aisle along the full width (C6) — the single most important
  circulation element in the building.
- Counting/preparation surface at the counter's back edge (part of F07).
- Label printer at X 7.30 on the counter's staff side (IP04).
- Dispensing tray, counting spatula, and a reference formulary within arm's reach.
- Gate opening at X 7.70–8.60 (public ↔ staff).

**Must not**
- Be obstructed by stock boxes. Backstock lives in Z9, not in the aisle.

**Builder notes.** This aisle is where the player will spend most of their time standing.
It must have enough headroom and shoulder room for the camera to feel comfortable in both
first- and third-person. 1.10 m is generous for a real pharmacy and deliberate for camera
comfort.

---

## Z7 — Consultation & clinical room

**Extent:** X 0.23–3.85, Y 3.40–7.00 · 13.0 m² · Patient (private)

**Function.** Two related activities in one enclosed room: seated consultation (south half)
and clinical measurement (north half). This is the room that makes realistic clinical
teaching possible.

**Must contain — consultation half (Y 3.40–5.20)**
- Consult desk F09 (1.00 × 0.70 m, 0.75 m high) against the west wall.
- Two chairs F10/F11 facing each other across the desk — one for the pharmacist, one for
  the patient. Face-to-face, not side-by-side.
- Notes folder and patient information leaflets on the desk.
- Door D1 in partition P2, X 2.60–3.50, with frosted glazing 1.2–2.0 m.

**Must contain — measurement half (Y 5.20–7.00)**
- Standing scale F12 (0.50 × 0.60 m) with 0.9 m clear in front for stepping on.
- Stadiometer F13 mounted on the north wall above the scale position.
- Measurement table F14 (0.85 × 0.55 m, 0.75 m high) along the north wall.
- BP monitor F15 on the table.
- **Patient measurement chair F24** — the patient must be seated for a BP reading
  (arms supported, feet flat). This was missing from the first pass of the plan and was
  caught by reviewing the rendered drawing.
- Hand sanitiser dispenser by the door.
- A 1.70 × 2.34 m clear floor area (C8) — enough for a wheelchair turning circle and for
  the player to move around a standing patient.

**Must not**
- Be visible or audible from the public floor when the door is closed. Confidentiality is
  both an ethical requirement and a teaching point.
- Be so large that it feels like a hospital room. 13 m² is a generous consulting room for
  a community pharmacy; it should feel calm, not clinical-institutional.

**Builder notes.** The room spans the full depth deliberately: it gives a genuine
public/private threshold and removes the room from the constant flow of the front of shop.
Lighting here is warmer and slightly dimmer than the dispensing area (blueprint §9) so the
change of function is *felt*, not just signposted.

---

## Z8 — Pharmacist workstation

**Extent:** X 6.60–8.30, Y 5.20–7.00 · 3.1 m² · Staff

**Function.** Documentation, medicine lookup, and telephone calls to prescribers — the
administrative spine of a consultation.

**Must contain**
- Desk F19 (1.50 × 0.65 m, 0.75 m high) on the north wall.
- Monitor F20, keyboard and mouse.
- Desk phone (IP05) — placed at the desk's east end, reachable while standing.
- Task chair F21.
- Reference shelf above the desk: BNF/formulary, Ghana STG, a folder of SOPs.
- Task light or reliance on L5; the workstation must be bright enough to read small print.

**Must not**
- Share a surface with the preparation bench. Contamination and paperwork do not mix, and
  the separation is a teaching point about dispensing hygiene.

**Gameplay notes.** The monitor is an interaction point that will eventually open the
medicine database and the documentation form. It is *not* a UI shortcut that bypasses
physical stock selection — it supports, not replaces, the shelf interaction.

---

## Z9 — Storage & cold chain

**Extent:** X 8.30–9.77, Y 5.20–7.00 · 2.7 m² · Staff

**Function.** Backstock and the pharmaceutical refrigerator.

**Must contain**
- Storage shelving F22 on the east wall (0.50 × 1.20 m, 1.95 m high, 4 tiers).
- Pharmaceutical refrigerator F23 (0.65 × 0.70 m, 1.70 m high) with glass door.
- 0.30 m clearance around the fridge for door swing and for air circulation at the back.
- Temperature log sheet on the wall beside the fridge.
- A cold box / vaccine carrier on the shelf.

**Must not**
- Place the refrigerator next to a heat source. It is deliberately at the **north-east
  corner, away from the south glazing** and from the ceiling light directly over the
  counter — this is a cold-chain requirement and a teaching point.
- Be publicly accessible. This zone sits behind the counter beyond the staff gate.

**Builder notes.** This is the smallest zone (2.6 m²) and the most functionally dense. The
1.10 m aisle in front of it (part of C6) is what makes it usable. If the fridge needs more
clearance than the plan allows, take space from Z8, not from the aisle.

---

## Z10 — Staff workspace (rear)

**Extent:** X 3.96–6.60, Y 5.20–7.00 · 4.7 m² · Staff

**Function.** Preparation, hygiene, personal storage, and rear access.

**Must contain**
- Prep bench F16 (1.45 × 0.60 m, 0.90 m high) on the north wall.
- Hand-wash sink F17 (0.60 × 0.55 m) with tiled splashback, immediately beside the bench.
- Lockers F18 (0.55 × 0.65 m, 1.80 m high) — two doors.
- Rear service door O3 at X 3.98–4.88 with 1.80 m clear approach (C9).
- General waste bin and sharps container.
- Wall clock.
- A small staff stool (optional).

**Must not**
- Have the rear door blocked by the bench or lockers. Delivery access is the whole point
  of this door.

**Builder notes.** Sink beside the bench is deliberate: hand-washing before dispensing is a
procedure the simulation should eventually require, and the adjacency makes it natural
rather than an arbitrary prompt.

---

## Zone adjacency rationale

| Pair | Relationship | Why |
| --- | --- | --- |
| Z1 ↔ Z4 | Direct | Arrival must open into circulation, not into furniture |
| Z2 ↔ Z4 | Adjacent, open | Waiting patients must see the counter |
| Z3 ↔ Z4 | Adjacent, open | Browsing must not leave the supervised area |
| Z4 ↔ Z5 | Direct | The customer's destination must be obvious from the door |
| Z5 ↔ Z6 | Back-to-back | Serve and prepare are the same transaction |
| Z6 ↔ Z9 | Via gate | Stock retrieval without crossing the public floor |
| Z6 ↔ Z8 | Adjacent | Documentation happens between transactions |
| Z4 ↔ Z7 | Door D1 | Private consultation reached from public floor, not through staff area |
| Z7 ↔ Z7 | Internal | Consult and measure in one room: one privacy event, two activities |
| Z10 ↔ Z9 | Adjacent, open | Prep, hygiene and stock form one staff territory |
| Z10 ↔ Z6 | Open | Staff enter at the rear and reach the counter without entering public space |

**The one deliberately broken adjacency:** Z7 (clinical) does **not** connect directly to
Z6 (dispensing). A patient walks from the public floor into privacy; they do not walk
behind the counter. That is both realistic and a confidentiality requirement.
