#!/usr/bin/env python3
"""Attach the procedural textures to the shipped GLBs (idempotent post-process).

    python3 tools/textures/texturize_glbs.py [--check]

For every material in TEXTURED:
  * adds baseColorTexture + normalTexture (external URIs into assets/textures,
    so shared textures are not duplicated inside each GLB),
  * divides baseColorFactor by the albedo maps' stored linear mean so the
    spec palette is preserved,
  * rescales the primitive's TEXCOORD_0 (authored in metres) to tile once per
    TILE metres.
Materials are tagged extras.pps_textured so a second run changes nothing.
Run after the GLB builders, before validate_assets.
"""
import json, struct, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from generate_textures import LINEAR_MEAN  # noqa: E402

# material -> (texture kind, metres per texture repeat)
TEXTURED = {
    "PPS_MAT_TILE_FLOOR_600": ("tile", 1.2),
    "PPS_MAT_PAINT_WALL_OFFWHITE": ("plaster", 1.0),
    "PPS_MAT_PAINT_WALL_GREEN": ("plaster", 1.0),
    "PPS_MAT_CEILING_MINERAL": ("ceiling", 1.2),
    "PPS_MAT_LAMINATE_COUNTER": ("laminate", 0.8),
    "PPS_MAT_LAMINATE_CARCASS": ("laminate", 0.8),
    "PPS_MAT_SHELF_BOARD": ("wood_light", 0.8),
    "PPS_MAT_TIMBER_FRAME": ("wood_dark", 0.8),
    "PPS_MAT_METAL_BRUSHED": ("brushed", 0.5),
    "PPS_MAT_STEEL_MEDICAL": ("brushed", 0.5),
    "PPS_MAT_METAL_GALVANISED": ("brushed", 0.5),
    "PPS_MAT_LAMINATE_STAINLESS": ("brushed", 0.5),
    "PPS_MAT_PAINT_METAL_WHITE": ("powder", 0.5),
    "PPS_MAT_METAL_POWDER": ("powder", 0.5),
    "PPS_MAT_FABRIC_SEAT": ("fabric", 0.25),
    "PPS_MAT_FABRIC_BELT": ("fabric", 0.25),
    "PPS_MAT_NYLON_NAVY": ("fabric", 0.25),
    "PPS_MAT_CORK": ("cork", 0.4),
    "PPS_MAT_RUBBER": ("rubber", 0.3),
    "PPS_MAT_RUBBER_BLACK": ("rubber", 0.3),
    "PPS_MAT_VINYL_SKIRTING": ("rubber", 0.3),
    "PPS_MAT_KEY_RUBBER": ("rubber", 0.3),
    "PPS_MAT_BOARD_KRAFT": ("kraft", 0.3),
    "PPS_MAT_BOARD_CARTON": ("kraft", 0.3),
    "PPS_MAT_PAPER_KRAFT": ("kraft", 0.3),
}


def read(p):
    b = p.read_bytes()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    bin_off = 20 + jl
    bl = struct.unpack("<I", b[bin_off:bin_off + 4])[0]
    return j, bytearray(b[bin_off + 8:bin_off + 8 + bl])


def write(p, j, binb):
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    binb = bytes(binb) + b"\0" * (-len(binb) % 4)
    total = 12 + 8 + len(js) + 8 + len(binb)
    p.write_bytes(struct.pack("<III", 0x46546C67, 2, total)
                  + struct.pack("<II", len(js), 0x4E4F534A) + js
                  + struct.pack("<II", len(binb), 0x004E4942) + binb)


def process(p, check=False):
    j, binb = read(p)
    todo = [i for i, m in enumerate(j.get("materials", []))
            if m["name"] in TEXTURED and not m.get("extras", {}).get("pps_textured")]
    if not todo:
        return 0
    if check:
        return len(todo)
    j.setdefault("samplers", [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}])
    j.setdefault("images", [])
    j.setdefault("textures", [])
    cache = {}

    def tex(uri):
        if uri not in cache:
            j["images"].append({"uri": uri})
            j["textures"].append({"sampler": 0, "source": len(j["images"]) - 1})
            cache[uri] = len(j["textures"]) - 1
        return cache[uri]

    # which accessors hold each material's UVs (guard against sharing)
    owner = {}
    for mesh in j["meshes"]:
        for prim in mesh["primitives"]:
            a = prim["attributes"].get("TEXCOORD_0")
            if a is not None and "material" in prim:
                owner.setdefault(a, set()).add(prim["material"])
    scaled = set()
    rel = "../" * len(p.relative_to(ROOT / "assets").parts[:-1]) + "textures/"
    for mi in todo:
        m = j["materials"][mi]
        kind, tile = TEXTURED[m["name"]]
        pbr = m["pbrMetallicRoughness"]
        pbr["baseColorFactor"] = [round(min(1.0, c / LINEAR_MEAN), 4) for c in pbr["baseColorFactor"][:3]] + [pbr["baseColorFactor"][3]]
        pbr["baseColorTexture"] = {"index": tex(f"{rel}{kind}_albedo.jpg")}
        m["normalTexture"] = {"index": tex(f"{rel}{kind}_normal.png"), "scale": 1.0}
        m.setdefault("extras", {})["pps_textured"] = True
        for mesh in j["meshes"]:
            for prim in mesh["primitives"]:
                if prim.get("material") != mi:
                    continue
                a = prim["attributes"].get("TEXCOORD_0")
                if a is None or a in scaled:
                    continue
                if len(owner[a]) != 1:
                    raise SystemExit(f"{p.name}: UV accessor {a} shared by several materials")
                acc = j["accessors"][a]
                bv = j["bufferViews"][acc["bufferView"]]
                off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
                uv = np.frombuffer(binb, dtype=np.float32, count=acc["count"] * 2, offset=off)
                if np.abs(uv).max() > 60:
                    raise SystemExit(f"{p.name}: UVs on {m['name']} do not look metric")
                new = (uv / tile).astype(np.float32)
                binb[off:off + new.nbytes] = new.tobytes()
                acc["min"] = new.reshape(-1, 2).min(0).tolist()
                acc["max"] = new.reshape(-1, 2).max(0).tolist()
                scaled.add(a)
    j["extensionsUsed"] = j.get("extensionsUsed", [])
    write(p, j, binb)
    return len(todo)


if __name__ == "__main__":
    check = "--check" in sys.argv
    n = 0
    for p in sorted((ROOT / "assets").rglob("*.glb")):
        k = process(p, check)
        if k:
            print(f"{p.relative_to(ROOT)}: {k} materials {'pending' if check else 'textured'}")
            n += k
    print(f"total {n}")
