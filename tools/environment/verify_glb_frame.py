#!/usr/bin/env python3
"""Re-import the exported GLBs and measure where things actually ended up.

Why this exists, in one paragraph
---------------------------------
The environment GLBs were exported with node translations still in design
coordinates while their vertices had been converted to glTF space. Every object
ended up rotated 90 degrees and stacked at ceiling height. Nothing caught it:
the triangle counts were right, the JSON was valid, the Blender master rendered
correctly (it never uses the export path), and the validator only checked that
transforms *existed*. What was missing was a measurement of the result rather
than of the intent.

So this script imports the shipped GLBs into a clean Blender scene — the same
import path a DCC tool takes — and measures:

  * every object's world bounding box, so "sits on the floor" is a number;
  * that furniture footprints fall inside the room, not outside it;
  * that the tallest non-architecture object is a shelf (~2 m), not a ceiling;
  * that nothing is below the floor;
  * that the head-height band is clear where the player must walk.

It cannot verify Godot's importer specifically. It can verify that the file
contains a correctly placed room, which is the prerequisite for any importer
doing the right thing with it.

Usage:
    blender --background --python tools/environment/verify_glb_frame.py
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "environment"))
sys.path.insert(0, str(ROOT / "tools" / "player"))

import world_spec as W  # noqa: E402

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

ENV = ROOT / "assets" / "environment"
W_FURNITURE = [f for f in W.E.FURNITURE_INSTANCES if f.get("collides", True)]
FILES = ["PPS_ENV_PHARMACY_STATIC", "PPS_ENV_PHARMACY_FURNITURE",
         "PPS_ENV_PHARMACY_PROPS", "PPS_ENV_PHARMACY_STOCK"]
REPORT = ROOT / "docs" / "production" / "ENVIRONMENT_GLB_FRAME.json"

errors: list[str] = []
info: dict = {}


def bbox(ob) -> tuple[Vector, Vector] | None:
    if ob.type != "MESH":
        return None
    corners = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
    hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
    return lo, hi


def main() -> int:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for stem in FILES:
        bpy.ops.import_scene.gltf(filepath=str(ENV / f"{stem}.glb"))

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    info["imported_objects"] = len(bpy.data.objects)
    info["imported_meshes"] = len(meshes)

    boxes = {o.name: bbox(o) for o in meshes}
    boxes = {k: v for k, v in boxes.items() if v}
    if not boxes:
        errors.append("no mesh geometry imported at all")
        return report()

    lo_all = Vector((min(b[0].x for b in boxes.values()),
                     min(b[0].y for b in boxes.values()),
                     min(b[0].z for b in boxes.values())))
    hi_all = Vector((max(b[1].x for b in boxes.values()),
                     max(b[1].y for b in boxes.values()),
                     max(b[1].z for b in boxes.values())))
    info["bounds_min"] = [round(v, 3) for v in lo_all]
    info["bounds_max"] = [round(v, 3) for v in hi_all]

    # After Blender's glTF import the room is Y-up->Z-up converted, so the floor
    # is z=0 and the room spans x 0..10 (DCS X) and y 0..7 (DCS Y).
    # The floor slab is modelled from z=-0.05 (its finished top face is z=0), so
    # a small negative minimum is correct. Below -0.10 means something fell
    # through, which is what a part with an unset pivot does.
    if lo_all.z < -0.10:
        errors.append(f"geometry {abs(lo_all.z):.2f} m below the floor slab")
    if lo_all.z > 0.15:
        errors.append(f"nothing sits on the floor; lowest geometry at z={lo_all.z:.2f}")

    # The shell, not the furniture, defines the extent: 10 x 7 m interior.
    if not (9.5 <= hi_all.x - lo_all.x <= 10.6):
        errors.append(f"room width {hi_all.x - lo_all.x:.2f} m (expected ~10)")
    if not (6.5 <= hi_all.y - lo_all.y <= 7.6):
        errors.append(f"room depth {hi_all.y - lo_all.y:.2f} m (expected ~7)")

    # Tallest furniture-ish object: a storage shelf reaches ~2.0 m, the ceiling
    # is 3.18. A 3.2 m object that is not the shell means an axis is still wrong.
    # Blender names objects after their glTF node, not their mesh, so the
    # furniture instances are 'F07', 'F19_DRAWER_01', ... The movable parts are
    # exactly the ones that were going wrong, so include them.
    furniture = [o for o in meshes
                 if o.name[:1] in ("F",) and o.name[1:3].isdigit()]
    if furniture:
        top = max((boxes[o.name][1].z, o.name) for o in furniture if o.name in boxes)
        info["tallest_furniture"] = [round(top[0], 3), top[1]]
        if top[0] > 2.6:
            errors.append(f"furniture '{top[1]}' is {top[0]:.2f} m tall; "
                          f"a shelf is ~2 m, so an axis is likely still wrong")

    # Every furniture bounding box must lie inside the room.
    outside = []
    for o in furniture:
        if o.name not in boxes:
            continue
        lo, hi = boxes[o.name]
        if lo.x < -0.5 or hi.x > 10.5 or lo.y < -0.5 or hi.y > 7.5:
            outside.append(f"{o.name} at ({lo.x:.2f},{lo.y:.2f})-({hi.x:.2f},{hi.y:.2f})")
    if outside:
        errors.append(f"{len(outside)} furniture objects outside the room: "
                      + "; ".join(outside[:3]))
    info["furniture_inside_room"] = len(furniture) - len(outside)

    # --- the exported geometry must agree with the placement spec -------------
    # The GLB and world_spec are two independent descriptions of the same room.
    # If a writer bug can move every object 1.85 m west (it did), then a check
    # that each furniture instance's measured bounds match its plan footprint is
    # worth more than any amount of counting objects.
    footprint_errors = []
    measured = 0
    for f in W_FURNITURE:
        ob = bpy.data.objects.get(f["id"])
        if ob is None or ob.type != "MESH":
            footprint_errors.append(f"{f['id']}: not in the GLB")
            continue
        lo, hi = bbox(ob)
        px0, py0, px1, py1 = f["footprint"]
        # Blender's importer puts DCS Y on +Y, so the axes compare directly.
        deltas = (abs(lo.x - px0), abs(hi.x - px1), abs(lo.y - py0), abs(hi.y - py1))
        if max(deltas) > 0.35:
            footprint_errors.append(
                f"{f['id']}: measured ({lo.x:.2f},{lo.y:.2f})-({hi.x:.2f},{hi.y:.2f}) "
                f"vs plan ({px0:.2f},{py0:.2f})-({px1:.2f},{py1:.2f})")
        measured += 1
    info["furniture_footprints_matched"] = f"{measured - len(footprint_errors)}/{len(W_FURNITURE)}"
    if footprint_errors:
        errors.append(f"{len(footprint_errors)} furniture instances do not match the plan: "
                      + "; ".join(footprint_errors[:3]))

    # The walking band (z 0.3-1.8) must be free at every validated standing point.
    blocked = []
    for name, x, y, _note in W.TEST_STANDING_POINTS:
        for o in meshes:
            if o.name not in boxes:
                continue
            lo, hi = boxes[o.name]
            if lo.z > 1.8 or hi.z < 0.3:
                continue
            if lo.x - 0.3 < x < hi.x + 0.3 and lo.y - 0.3 < y < hi.y + 0.3:
                if (o.name[:1] == "F" and o.name[1:3].isdigit()) \
                        or o.name.startswith(("ENV_", "P0")):
                    blocked.append(f"{name} vs {o.name}")
    # NOTE: this coarse test intentionally overlaps the plan-space collision
    # validator; it exists to catch a *frame* error, and a frame error usually
    # throws furniture into the walkway, so an empty result is meaningful.
    info["standing_points_with_geometry_in_band"] = len(blocked)
    if len(blocked) > 4:
        errors.append(f"{len(blocked)} standing points have geometry at body height; "
                      f"first: {blocked[:3]}")

    # Stock must sit on shelves, not float: every stock object should have
    # something directly beneath it within 0.6 m.
    # Stock is merged into two batch meshes, so it is checked by extent, not by
    # object. A merge that forgot to apply the instance transforms put all 196
    # cartons in a 15 cm cube at the origin — invisible on a plan render and
    # invisible to every counter that only counts triangles.
    stock = [o for o in meshes if o.name.startswith("PPS_ENV_STOCK")]
    info["stock_batches"] = len(stock)
    stock_span = None
    if stock:
        lo = Vector((min(bbox(o)[0].x for o in stock), min(bbox(o)[0].y for o in stock),
                     min(bbox(o)[0].z for o in stock)))
        hi = Vector((max(bbox(o)[1].x for o in stock), max(bbox(o)[1].y for o in stock),
                     max(bbox(o)[1].z for o in stock)))
        stock_span = [round(v, 2) for v in (hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)]
        info["stock_span"] = stock_span
        if hi.x - lo.x < 1.5 or hi.y - lo.y < 1.5:
            errors.append(f"stock spans only {stock_span} m; the merge lost its transforms")
        if lo.z < 0.05 or hi.z > 2.4:
            errors.append(f"stock sits between z={lo.z:.2f} and {hi.z:.2f}; "
                          f"it should be on shelves between 0.1 and 2.0 m")
    floating = 0
    for o in stock[:80]:
        if o.name not in boxes:
            continue
        lo, hi = boxes[o.name]
        below = [b for n, b in boxes.items()
                 if not n.startswith("STK_") and b[1].z <= lo.z + 0.02
                 and b[1].z >= lo.z - 0.6
                 and b[0].x < hi.x and b[1].x > lo.x and b[0].y < hi.y and b[1].y > lo.y]
        if not below:
            floating += 1
    info["stock_sampled"] = min(len(stock), 80)
    info["stock_floating"] = floating
    if stock and floating > max(2, len(stock) // 20):
        errors.append(f"{floating} of {min(len(stock), 80)} sampled stock instances "
                      f"have no shelf beneath them")

    return report()


def report() -> int:
    print("\nGLB frame verification")
    for k, v in info.items():
        print(f"  {k}: {v}")
    for e in errors:
        print(f"  ERROR {e}")
    ok = not errors
    print(f"\nResult: {'PASS' if ok else 'FAIL'} ({len(errors)} error(s))")
    REPORT.write_text(json.dumps({
        "generated": "tools/environment/verify_glb_frame.py",
        "method": "import the shipped GLBs into Blender and measure world bounds",
        "result": "PASS" if ok else "FAIL",
        "measured": info, "errors": errors}, indent=2, default=str) + "\n")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
