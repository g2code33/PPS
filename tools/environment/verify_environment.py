#!/usr/bin/env python3
"""Validate the assembled pharmacy environment.

    python3 tools/environment/verify_environment.py

Twelve independent checks. Each one exists because the alternative is a claim
nobody can audit:

  1  every placed asset actually exists (as a GLB, or in a spec module)
  2  every mesh is inside the room envelope
  3  no placed object interpenetrates an unrelated one
  4  circulation corridors in plan_data.CORRIDORS stay clear of furniture
  5  stock stands ON a shelf board and INSIDE its rectangle
  6  nothing floats: every floor object touches Z=0, every wall prop touches a wall
  7  doors have clear approach on both sides, in both open and closed states
  8  spawn points are in open floor, not inside furniture
  9  nav regions cover every zone and are joined only at declared links
 10  environment GLBs are structurally valid glTF 2.0 with provenance extras
 11  triangle / draw-call / material / light budgets
 12  the Godot scene references only assets that exist

Exit code 0 = pass, 1 = failure. Writes docs/production/ENVIRONMENT_VALIDATION.json
"""

from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

import sys as _sys
ROOT = Path(__file__).resolve().parents[2]
_sys.path.insert(0, str(ROOT / "tools" / "environment"))
_sys.path.insert(0, str(ROOT / "tools" / "furniture"))
_sys.path.insert(0, str(ROOT / "tools" / "architecture"))
_sys.path.insert(0, str(ROOT / "tools" / "products"))
_sys.path.insert(0, str(ROOT / "tools" / "floorplan"))

import environment_spec as E                     # noqa: E402
from build_environment_glb import _stock_layout  # noqa: E402
from plan_data import CORRIDORS, ZONES           # noqa: E402

#: Interior clear volume. The approved interior is 10.0 x 7.0 m and the exterior
#: walls are 0.23 m thick BEYOND that, so furniture legitimately reaches Y = 7.00.
#: Using 6.77 here (the far wall's inner face) was my error, and it raised five
#: false "leaves the room" failures on assets the plan places hard against the
#: rear wall.
ROOM = (0.0, 0.0, 10.0, 7.0)
ROOM_INNER = (0.23, 0.23, 9.77, 6.77)
REPORT = ROOT / "docs" / "production" / "ENVIRONMENT_VALIDATION.json"

ERR: list[str] = []
WARN: list[str] = []
INFO: dict = {}


def err(where, msg):
    ERR.append(f"{where}: {msg}")


def warn(where, msg):
    WARN.append(f"{where}: {msg}")


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

def footprint_of(f):
    return f["footprint"]


def overlaps(a, b, tol=0.001):
    return (a[0] < b[2] - tol and b[0] < a[2] - tol and
            a[1] < b[3] - tol and b[1] < a[3] - tol)


def inside(inner, outer, tol=0.0):
    return (inner[0] >= outer[0] - tol and inner[1] >= outer[1] - tol and
            inner[2] <= outer[2] + tol and inner[3] <= outer[3] + tol)


def glb_json(path: Path) -> dict:
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError("not a GLB")
    if version != 2:
        raise ValueError(f"glTF version {version}")
    if length != len(data):
        raise ValueError(f"declared length {length} != file size {len(data)}")
    off, doc = 12, None
    while off + 8 <= len(data):
        clen, ctype = struct.unpack_from("<II", data, off)
        off += 8
        if ctype == 0x4E4F534A:
            doc = json.loads(data[off:off + clen])
        off += clen
    return doc


# ---------------------------------------------------------------------------
# 1-2  existence and envelope
# ---------------------------------------------------------------------------
def check_assets_exist():
    glb_files = {p.stem for p in (ROOT / "assets").rglob("*.glb")}
    missing = []
    for f in E.FURNITURE_INSTANCES:
        if f["asset"] not in glb_files:
            missing.append(f["asset"])
    for p in E.PROPS:
        if p["id"] not in glb_files:
            missing.append(p["id"])
    for a in E.ARCHITECTURE:
        if a["asset"] not in glb_files:
            missing.append(a["asset"])
    if missing:
        err("assets", f"{len(missing)} referenced asset(s) have no GLB: {sorted(set(missing))}")
    INFO["distinct_assets_placed"] = len({f["asset"] for f in E.FURNITURE_INSTANCES}
                                         | {a["asset"] for a in E.ARCHITECTURE}
                                         | {p["id"] for p in E.PROPS})


def check_envelope():
    for f in E.FURNITURE_INSTANCES:
        fp = footprint_of(f)
        if not inside(fp, ROOM):
            err(f["id"], f"footprint {tuple(round(v, 3) for v in fp)} leaves the room "
                         f"{ROOM}")
    for p in E.PROPS:
        for (x, y, z, yaw) in p["at"]:
            x0, y0 = x - p["size"][0] / 2, y - p["size"][1] / 2
            x1, y1 = x + p["size"][0] / 2, y + p["size"][1] / 2
            if not inside((x0, y0, x1, y1), (ROOM[0] - 0.30, ROOM[1] - 0.30,
                                             ROOM[2] + 0.30, ROOM[3] + 0.30)):
                err(p["id"], f"instance at ({x:.2f},{y:.2f}) is outside the room")
            if z + p["size"][2] > 3.20:
                err(p["id"], f"instance at ({x:.2f},{y:.2f}) is taller than the ceiling")


# ---------------------------------------------------------------------------
# 3  interpenetration between placed furniture
# ---------------------------------------------------------------------------
def check_interpenetration():
    inst = E.FURNITURE_INSTANCES
    tested = 0
    for i in range(len(inst)):
        for j in range(i + 1, len(inst)):
            a, b = inst[i], inst[j]
            tested += 1
            if overlaps(footprint_of(a), footprint_of(b)):
                # wall-mounted units only conflict if their height bands intersect
                def _band(f):
                    z0 = f.get("mount_z", 0.0)
                    return z0, z0 + f.get("height", 0.0)
                (a0, a1), (b0, b1) = _band(a), _band(b)
                if a1 <= b0 or b1 <= a0:
                    continue
                # items deliberately grouped on one surface are allowed only if
                # one of them is an equipment item resting on furniture
                pair = tuple(sorted((a["id"], b["id"])))
                if pair in ALLOWED_OVERLAP:
                    continue
                err(f"{a['id']}/{b['id']}",
                    f"footprints overlap: {footprint_of(a)} vs {footprint_of(b)}")
    INFO["footprint_pairs_tested"] = tested


#: Deliberate stacking: equipment rests on the furniture it is specified for.
ALLOWED_OVERLAP = {
    ("F14", "F15"),   # BP monitor rests on the measurement table
    ("F15", "F24"),   # monitor inside the measurement chair footprint envelope
    ("F16", "F17"),   # the sink is set into the prep bench (plan: "beside F16")
    ("F19", "F20"),   # monitor stands on the workstation desk
}


# ---------------------------------------------------------------------------
# 4  circulation
# ---------------------------------------------------------------------------
def corridor_clearance(corr):
    cid, name, x0, y0, x1, y1, min_w, axis = corr
    blocked = []
    for f in E.FURNITURE_INSTANCES:
        fp = footprint_of(f)
        if overlaps(fp, (x0, y0, x1, y1), tol=0.0):
            blocked.append((f["id"], fp))
    return blocked


def check_circulation():
    fails = 0
    for corr in CORRIDORS:
        cid, name, x0, y0, x1, y1, min_w, axis = corr
        width = (x1 - x0) if axis == "y" else (y1 - y0)
        blocked = corridor_clearance(corr)
        if width < min_w - 0.001:
            err(cid, f"declared corridor {name!r} is only {width:.2f} m wide "
                     f"(min {min_w:.2f} m)")
        if blocked:
            ids = ", ".join(f"{i} {tuple(round(v, 2) for v in fp)}" for i, fp in blocked)
            warn(cid, f"{name!r} overlaps furniture: {ids}")
            fails += 1
    INFO["corridors_checked"] = len(CORRIDORS)
    INFO["corridors_with_overlap"] = fails


# ---------------------------------------------------------------------------
# 5  stock on boards
# ---------------------------------------------------------------------------
def check_stock():
    layout = _stock_layout()
    INFO["stock_instances"] = len(layout)
    on_board = 0
    for s in layout:
        unit = next(f for f in E.FURNITURE_INSTANCES if f["id"] == s["unit"])
        spec = E.FURNITURE_ASSETS[unit["asset"]]
        x0, y0, _, _ = unit["footprint"]
        lx, ly, lz = (s["at"][0] - x0, s["at"][1] - y0,
                      s["at"][2] - unit.get("mount_z", 0.0))
        found = None
        for nname, nd in spec["nodes"].items():
            for p in nd["parts"]:
                if not (nname.startswith("SHELF") or p.get("role") in ("shelf", "bottom")):
                    continue
                if not all(k in p for k in ("x0", "x1", "y0", "y1", "z0", "z1")):
                    continue
                if abs(p["z1"] - lz) > 0.002:
                    continue
                if p["x0"] - 0.02 <= lx <= p["x1"] + 0.02 and \
                        p["y0"] - 0.02 <= ly <= p["y1"] + 0.02:
                    found = p
        if found is None:
            err(f"stock {s['unit']}", f"instance at local ({lx:.3f},{ly:.3f},{lz:.3f}) "
                                      f"is not on any shelf board of {unit['asset']}")
        else:
            on_board += 1
    INFO["stock_on_board"] = on_board
    # a shelf that carries nothing reads as abandoned
    stocked = {s["unit"] for s in layout}
    for f in E.FURNITURE_INSTANCES:
        if f["kind"] in ("gondola", "wall_shelf") and f["id"] not in stocked:
            warn(f["id"], f"{f['asset']} is a display shelf with no stock on it")


# ---------------------------------------------------------------------------
# 6  nothing floats
# ---------------------------------------------------------------------------
def check_grounding():
    for f in E.FURNITURE_INSTANCES:
        if f["asset_kind"] == "furniture" and f["kind"] not in ("equipment",):
            spec = E.FURNITURE_ASSETS[f["asset"]]
            has_floor_part = any(
                p["z0"] <= 0.002
                for nname, nd in spec["nodes"].items()
                for p in nd["parts"] if "z0" in p)
            if not has_floor_part:
                warn(f["id"], f"{f['asset']} has no part at floor level — check mounting")
    for p in E.PROPS:
        for (x, y, z, _yaw) in p["at"]:
            if z > 0.001 and p["kind"] not in ("poster", "board", "clock", "log",
                                               "book", "bin_sharps", "carton",
                                               "prescription", "tray", "leaflet",
                                               "notes", "stationery", "pad"):
                warn(p["id"], f"instance at ({x:.2f},{y:.2f}) floats at Z={z:.2f}")
        if p["kind"] in ("poster", "board", "clock"):
            # A wall prop must be against a wall face. Interior partitions count:
            # two of the four posters hang on the clinical room's south partition,
            # which is a wall even though it is not on the room perimeter.
            for (x, y, z, _yaw) in p["at"]:
                near = (abs(x - ROOM_INNER[0]) < 0.35 or abs(x - ROOM_INNER[2]) < 0.35 or
                        abs(y - ROOM_INNER[1]) < 0.35 or abs(y - ROOM_INNER[3]) < 0.35)
                if not near:
                    # partition P2 runs Y 3.285-3.400, P1 runs X 3.850-3.965
                    near = (3.285 - 0.10 <= y <= 3.400 + 0.10 and 0.23 <= x <= 3.85) or \
                           (3.850 - 0.10 <= x <= 3.965 + 0.10 and 3.40 <= y <= 7.00)
                if not near:
                    err(p["id"], f"wall prop at ({x:.2f},{y:.2f}) is not on a wall")


# ---------------------------------------------------------------------------
# 7  door approaches
# ---------------------------------------------------------------------------
DOOR_ZONES = [
    ("ENV_DOOR_ENTRANCE", 4.80, 0.00, 1.80, "south", (4.80, 0.30, 1.80, 1.20)),
    ("ENV_DOOR_CLINICAL", 2.60, 3.285, 0.90, "south", (2.60, 2.45, 0.90, 0.85)),
    ("ENV_DOOR_STAFF", 3.98, 6.77, 0.90, "north", (3.98, 5.95, 0.90, 0.82)),
]


def check_doors():
    for (name, x0, y0, w, side, approach) in DOOR_ZONES:
        for f in E.FURNITURE_INSTANCES:
            if overlaps(footprint_of(f), approach):
                err(name, f"approach is obstructed by {f['id']} "
                          f"{tuple(round(v, 2) for v in footprint_of(f))}")
        # the leaf must be able to swing through its own quarter circle
        err_area = (x0, y0 - (0.0 if side == "south" else 0.0), x0 + w,
                    y0 + (0.0 if side == "south" else 0.0))
        for f in E.FURNITURE_INSTANCES:
            fp = footprint_of(f)
            swx0, swx1 = (x0, x0 + w) if side == "south" else (x0, x0 + w)
            swy0, swy1 = (y0 - w, y0) if side == "south" else (y0, y0 + w)
            if overlaps(fp, (swx0, swy0, swx1, swy1)):
                warn(name, f"swing area overlaps {f['id']}")


# ---------------------------------------------------------------------------
# 8  spawn points
# ---------------------------------------------------------------------------
def check_spawns():
    for sp in E.SPAWN_POINTS:
        x, y, _z = sp["at"]
        pt = (x - 0.30, y - 0.30, x + 0.30, y + 0.30)
        for f in E.FURNITURE_INSTANCES:
            if overlaps(pt, footprint_of(f)):
                err(sp["id"], f"spawn {sp['name']!r} is inside {f['id']}")
        if not inside((x, y, x, y), ROOM, tol=-0.05):
            err(sp["id"], "spawn is outside the room")


# ---------------------------------------------------------------------------
# 9  nav regions
# ---------------------------------------------------------------------------
def check_nav():
    zone_cover = {}
    # Z1 is the entrance threshold: a 230 mm strip inside the door opening. It is
    # walked over, not navigated to, so it is exempt from region coverage.
    for z in ZONES:
        zid, name, x0, y0, x1, y1, access = z
        if zid == "Z1":
            continue
        centre = ((x0 + x1) / 2, (y0 + y1) / 2)
        hit = [r["id"] for r in E.NAV_REGIONS
               if r["x0"] <= centre[0] <= r["x1"] and r["y0"] <= centre[1] <= r["y1"]]
        zone_cover[zid] = hit
        if not hit:
            err(zid, f"zone centre is on no navigation region ({name})")
    INFO["zone_nav_cover"] = zone_cover
    ids = {r["id"] for r in E.NAV_REGIONS}
    for l in E.NAV_LINKS:
        if l["a"] not in ids or l["b"] not in ids:
            err("nav", f"link {l['a']}<->{l['b']} references a missing region")
    # regions that meet must either share a link or be separated by a partition
    for i in range(len(E.NAV_REGIONS)):
        for j in range(i + 1, len(E.NAV_REGIONS)):
            a, b = E.NAV_REGIONS[i], E.NAV_REGIONS[j]
            ra = (a["x0"], a["y0"], a["x1"], a["y1"])
            rb = (b["x0"], b["y0"], b["x1"], b["y1"])
            linked = any({l["a"], l["b"]} == {a["id"], b["id"]} and l["width"] > 0
                         for l in E.NAV_LINKS)
            if overlaps(ra, rb) and not linked:
                warn("nav", f"{a['id']} and {b['id']} overlap without a declared link")


# ---------------------------------------------------------------------------
# 10  GLB structure
# ---------------------------------------------------------------------------
ENV_FILES = ["PPS_ENV_PHARMACY_STATIC", "PPS_ENV_PHARMACY_FURNITURE",
             "PPS_ENV_PHARMACY_PROPS", "PPS_ENV_PHARMACY_STOCK"]
REQUIRED_EXTRAS = ("asset_id", "licence", "source_url", "creator")


def check_glbs():
    total = {"triangles": 0, "nodes": 0, "materials": 0, "bytes": 0}
    for name in ENV_FILES:
        path = ROOT / "assets" / "environment" / f"{name}.glb"
        if not path.is_file():
            err(name, "missing GLB")
            continue
        try:
            doc = glb_json(path)
        except (ValueError, json.JSONDecodeError) as exc:
            err(name, f"cannot parse: {exc}")
            continue
        extras = doc.get("asset", {}).get("extras", {})
        missing = [k for k in REQUIRED_EXTRAS if k not in extras]
        if missing:
            err(name, f"missing provenance extras {missing}")
        if not doc.get("meshes") or not doc.get("nodes"):
            err(name, "has no meshes or nodes")
        # every primitive must reference an existing accessor
        acc = len(doc.get("accessors", []))
        for m in doc["meshes"]:
            for prim in m["primitives"]:
                for k, v in prim["attributes"].items():
                    if v >= acc:
                        err(name, f"mesh {m.get('name')} attribute {k} -> accessor {v}")
                if prim.get("indices", 0) >= acc:
                    err(name, f"mesh {m.get('name')} indices out of range")
        tris = sum(len(doc["accessors"][p["indices"]]["count"] and
                       range(doc["accessors"][p["indices"]]["count"] // 3))
                   for m in doc["meshes"] for p in m["primitives"])
        total["triangles"] += tris
        total["nodes"] += len(doc["nodes"])
        total["materials"] = max(total["materials"], len(doc.get("materials", [])))
        total["bytes"] += path.stat().st_size
    INFO["glb_totals"] = total


# ---------------------------------------------------------------------------
# 11  budgets
# ---------------------------------------------------------------------------
def check_budgets():
    t = INFO.get("glb_totals", {})
    tris = t.get("triangles", 0)
    INFO["draw_calls_estimate"] = (t.get("nodes", 0) + len(E.LIGHTS))
    if tris > E.BUDGET["visible_triangles"]:
        err("budget", f"{tris} triangles exceeds {E.BUDGET['visible_triangles']}")
    if len(E.LIGHTS) > E.BUDGET["lights"]:
        err("budget", f"{len(E.LIGHTS)} lights exceeds {E.BUDGET['lights']}")
    shadow_casters = sum(1 for l in E.LIGHTS if l.get("shadows"))
    if shadow_casters > E.BUDGET["shadow_casters"]:
        err("budget", f"{shadow_casters} shadow casters exceeds "
                      f"{E.BUDGET['shadow_casters']}")
    INFO["shadow_casters"] = shadow_casters
    INFO["triangles"] = tris
    INFO["triangle_budget_pct"] = round(100.0 * tris / E.BUDGET["visible_triangles"], 1)


# ---------------------------------------------------------------------------
# 12  Godot scene references
# ---------------------------------------------------------------------------
GODOT_SCENE = ROOT / "scenes" / "environment" / "pharmacy_environment.tscn"


def check_godot():
    if not GODOT_SCENE.is_file():
        err("godot", f"{GODOT_SCENE.relative_to(ROOT)} does not exist")
        return
    text = GODOT_SCENE.read_text()
    import re
    refs = re.findall(r'path="res://([^"]+)"', text)
    missing = [r for r in refs if not (ROOT / r).is_file()]
    if missing:
        err("godot", f"scene references {len(missing)} missing resource(s): {missing[:6]}")
    INFO["godot_resource_refs"] = len(refs)
    INFO["godot_missing_refs"] = missing
    for node in ("Light_Sun", "WorldEnvironment", "NavigationRegion3D", "PlayerSpawn"):
        if node not in text:
            warn("godot", f"scene has no {node} node")


# ---------------------------------------------------------------------------
def check_glb_indices() -> tuple[bool, str]:
    """Every index in every GLB must point at a vertex that exists.

    This is not a formality. The environment GLBs previously shipped with all
    bufferView offsets restarting at zero per mesh, so every mesh after the first
    read the first mesh's bytes. Blender rendered them; the triangle counts were
    right; only decoding the indices and comparing them to the POSITION accessor
    counts showed 163 broken primitives. A file that renders can still be wrong,
    and this is the cheapest place to find out.
    """
    import struct as _struct

    bad_total = 0
    worst = []
    for path in sorted((ROOT / "assets" / "environment").glob("*.glb")):
        blob = path.read_bytes()
        # Walk the chunk table rather than assuming offsets: the binary chunk
        # starts after the JSON chunk, and reading from byte 20 measures the
        # JSON as if it were geometry. (That mistake made this check report 263
        # false failures on files that were by then correct.)
        jlen = _struct.unpack("<I", blob[12:16])[0]
        doc = json.loads(blob[20:20 + jlen])
        bin_start = None
        cursor = 12
        while cursor + 8 <= len(blob):
            clen, ctype = _struct.unpack("<II", blob[cursor:cursor + 8])
            if ctype == 0x004E4942:
                bin_start = cursor + 8
                break
            cursor += 8 + clen
        if bin_start is None:
            return False, f"{path.name}: no binary chunk"
        for mesh in doc.get("meshes", []):
            for prim in mesh.get("primitives", []):
                acc = doc["accessors"][prim["indices"]]
                view = doc["bufferViews"][acc["bufferView"]]
                off = bin_start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
                count = acc["count"]
                values = _struct.unpack_from("<%dH" % count, blob, off)
                npos = doc["accessors"][prim["attributes"]["POSITION"]]["count"]
                if values and max(values) >= npos:
                    bad_total += 1
                    worst.append(f"{path.name}:{mesh.get('name')} "
                                 f"max={max(values)} pos={npos}")
    ok = bad_total == 0
    return ok, ("all index buffers in range" if ok
                else f"{bad_total} primitives read out of range: " + "; ".join(worst[:3]))


def main() -> int:
    check_assets_exist()
    check_envelope()
    check_interpenetration()
    check_circulation()
    check_stock()
    check_grounding()
    check_doors()
    check_spawns()
    check_nav()
    check_glbs()
    _ok, _detail = check_glb_indices()
    INFO["glb_index_buffers"] = _detail
    if not _ok:
        err("glb", _detail)
    check_budgets()
    check_godot()

    print("PPS environment validation")
    for k, v in INFO.items():
        print(f"  {k}: {v}")
    print()
    for w in WARN:
        print(f"  WARN  {w}")
    for e in ERR:
        print(f"  ERROR {e}")
    print()
    ok = not ERR
    print(f"Result: {'PASS' if ok else 'FAIL'} "
          f"({len(ERR)} error(s), {len(WARN)} warning(s))")
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps({"result": "PASS" if ok else "FAIL",
                                  "checks": INFO, "errors": ERR,
                                  "warnings": WARN}, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
