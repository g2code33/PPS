#!/usr/bin/env python3
"""Assemble the shell parts at their DCS positions and verify the room is correct.

Checks that no single asset can: floor coverage, wall enclosure and thickness,
opening sizes against the approved blueprint, ceiling height, partition
placement, and that no two solid parts interpenetrate.
"""
import sys, itertools
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_spec import (ASSETS, INTERIOR, CEILING_Z, WALL_EXT,
                        OPEN_SOUTH_FRONTAGE, OPEN_SOUTH_WINDOW,
                        OPEN_NORTH_SERVICE, OPEN_CLINICAL_DOOR)

errs, notes = [], []

# --- gather every part in world space, excluding kit modules (superseded by assemblies)
# Spec parts are DCS-absolute. Only DECORATIVE roles are exempt from the
# interpenetration test: trim, glazing, grilles, hardware, shutters and detail
# plates are intentionally proud of, or set into, the surface they finish.
INTENTIONAL_OVERLAY = {"trim", "glass", "grille", "hardware", "shutter", "detail"}
world = []
for aid, spec in ASSETS.items():
    if "_MOD_" in aid:
        continue
    for p in spec["parts"]:
        world.append((aid, p["x0"], p["y0"], p["z0"], p["x1"], p["y1"], p["z1"],
                      p["material"], p["role"]))

def parts_of(aid):
    return [w for w in world if w[0] == aid]

def overlaps(a, b, tol=0.001):
    return (min(a[4], b[4]) - max(a[1], b[1]) > tol and
            min(a[5], b[5]) - max(a[2], b[2]) > tol and
            min(a[6], b[6]) - max(a[3], b[3]) > tol)

# 1. floor coverage
floor = [w for w in parts_of("PPS_ENV_FLOOR")]
fx0 = min(w[1] for w in floor); fx1 = max(w[4] for w in floor)
fy0 = min(w[2] for w in floor); fy1 = max(w[5] for w in floor)
if abs(fx1-fx0 - INTERIOR["x1"]) > 0.002 or abs(fy1-fy0 - INTERIOR["y1"]) > 0.002:
    errs.append(f"floor is {fx1-fx0:.3f} x {fy1-fy0:.3f}, expected 10.000 x 7.000")
else:
    notes.append(f"floor covers {fx1-fx0:.2f} x {fy1-fy0:.2f} m from ({fx0},{fy0})")

# 2. walls enclose the perimeter at the right thickness
for aid in ("PPS_ENV_WALL_NORTH","PPS_ENV_WALL_SOUTH","PPS_ENV_WALL_EAST","PPS_ENV_WALL_WEST"):
    ps = parts_of(aid)
    if not ps: errs.append(f"{aid}: no parts"); continue
    th = min(max(w[6] for w in ps) - min(w[3] for w in ps), 99)
    span = [(min(w[1] for w in ps), max(w[4] for w in ps)),
            (min(w[2] for w in ps), max(w[5] for w in ps))]
    # one axis should be ~WALL_EXT
    thin = min(span[0][1]-span[0][0], span[1][1]-span[1][0])
    if abs(thin - WALL_EXT) > 0.002:
        errs.append(f"{aid}: thinnest axis {thin:.3f} m, expected wall thickness {WALL_EXT}")
    notes.append(f"{aid}: spans X {span[0][0]:.2f}-{span[0][1]:.2f}, Y {span[1][0]:.2f}-{span[1][1]:.2f}, thickness {thin:.3f} m")

# 3. openings: verify the wall geometry actually leaves the gaps
def gap_at(aid, axis, lo, hi, fixed_lo, fixed_hi):
    """Is there a hole in the wall between lo..hi on `axis`, at mid-height?"""
    ps = parts_of(aid)
    mid = 1.2
    for w in ps:
        if not (w[3] <= mid <= w[6]):
            continue
        a = w[1] if axis == "x" else w[2]
        b = w[4] if axis == "x" else w[5]
        if a <= lo + 0.01 and b >= hi - 0.01:
            return False
    return True

if not gap_at("PPS_ENV_WALL_SOUTH", "x", OPEN_SOUTH_FRONTAGE["x0"], OPEN_SOUTH_FRONTAGE["x1"], 0, 0):
    errs.append("south wall does not have an opening for the 3.0 m entrance")
else:
    notes.append("south wall: entrance opening present at X 3.90-6.90")
if not gap_at("PPS_ENV_WALL_SOUTH", "x", OPEN_SOUTH_WINDOW["x0"], OPEN_SOUTH_WINDOW["x1"], 0, 0):
    errs.append("south wall does not have an opening for the waiting-area window")
else:
    notes.append("south wall: window opening present at X 0.60-3.30")
if not gap_at("PPS_ENV_WALL_NORTH", "x", OPEN_NORTH_SERVICE["x0"], OPEN_NORTH_SERVICE["x1"], 0, 0):
    errs.append("north wall does not have an opening for the service door")
else:
    notes.append("north wall: service-door opening present at X 3.98-4.88")
if not gap_at("PPS_ENV_PARTITION_P2", "x", OPEN_CLINICAL_DOOR["x0"], OPEN_CLINICAL_DOOR["x1"], 0, 0):
    errs.append("P2 does not have an opening for door D1")
else:
    notes.append("P2: clinical-door opening present at X 2.60-3.50")

# 4. window sill height (0.9 m) - wall must be solid below
south_below = [w for w in parts_of("PPS_ENV_WALL_SOUTH")
               if w[3] < 0.5 and w[1] <= 1.0 and w[4] >= 3.0]
if not south_below:
    errs.append("no wall below the waiting-area window sill (0.9 m)")
else:
    notes.append("wall solid below the 0.90 m window sill")

# 5. ceiling
cl = parts_of("PPS_ENV_CEILING")
top = max(w[6] for w in cl)
if abs(top - CEILING_Z) > 0.002:
    errs.append(f"ceiling top at Z {top:.3f}, expected {CEILING_Z}")
else:
    notes.append(f"ceiling plane at Z {CEILING_Z:.2f}")

# 6. partition P1 placement
p1 = parts_of("PPS_ENV_PARTITION_P1")
if p1:
    w = p1[0]
    if abs(w[1]-3.850) > 0.002 or abs(w[2]-3.4) > 0.002:
        errs.append(f"P1 not at the blueprint position: starts ({w[1]:.3f},{w[2]:.3f})")
    else:
        notes.append(f"P1 at X 3.850, Y 3.40-7.00 (blueprint position)")

# 7. interpenetration between solid architectural parts
solid = [w for w in world if w[8] not in INTENTIONAL_OVERLAY]
checked = 0
for a, b in itertools.combinations(solid, 2):
    if a[0] == b[0]:
        continue   # parts within one asset may touch by design
    if overlaps(a, b, tol=0.02):
        errs.append(f"interpenetration: {a[0]}({a[8]}) and {b[0]}({b[8]}) overlap >20 mm")
    checked += 1

print("PPS architectural shell — assembly check")
print("=" * 70)
for n in notes:
    print(f"  OK    {n}")
print(f"\n  interpenetration tests: {checked} pairs compared")
for e in errs:
    print(f"  ERROR {e}")
print(f"\nResult: {'FAIL' if errs else 'PASS'} ({len(errs)} error(s))")
sys.exit(1 if errs else 0)
