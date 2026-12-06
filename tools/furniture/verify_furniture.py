#!/usr/bin/env python3
"""Per-asset validation of the exported PPS furniture GLBs.

Complements tools/validate_assets.py (which enforces the repository-wide rules)
by checking the things that are specific to furniture and can only be checked
against the spec:

  1  STRUCTURE      valid GLB, glTF 2.0, one scene, every node reachable
  2  GEOMETRY       every part's triangles are inside the declared size envelope
  3  NORMALS        unit length, and triangle winding agrees with the normal
  4  UVS            TEXCOORD_0 present and non-degenerate on every primitive
  5  MATERIALS      names are PPS_MAT_*, and every material in the spec is present
  6  PROVENANCE     asset_id / licence / source_url / creator extras present
  7  NAMING         SM_<ASSET_ID> root, <ASSET_ID>_<PART> for movable nodes
  8  PIVOTS         movable nodes carry a pivot inside the asset envelope, and a
                    declared axis (slide for drawers, rotate for hinged parts)
  9  REGISTER       every exported asset has a row in ASSET_REGISTER.md
 10  BUDGET         triangle count within the FURN/SHELF floor-set budget

Run: python3 tools/furniture/verify_furniture.py
Exit code 0 = pass, 1 = failures.
"""

from __future__ import annotations

import json
import math
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/furniture"))
from furniture_spec import ASSETS, MATERIALS  # noqa: E402

CATEGORY_DIR = {"FURN": "furn", "SHELF": "shelf", "PROP": "prop"}

FLOAT, USHORT = 5126, 5123
errors: list[str] = []
warnings: list[str] = []
checks: dict[str, int] = {}


def err(section, msg):
    errors.append(f"[{section}] {msg}")


def warn(section, msg):
    warnings.append(f"[{section}] {msg}")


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
        vals = struct.unpack_from("<" + fmt * ncomp, blob,
                                  start + i * size * ncomp)
        out.append(vals[0] if ncomp == 1 else vals)
    return out


REGISTER = ROOT / "docs/production/ASSET_REGISTER.md"
registered = set(re.findall(r"PPS_[A-Z0-9_]+", REGISTER.read_text(encoding="utf-8"))) \
    if REGISTER.is_file() else set()

BUDGET = {"FURN": 12000, "SHELF": 12000, "PROP": 3000}

TOTAL_TRIS = 0
for asset_id, spec in sorted(ASSETS.items()):
    cat = spec["category"]
    path = ROOT / "assets" / CATEGORY_DIR[cat] / f"{asset_id}.glb"
    if not path.is_file():
        err("STRUCTURE", f"{asset_id}: {path.relative_to(ROOT)} is missing")
        continue

    # ---- 1. structure -------------------------------------------------
    try:
        doc, blob = read_glb(path)
    except (ValueError, KeyError, struct.error) as exc:
        err("STRUCTURE", f"{asset_id}: cannot parse GLB ({exc})")
        continue
    checks["STRUCTURE"] = checks.get("STRUCTURE", 0) + 1
    if len(doc.get("scenes", [])) != 1:
        err("STRUCTURE", f"{asset_id}: expected exactly 1 scene")
    scene_roots = doc["scenes"][0].get("nodes", [])
    if len(scene_roots) != 1:
        err("STRUCTURE", f"{asset_id}: expected a single root node")
    seen_nodes = set()

    def walk(i):
        if i in seen_nodes:
            return
        seen_nodes.add(i)
        for c in doc["nodes"][i].get("children", []):
            walk(c)

    for r in scene_roots:
        walk(r)
    orphan = set(range(len(doc["nodes"]))) - seen_nodes
    if orphan:
        err("STRUCTURE", f"{asset_id}: {len(orphan)} node(s) unreachable from the scene")

    # ---- 2/3/4. geometry, normals, UVs --------------------------------
    w, d, h = spec["size"]
    slack = 0.0015
    tri_budget = BUDGET[cat]
    tris = 0
    # node translation puts each part back into the asset's own frame, whose
    # origin is the base centre, so the envelope is +/-w/2, 0..h, +/-d/2
    node_of_mesh = {n["mesh"]: n for n in doc["nodes"] if "mesh" in n}
    for mi, mesh in enumerate(doc["meshes"]):
        tr = node_of_mesh.get(mi, {}).get("translation", [0.0, 0.0, 0.0])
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
                # glTF is Y-up: x, y, -z  <->  local x, z, y. Already translated
                # back into the asset frame above.
                if not (-w / 2 - slack <= p[0] <= w / 2 + slack):
                    err("GEOMETRY", f"{asset_id}: vertex x {p[0]:.3f} outside "
                                    f"declared width {w:.3f}")
                    break
                if not (-slack <= p[1] <= h + slack):
                    err("GEOMETRY", f"{asset_id}: vertex y {p[1]:.3f} outside "
                                    f"declared height {h:.3f}")
                    break
                if not (h * 0 - d / 2 - slack <= -p[2] <= d / 2 + slack):
                    err("GEOMETRY", f"{asset_id}: vertex depth {-p[2]:.3f} outside "
                                    f"declared depth {d:.3f}")
                    break
            for n in nrm:
                if abs(math.sqrt(sum(v * v for v in n)) - 1.0) > 1e-3:
                    err("NORMALS", f"{asset_id}: non-unit normal {n}")
                    break
            # winding: the triangle normal must agree with the stored normal
            flipped = 0
            if max(idx) >= len(pos) or min(idx) < 0:
                err("GEOMETRY", f"{asset_id}: index buffer references vertices "
                                f"outside the position accessor (max index {max(idx)}, "
                                f"{len(pos)} vertices)")
            for t in range(min(len(idx) // 3, 400)):
                if max(idx[t * 3:t * 3 + 3]) >= len(pos):
                    break
                a, b, c = pos[idx[t * 3]], pos[idx[t * 3 + 1]], pos[idx[t * 3 + 2]]
                e1 = [b[i] - a[i] for i in range(3)]
                e2 = [c[i] - a[i] for i in range(3)]
                fn = [e1[1] * e2[2] - e1[2] * e2[1],
                      e1[2] * e2[0] - e1[0] * e2[2],
                      e1[0] * e2[1] - e1[1] * e2[0]]
                ln = math.sqrt(sum(v * v for v in fn))
                if ln < 1e-9:
                    continue      # degenerate sliver, checked elsewhere
                fn = [v / ln for v in fn]
                if sum(fn[i] * nrm[idx[t * 3]][i] for i in range(3)) < 0.5:
                    flipped += 1
            if flipped:
                err("NORMALS", f"{asset_id}: {flipped} triangle(s) wound against "
                               "their stored normal (inverted faces in engine)")
            # UVs must actually vary, otherwise tiling is impossible
            us = [u[0] for u in uv]
            vs = [u[1] for u in uv]
            if max(us) - min(us) < 1e-6 and max(vs) - min(vs) < 1e-6:
                err("UVS", f"{asset_id}: primitive has degenerate UVs")
    checks["GEOMETRY"] = checks.get("GEOMETRY", 0) + 1
    TOTAL_TRIS += tris
    if tris > tri_budget:
        err("BUDGET", f"{asset_id}: {tris} triangles exceeds the {tri_budget} "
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
    extras = set(doc.get("asset", {}).get("extras", {}))
    for key in ("asset_id", "licence", "source_url", "creator"):
        if key not in extras:
            err("PROVENANCE", f"{asset_id}: missing '{key}' in asset extras")
    if doc.get("asset", {}).get("extras", {}).get("asset_id") != asset_id:
        err("PROVENANCE", f"{asset_id}: extras.asset_id does not match the filename")
    checks["PROVENANCE"] = checks.get("PROVENANCE", 0) + 1

    # ---- 7. naming ----------------------------------------------------
    root = doc["nodes"][scene_roots[0]]
    if root.get("name") != f"SM_{asset_id}_ROOT":
        err("NAMING", f"{asset_id}: root node is '{root.get('name')}', expected "
                      f"'SM_{asset_id}_ROOT'")
    for child in root.get("children", []):
        nm = doc["nodes"][child].get("name", "")
        if not nm.startswith(f"SM_{asset_id}"):
            err("NAMING", f"{asset_id}: child node '{nm}' is not prefixed with the "
                          "asset id")
    checks["NAMING"] = checks.get("NAMING", 0) + 1

    # ---- 8. pivots ----------------------------------------------------
    for nname, node in spec["nodes"].items():
        if nname == "BODY":
            continue
        px, py, pz = node["pivot"]
        if not (-0.001 <= px <= w + 0.001 and -0.001 <= py <= d + 0.001
                and 0.0 <= pz <= h + 0.001):
            err("PIVOTS", f"{asset_id}/{nname}: pivot {node['pivot']} outside the "
                          f"{spec['size']} envelope")
        kind = node.get("kind")
        if kind == "drawer" and not node.get("slide_axis"):
            err("PIVOTS", f"{asset_id}/{nname}: drawer has no slide axis")
        if kind == "hinged_door" and node.get("rotate_axis") != [0, 0, 1]:
            err("PIVOTS", f"{asset_id}/{nname}: hinged door must rotate about Z")
        checks["PIVOTS"] = checks.get("PIVOTS", 0) + 1

    # ---- 9. register --------------------------------------------------
    if asset_id not in registered:
        err("REGISTER", f"{asset_id}: no row in ASSET_REGISTER.md")
    checks["REGISTER"] = checks.get("REGISTER", 0) + 1

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
print("PPS furniture validation — per-asset\n")
print(f"  {len(ASSETS)} assets, {TOTAL_TRIS} triangles total\n")
for section, n in checks.items():
    print(f"  {section:12} {n:4} checked")
print()
for w_ in warnings:
    print(f"  WARN  {w_}")
for e in errors:
    print(f"  ERROR {e}")
print()
print(f"Result: {'FAIL' if errors else 'PASS'} "
      f"({len(errors)} error(s), {len(warnings)} warning(s))")

Path(ROOT / "docs/production/FURNITURE_VALIDATION.json").write_text(json.dumps({
    "generated": "tools/furniture/verify_furniture.py",
    "assets": len(ASSETS),
    "total_triangles": TOTAL_TRIS,
    "checks": checks,
    "errors": errors,
    "warnings": warnings,
    "result": "FAIL" if errors else "PASS",
}, indent=2))
print("report: docs/production/FURNITURE_VALIDATION.json")
sys.exit(1 if errors else 0)
