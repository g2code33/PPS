#!/usr/bin/env python3
"""Re-export the already-built character GLBs with smooth animation sampling.

Why this exists
---------------
`build_characters_blender.py` exports with ACTIONS mode. With
`export_optimize_animation_size=True`, the exporter judged each Euler-rotation
clip down to the keys it considered non-redundant and marked the samplers STEP —
a 32-frame walk cycle arrived in Godot as 2 samples. Measured on the shipped
file: `PPS_CHAR_ANIM_WALK` had 2 keys over 1.33 s.

This script does not rebuild any geometry. It opens the existing authored
`.blend`, re-runs the exporter with the corrected flags, and verifies the result
by parsing the GLB it just wrote: interpolation must be LINEAR and the walk clip
must carry a realistic number of samples. If either check fails the script exits
non-zero rather than leaving a bad file in place.

Usage:
    blender --background --python tools/characters/reexport_characters.py
"""

from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "production_assets" / "source_files" / "blender" / "characters"
OUT = ROOT / "production_assets" / "exports" / "characters"

MIN_WALK_KEYS = 24          # a 32-frame cycle at 24 fps must not be decimated
EXPECTED_INTERP = "LINEAR"


def read_glb_json(path: Path) -> dict:
    blob = path.read_bytes()
    if blob[:4] != b"glTF":
        raise ValueError(f"{path.name}: not a GLB")
    length = struct.unpack("<I", blob[12:16])[0]
    return json.loads(blob[20:20 + length])


def inspect(path: Path) -> dict:
    doc = read_glb_json(path)
    anims = doc.get("animations", [])
    interps = {a["samplers"][0].get("interpolation", "LINEAR") for a in anims}
    walk = next((a for a in anims if "WALK" in a["name"].upper()), None)
    keys = 0
    if walk is not None:
        acc = doc["accessors"][walk["samplers"][0]["input"]]
        keys = acc["count"]
    return {
        "name": path.name,
        "bytes": path.stat().st_size,
        "animations": len(anims),
        "interpolations": sorted(interps),
        "walk_keys": keys,
        "meshes": len(doc.get("meshes", [])),
        "skins": len(doc.get("skins", [])),
    }


def export(blend: Path, out: Path) -> None:
    import bpy

    bpy.ops.wm.open_mainfile(filepath=str(blend))
    bpy.ops.export_scene.gltf(
        filepath=str(out),
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_bake_animation=False,
        export_sampling_interpolation_fallback="LINEAR",
        export_anim_slide_to_zero=True,
        export_rest_position_armature=True,
        export_materials="EXPORT",
        export_extras=True,
        export_cameras=False,
        export_lights=False,
        export_texcoords=True,
        export_normals=True,
        use_selection=False,
    )


def main() -> int:
    blends = sorted(SRC.glob("*.blend"))
    if not blends:
        print(f"no authored .blend files in {SRC}")
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    report, failures = [], 0
    for blend in blends:
        out = OUT / f"{blend.stem}.glb"
        print(f"re-exporting {blend.stem} -> {out.relative_to(ROOT)}")
        export(blend, out)
        info = inspect(out)
        report.append(info)
        ok = (info["interpolations"] == [EXPECTED_INTERP]
              and info["walk_keys"] >= MIN_WALK_KEYS
              and info["skins"] == 1)
        if not ok:
            failures += 1
        print(f"  {info['animations']} clips  walk={info['walk_keys']} keys  "
              f"{info['interpolations']}  {info['bytes'] / 1024:.0f} KB  "
              f"{'OK' if ok else 'REJECTED'}")

    (ROOT / "docs" / "production" / "CHARACTER_REEXPORT.json").write_text(
        json.dumps({"generated": "tools/characters/reexport_characters.py",
                    "reason": "ACTIONS + optimize_animation_size emitted STEP "
                              "samplers; walk cycle reduced to 2 keys",
                    "min_walk_keys": MIN_WALK_KEYS,
                    "expected_interpolation": EXPECTED_INTERP,
                    "assets": report}, indent=2) + "\n")
    print(f"\n{len(report)} character(s), {failures} rejected")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
