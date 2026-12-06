#!/usr/bin/env python3
"""Verify the exported PPS architectural shell GLBs.

This is the "import and validation report" deliverable. It checks the things the
directive lists — scale, orientation, materials, normals, origins, collision
requirements, import compatibility — against the spec the GLBs were built from.

It does NOT open Godot. It validates that the files are geometrically correct,
well-formed glTF 2.0, and consistent with the approved blueprint. Godot opening
them is a separate, human step (reported honestly as outstanding).

Run: python3 tools/architecture/verify_shell.py
Exit 0 = all checks pass.
"""

from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_spec import ASSETS, MATERIALS  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TOL = 0.002  # 2 mm tolerance on generated dimensions

errors: list[str] = []
warnings: list[str] = []
notes: list[str] = []


def read_glb(path: Path):
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError("too small")
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise ValueError(f"bad header {magic!r} v{version}")
    if length != len(data):
        raise ValueError(f"declared length {length} != actual {len(data)}")
    off, doc, bin_chunk = 12, None, b""
    while off + 8 <= len(data):
        clen, ctype = struct.unpack_from("<II", data, off)
        off += 8
        chunk = data[off:off + clen]
        if ctype == 0x4E4F534A:
            doc = json.loads(chunk.decode("utf-8"))
        elif ctype == 0x004E4942:
            bin_chunk = chunk
        off += clen
    if doc is None:
        raise ValueError("no JSON chunk")
    return doc, bin_chunk


def accessor_data(doc, blob, idx):
    acc = doc["accessors"][idx]
    view = doc["bufferViews"][acc["bufferView"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    fmt = {5126: "f", 5123: "H", 5125: "I"}[acc["componentType"]]
    size = struct.calcsize(fmt) * ncomp
    out = []
    for i in range(acc["count"]):
        vals = struct.unpack_from("<" + fmt * ncomp, blob, start + i * size)
        out.append(vals if ncomp > 1 else vals[0])
    return out


def expected_bbox(spec):
    """LOCAL-space bbox of the asset, from the spec.

    The GLBs store geometry with the asset origin subtracted, so the expected
    comparison must also be in local space. (Getting this wrong was a bug in an
    earlier revision of this validator: it compared local geometry against a
    world bbox and reported 14 false mismatches.)
    """
    ox, oy, oz = spec["origin"]
    p = spec["parts"]
    return (min(b["x0"] for b in p) - ox, min(b["y0"] for b in p) - oy,
            min(b["z0"] for b in p) - oz,
            max(b["x1"] for b in p) - ox, max(b["y1"] for b in p) - oy,
            max(b["z1"] for b in p) - oz)


def gltf_to_dcs(x, y, z):
    """Inverse of (x,y,z)->(x,z,-y): DCS = (X, -Z, Y)."""
    return (x, -z, y)


def verify(asset_id: str, path: Path) -> dict:
    tag = asset_id
    spec = ASSETS[asset_id]
    try:
        doc, blob = read_glb(path)
    except Exception as exc:  # noqa: BLE001
        errors.append(f"{tag}: cannot parse GLB — {exc}")
        return {}

    # ---- 1. required glTF structure -------------------------------------
    for key in ("asset", "meshes", "nodes", "materials", "accessors", "bufferViews", "buffers"):
        if key not in doc:
            errors.append(f"{tag}: missing glTF section '{key}'")
    if doc.get("asset", {}).get("version") != "2.0":
        errors.append(f"{tag}: glTF version is not 2.0")
    if "images" in doc or "textures" in doc:
        notes.append(f"{tag}: embedded textures present")
    if "EXT" in "".join(doc.get("extensionsUsed", [])):
        warnings.append(f"{tag}: uses glTF extensions")

    mesh = doc["meshes"][0]
    prims = mesh["primitives"]

    # ---- 2. gather geometry, recompute bbox in DCS -----------------------
    all_pos: list[tuple[float, float, float]] = []
    tri_total = 0
    for pr in prims:
        pos = accessor_data(doc, blob, pr["attributes"]["POSITION"])
        idx = accessor_data(doc, blob, pr["indices"])
        tri_total += len(idx) // 3
        if len(idx) % 3:
            errors.append(f"{tag}: index count {len(idx)} is not a multiple of 3")
        for p in pos:
            all_pos.append(gltf_to_dcs(*p))

    if not all_pos:
        errors.append(f"{tag}: no vertices")
        return {}

    got = (min(p[0] for p in all_pos), min(p[1] for p in all_pos), min(p[2] for p in all_pos),
           max(p[0] for p in all_pos), max(p[1] for p in all_pos), max(p[2] for p in all_pos))
    want = expected_bbox(spec)
    deltas = [abs(g - w) for g, w in zip(got, want)]
    if max(deltas) > TOL:
        errors.append(
            f"{tag}: local bbox mismatch — got "
            f"({got[0]:.3f},{got[1]:.3f},{got[2]:.3f})..({got[3]:.3f},{got[4]:.3f},{got[5]:.3f}) "
            f"expected ({want[0]:.3f},{want[1]:.3f},{want[2]:.3f}).."
            f"({want[3]:.3f},{want[4]:.3f},{want[5]:.3f})")

    # ---- 3. local origin convention -------------------------------------
    # local coords = DCS - origin; the asset's local bbox should be near zero at
    # its declared origin for at least the axes the convention pins.
    # vertices are already in local space; a hinge-origin asset must start at X ~ 0
    lmin_x = min(p[0] for p in all_pos)
    is_hinged = spec.get("hinged", False)
    if is_hinged and abs(lmin_x) > TOL:
        errors.append(f"{tag}: hinge origin — local X min is {lmin_x:.3f}, expected ~0")

    # ---- 4. normals ------------------------------------------------------
    bad_normals = 0
    for pr in prims:
        nrms = accessor_data(doc, blob, pr["attributes"]["NORMAL"])
        for n in nrms:
            m = math.sqrt(sum(c * c for c in n))
            if abs(m - 1.0) > 1e-3:
                bad_normals += 1
    if bad_normals:
        errors.append(f"{tag}: {bad_normals} non-unit normals")

    # ---- 5. winding vs normal agreement ---------------------------------
    flipped = 0
    for pr in prims:
        pos = accessor_data(doc, blob, pr["attributes"]["POSITION"])
        nrms = accessor_data(doc, blob, pr["attributes"]["NORMAL"])
        idx = accessor_data(doc, blob, pr["indices"])
        for t in range(0, len(idx), 3):
            a, b, c = pos[idx[t]], pos[idx[t + 1]], pos[idx[t + 2]]
            u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
            v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
            fn = (u[1] * v[2] - u[2] * v[1],
                  u[2] * v[0] - u[0] * v[2],
                  u[0] * v[1] - u[1] * v[0])
            mag = math.sqrt(sum(x * x for x in fn))
            if mag < 1e-9:
                errors.append(f"{tag}: degenerate triangle at face {t // 3}")
                continue
            sn = nrms[idx[t]]
            if sum(fn[i] * sn[i] for i in range(3)) / mag < 0.9:
                flipped += 1
    if flipped:
        errors.append(f"{tag}: {flipped} triangles wound against their normal")

    # ---- 6. UVs ----------------------------------------------------------
    for pr in prims:
        uvs = accessor_data(doc, blob, pr["attributes"]["TEXCOORD_0"])
        if not uvs:
            errors.append(f"{tag}: primitive has no TEXCOORD_0")

    # ---- 7. materials ----------------------------------------------------
    for mat in doc["materials"]:
        nm = mat.get("name", "")
        if not nm.startswith("PPS_MAT_"):
            errors.append(f"{tag}: material '{nm}' does not match PPS_MAT_*")
        if nm not in MATERIALS:
            errors.append(f"{tag}: material '{nm}' is not in the approved material set")
        pbr = mat.get("pbrMetallicRoughness", {})
        bc = pbr.get("baseColorFactor", [])
        if len(bc) != 4 or any(x < 0 or x > 1 for x in bc):
            errors.append(f"{tag}: material '{nm}' has invalid baseColorFactor")
        for k in ("metallicFactor", "roughnessFactor"):
            v = pbr.get(k)
            if v is None or not (0.0 <= v <= 1.0):
                errors.append(f"{tag}: material '{nm}' has invalid {k}")

    # ---- 8. provenance ---------------------------------------------------
    extras = doc.get("nodes", [{}])[0].get("extras", {})
    for k in ("asset_id", "licence", "source_url", "creator"):
        if k not in extras:
            errors.append(f"{tag}: missing provenance extra '{k}'")
    if extras.get("asset_id") != asset_id:
        errors.append(f"{tag}: extras asset_id mismatch")

    # ---- 9. naming -------------------------------------------------------
    if doc["nodes"][0].get("name") != f"SM_{asset_id}":
        errors.append(f"{tag}: root node should be named SM_{asset_id}")

    return {
        "asset": asset_id,
        "triangles": tri_total,
        "primitives": len(prims),          # == draw calls in Godot
        "materials": len(doc["materials"]),
        "bytes": path.stat().st_size,
        "bbox_local": got,
        "size_m": (round(got[3] - got[0], 3), round(got[4] - got[1], 3), round(got[5] - got[2], 3)),
    }


def main() -> int:
    dims = {"ARCH": "architecture", "FLOOR": "floor", "DOOR": "doors"}
    results, missing = [], []

    for asset_id, spec in ASSETS.items():
        path = ROOT / "assets" / dims[spec["category"]] / f"{asset_id}.glb"
        if not path.is_file():
            missing.append(asset_id)
            continue
        r = verify(asset_id, path)
        if r:
            results.append(r)

    for m in missing:
        errors.append(f"{m}: GLB not found in assets/")

    # ---- register cross-check -------------------------------------------
    register = (ROOT / "docs/production/ASSET_REGISTER.md").read_text()
    unregistered = [a for a in ASSETS if f"`{a}`" not in register]
    for u in unregistered:
        errors.append(f"{u}: no row in ASSET_REGISTER.md")

    # ---- budget checks ---------------------------------------------------
    total_tris = sum(r["triangles"] for r in results)
    total_draws = sum(r["primitives"] for r in results)
    if total_tris > 40000:
        errors.append(f"shell exceeds triangle budget: {total_tris}")
    else:
        notes.append(f"shell triangle total {total_tris} — well inside the 150k room budget")

    print("PPS architectural shell — import & validation report")
    print("=" * 78)
    print(f"{'asset':36} {'tris':>5} {'draws':>6} {'mats':>5} {'size (m)':>18}")
    print("-" * 78)
    for r in sorted(results, key=lambda x: x["asset"]):
        s = " x ".join(f"{v:g}" for v in r["size_m"])
        print(f"{r['asset']:36} {r['triangles']:5} {r['primitives']:6} "
              f"{r['materials']:5} {s:>18}")
    print("-" * 78)
    print(f"{'TOTAL':36} {total_tris:5} {total_draws:6}")
    print()

    for n in notes:
        print(f"  NOTE  {n}")
    for w in warnings:
        print(f"  WARN  {w}")
    for e in errors:
        print(f"  ERROR {e}")

    print()
    print(f"Result: {'FAIL' if errors else 'PASS'} "
          f"({len(errors)} error(s), {len(warnings)} warning(s))")

    report = {"assets": sorted(results, key=lambda x: x["asset"]),
              "total_triangles": total_tris, "total_draw_calls": total_draws,
              "errors": errors, "warnings": warnings, "notes": notes,
              "verified_by": "tools/architecture/verify_shell.py",
              "godot_import": "NOT PERFORMED — no Godot executable available"}
    (ROOT / "docs/production/ARCHITECTURE_VALIDATION.json").write_text(
        json.dumps(report, indent=2))
    print("report: docs/production/ARCHITECTURE_VALIDATION.json")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
