#!/usr/bin/env python3
"""Render the pharmacy title-screen plate from the shipped GLB assets.

    blender --background --python tools/player/render_menu_backdrop.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "player"))

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import render_player_views as R  # noqa: E402

OUT = ROOT / "assets" / "ui" / "pps_menu_backdrop.png"


def main() -> None:
    R.reset()
    for path in R.GLBS:
        R.import_glb(path)
    R.import_glb(R.CHAR)
    R.setup_world(0.30)
    R.add_lights()

    for obj in bpy.context.scene.objects:
        if obj.name.startswith(("ENV_CEILING", "ENV_SOFFIT", "ENV_SHUTTER")):
            obj.hide_render = True

    armature = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    stand = Vector((6.55, 2.70, 0.0))
    face_target = Vector((6.30, 1.0, 0.0))
    armature.location = stand
    armature.rotation_euler.z = math.atan2(
        face_target.y - stand.y, face_target.x - stand.x
    ) - math.pi / 2.0

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 36
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 900
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = -0.45

    key_data = bpy.data.lights.new("TITLE_KEY", type="AREA")
    key_data.energy = 420.0
    key_data.shape = "DISK"
    key_data.size = 3.0
    key = bpy.data.objects.new("TITLE_KEY", key_data)
    key.location = (7.8, 0.9, 3.0)
    key.rotation_euler = (Vector((6.4, 2.7, 1.0)) - key.location).to_track_quat(
        "-Z", "Y"
    ).to_euler()
    sc.collection.objects.link(key)

    camera = R.add_camera(
        "TITLE_CAMERA",
        (7.45, 0.72, 1.72),
        (5.85, 3.38, 1.02),
        34.0,
    )
    sc.camera = camera
    sc.render.filepath = str(OUT)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
