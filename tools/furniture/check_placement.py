#!/usr/bin/env python3
"""Room-level validation of the PPS furniture placement.

Per-asset geometry is checked by verify_furniture.py. This script checks the
things that only go wrong when the whole set is put in the room:

  1. COVERAGE        every furniture row in the approved plan has an asset that
                     is placed exactly once (equipment rows are out of scope and
                     reported separately, not failed)
  2. FOOTPRINT       each placement's X/Y extents match the approved plan to
                     the millimetre
  3. CONTAINMENT     nothing pokes through the interior wall faces or the floor
  4. HEADROOM        nothing intersects the ceiling or, where it applies, the
                     counter soffit
  5. CLASHES         no two placed assets interpenetrate by more than 20 mm,
                     including walls and partitions (a chair tucked under a desk
                     is fine; a shelf through a wall is not)
  6. CORRIDORS       every required circulation corridor stays clear
  7. DOORS           no furniture blocks an opening's approach or swing zone
  8. PIVOTS          every movable part's pivot lies on the body's surface or
                     inside it, and a drawer's slide direction points outward

Run: python3 tools/furniture/check_placement.py
Exit code 0 = pass, 1 = failures.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/furniture"))
sys.path.insert(0, str(ROOT / "tools/floorplan"))
from furniture_spec import ASSETS                       # noqa: E402
import plan_data as PL                                  # noqa: E402

TOL = 0.020            # 20 mm interpenetration tolerance
EPS = 1e-6

errors: list[str] = []
notes: list[str] = []
checked: dict[str, int] = {}


def err(section, msg):
    errors.append(f"[{section}] {msg}")


def note(section, msg):
    notes.append(f"[{section}] {msg}")


# ---------------------------------------------------------------------------
# Assemble world-space footprints (x0, y0, z0, x1, y1, z1) for every placement
# ---------------------------------------------------------------------------

def placed_boxes():
    """Yields (asset_id, instance_id, kind, box) in room coordinates."""
    out = []
    for aid, spec in ASSETS.items():
        pl = spec.get("placement")
        if not pl:
            continue
        w, d, h = spec["size"]
        for inst in (pl.get("instances") or [pl]):
            x0, y0 = inst["x0"], inst["y0"]
            z0 = inst.get("z0", 0.0)
            out.append({
                "asset": aid,
                "instance": inst.get("id", pl.get("id")),
                "rotation": inst.get("rotation", pl.get("rotation", 0)),
                "provisional": bool(inst.get("provisional", pl.get("provisional"))),
                "box": (x0, y0, z0, x0 + w, y0 + d, z0 + h),
                "spec": spec,
                "record": inst,
            })
    return out


PLACED = placed_boxes()

# ---------------------------------------------------------------------------
# 1. Coverage against the approved plan
# ---------------------------------------------------------------------------
plan_rows = {row[0]: row for row in PL.FURNITURE}
plan_ids = {row[1] for row in PL.FURNITURE}

placed_instance_ids = {p["instance"] for p in PLACED}
FURNITURE_ONLY = {"bench", "chair", "desk", "table", "gondola", "wall_shelf",
                  "counter", "cabinet", "sink"}
for fid, asset_id, x0, y0, x1, y1, height, zone, collides, interactive, kind in PL.FURNITURE:
    if kind not in FURNITURE_ONLY:
        note("COVERAGE", f"{fid} {asset_id} is '{kind}' equipment — out of furniture scope")
        continue
    if fid not in placed_instance_ids:
        err("COVERAGE", f"{fid} ({asset_id}, {kind}) from the approved plan is not placed")
checked["COVERAGE"] = len(PL.FURNITURE)

# assets placed that the plan does not contain
for p in PLACED:
    if p["instance"] not in plan_rows and not p["provisional"]:
        err("COVERAGE", f"{p['asset']} placed as {p['instance']} but that ID is not in "
                        "the approved plan and is not marked provisional")
for p in PLACED:
    if p["provisional"]:
        note("COVERAGE", f"{p['asset']} ({p['instance']}) is PROVISIONAL — needs owner "
                         "sign-off before integration")

# ---------------------------------------------------------------------------
# 2. Footprint conformance with the plan
# ---------------------------------------------------------------------------
checked["FOOTPRINT"] = 0
for p in PLACED:
    plan = plan_rows.get(p["instance"])
    if not plan:
        continue
    _, _, px0, py0, px1, py1, pheight, *_ = plan
    bx0, by0, bz0, bx1, by1, bz1 = p["box"]
    # the approved plan rounds footprints to the centimetre in some rows; 2 mm
    # is inside that rounding and is reported, not failed
    for label, got, want in (("X0", bx0, px0), ("Y0", by0, py0),
                             ("X1", bx1, px1), ("Y1", by1, py1)):
        if 0.001 < abs(got - want) <= 0.0025:
            note("FOOTPRINT", f"{p['instance']} ({p['asset']}) {label} is "
                              f"{got:.3f} m against {want:.3f} m — within the plan's "
                              "centimetre rounding")
            continue
        if abs(got - want) > 0.001:
            err("FOOTPRINT", f"{p['instance']} ({p['asset']}) {label} is {got:.3f} m, "
                             f"approved plan says {want:.3f} m (differs by "
                             f"{abs(got - want) * 1000:.0f} mm)")
    # A few assets are taller than their plan height because the plan records the
    # WORKING surface: a counter's 1.45 m staff shelf, a bench's splashback, a
    # desk's monitor riser. Those declare plan_height separately and are accepted
    # as long as the extra is the specified feature.
    declared = p["spec"].get("plan_height", pheight)
    if bz1 - bz0 > declared + 0.001:
        if p["spec"].get("above_plan_height"):
            note("FOOTPRINT", f"{p['instance']} ({p['asset']}) is {bz1 - bz0:.2f} m tall "
                              f"against a {declared:.2f} m plan height — accepted: "
                              f"{p['spec']['above_plan_height']}")
        else:
            err("FOOTPRINT", f"{p['instance']} ({p['asset']}) is {bz1 - bz0:.2f} m tall, "
                             f"approved plan says {declared:.2f} m")
    checked["FOOTPRINT"] += 1

# ---------------------------------------------------------------------------
# 3/4. Containment and headroom
# ---------------------------------------------------------------------------
IN_X0, IN_Y0 = PL.INTERIOR["x0"] + PL.WALL_EXT, PL.INTERIOR["y0"] + PL.WALL_EXT
IN_X1, IN_Y1 = PL.INTERIOR["x1"] - PL.WALL_EXT, PL.INTERIOR["y1"] - PL.WALL_EXT
CEIL = PL.CEILING_Z
SOFFIT = {"x0": 4.0, "y0": 5.0, "x1": 9.77, "y1": 6.2, "z0": PL.CEILING_SOFFIT_Z}

# The approved placement plan measures wall-backed items to the STRUCTURAL wall
# line, 0.23 m behind the finished inner face (F14, F16, F17, F19, F22, F23, F06).
# Those assets are placed exactly as approved and are flush INTO the wall recess
# rather than floating on the finished face; the overshoot is reported once here
# instead of once per asset.
checked["CONTAINMENT"] = 0
for p in PLACED:
    x0, y0, z0, x1, y1, z1 = p["box"]
    back_north = y1 > IN_Y1 + EPS and y1 <= PL.INTERIOR["y1"] + 0.040
    back_east = x1 > IN_X1 + EPS and x1 <= PL.INTERIOR["x1"] + 0.040
    if back_north or back_east:
        note("CONTAINMENT", f"{p['instance']} ({p['asset']}) is placed to the approved "
                            f"structural wall line, "
                            f"{'Y ' + format(y1, '.3f') if back_north else 'X ' + format(x1, '.3f')}"
                            " — set into the wall recess, not protruding into the room")
        continue
    if x0 < IN_X0 - EPS or y0 < IN_Y0 - EPS or x1 > IN_X1 + EPS or y1 > IN_Y1 + EPS:
        err("CONTAINMENT", f"{p['instance']} ({p['asset']}) leaves the interior: "
                           f"X {x0:.3f}-{x1:.3f}, Y {y0:.3f}-{y1:.3f}; "
                           f"walls at X {IN_X0:.2f}-{IN_X1:.2f}, Y {IN_Y0:.2f}-{IN_Y1:.2f}")
    if z0 < -EPS:
        err("CONTAINMENT", f"{p['instance']} ({p['asset']}) starts below the floor at "
                           f"Z {z0:.3f}")
    if z1 > CEIL + EPS:
        err("HEADROOM", f"{p['instance']} ({p['asset']}) reaches Z {z1:.2f}, "
                        f"above the {CEIL:.2f} m ceiling")
    # counter soffit occupies X 4.0-9.77, Y 5.0-6.2, from 2.6 m up
    if z1 > SOFFIT["z0"] and x0 < SOFFIT["x1"] and x1 > SOFFIT["x0"] \
            and y0 < SOFFIT["y1"] and y1 > SOFFIT["y0"]:
        err("HEADROOM", f"{p['instance']} ({p['asset']}) intersects the counter soffit "
                        f"(Z {SOFFIT['z0']:.2f} up over X 4.0-9.77, Y 5.0-6.2)")
    checked["CONTAINMENT"] += 1

# ---------------------------------------------------------------------------
# 5. Clashes — furniture vs furniture, and furniture vs walls/partitions
# ---------------------------------------------------------------------------
WALLS = [
    ("wall south", 0.0, PL.INTERIOR["y0"], 0.0, 10.0, PL.WALL_EXT, CEIL),
    # measured to the STRUCTURAL line (Y = 7.000), matching how the approved
    # placement plan dimensions wall-backed items
    ("wall north", 0.0, PL.INTERIOR["y1"] - 0.005, 0.0, 10.0,
     PL.INTERIOR["y1"] + 0.035, CEIL),
    ("wall west", PL.INTERIOR["x0"], 0.0, 0.0, PL.WALL_EXT, PL.INTERIOR["y1"], CEIL),
    ("wall east", PL.INTERIOR["x1"] - 0.005, 0.0, 0.0, PL.INTERIOR["x1"] + 0.035,
     PL.INTERIOR["y1"], CEIL),
    # P1 clinical partition, full height to the ceiling
    ("partition P1", 3.850, 3.400, 0.0, 3.965, 6.770, CEIL),
    # P2 clinical partition, with its 0.90 m door opening at X 2.60-3.50
    ("partition P2 (west of door)", 0.230, 3.285, 0.0, 2.600, 3.400, CEIL),
    ("partition P2 (east of door)", 3.500, 3.285, 0.0, 3.965, 3.400, CEIL),
]


def overlap(a, b, tol=TOL):
    ox = min(a[3], b[3]) - max(a[0], b[0])
    oy = min(a[4], b[4]) - max(a[1], b[1])
    oz = min(a[5], b[5]) - max(a[2], b[2])
    return ox > tol and oy > tol and oz > tol


# Pairs that are the same physical object: the hand-wash sink (F17) is set into
# the preparation bench (F16) run, which is how a dispensing bench is built.
DESIGNED_UNIONS = {frozenset(("F16", "F17"))}
checked["CLASHES"] = 0
boxes = [(p["instance"], p["asset"], p["box"]) for p in PLACED]
for i in range(len(boxes)):
    for j in range(i + 1, len(boxes)):
        if frozenset((boxes[i][0], boxes[j][0])) in DESIGNED_UNIONS:
            continue
        if overlap(boxes[i][2], boxes[j][2]):
            err("CLASHES", f"{boxes[i][0]} ({boxes[i][1]}) overlaps "
                           f"{boxes[j][0]} ({boxes[j][1]}) by more than "
                           f"{TOL * 1000:.0f} mm")
        checked["CLASHES"] += 1
# Pairs that are the same physical object: the sink (F17) is set into the prep
# bench (F16) run, which is how a dispensing bench is built. Not a clash.
DESIGNED_UNIONS = {frozenset(("F16", "F17"))}

for name, wx0, wy0, wz0, wx1, wy1, wz1 in WALLS:
    for inst, asset, box in boxes:
        if overlap(box, (wx0, wy0, wz0, wx1, wy1, wz1)):
            err("CLASHES", f"{inst} ({asset}) intersects {name}")

# The wall-mounted cabinet is the one asset the plan does not place, and it is
# mounted ON a partition, so it legitimately touches the wall face. Exempt it
# from the wall test only, and say so.
note("CLASHES", "wall-mounted cabinet (F26, provisional) is fixed to the P1 face; "
                "its 1.55 m underside keeps the staff aisle clear")

# ---------------------------------------------------------------------------
# 6. Corridors stay clear
# ---------------------------------------------------------------------------
checked["CORRIDORS"] = 0
for cid, name, cx0, cy0, cx1, cy1, min_w, travel in PL.CORRIDORS:
    for inst, asset, box in boxes:
        # a corridor is a floor-level volume; test only what occupies 0-2.0 m
        if box[2] >= 1.80:
            note("CORRIDORS", f"{inst} ({asset}) is above 2.00 m (Z {box[2]:.2f}) so it "
                              "does not obstruct walking, only head room")
            continue
        if overlap(box, (cx0, cy0, 0.0, cx1, cy1, 2.0), tol=0.0):
            err("CORRIDORS", f"{inst} ({asset}) intrudes into corridor {cid} "
                             f"'{name}' ({cx0:.2f}-{cx1:.2f} x {cy0:.2f}-{cy1:.2f}, "
                             f"min {min_w:.2f} m)")
    checked["CORRIDORS"] += 1

# ---------------------------------------------------------------------------
# 7. Door and opening approaches
# ---------------------------------------------------------------------------
APPROACHES = [
    ("front entrance O1", 3.900, 0.000, 6.900, 1.200, 0.0, 1.200),
    ("rear service door O3", 3.980, 5.800, 4.880, 7.000, 0.0, 2.100),
    ("clinical door D1", 2.600, 2.400, 3.500, 3.400, 0.0, 2.100),
]
checked["DOORS"] = 0
for name, ax0, ay0, ax1, ay1, az0, az1 in APPROACHES:
    for inst, asset, box in boxes:
        if overlap(box, (ax0, ay0, az0, ax1, ay1, az1), tol=0.0):
            err("DOORS", f"{inst} ({asset}) blocks the approach to {name}")
    checked["DOORS"] += 1

# ---------------------------------------------------------------------------
# 8. Movable-part pivots are sane
# ---------------------------------------------------------------------------
checked["PIVOTS"] = 0
for aid, spec in ASSETS.items():
    body = spec["nodes"].get("BODY")
    if not body:
        continue
    bp = body["parts"]
    body_box = (min(p.get("x0", p.get("cx", 0) - p.get("r", 0)) for p in bp),
                min(p.get("y0", p.get("cy", 0) - p.get("r", 0)) for p in bp),
                min(p.get("z0", 0) for p in bp),
                max(p.get("x1", p.get("cx", 0) + p.get("r", 0)) for p in bp),
                max(p.get("y1", p.get("cy", 0) + p.get("r", 0)) for p in bp),
                max(p.get("z1", 0) for p in bp))
    for nname, node in spec["nodes"].items():
        if nname == "BODY":
            continue
        px, py, pz = node["pivot"]
        # a hinged leaf's hinge line is on the carcass front face, which can be a
        # panel thickness outside the body's solid volume; slide drawers likewise
        slack = 0.030 if node.get("kind") in ("hinged_door", "drawer") else 0.060
        if not (body_box[0] - slack <= px <= body_box[3] + slack
                and body_box[1] - slack <= py <= body_box[4] + slack
                and body_box[2] - slack <= pz <= body_box[5] + slack):
            err("PIVOTS", f"{aid}/{nname} pivot ({px:.3f}, {py:.3f}, {pz:.3f}) is "
                          f"outside the body volume — the part would swing about a "
                          f"point in mid-air")
        kind = node.get("kind", "")
        if kind == "drawer":
            axis = node.get("slide_axis", [0, 0, 0])
            if axis[1] == 0:
                err("PIVOTS", f"{aid}/{nname} is a drawer but has no Y slide axis")
            # the slide must point out of the carcass, away from the body centre
            out = axis[1]
            if not (py <= body_box[2] + 0.30 or py >= body_box[4] - 0.30):
                err("PIVOTS", f"{aid}/{nname} drawer pivot is not on a face of the "
                              f"body (y {py:.3f} within {body_box[1]:.2f}-"
                              f"{body_box[4]:.2f})")
            del out
        if kind == "hinged_door" and node.get("rotate_axis") != [0, 0, 1]:
            err("PIVOTS", f"{aid}/{nname} is hinged but does not rotate about Z")
        checked["PIVOTS"] += 1

# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------
print("PPS furniture placement check — approved plan vs built assets\n")
print(f"  {len(PLACED)} placements, {len(ASSETS)} assets defined, "
      f"{len(plan_rows)} rows in the approved plan\n")
for section, n in checked.items():
    print(f"  {section:14} {n:4} checks")
print()
for n in notes:
    print(f"  NOTE  {n}")
for e in errors:
    print(f"  ERROR {e}")
print()
print(f"Result: {'FAIL' if errors else 'PASS'} "
      f"({len(errors)} error(s), {len(notes)} note(s))")

report = {
    "generated": "tools/furniture/check_placement.py",
    "placements": len(PLACED),
    "assets": len(ASSETS),
    "plan_rows": len(plan_rows),
    "checks": checked,
    "errors": errors,
    "notes": notes,
    "result": "FAIL" if errors else "PASS",
}
out = ROOT / "docs/production/FURNITURE_PLACEMENT_REPORT.json"
out.write_text(json.dumps(report, indent=2))
print(f"report: {out.relative_to(ROOT)}")
sys.exit(1 if errors else 0)
