#!/usr/bin/env python3
"""The interactive objects in the pharmacy — one row per thing you can touch.

This is the *single* place that says "there is a fridge door and here is what it
does". The scene generator turns these rows into anchors; the validator checks
every anchor against the GLB that actually ships. Adding an interactive object is
a row here, not an edit to a controller.

Why a table and not 24 hand-written scenes
------------------------------------------
The room's geometry is regenerated from the plan (`environment_spec.py`) on every
build, so any hand-authored per-object scene would be a second description of
where things are, free to drift. Rows here reference the *instance ids the plan
already assigns* (F07, F23, ENV_DOOR_STAFF), so a plan change either updates the
interaction automatically or fails the validator loudly.

Fields
------
id        stable interaction id, unique. Used by tests and the result log.
script    which Interactable subclass gives this object its verbs.
instance  the plan instance the behaviour is anchored to (DCS placement source).
part      optional sub-node to move; a drawer, a leaf, a fan.
plus any exported property the subclass declares (display_name, interact_range,
range, swing_degrees, tier_count, ...). A property the script does not declare is
dropped with a warning rather than silently accepted.

Deliberately contains: no clinical rules, no dispensing logic, no patient
dialogue, no medicine identity. Contents are physical labels only.
"""

from __future__ import annotations

IX = "res://scripts/interaction/"

SHELF = IX + "medicine_display.gd"   # a shelf IS a medicine display
OPENABLE = IX + "openable.gd"
CONTAINER = IX + "container.gd"
EQUIPMENT = IX + "equipment.gd"
SEAT = IX + "seat.gd"
CARRY_ITEM = IX + "carry_item.gd"


def _row(id, script, instance, name, **kw):
    row = {
        "id": id,
        "script": script,
        "instance": instance,
        "display_name": name,
    }
    row.update(kw)
    return row


# ---------------------------------------------------------------------------
# The objects, grouped by what a student would do with them
# ---------------------------------------------------------------------------

ROWS = [
    # --- doors and drawers -------------------------------------------------
    _row("IX_DOOR_ENTRANCE", OPENABLE, "ENV_DOOR_ENTRANCE", "entrance door",
         part="ENV_DOOR_ENTRANCE", interact_range=2.20, swing_degrees=95.0,
         swing_sign=1.0, swing_seconds=0.80, priority=1,
         description="The shop's front door. It opens outward onto the street."),
    _row("IX_DOOR_CLINICAL", OPENABLE, "ENV_DOOR_CLINICAL", "clinical room door",
         part="ENV_DOOR_CLINICAL", interact_range=1.80, swing_degrees=95.0,
         swing_seconds=0.70, priority=1,
         description="Leads into the consultation room."),
    _row("IX_DOOR_STAFF", OPENABLE, "ENV_DOOR_STAFF", "staff room door",
         part="ENV_DOOR_STAFF", interact_range=1.80, swing_degrees=95.0,
         swing_seconds=0.70, priority=1,
         description="Staff only: the preparation and storage area."),
    # The counter drawers pull out to the south (toward the customer), which in
    # the part's own frame is -Y. Slide distances are the drawer's own depth minus
    # what stays inside the carcass, measured from the exported bound boxes.
    _row("IX_COUNTER_DRAWER_1", OPENABLE, "F07_DRAWER_01", "top counter drawer",
         part="F07_DRAWER_01", motion="slide", interact_range=1.50,
         slide_offset=[0.0, -0.34, 0.0], swing_seconds=0.40, priority=1,
         description="A shallow drawer under the transaction shelf."),
    _row("IX_COUNTER_DRAWER_2", OPENABLE, "F07_DRAWER_02", "middle counter drawer",
         part="F07_DRAWER_02", motion="slide", interact_range=1.50,
         slide_offset=[0.0, -0.34, 0.0], swing_seconds=0.40, priority=1),
    _row("IX_COUNTER_DRAWER_3", OPENABLE, "F07_DRAWER_03", "lower counter drawer",
         part="F07_DRAWER_03", motion="slide", interact_range=1.50,
         slide_offset=[0.0, -0.34, 0.0], swing_seconds=0.40, priority=1),
    _row("IX_COUNTER_CUPBOARD_A", OPENABLE, "F07_CUPBOARD_DOOR_A",
         "counter cupboard door",
         part="F07_CUPBOARD_DOOR_A", interact_range=1.50, swing_degrees=100.0,
         swing_seconds=0.55, priority=1),
    _row("IX_CONSULT_DRAWER", OPENABLE, "F09_DRAWER_01",
         "consultation desk drawer", motion="slide",
         part="F09_DRAWER_01", interact_range=1.50,
         slide_offset=[0.0, -0.40, 0.0], swing_seconds=0.40, priority=1),
    _row("IX_SINK_CABINET", OPENABLE, "F18_DOOR_LEFT", "staff locker door",
         part="F18_DOOR_LEFT", interact_range=1.50, swing_degrees=100.0,
         swing_seconds=0.55, priority=1),
    # The workstation faces the rear wall, so its drawers pull north: +Y.
    _row("IX_WORKSTATION_DRAWER_A", OPENABLE, "F19_DRAWER_01",
         "workstation drawer", motion="slide",
         part="F19_DRAWER_01", interact_range=1.50,
         slide_offset=[0.0, 0.40, 0.0], swing_seconds=0.40, priority=1),
    _row("IX_WORKSTATION_DRAWER_B", OPENABLE, "F19_DRAWER_02",
         "lower workstation drawer", motion="slide",
         part="F19_DRAWER_02", interact_range=1.50,
         slide_offset=[0.0, 0.40, 0.0], swing_seconds=0.40, priority=1),

    # --- containers --------------------------------------------------------
    _row("IX_FRIDGE", CONTAINER, "F23", "refrigerator",
         part="F23_DOOR", interact_range=1.70, is_cold=True, priority=2,
         contents=["PPS_PROD_SUSPENSION_BOTTLE", "PPS_PROD_EYEDROP"],
         description="Cold storage. Open it, then look inside."),

    # --- shelves -----------------------------------------------------------
    _row("IX_SHELF_GONDOLA", SHELF, "F05", "medicine gondola",
         interact_range=1.70,
         location_ids=["LOC_GONDOLA_A", "LOC_GONDOLA_B"],
         description="Open shelving that customers can browse."),
    _row("IX_SHELF_WALL", SHELF, "F06", "wall shelving",
         interact_range=1.60, location_id="LOC_WALL_SHELF",
         description="Rear-wall shelving, browsable from the shop floor."),
    _row("IX_SHELF_BACKSTOCK", SHELF, "F22", "back-stock shelving",
         interact_range=1.60, location_id="LOC_BACKSTOCK", staff_only=True,
         description="Reserve stock. Staff only."),

    # --- fixed equipment ---------------------------------------------------
    _row("IX_COMPUTER", EQUIPMENT, "F20", "computer monitor",
         interact_range=1.40, cycle_seconds=0.0,
         idle_reading="--", active_reading="patient record screen",
         description="The dispensing computer. Nothing here writes a prescription."),
    _row("IX_CONSULT_COMPUTER", EQUIPMENT, "F09", "consultation desk computer",
         interact_range=1.40, cycle_seconds=0.0,
         idle_reading="--", active_reading="consultation notes screen"),
    _row("IX_BP_MONITOR", EQUIPMENT, "F15", "blood pressure monitor",
         interact_range=1.30, cycle_seconds=6.0,
         idle_reading="--", active_reading="reading: --",
         description="Power it on, then take a reading. No values are simulated."),
    _row("IX_WEIGHING_SCALE", EQUIPMENT, "F12", "weighing scale",
         interact_range=1.40, cycle_seconds=3.0,
         idle_reading="0.0", active_reading="weight: -- kg"),
    _row("IX_STADIOMETER", EQUIPMENT, "F13", "stadiometer",
         interact_range=1.30, cycle_seconds=0.0,
         idle_reading="--", active_reading="height: -- cm"),

    # --- seats -------------------------------------------------------------
    _row("IX_CHAIR_WAITING_1", SEAT, "F02", "waiting chair",
         interact_range=1.30, seat_height=0.45),
    _row("IX_CHAIR_WAITING_2", SEAT, "F03", "waiting chair",
         interact_range=1.30, seat_height=0.45),
    _row("IX_CHAIR_CONSULT", SEAT, "F10", "consultation chair",
         interact_range=1.30, seat_height=0.45),
    _row("IX_CHAIR_MEASURE", SEAT, "F24", "measurement chair",
         interact_range=1.30, seat_height=0.45),

    # --- objects you can carry --------------------------------------------
    _row("IX_ITEM_THERMOMETER", CARRY_ITEM, "F15", "thermometer",
         interact_range=1.20,
         description="Belongs on the measurement table."),
    _row("IX_ITEM_TRAY", CARRY_ITEM, "F16_TRAY_01", "dispensing tray",
         interact_range=1.40,
         description="Used for assembling a dispensed item."),
]


#: Instance names that must resolve in the shipped furniture/props GLBs. Exported
#: so the validator can assert the table has not drifted from the plan, instead
#: of trusting that it has not.
def instance_names() -> list[str]:
    out = []
    for row in ROWS:
        name = str(row.get("instance", ""))
        if name and name not in out:
            out.append(name)
    return out


def part_names() -> list[tuple[str, str]]:
    return [(row["id"], row["part"]) for row in ROWS if row.get("part")]


#: Coverage required by the brief (PROMPT 11 §4). Every one of these must appear
#: as a resolved script at the end of the layout; the validator fails if not.
REQUIRED_CATEGORIES = {
    "medicine shelves": ["IX_SHELF_GONDOLA", "IX_SHELF_WALL", "IX_SHELF_BACKSTOCK"],
    "medicine containers": ["IX_FRIDGE", "IX_SINK_CABINET"],
    "dispensing counter": ["IX_COUNTER_DRAWER_1", "IX_COUNTER_CUPBOARD_A"],
    "computer": ["IX_COMPUTER", "IX_CONSULT_COMPUTER"],
    "refrigerator": ["IX_FRIDGE"],
    "consultation desk": ["IX_CONSULT_COMPUTER", "IX_CONSULT_DRAWER"],
    "chairs": ["IX_CHAIR_WAITING_1", "IX_CHAIR_CONSULT"],
    "blood pressure monitor": ["IX_BP_MONITOR"],
    "weighing scale": ["IX_WEIGHING_SCALE"],
    "thermometer": ["IX_ITEM_THERMOMETER"],
    "doors": ["IX_DOOR_ENTRANCE", "IX_DOOR_CLINICAL", "IX_DOOR_STAFF"],
    "drawers": ["IX_COUNTER_DRAWER_1", "IX_WORKSTATION_DRAWER_A"],
}


def summary() -> dict:
    ids = [row["id"] for row in ROWS]
    return {
        "rows": len(ROWS),
        "unique_ids": len(set(ids)),
        "duplicates": sorted({i for i in ids if ids.count(i) > 1}),
        "with_parts": len(part_names()),
        "categories": len(REQUIRED_CATEGORIES),
    }


if __name__ == "__main__":
    import json
    print(json.dumps(summary(), indent=2))
    for row in ROWS:
        print(f"  {row['id']:28} {row['script'].split('/')[-1]:16} {row['instance']:20} "
              f"{row['display_name']}")
