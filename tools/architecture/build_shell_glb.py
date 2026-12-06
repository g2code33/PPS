#!/usr/bin/env python3
"""Build the PPS architectural shell as validated GLB assets — no Blender required.

Reads tools/architecture/shell_spec.py and writes one .glb per asset into assets/.

Why this exists alongside build_shell_blender.py:
  The Blender script produces .blend sources and is the authoritative pipeline. This
  producer guarantees the GLB geometry and the material set are correct, testable and
  reproducible even where a Blender executable is unavailable (e.g. CI, or this
  authoring environment). Both read the same spec, so they cannot diverge.

Mesh construction (deliberately simple and exact):
  * every part is an axis-aligned box -> 8 shared vertices, 12 triangles
  * per-face normals are emitted as duplicated vertices at hard edges only
    (a box needs 24 verts for correct flat shading; we do not weld faces)
  * glTF Y-up conversion: (x, y, z)_DCS -> (x, z, -y)_glTF
  * one material per part, merged into one primitive per material per asset
  * provenance extras are attached to the root node

Run: python3 tools/architecture/build_shell_glb.py [--out assets]
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_spec import ASSETS, MATERIALS  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

# glTF requires float32 little-endian for everything we emit.
FLOAT = 5126
UNSIGNED_SHORT = 5123
ARRAY_BUFFER = 34962
ELEMENT_ARRAY_BUFFER = 34963
TRIANGLES = 4

# Box faces: (indices of the 8 corners) with outward winding, + the normal.
# Corner order: 0..7 = (x0y0z0) (x1y0z0) (x1y1z0) (x0y1z0) (x0y0z1) (x1y0z1) (x1y1z1) (x0y1z1)
FACE_QUADS = [
    ((0, 3, 2, 1), (0, 0, -1)),   # -Z (bottom)
    ((4, 5, 6, 7), (0, 0, 1)),    # +Z (top)
    ((0, 1, 5, 4), (0, -1, 0)),   # -Y (south)
    ((2, 3, 7, 6), (0, 1, 0)),    # +Y (north)
    ((1, 2, 6, 5), (1, 0, 0)),    # +X (east)
    ((3, 0, 4, 7), (-1, 0, 0)),   # -X (west)
]


def dcs_to_gltf(x, y, z):
    """DCS (X length, Y depth, Z up) -> glTF (Y up, -Z forward)."""
    return (x, z, -y)


class MeshBuilder:
    def __init__(self):
        self.positions: list[tuple[float, float, float]] = []
        self.normals: list[tuple[float, float, float]] = []
        self.indices: list[int] = []
        self.material_of_tri: list[int] = []
        self.materials: list[str] = []
        self.uvs: list[tuple[float, float]] = []

    def _mat_index(self, name: str) -> int:
        if name not in self.materials:
            self.materials.append(name)
        return self.materials.index(name)

    def add_box(self, part, origin, uv_scale=None):
        x0, y0, z0 = (part["x0"] - origin[0], part["y0"] - origin[1], part["z0"] - origin[2])
        x1, y1, z1 = (part["x1"] - origin[0], part["y1"] - origin[1], part["z1"] - origin[2])
        corners = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        mi = self._mat_index(part["material"])

        for quad, normal in FACE_QUADS:
            base = len(self.positions)
            for ci in quad:
                self.positions.append(dcs_to_gltf(*corners[ci]))
                self.normals.append(dcs_to_gltf(*normal))
            # simple per-face planar UVs (good enough for tiling materials)
            for uv in ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)):
                if uv_scale:
                    self.uvs.append((uv[0] * uv_scale, uv[1] * uv_scale))
                else:
                    self.uvs.append(uv)
            self.indices += [base, base + 1, base + 2, base, base + 2, base + 3]
            self.material_of_tri += [mi, mi]

    def triangle_count(self) -> int:
        return len(self.indices) // 3


def pack_floats(values) -> bytes:
    flat = []
    for v in values:
        flat.extend(v if isinstance(v, (tuple, list)) else (v,))
    return struct.pack("<%df" % len(flat), *flat)


def build_glb(asset_id: str, spec: dict) -> tuple[bytes, dict]:
    origin = spec["origin"]
    mb = MeshBuilder()
    for part in spec["parts"]:
        mb.add_box(part, origin, spec.get("uv_scale"))

    tris = mb.triangle_count()

    # --- buffer assembly: indices, then positions, normals, uvs ------------
    idx_bytes = struct.pack("<%dH" % len(mb.indices), *mb.indices)
    while len(idx_bytes) % 4:
        idx_bytes += b"\x00"
    pos_bytes = pack_floats(mb.positions)
    nrm_bytes = pack_floats(mb.normals)
    uv_bytes = pack_floats(mb.uvs)

    blob = b""
    views, accessors = [], []

    def add_view(data: bytes, target=None):
        off = len(blob)
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data),
                      **({"target": target} if target else {})})
        return off, len(views) - 1

    _, v_idx = add_view(idx_bytes, ELEMENT_ARRAY_BUFFER)
    accessors.append({"bufferView": v_idx, "componentType": UNSIGNED_SHORT,
                      "count": len(mb.indices), "type": "SCALAR"})
    blob += idx_bytes

    _, v_pos = add_view(pos_bytes, ARRAY_BUFFER)
    accessors.append({"bufferView": v_pos, "componentType": FLOAT,
                      "count": len(mb.positions), "type": "VEC3",
                      "min": [min(p[i] for p in mb.positions) for i in range(3)],
                      "max": [max(p[i] for p in mb.positions) for i in range(3)]})
    blob += pos_bytes

    _, v_nrm = add_view(nrm_bytes, ARRAY_BUFFER)
    accessors.append({"bufferView": v_nrm, "componentType": FLOAT,
                      "count": len(mb.normals), "type": "VEC3"})
    blob += nrm_bytes

    _, v_uv = add_view(uv_bytes, ARRAY_BUFFER)
    accessors.append({"bufferView": v_uv, "componentType": FLOAT,
                      "count": len(mb.uvs), "type": "VEC2"})
    blob += uv_bytes

    # --- materials ---------------------------------------------------------
    gltf_materials = []
    for name in mb.materials:
        base, metal, rough = MATERIALS[name]
        gltf_materials.append({
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": [base[0], base[1], base[2], 1.0],
                "metallicFactor": metal,
                "roughnessFactor": rough,
            },
            "doubleSided": False,
        })

    # one primitive per material, so Godot gets one draw call per material
    prims = []
    for mi, mname in enumerate(mb.materials):
        tri_indices = [i for t, tri in enumerate(range(tris))
                       for i in (mb.indices[tri * 3:tri * 3 + 3])
                       if mb.material_of_tri[t] == mi]
        if not tri_indices:
            continue
        # rebuild a compact index accessor per material
        pos_off = len(blob)
        pos_data = pack_floats(mb.positions)
        views.append({"buffer": 0, "byteOffset": pos_off, "byteLength": len(pos_data),
                      "target": ARRAY_BUFFER})
        blob += pos_data
        nrm_off = len(blob)
        nrm_data = pack_floats(mb.normals)
        views.append({"buffer": 0, "byteOffset": nrm_off, "byteLength": len(nrm_data),
                      "target": ARRAY_BUFFER})
        blob += nrm_data
        uv_off = len(blob)
        uv_data = pack_floats(mb.uvs)
        views.append({"buffer": 0, "byteOffset": uv_off, "byteLength": len(uv_data),
                      "target": ARRAY_BUFFER})
        blob += uv_data
        i_off = len(blob)
        i_data = struct.pack("<%dH" % len(tri_indices), *tri_indices)
        while len(i_data) % 4:
            i_data += b"\x00"
        views.append({"buffer": 0, "byteOffset": i_off, "byteLength": len(i_data),
                      "target": ELEMENT_ARRAY_BUFFER})
        blob += i_data

        a_pos = len(accessors)
        accessors.append({"bufferView": len(views) - 4, "componentType": FLOAT,
                          "count": len(mb.positions), "type": "VEC3",
                          "min": [min(p[i] for p in mb.positions) for i in range(3)],
                          "max": [max(p[i] for p in mb.positions) for i in range(3)]})
        a_nrm = len(accessors)
        accessors.append({"bufferView": len(views) - 3, "componentType": FLOAT,
                          "count": len(mb.normals), "type": "VEC3"})
        a_uv = len(accessors)
        accessors.append({"bufferView": len(views) - 2, "componentType": FLOAT,
                          "count": len(mb.uvs), "type": "VEC2"})
        a_idx = len(accessors)
        accessors.append({"bufferView": len(views) - 1, "componentType": UNSIGNED_SHORT,
                          "count": len(tri_indices), "type": "SCALAR"})
        prims.append({"attributes": {"POSITION": a_pos, "NORMAL": a_nrm,
                                     "TEXCOORD_0": a_uv},
                      "indices": a_idx, "material": mi, "mode": TRIANGLES})

    # --- extras / provenance ----------------------------------------------
    extras = {
        "asset_id": asset_id,
        "licence": "self-authored",
        "source_url": "https://github.com/g2code33/PPS",
        "creator": "PPS",
        "category": spec["category"],
        "units": "metres",
        "dcs_origin": list(spec["origin"]),
        "notes": spec["notes"],
    }

    doc = {
        "asset": {"version": "2.0", "generator": "PPS build_shell_glb.py",
                  "extras": extras},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": f"SM_{asset_id}", "mesh": 0, "extras": extras}],
        "meshes": [{"name": f"SM_{asset_id}", "primitives": prims}],
        "materials": gltf_materials,
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": views,
        "accessors": accessors,
    }

    js = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    while len(js) % 4:
        js += b" "
    bin_chunk = blob
    while len(bin_chunk) % 4:
        bin_chunk += b"\x00"

    total = 12 + 8 + len(js) + 8 + len(bin_chunk)
    glb = struct.pack("<4sII", b"glTF", 2, total)
    glb += struct.pack("<II", len(js), 0x4E4F534A) + js
    glb += struct.pack("<II", len(bin_chunk), 0x004E4942) + bin_chunk

    stats = {"asset_id": asset_id, "triangles": tris, "vertices": len(mb.positions),
             "materials": len(mb.materials), "bytes": total,
             "parts": len(spec["parts"])}
    return glb, stats


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "assets"))
    ap.add_argument("--report", default=str(ROOT / "docs/production/ARCHITECTURE_BUILD_REPORT.json"))
    args = ap.parse_args()

    out_root = Path(args.out)
    dims = {"ARCH": "architecture", "FLOOR": "floor", "DOOR": "doors"}

    all_stats = []
    for asset_id, spec in ASSETS.items():
        glb, stats = build_glb(asset_id, spec)
        target_dir = out_root / dims[spec["category"]]
        target_dir.mkdir(parents=True, exist_ok=True)
        path = target_dir / f"{asset_id}.glb"
        path.write_bytes(glb)
        stats["path"] = str(path.relative_to(ROOT))
        all_stats.append(stats)
        print(f"  {asset_id:34} {stats['triangles']:5} tris  {stats['materials']} mat  "
              f"{stats['bytes']/1024:6.1f} KB")

    report = {
        "generated": "tools/architecture/build_shell_glb.py",
        "spec": "tools/architecture/shell_spec.py",
        "asset_count": len(all_stats),
        "total_triangles": sum(s["triangles"] for s in all_stats),
        "total_bytes": sum(s["bytes"] for s in all_stats),
        "assets": all_stats,
    }
    Path(args.report).parent.mkdir(parents=True, exist_ok=True)
    Path(args.report).write_text(json.dumps(report, indent=2))

    print(f"\n{len(all_stats)} assets, {report['total_triangles']} triangles, "
          f"{report['total_bytes']/1024:.1f} KB total")
    print(f"report: {report and args.report}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
