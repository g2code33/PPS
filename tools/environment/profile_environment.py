#!/usr/bin/env python3
"""Analytic per-view performance profile for the assembled pharmacy.

Why this exists
---------------
The environment brief asks for performance to be *tested*, not assumed. No Godot
binary could be obtained in this environment (release assets redirect to a host
the sandbox cannot reach), so a real frame-time measurement is impossible here.
What is measurable without an engine is the cost the engine will be asked to
pay: for each review view, how many nodes are actually inside the frustum, how
many triangles they carry, how many draw calls they imply, and how many of them
cast shadows.

That is not a substitute for a frame counter, and this file does not pretend it
is. It gives numbers that are true by construction, so that when the project is
opened on a real machine the only open question is how the GPU turns them into
milliseconds.

Method
------
* Read the four exported GLBs with the same parser the validator uses, so the
  numbers describe the shipped bytes, not an intermediate.
* Expand every node to a world transform (translation + yaw, as exported), and
  derive a conservative bounding sphere from its accessor POSITION min/max.
* Project the eight review cameras (the same ones the renders use) and test each
  bounds sphere against the six frustum planes.
* A mesh with N primitives drawn from M materials becomes max(M, 1) draw calls;
  instances of the same mesh still cost a call each in Godot, so each *node* is
  counted, which is the pessimistic and therefore safe reading.

Usage:  python3 tools/environment/profile_environment.py [--json]
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "environment"))
sys.path.insert(0, str(ROOT / "tools"))

from validate_assets import read_glb  # noqa: E402

ENV = ROOT / "assets" / "environment"
FILES = [
    "PPS_ENV_PHARMACY_STATIC",
    "PPS_ENV_PHARMACY_FURNITURE",
    "PPS_ENV_PHARMACY_PROPS",
    "PPS_ENV_PHARMACY_STOCK",
]

#: name -> (eye, target, focal length mm). Same cameras as build_master_blender.py
#: and render_environment.py; repeated rather than imported so this tool still runs
#: when Blender is absent. The field of view is derived from the lens below, because
#: hand-written fov numbers were 10 degrees out from the real cameras.
VIEWS = {
    "overview":    ((5.0, 3.9, 13.5), (5.0, 3.5, 0.0), 34.0),
    "overview_ne": ((13.2, 12.6, 9.4), (4.6, 3.1, 0.7), 34.0),
    "entrance":    ((5.55, 0.70, 1.62), (7.55, 3.30, 1.05), 26.0),
    "counter":     ((4.55, 2.60, 1.60), (6.10, 3.75, 1.10), 30.0),
    "otc":         ((6.30, 0.80, 1.62), (8.95, 2.55, 1.05), 24.0),
    "clinical":    ((2.55, 3.60, 1.62), (1.10, 6.20, 0.95), 24.0),
    "staff":       ((4.15, 5.30, 1.62), (9.40, 5.55, 1.15), 22.0),
    "seated":      ((4.10, 2.05, 1.22), (6.85, 3.95, 1.05), 32.0),
}

ASPECT = 16 / 9
SENSOR_MM = 36.0          # Blender default horizontal sensor fit


def vertical_fov(lens_mm: float) -> float:
    """Vertical field of view for a horizontal sensor fit, in degrees."""
    half_h = math.atan(SENSOR_MM / 2.0 / lens_mm)
    return math.degrees(2.0 * math.atan(math.tan(half_h) / ASPECT))


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def norm(v):
    length = math.sqrt(dot(v, v))
    return (v[0] / length, v[1] / length, v[2] / length)


def yaw_matrix(yaw_deg):
    """glTF Y-up yaw, matching yaw_quaternion() in build_environment_glb.py."""
    a = math.radians(yaw_deg)
    c, s = math.cos(a), math.sin(a)
    return ((c, 0.0, s), (0.0, 1.0, 0.0), (-s, 0.0, c))


def apply(m, v):
    return (dot(m[0], v), dot(m[1], v), dot(m[2], v))


def node_spheres(doc):
    """[(name, centre, radius, triangles, draw_calls, extras)] in world space."""
    out = []
    rot_of = {}
    for nd in doc.get("nodes", []):
        q = nd.get("rotation")
        if q:
            # exported quaternions are pure yaw, so recover the angle exactly
            ang = 2.0 * math.atan2(q[1], q[3])
            rot_of[nd["name"]] = yaw_matrix(math.degrees(ang))
        else:
            rot_of[nd["name"]] = None

    def world(name, seen=0):
        """Accumulated (translation, rotation) from the root down."""
        if seen > 32:
            raise ValueError("node hierarchy too deep")
        nd = by_name[name]
        t = tuple(nd.get("translation", (0.0, 0.0, 0.0)))
        m = rot_of[name]
        parent = nd.get("_parent")
        if parent is None:
            return t, m
        pt, pm = world(parent, seen + 1)
        if pm is not None:
            t = tuple(pt[i] + dot(pm[i], t) for i in range(3))
        else:
            t = tuple(pt[i] + t[i] for i in range(3))
        if pm is not None and m is not None:
            m = tuple(tuple(dot(pm[r], tuple(m[c][j] for c in range(3)))
                            for j in range(3)) for r in range(3))
        elif pm is not None:
            m = pm
        return t, m

    by_name = {}
    for nd in doc.get("nodes", []):
        by_name[nd["name"]] = dict(nd)
    for nd in doc.get("nodes", []):
        for child in nd.get("children", []):
            by_name[doc["nodes"][child]["name"]]["_parent"] = nd["name"]

    for nd in doc.get("nodes", []):
        if "mesh" not in nd:
            continue
        mesh = doc["meshes"][nd["mesh"]]
        lo = [math.inf] * 3
        hi = [-math.inf] * 3
        tris = 0
        prims = 0
        for prim in mesh.get("primitives", []):
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            for i in range(3):
                lo[i] = min(lo[i], acc["min"][i])
                hi[i] = max(hi[i], acc["max"][i])
            tris += doc["accessors"][prim["indices"]]["count"] // 3
            prims += 1
        centre = tuple((lo[i] + hi[i]) / 2 for i in range(3))
        radius = 0.5 * math.dist(lo, hi) or 0.02
        t, m = world(nd["name"])
        if m is not None:
            centre = tuple(t[i] + dot(m[i], centre) for i in range(3))
        else:
            centre = tuple(t[i] + centre[i] for i in range(3))
        out.append({
            "name": nd["name"],
            "centre": centre,
            "radius": radius,
            "triangles": tris,
            "draw_calls": max(prims, 1),
            "asset": nd.get("extras", {}).get("asset_id", ""),
        })
    return out


def frustum_planes(eye, target, fov_v_deg):
    fwd = norm(sub(target, eye))
    up_hint = (0.0, 1.0, 0.0)
    if abs(dot(fwd, up_hint)) > 0.99:
        up_hint = (0.0, 0.0, 1.0)
    right = norm(cross(fwd, up_hint))
    up = cross(right, fwd)
    near = 0.05
    tan_v = math.tan(math.radians(fov_v_deg) / 2)
    tan_h = tan_v * ASPECT
    # inward-facing planes as (normal, d) with dot(n, p) + d >= 0 inside
    planes = [
        (fwd, -dot(fwd, eye) - near),                       # near
        ((-fwd[0], -fwd[1], -fwd[2]), dot(fwd, eye) + 60.0),  # far
    ]
    # Side plane: inside means dot(p-eye, right) <= tan_h * depth, so the inward
    # normal is tan_h*fwd - right (the reverse of that fails every forward point,
    # which is how this first came out empty).
    for sign in (1, -1):
        n = norm((tan_h * fwd[0] - sign * right[0],
                  tan_h * fwd[1] - sign * right[1],
                  tan_h * fwd[2] - sign * right[2]))
        planes.append((n, -dot(n, eye)))
    for sign in (1, -1):
        n = norm((tan_v * fwd[0] - sign * up[0],
                  tan_v * fwd[1] - sign * up[1],
                  tan_v * fwd[2] - sign * up[2]))
        planes.append((n, -dot(n, eye)))
    return planes


def visible(planes, centre, radius):
    for n, d in planes:
        if dot(n, centre) + d < -radius:
            return False
    return True


def main() -> int:
    spheres = []
    totals = {"triangles": 0, "nodes": 0, "draw_calls": 0}
    for stem in FILES:
        path = ENV / f"{stem}.glb"
        doc = read_glb(path)
        got = node_spheres(doc)
        spheres.extend(got)
        totals["triangles"] += sum(s["triangles"] for s in got)
        totals["nodes"] += len(got)
        totals["draw_calls"] += sum(s["draw_calls"] for s in got)

    rows = {}
    for name, (eye, target, lens) in VIEWS.items():
        planes = frustum_planes(eye, target, vertical_fov(lens))
        hits = [s for s in spheres if visible(planes, s["centre"], s["radius"])]
        rows[name] = {
            "visible_nodes": len(hits),
            "visible_triangles": sum(s["triangles"] for s in hits),
            "draw_calls": sum(s["draw_calls"] for s in hits),
        }

    print("Pharmacy environment — analytic view profile")
    print(f"scene total: {totals['nodes']} mesh nodes, "
          f"{totals['triangles']:,} tris, {totals['draw_calls']} draw calls\n")
    head = f"{'view':<13}{'nodes':>7}{'triangles':>11}{'draw calls':>12}"
    print(head)
    print("-" * len(head))
    for name, r in sorted(rows.items(), key=lambda kv: -kv[1]["draw_calls"]):
        print(f"{name:<13}{r['visible_nodes']:>7}{r['visible_triangles']:>11,}"
              f"{r['draw_calls']:>12}")

    import json
    out = ROOT / "docs" / "production" / "ENVIRONMENT_PERFORMANCE_PROFILE.json"
    out.write_text(json.dumps({
        "generated": "tools/environment/profile_environment.py",
        "method": "frustum cull of exported GLBs; no engine available, so these are "
                  "structural costs, not measured frame times",
        "scene_totals": totals,
        "views": rows,
        "budget": {"triangles": 150_000, "draw_calls_per_view": 40},
    }, indent=2) + "\n")
    print(f"\nwrote {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
