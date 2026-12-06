#!/usr/bin/env python3
"""Render the environment preview set from the master .blend.

    python tools/environment/render_environment.py [--views all|overview,entrance,...]
                                                   [--samples 48] [--scale 1.0]

Writes PNGs to docs/design/diagrams/environment/. These are the "preview
screenshots" deliverable: real Cycles renders of the assembled scene, at the
eye heights a player will actually use (1.62 m standing, 1.20 m seated).

They are also a lighting check. The brief asks for believable pharmacy lighting
with no excessive glow, and the honest way to check that is to render from
inside the room and look — the numbers in a light list cannot tell you whether
the counter is readable.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "environment"))
import environment_spec as E                                        # noqa: E402

#: Views that need the ceiling hidden to see into the room.
CUTAWAY = {"overview", "overview_ne"}
HIDE_FOR_CUTAWAY = ("ENV_CEILING", "ENV_SOFFIT", "ENV_SHUTTER")

BLEND = ROOT / "production_assets/source_files/blender/environment/PPS_ENV_PHARMACY_MASTER.blend"
OUT = ROOT / "docs" / "design" / "diagrams" / "environment"

#: name -> (camera object, resolution, samples, note)
VIEWS = {
    "overview":   ("CAM_OVERVIEW", (1400, 800), 64, "the whole room, cut-away"),
    "overview_ne": ("CAM_OVERVIEW_NE", (1400, 800), 64, "from the north-east, cut-away"),
    "entrance":   ("CAM_ENTRANCE", (1280, 720), 96, "standing at the door"),
    "counter":    ("CAM_COUNTER", (1280, 720), 96, "the queue, eye height"),
    "otc":        ("CAM_OTC", (1280, 720), 96, "browsing the OTC shelves"),
    "clinical":   ("CAM_CLINICAL", (1280, 720), 96, "inside the consultation room"),
    "staff":      ("CAM_STAFF", (1280, 720), 96, "staff aisle towards the workstation"),
    "seated":     ("CAM_SEATED", (1280, 720), 96, "seated patient at the counter"),
}


def extra_cameras():
    """Two cameras the master file does not need but the review does."""
    def add(name, loc, tgt, lens):
        if name in bpy.data.objects:
            return bpy.data.objects[name]
        data = bpy.data.cameras.new(name)
        data.lens = lens
        ob = bpy.data.objects.new(name, data)
        ob.location = loc
        ob.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(ob)
        return ob
    # the overview cameras sit above the ceiling slab, so the roof is cut away
    # for those views and only those views (see CUTAWAY)
    # seated eye height, oblique along the counter face rather than square-on:
    # square-on at 55 mm framed nothing but the counter front
    add("CAM_SEATED", (4.10, 2.05, 1.22), (6.85, 3.95, 1.05), 32)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--views", default="all")
    ap.add_argument("--samples", type=int, default=0)
    ap.add_argument("--scale", type=float, default=1.0)
    args = ap.parse_args()

    bpy.ops.wm.open_mainfile(filepath=str(BLEND))
    extra_cameras()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.transparent_max_bounces = 2
    sc.render.image_settings.file_format = "PNG"
    sc.render.film_transparent = False

    names = list(VIEWS) if args.views == "all" else args.views.split(",")
    OUT.mkdir(parents=True, exist_ok=True)
    for name in names:
        cam_name, res, samples, note = VIEWS[name]
        cam = bpy.data.objects.get(cam_name)
        if cam is None:
            print(f"  ! {name}: no camera {cam_name}")
            continue
        cut = name in CUTAWAY
        for obname in HIDE_FOR_CUTAWAY:
            ob = bpy.data.objects.get(obname)
            if ob:
                ob.hide_render = cut
        sc.camera = cam
        sc.render.resolution_x = int(res[0] * args.scale)
        sc.render.resolution_y = int(res[1] * args.scale)
        sc.cycles.samples = args.samples or samples
        sc.render.filepath = str(OUT / f"env_{name}.png")
        bpy.ops.render.render(write_still=True)
        print(f"  rendered {name} -> {sc.render.filepath}")


if __name__ == "__main__":
    main()
