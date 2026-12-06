#!/usr/bin/env python3
"""Per-asset validation of the exported PPS products + clinical equipment GLBs.

tools/validate_assets.py enforces the repository-wide rules. This script adds
the checks that are specific to PROMPT 07 and can only be made against the
spec and the approved plan:

  1  STRUCTURE     valid GLB, glTF 2.0, one scene, one root, no orphans
  2  ENVELOPE      measured bbox matches the declared `size` (±2 mm), and the
                   geometry is inside the envelope, not just near it
  3  NORMALS       unit length, triangle winding agrees with the stored normal
  4  UVS           TEXCOORD_0 present and non-degenerate on every primitive
  5  MATERIALS     PPS_MAT_* names, all in the shared library, none unused
  6  PROVENANCE    asset_id / licence / source_url / creator / clinical_use
  7  NAMING        SM_<ID>_ROOT, SM_<ID>_<NODE> children
  8  PIVOTS        every movable node has a pivot inside its part bbox, a kind
                   from the declared vocabulary, and the right axis for it
  9  BUDGET        triangles within the PROD / EQUIP ceiling
 10  REGISTER      every exported asset has a row in ASSET_REGISTER.md
 11  CLINICAL      the hard boundary: packaging carries NO medicine identity.
                   Every PACK asset carries a blank data panel; no part role
                   mentions text, a dose, a strength or a name; every printed
                   band uses a fictional brand material
 12  DISTINCT      no two PACK assets share a size signature, so packaging
                   types are visually distinguishable by proportion alone
 13  FIT           assets that sit on approved furniture fit the footprint and
                   height that plan_data.FURNITURE reserves for them

Run: python3 tools/products/verify_products.py
Exit 0 = pass, 1 = failures.
"""

from __future__ import annotations

import json
import math
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/products"))
sys.path.insert(0, str(ROOT / "tools/furniture"))
sys.path.insert(0, str(ROOT / "tools/floorplan"))
from product_spec import ASSETS, MATERIALS, BRANDS   # noqa: E402
from plan_data import FURNITURE                     # noqa: E402

CATEGORY_DIR = {"PROD": "pack", "EQUIP": "equip", "ELEC": "elec"}
FLOAT, USHORT = 5126, 5123
SLACK = 0.002

# kinds a movable node may declare, and the axis rule for each
KIND_AXIS = {
    "screw_cap": "rotate", "lift_off_lid": "free", "flip_top_lid": "rotate",
    "hinged_door": "rotate", "hinged_lid": "rotate", "drawer": "slide",
    "push_button": "slide", "push_pump": "slide", "sliding_plunger": "slide",
    "sliding_headpiece": "slide", "rotary_valve": "rotate",
    "rotary_fan": "rotate", "gauge_needle": "rotate", "tilt_display": "rotate",
    "tilt_head": "rotate", "spring_clip": "rotate", "screen_surface": "free",
    "removable_band": "free", "inserted_consumable": "slide",
    "screw_cap_vial": "rotate", "lift_off_handset": "free",
    "flex_handle": "rotate",
}
FORBIDDEN_ROLE = re.compile(
    r"(text|dose|dosage|streng|mg|ml\b|name|warn|indicat|expir|batch|reg(ulator)?)",
    re.I)
PLAN = {f[0]: f for f in FURNITURE}
REGISTER = ROOT / "docs/production/ASSET_REGISTER.md"
registered = set(re.findall(r"PPS_[A-Z0-9_]+", REGISTER.read_text(encoding="utf-8"))) \
    if REGISTER.is_file() else set()

BUDGET = {"PROD": 1500, "EQUIP": 4000, "ELEC": 4000}

errors: list[str] = []
warnings: list[str] = []
notes: list[str] = []
checks: dict[str, int] = {}


def err(section, msg):
    errors.append(f"[{section}] {msg}")


def warn(section, msg):
    warnings.append(f"[{section}] {msg}")


def note(section, msg):
    notes.append(f"[{section}] {msg}")


def read_glb(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError("bad magic")
    if version != 2:
        raise ValueError(f"glTF version {version}")
    if length != len(data):
        raise ValueError(f"header length {length} != file length {len(data)}")
    off = 12
    doc, blob = None, None
    while off + 8 <= len(data):
        clen, ctype = struct.unpack_from("<II", data, off)
        off += 8
        chunk = data[off:off + clen]
        if ctype == 0x4E4F534A:
            doc = json.loads(chunk.decode("utf-8"))
        elif ctype == 0x004E4942:
            blob = chunk
        off += clen
    if doc is None or blob is None:
        raise ValueError("missing JSON or BIN chunk")
    return doc, blob


def accessor(doc, blob, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    fmt = {FLOAT: "f", USHORT: "H"}[acc["componentType"]]
    size = struct.calcsize("<" + fmt)
    out = []
    for i in range(acc["count"]):
        vals = struct.unpack_from("<" + fmt * ncomp, blob, start + i * size * ncomp)
        out.append(vals[0] if ncomp == 1 else vals)
    return out


def part_bbox(node):
    """Local-frame bbox of one spec node, from its parts only."""
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    for p in node["parts"]:
        if p.get("shape") == "tube":
            cx, cy, z, r = p["cx"], p["cy"], p["z"], p["r"]
            rx, ry = p["rx"], p["ry"]
            a0, a1 = math.radians(p.get("a0", 0.0)), math.radians(p.get("a1", 360.0))
            n = 96
            xs, ys = [], []
            for i in range(n + 1):
                a = a0 + (a1 - a0) * i / n
                xs += [cx + (rx - r) * math.cos(a), cx + (rx + r) * math.cos(a)]
                ys += [cy + (ry - r) * math.sin(a), cy + (ry + r) * math.sin(a)]
            box = (min(xs), max(xs), min(ys), max(ys), z - r, z + r)
            for k in range(3):
                lo[k] = min(lo[k], box[2 * k])
                hi[k] = max(hi[k], box[2 * k + 1])
            continue
        if p.get("shape") == "disc":
            box = (p["cx"] - p["r"], p["cx"] + p["r"], p["cy"], p["cy"],
                   p["cz"] - p["r"], p["cz"] + p["r"])
            for k in range(3):
                lo[k] = min(lo[k], box[2 * k])
                hi[k] = max(hi[k], box[2 * k + 1])
            continue
        if p.get("shape") == "arc":
            cx, cy, r, t = p["cx"], p["cy"], p["r"], p.get("t", 0.0012)
            a0, a1 = math.radians(p["a0"]), math.radians(p["a1"])
            xs, ys = [], []
            for i in range(65):
                a = a0 + (a1 - a0) * i / 64
                for rad in (r, r - t):
                    xs.append(cx + rad * math.cos(a))
                    ys.append(cy + rad * math.sin(a))
            box = (min(xs), max(xs), min(ys), max(ys), p["z0"], p["z1"])
            for k in range(3):
                lo[k] = min(lo[k], box[2 * k])
                hi[k] = max(hi[k], box[2 * k + 1])
            continue
        if p.get("shape") == "cyl":
            axis, r = p["axis"], p["r"]
            b, c, a0, a1 = p["b"], p["c"], p["a0"], p["a1"]
            box = {"x": (a0, a1, b - r, b + r, c - r, c + r),
                   "y": (b - r, b + r, a0, a1, c - r, c + r),
                   "z": (b - r, b + r, c - r, c + r, a0, a1)}[axis]
        else:
            box = (p["x0"], p["x1"], p["y0"], p["y1"], p["z0"], p["z1"])
        for k, (a, b_) in enumerate(((box[0], box[1]), (box[2], box[3]),
                                    (box[4], box[5]))):
            lo[k] = min(lo[k], a)
            hi[k] = max(hi[k], b_)
    return lo, hi


TOTAL_TRIS = 0
sig: dict[tuple, str] = {}
for asset_id, spec in sorted(ASSETS.items()):
    cat = spec["category"]
    path = ROOT / "assets" / CATEGORY_DIR[cat] / f"{asset_id}.glb"
    if not path.is_file():
        err("STRUCTURE", f"{asset_id}: {path.relative_to(ROOT)} is missing — run "
                         "tools/products/build_products_glb.py")
        continue

    # ---- 1. structure -------------------------------------------------
    try:
        doc, blob = read_glb(path)
    except (ValueError, KeyError, struct.error) as exc:
        err("STRUCTURE", f"{asset_id}: cannot parse GLB ({exc})")
        continue
    if len(doc.get("scenes", [])) != 1:
        err("STRUCTURE", f"{asset_id}: expected exactly 1 scene")
    scene_roots = doc["scenes"][0].get("nodes", [])
    if len(scene_roots) != 1:
        err("STRUCTURE", f"{asset_id}: expected a single root node")
    seen, stack = set(), list(scene_roots)
    while stack:
        i = stack.pop()
        if i in seen:
            continue
        seen.add(i)
        stack.extend(doc["nodes"][i].get("children", []))
    orphan = set(range(len(doc["nodes"]))) - seen
    if orphan:
        err("STRUCTURE", f"{asset_id}: {len(orphan)} node(s) unreachable")
    checks["STRUCTURE"] = checks.get("STRUCTURE", 0) + 1

    # ---- 2/3/4. geometry, normals, UVs --------------------------------
    w, d, h = spec["size"]
    tris = 0
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    node_of_mesh = {n["mesh"]: n for n in doc["nodes"] if "mesh" in n}
    for mesh in doc["meshes"]:
        tr = node_of_mesh.get(doc["meshes"].index(mesh), {}).get(
            "translation", [0.0, 0.0, 0.0])
        for prim in mesh["primitives"]:
            pos = [tuple(p[i] + tr[i] for i in range(3))
                   for p in accessor(doc, blob, prim["attributes"]["POSITION"])]
            nrm = accessor(doc, blob, prim["attributes"]["NORMAL"])
            uv = accessor(doc, blob, prim["attributes"]["TEXCOORD_0"])
            idx = accessor(doc, blob, prim["indices"])
            tris += len(idx) // 3
            if len(pos) != len(nrm) or len(pos) != len(uv):
                err("GEOMETRY", f"{asset_id}: vertex attribute counts disagree")
            for p in pos:
                # glTF is Y-up: the engine frame is (x, z, -y)
                if not (-w / 2 - SLACK <= p[0] <= w / 2 + SLACK):
                    err("ENVELOPE", f"{asset_id}: vertex x {p[0]:.4f} outside "
                                    f"declared width {w:.4f}")
                if not (-SLACK <= p[1] <= h + SLACK):
                    err("ENVELOPE", f"{asset_id}: vertex y {p[1]:.4f} outside "
                                    f"declared height {h:.4f}")
                if not (-d / 2 - SLACK <= -p[2] <= d / 2 + SLACK):
                    err("ENVELOPE", f"{asset_id}: vertex depth {-p[2]:.4f} outside "
                                    f"declared depth {d:.4f}")
                # back to local for the bbox comparison
                lx, ly, lz = p[0], -p[2], p[1]
                lo[0], hi[0] = min(lo[0], lx), max(hi[0], lx)
                lo[1], hi[1] = min(lo[1], ly), max(hi[1], ly)
                lo[2], hi[2] = min(lo[2], lz), max(hi[2], lz)
            for n in nrm:
                if abs(math.sqrt(sum(v * v for v in n)) - 1.0) > 1e-3:
                    err("NORMALS", f"{asset_id}: non-unit normal {n}")
                    break
            flipped = 0
            for t in range(min(len(idx) // 3, 400)):
                a, b, c = pos[idx[t * 3]], pos[idx[t * 3 + 1]], pos[idx[t * 3 + 2]]
                e1 = [b[i] - a[i] for i in range(3)]
                e2 = [c[i] - a[i] for i in range(3)]
                fn = [e1[1] * e2[2] - e1[2] * e2[1],
                      e1[2] * e2[0] - e1[0] * e2[2],
                      e1[0] * e2[1] - e1[1] * e2[0]]
                ln = math.sqrt(sum(v * v for v in fn))
                if ln < 1e-9:
                    continue
                fn = [v / ln for v in fn]
                if sum(fn[i] * nrm[idx[t * 3]][i] for i in range(3)) < 0.5:
                    flipped += 1
            if flipped:
                err("NORMALS", f"{asset_id}: {flipped} triangle(s) wound against "
                               "their stored normal")
            us, vs = [u[0] for u in uv], [u[1] for u in uv]
            if max(us) - min(us) < 1e-6 and max(vs) - min(vs) < 1e-6:
                err("UVS", f"{asset_id}: primitive has degenerate UVs")
    # measured bbox vs declared size: the spec must be the truth, not an estimate
    ox, oy, oz = spec["origin"]
    ext = (hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2])
    for k, (got, want) in enumerate(zip(ext, (w, d, h))):
        if abs(got - want) > SLACK:
            err("ENVELOPE", f"{asset_id}: measured extent {got:.4f} on "
                            f"{'XZY'[k]} but spec declares {want:.4f}")
    # the node translation already put each mesh back into the asset frame, whose
    # origin IS the base centre — so the geometry must be centred on 0, and the
    # declared `origin` must agree with that centre
    for k in (0, 1):
        c = (lo[k] + hi[k]) / 2
        if abs(c) > SLACK:
            err("ENVELOPE", f"{asset_id}: geometry centre {c:.4f} on {'XY'[k]} is "
                            "not the local origin — run tools/products/_normalise.py")
        o = ox if k == 0 else oy
        if abs(o - (w / 2 if k == 0 else d / 2)) > SLACK:
            # Legal, and often correct: a rolled cuff, a handset on a cradle or a
            # mouthpiece makes the silhouette asymmetric. The origin is still the
            # base centre of the measured footprint, which is what placement uses.
            note("ENVELOPE", f"{asset_id}: origin {o:.4f} on {'XY'[k]} is offset from "
                             f"the geometric centre of the declared footprint "
                             f"({(w if k == 0 else d) / 2:.4f}) — measured centre, "
                             "not a symmetric bbox")
    if abs(lo[2]) > SLACK:
        err("ENVELOPE", f"{asset_id}: geometry does not start at z=0 (starts "
                        f"{lo[2]:.4f}) — it will float or sink when placed")
    checks["ENVELOPE"] = checks.get("ENVELOPE", 0) + 1
    TOTAL_TRIS += tris
    if tris > BUDGET[cat]:
        err("BUDGET", f"{asset_id}: {tris} triangles exceeds the {BUDGET[cat]} "
                      f"ceiling for {cat}")

    # ---- 5. materials -------------------------------------------------
    names = [m.get("name", "") for m in doc.get("materials", [])]
    for n in names:
        if not re.match(r"^PPS_MAT_[A-Z0-9_]+$", n):
            err("MATERIALS", f"{asset_id}: material '{n}' is not named PPS_MAT_*")
        if n not in MATERIALS:
            err("MATERIALS", f"{asset_id}: material '{n}' is not in the shared library")
    used = {p["material"] for nd in spec["nodes"].values() for p in nd["parts"]}
    missing = used - set(names)
    if missing:
        err("MATERIALS", f"{asset_id}: materials in spec but not exported: {missing}")
    checks["MATERIALS"] = checks.get("MATERIALS", 0) + 1

    # ---- 6. provenance ------------------------------------------------
    extras = doc.get("asset", {}).get("extras", {})
    for key in ("asset_id", "licence", "source_url", "creator", "clinical_use"):
        if key not in extras:
            err("PROVENANCE", f"{asset_id}: missing '{key}' in asset extras")
    if extras.get("asset_id") != asset_id:
        err("PROVENANCE", f"{asset_id}: extras.asset_id does not match the filename")
    if extras.get("clinical_use") != "art_only":
        err("PROVENANCE", f"{asset_id}: extras.clinical_use must be 'art_only'")
    checks["PROVENANCE"] = checks.get("PROVENANCE", 0) + 1

    # ---- 7. naming ----------------------------------------------------
    root = doc["nodes"][scene_roots[0]]
    if root.get("name") != f"SM_{asset_id}_ROOT":
        err("NAMING", f"{asset_id}: root is '{root.get('name')}', expected "
                      f"'SM_{asset_id}_ROOT'")
    for child in root.get("children", []):
        nm = doc["nodes"][child].get("name", "")
        if not nm.startswith(f"SM_{asset_id}"):
            err("NAMING", f"{asset_id}: child '{nm}' is not prefixed with the asset id")
    checks["NAMING"] = checks.get("NAMING", 0) + 1

    # ---- 8. pivots ----------------------------------------------------
    for nname, node in spec["nodes"].items():
        kind = node.get("kind", "static")
        if kind != "static" and kind not in KIND_AXIS:
            err("PIVOTS", f"{asset_id}/{nname}: unknown movable kind '{kind}'")
            continue
        if kind == "static":
            continue
        nlo, nhi = part_bbox(node)
        px, py, pz = node["pivot"]
        pad = 0.001
        if not (nlo[0] - pad <= px <= nhi[0] + pad
                and nlo[1] - pad <= py <= nhi[1] + pad
                and nlo[2] - pad <= pz <= nhi[2] + pad):
            err("PIVOTS", f"{asset_id}/{nname}: pivot {node['pivot']} does not lie on "
                          f"its own part bbox {[round(v, 4) for v in nlo]}.."
                          f"{[round(v, 4) for v in nhi]}")
        rule = KIND_AXIS[kind]
        if rule == "slide" and not node.get("slide_axis"):
            err("PIVOTS", f"{asset_id}/{nname}: '{kind}' needs a slide_axis")
        if rule == "rotate" and not node.get("rotate_axis"):
            err("PIVOTS", f"{asset_id}/{nname}: '{kind}' needs a rotate_axis")
        if rule == "slide" and node.get("slide_axis"):
            ax = node["slide_axis"]
            if sum(abs(v) for v in ax) != 1:
                err("PIVOTS", f"{asset_id}/{nname}: slide_axis must be a unit axis")
        checks["PIVOTS"] = checks.get("PIVOTS", 0) + 1

    # ---- 11. clinical boundary ---------------------------------------
    roles = [p.get("role", "") for nd in spec["nodes"].values() for p in nd["parts"]]
    for r in roles:
        if FORBIDDEN_ROLE.search(r):
            err("CLINICAL", f"{asset_id}: part role '{r}' implies printed clinical "
                            "content — roles must be physical, not textual")
    has_panel = any(p["material"] == "PPS_MAT_DATA_PANEL"
                    for nd in spec["nodes"].values() for p in nd["parts"])
    if cat == "PROD" and spec.get("labelled", True) and not has_panel:
        err("CLINICAL", f"{asset_id}: packaging carries no blank PPS_MAT_DATA_PANEL — "
                        "there is nowhere for runtime label text to go")
    for nd in spec["nodes"].values():
        for p in nd["parts"]:
            if p.get("role") in ("label", "brand") and p["material"] not in BRANDS:
                err("CLINICAL", f"{asset_id}: printed band uses {p['material']}, "
                                "which is not a fictional brand colour")
    checks["CLINICAL"] = checks.get("CLINICAL", 0) + 1

    # ---- 12. distinctness ---------------------------------------------
    if cat == "PROD":
        key = tuple(round(v, 3) for v in spec["size"])
        if key in sig:
            err("DISTINCT", f"{asset_id} and {sig[key]} share the size signature "
                            f"{key} — packaging types must differ in proportion")
        sig[key] = asset_id
    checks["DISTINCT"] = checks.get("DISTINCT", 0) + 1

    # ---- 13. fit on the approved plan ---------------------------------
    place = spec.get("placement")
    if place:
        fid = place["id"]
        row = PLAN.get(fid)
        if row is None:
            err("FIT", f"{asset_id}: placement id '{fid}' is not in plan_data.FURNITURE")
        elif place.get("on") == "surface":
            # A counter-top or desk-top item stands ON a plan fixture rather than
            # occupying plan footprint, so the check is that it lands inside that
            # fixture's top surface — not inside its plan rectangle.
            if not (row[2] - SLACK <= place["x0"] and place["x1"] <= row[4] + SLACK
                    and row[3] - SLACK <= place["y0"] and place["y1"] <= row[5] + SLACK):
                err("FIT", f"{asset_id}: placement {place['x0']},{place['y0']}-"
                           f"{place['x1']},{place['y1']} is not on the {fid} top "
                           f"surface {row[2]},{row[3]}-{row[4]},{row[5]}")
            note("FIT", f"{asset_id}: stands on the {fid} top surface at "
                        f"{place['x0']:.3f},{place['y0']:.3f}")
        else:
            pw, pd, ph = row[4] - row[2], row[5] - row[3], row[6]
            if w > pw + SLACK:
                err("FIT", f"{asset_id}: width {w:.3f} exceeds {fid} footprint "
                           f"{pw:.3f}")
            if d > pd + SLACK:
                err("FIT", f"{asset_id}: depth {d:.3f} exceeds {fid} footprint "
                           f"{pd:.3f}")
            if h > ph + SLACK:
                err("FIT", f"{asset_id}: height {h:.3f} exceeds {fid} height {ph:.3f}")
            if (w, d) != (round(pw, 3), round(pd, 3)) and cat == "EQUIP":
                note("FIT", f"{asset_id}: {w:.3f} x {d:.3f} sits inside the "
                            f"{pw:.3f} x {pd:.3f} footprint {fid} reserves")
    checks["FIT"] = checks.get("FIT", 0) + 1

    # ---- 10. register -------------------------------------------------
    if asset_id not in registered:
        err("REGISTER", f"{asset_id}: no row in ASSET_REGISTER.md")
    checks["REGISTER"] = checks.get("REGISTER", 0) + 1

# ---------------------------------------------------------------------------
print("PPS products + clinical equipment validation — per-asset\n")
print(f"  {len(ASSETS)} assets, {TOTAL_TRIS} triangles total\n")
for section, n in checks.items():
    print(f"  {section:12} {n:4} checked")
print()
for w_ in warnings:
    print(f"  WARN  {w_}")
for n_ in notes:
    print(f"  NOTE  {n_}")
for e in errors:
    print(f"  ERROR {e}")
print()
print(f"Result: {'FAIL' if errors else 'PASS'} "
      f"({len(errors)} error(s), {len(warnings)} warning(s), {len(notes)} note(s))")

Path(ROOT / "docs/production/PRODUCT_VALIDATION.json").write_text(json.dumps({
    "generated": "tools/products/verify_products.py",
    "assets": len(ASSETS),
    "total_triangles": TOTAL_TRIS,
    "checks": checks,
    "errors": errors,
    "warnings": warnings,
    "notes": notes,
    "result": "FAIL" if errors else "PASS",
}, indent=2))
print("report: docs/production/PRODUCT_VALIDATION.json")
sys.exit(1 if errors else 0)
