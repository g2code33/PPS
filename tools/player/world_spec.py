#!/usr/bin/env python3
"""The walkable pharmacy: shell and furniture solids as data.

Why this file exists
--------------------
Two consumers must agree on where the room's solid geometry is:

  1. `tools/environment/build_player_world.py`, which generates the collision in
     the player test scene;
  2. `tools/player/validate_player_rig.py`, which proves that every spawn point,
     doorway and counter approach is actually reachable.

If the collision in the Godot scene and the boxes the validator reasons about
were authored separately, a passing validator would prove nothing. So both read
from here — and this file does not invent geometry. It reads the per-part
`collide` flags that `tools/architecture/shell_spec.py` and
`tools/furniture/furniture_spec.py` already declare for each asset, and the
placement truth in `tools/floorplan/plan_data.py`. The collision the player
meets is therefore the collision the asset was designed with.

Coordinate system
-----------------
Design space (DCS) throughout: X 0..10 west→east, Y 0..7 south→north, Z up.
Godot space is produced only at the edge, by `to_godot()`, using the mapping
fixed in ADR-012:

    Godot.x = DCS.x - 5.0
    Godot.y = DCS.z            (up)
    Godot.z = 3.5 - DCS.y      (DCS +Y/north is Godot -Z/forward)

Every box is axis-aligned in both spaces; only its centre moves.
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
for _sub in ("environment", "floorplan", "furniture", "architecture"):
    sys.path.insert(0, str(ROOT / "tools" / _sub))

import environment_spec as E  # noqa: E402
import plan_data as P  # noqa: E402
import shell_spec as S  # noqa: E402

# ---------------------------------------------------------------------------
# Shell
# ---------------------------------------------------------------------------

#: Interior clear extents (DCS). The 0.23 m walls sit outside this.
ROOM_X = (0.0, 10.0)
ROOM_Y = (0.0, 7.0)
CEILING_Z = 3.18

#: Assets whose `collide` parts are deliberately *not* turned into player
#: collision this phase, with the reason. See PLAYER_CONTROL.md §7.
#:
#: A closed door leaf collides with the player — correctly, in the real world.
#: But the clinical room is only reachable through D1, and the leaf is baked
#: closed into the static shell with no animation, so honouring its collision
#: would make an entire zone unreachable. A door that swings is Phase 11 work
#: (it needs the leaf as its own node plus an interaction). Until then the
#: opening is left clear, and the leaf is still *drawn*, still closed, and still
#: solid to nothing. That is a known, declared compromise, not an oversight.
DOOR_LEAVES_PASSABLE = {
    "PPS_ENV_DOOR_CLINICAL": "leaf is baked closed; D1 is the clinical room's only access",
    "PPS_ENV_DOOR_STAFF": "leaf is baked closed; O3 is the only rear egress",
    "PPS_ENV_DOOR_ENTRANCE": "all door parts are already non-colliding",
    "PPS_ENV_SHUTTER": "shutter is a display element, up during trading hours",
}

#: Shell part roles that never obstruct a walking player, whatever their flags.
NON_OBSTACLE_ROLES = {"floor", "ceiling"}


def architecture_solids() -> list[dict]:
    """Every colliding shell part, placed at its instance transform.

    Walls, partitions, jambs and the counter soffit all arrive through this one
    path, so a change to `shell_spec` flows into player collision automatically.
    """
    out: list[dict] = []
    for inst in E.ARCHITECTURE:
        asset = inst["asset"]
        if asset in E.KIT_ONLY:
            continue
        spec = S.ASSETS.get(asset)
        if spec is None:
            continue
        skip_doors = asset in DOOR_LEAVES_PASSABLE
        ox, oy, oz = spec["origin"]
        ax, ay, az = inst["at"]
        for i, part in enumerate(spec.get("parts") or []):
            if not part.get("collide"):
                continue
            if part.get("role") in NON_OBSTACLE_ROLES:
                continue
            if skip_doors and part.get("role") in ("door", "glass", "frame", "hardware"):
                continue
            # parts are authored in the asset's own frame around its origin
            x0 = part["x0"] - ox + ax
            x1 = part["x1"] - ox + ax
            y0 = part["y0"] - oy + ay
            y1 = part["y1"] - oy + ay
            z0 = part["z0"] - oz + az
            z1 = part["z1"] - oz + az
            out.append({
                "id": f"ARCH_{inst['id']}_{i}", "part": "architecture",
                "asset_id": asset, "role": part.get("role", "wall"),
                "instance": inst["id"],
                "x0": round(x0, 4), "x1": round(x1, 4),
                "y0": round(y0, 4), "y1": round(y1, 4),
                "z0": round(max(z0, 0.0), 4), "z1": round(z1, 4),
            })
    return out


def passages() -> list[dict]:
    """The three gaps a walking player may pass through.

    Read out of the plan rather than typed here: O1 is the entrance frontage,
    O3 the rear service door, and D1 the clinical-room door cut in partition P2.
    """
    out = []
    for o in P.OPENINGS:
        if o["z0"] > 0.02:            # a window, not a way through
            continue
        if o["wall"] == "south":
            box = {"x0": o["x0"], "x1": o["x1"], "y0": 0.0, "y1": 0.23}
        elif o["wall"] == "north":
            box = {"x0": o["x0"], "x1": o["x1"], "y0": 6.77, "y1": 7.0}
        else:
            continue
        box.update({"id": o["id"], "kind": o["kind"],
                    "note": o.get("note", ""), "z1": o["z1"]})
        out.append(box)
    out.append({"id": "D1", "kind": "interior_door",
                "x0": 2.6, "x1": 3.5, "y0": 3.285, "y1": 3.4, "z1": 2.10,
                "note": "clinical room door in partition P2 (shell_spec: 0.9 m leaf at X 2.6-3.5)"})
    return out


def building_line() -> list[dict]:
    """Invisible barrier at the two exterior openings.

    The street and the rear yard are not modelled, so a player who walks out of
    the shopfront would walk into grey void. These two thin, unrendered barriers
    hold the player at the building line, which is what a door frame does in a
    finished room. Documented as a boundary, not hidden as a bug.
    """
    return [
        {"id": "BARRIER_FRONT", "part": "boundary", "surface": "invisible",
         "note": "shopfront glazing/door line — the street is out of scope",
         "x0": 0.0, "x1": 10.0, "y0": -0.02, "y1": 0.0, "z0": 0.0, "z1": 2.6},
        {"id": "BARRIER_REAR", "part": "boundary", "surface": "invisible",
         "note": "rear service door line — the yard is out of scope",
         "x0": 0.0, "x1": 10.0, "y0": 7.0, "y1": 7.02, "z0": 0.0, "z1": 2.6},
    ]


def furniture_solids() -> list[dict]:
    """One box per placed furniture row.

    `environment_spec.FURNITURE_INSTANCES` carries the plan footprint and the
    instance transform; `furniture_spec` carries per-part collision volumes in
    the asset frame. Rotating those parts by the instance yaw would fit a few
    centimetres tighter, but every row here is axis-aligned at a multiple of 90
    degrees, so the world footprint is exactly as tight and cannot drift from
    the plan. Height comes from the placement row, so a counter blocks at 1.05 m
    and a chair at 0.85 m rather than everything blocking at eye level.
    """
    out = []
    for f in E.FURNITURE_INSTANCES:
        if not f.get("collides", True):
            continue
        x0, y0, x1, y1 = f["footprint"]
        height = f.get("height")
        if height is None:
            spec = E.FURNITURE_ASSETS.get(f["asset"]) or E.PRODUCT_ASSETS.get(f["asset"])
            size = (spec or {}).get("size")
            height = size[2] if size else 1.0
        out.append({
            "id": f"COL_{f['id']}", "part": "furniture", "asset_id": f["asset"],
            "instance": f["id"], "interactive": f.get("interactive", False),
            "x0": round(x0, 4), "x1": round(x1, 4),
            "y0": round(y0, 4), "y1": round(y1, 4),
            "z0": 0.0, "z1": round(float(height), 4),
        })
    return out


def floor_line() -> list[dict]:
    """The floor the player stands on.

    An unrendered slab whose top face is plan z = 0 (walking height), spanning
    the whole plan. Without it the capsule had nothing to land on: gravity
    pulled the body through the shopfront until the `bounds_y_min` clamp caught
    it, which put the first-person eye at ~1.0 m — staring into the counter
    slab — and let the step-up logic climb over the plinth when walking in.
    """
    return [
        {"id": "BARRIER_FLOOR", "part": "boundary", "surface": "invisible",
         "note": "walking surface — the ground is not modelled geometry",
         "x0": 0.0, "x1": 10.0, "y0": 0.0, "y1": 7.0, "z0": -0.25, "z1": 0.0},
    ]


def all_solids() -> list[dict]:
    return architecture_solids() + furniture_solids() + building_line() + floor_line()


def solid_kinds(solids: list[dict] | None = None) -> dict[str, int]:
    solids = all_solids() if solids is None else solids
    out: dict[str, int] = {}
    for s in solids:
        out[s["part"]] = out.get(s["part"], 0) + 1
    return out


# ---------------------------------------------------------------------------
# Player rig numbers — one source for the scene and for validation
# ---------------------------------------------------------------------------

PLAYER = {
    "capsule_radius": 0.30,      # shoulder width, not the silhouette
    "capsule_height": 1.70,      # total height of the capsule
    "eye_height": 1.62,          # ASSET_STANDARD §1.1, locked reference value
    "tp_pivot_height": 1.50,     # third-person orbit centre, just below the eyes
    "step_height": 0.30,         # clears a threshold, cannot climb the 0.45 m chair seat
    "max_slope_deg": 45.0,
    #: Responsive indoor movement; the player should cross the compact shop
    #: without the heavy, sluggish feel of the original 1.15 m/s pace.
    "walk_speed": 1.45,
    "run_speed": 2.8,
    "accel": 8.0,                # m/s² — smoother acceleration for a small shop
    "decel": 10.0,
    "turn_speed": 8.0,           # rad/s the body yaws toward travel direction
    "gravity": 9.8,
    "jump_velocity": 0.0,        # see docs/technical/PLAYER_CONTROL.md §5
    "coyote_time": 0.12,
}

# The supplied pharmacist GLB is Z-up and exported at a larger scale than PPS.
# These values were checked with Godot GLTFDocument parsing; the resulting model
# bounds are approximately 1.649 m tall. Keep them in the shared spec so the
# generated player scene and its validator cannot silently drift apart.
CHARACTER_VISUAL = {
    "rotation_degrees": (-90.0, 180.0, 0.0),
    "scale": 0.2,
    "measured_height_m": 1.649,
}

CAMERA = {
    "start_first_person": False, # show the full 3D avatar immediately
    "fp_fov": 75.0,              # comfortable at 1.62 m in a 10x7 m room
    "tp_fov": 72.0,
    "near": 0.05,
    "far": 60.0,
    "pitch_min": -85.0,
    "pitch_max": 80.0,
    #: The third-person boom sits above the shoulders and looks slightly down:
    #: that is what keeps a 1.7 m body readable in a 3.2 m room without tilting
    #: the horizon, which is the usual source of motion discomfort.
    "tp_distance": 2.80,
    "tp_distance_min": 0.90,
    "tp_distance_max": 4.20,
    "tp_probe_margin": 0.20,     # cast stop, so the camera never touches a wall
    "tp_min_clearance": 0.25,
    "smoothing": 16.0,           # responsive exponential camera follow
    "shoulder_offset": 0.42,     # keeps the body off the crosshair centreline
}

INPUT = {
    "mouse_sensitivity": 0.0022,     # rad per pixel at scale 1.0
    "mouse_sensitivity_min": 0.0004,
    "mouse_sensitivity_max": 0.0060,
    "stick_sensitivity": 2.4,        # rad/s at full deflection
    "invert_y": False,
    "deadzone": 0.20,
    "zoom_step": 0.30,
}

#: Interaction tuning. Every number here is referenced by exactly one place —
#: the generated scene — and asserted against it by validate_interaction.py, so
#: the script defaults, the scene and this table cannot drift apart.
#:
#: detect_radius is the *outer* bound: it is deliberately wider than the longest
#: per-object interact_range (1.6 m), because the per-object reach is the number
#: that should decide what the player can touch. If this were the tighter of the
#: two, tuning an object's range would silently do nothing.
INTERACTION = {
    "detect_radius": 2.60,
    "detect_height": 2.20,
    "min_distance": 0.25,
    "rescan_interval": 0.10,
    "debounce": 0.18,
    "default_range": 1.60,
    "default_cone_deg": 35.0,
}

#: The walkable envelope. A final clamp, so that even a physics glitch cannot
#: put the player outside the room. Slightly inside the painted walls.
BOUNDS = {"x0": 0.31, "x1": 9.69, "y0": 0.01, "y1": 6.99,
          "z_min": -0.6, "z_max": 2.40}

#: Places a validation run must be able to stand, with the reason each matters.
TEST_STANDING_POINTS = [
    ("entrance",       5.40, 1.35, "inside the door, first thing the player sees"),
    ("queue",          5.40, 2.60, "the queue line, 1.0 m from the counter"),
    ("counter_front",  5.60, 3.02, "within interaction reach of F07 (1.4 m radius)"),
    ("behind_counter", 5.00, 4.65, "staff side of the counter"),
    ("staff_aisle",    7.20, 4.70, "the 1.1 m staff corridor"),
    ("otc_aisle",      8.85, 1.50, "browsing the gondola"),
    ("waiting",        2.60, 1.50, "among the waiting chairs"),
    ("clinical_room",  2.20, 5.20, "inside the consultation room, through D1"),
    ("workstation",    7.45, 5.38, "at the pharmacist's desk, clear of the chair"),
    ("storage",        8.80, 5.60, "cold chain and backstock"),
    ("rear_door",      4.43, 6.75, "threshold of the service door"),
    ("toe_of_counter", 6.20, 3.06, "capsule tangent to the counter face, no clipping"),
]

#: Passages: (name, [(x, y), ...]) in DCS. Walking these waypoints must complete
#: without the capsule stopping. Corners are explicit waypoints: a straight line
#: between the ends of a dogleg cuts through furniture that the real route walks
#: around, and a test that walks through a chair proves nothing.
#:
#: Every coordinate below was chosen against the collision, not from the plan
#: diagram: the first draft of this table routed through chair F02 and along the
#: counter's own footprint, and the geometry check caught it.
TEST_PASSAGES = [
    ("through the entrance", [(5.40, 0.10), (5.40, 1.00)]),
    ("through D1 into clinical", [(3.05, 3.20), (3.05, 4.20)]),
    # into the staff aisle via the 0.9 m gate between the counter and its end
    # return (corridor C7), not through the counter itself
    ("counter gate into the staff aisle", [(8.15, 3.20), (8.15, 4.65)]),
    ("along the staff aisle", [(8.60, 4.65), (4.60, 4.65)]),
    ("through the rear door", [(4.43, 6.40), (4.43, 6.99)]),
    ("along the OTC aisle", [(8.85, 0.60), (8.85, 2.90)]),
    ("west of the gondola, south to north", [(7.00, 0.60), (7.00, 3.05)]),
    # waiting area: east of the chairs, not between them
    ("waiting area to the door", [(2.86, 1.50), (2.86, 0.60), (5.40, 0.60)]),
]


def to_godot(x: float, y: float, z: float) -> tuple[float, float, float]:
    return (x - 5.0, z, 3.5 - y)


def godot_box(b: dict) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
    """(centre, size) in Godot space for a DCS box."""
    cx = (b["x0"] + b["x1"]) / 2.0
    cy = (b["y0"] + b["y1"]) / 2.0
    cz = (b["z0"] + b["z1"]) / 2.0
    return (to_godot(cx, cy, cz),
            (b["x1"] - b["x0"], b["z1"] - b["z0"], b["y1"] - b["y0"]))


def footprint_hits(x: float, y: float, radius: float, solids: list[dict],
                   ignore: tuple[str, ...] = ()) -> list[dict]:
    """Solids a standing capsule at (x, y) would intersect.

    A circle-versus-rectangle test in the ground plane. Used by the validator to
    answer "can the player stand here?" and by the scene builder to assert that
    the spawn points it writes are not inside a wall.
    """
    hits = []
    for s in solids:
        if s["id"] in ignore:
            continue
        if s["part"] == "boundary":
            continue                     # 2 cm thin; not a standing obstacle
        if s["z0"] > PLAYER["capsule_height"]:
            continue                     # entirely overhead
        nx = min(max(x, s["x0"]), s["x1"])
        ny = min(max(y, s["y0"]), s["y1"])
        if (x - nx) ** 2 + (y - ny) ** 2 < radius ** 2:
            hits.append(s)
    return hits


if __name__ == "__main__":
    solids = all_solids()
    print(f"{len(solids)} solids: {solid_kinds(solids)}")
    print(f"{len(passages())} passages, {len(TEST_STANDING_POINTS)} standing points")
    bad = [(n, x, y) for n, x, y, _ in TEST_STANDING_POINTS
           if footprint_hits(x, y, PLAYER["capsule_radius"], solids)]
    print("blocked standing points:", bad or "none")
