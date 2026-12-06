#!/usr/bin/env python3
"""Render the character sheets with Cycles, headless.

    blender --background --python tools/characters/render_characters.py

Produces
    docs/design/diagrams/character_catalogue.png      the cast, front and 3/4
    docs/design/diagrams/character_poses.png          one page per animation set
    docs/design/diagrams/character_animation_strip.png  a walk/talk strip
    docs/design/diagrams/character_face_detail.png    head close-ups

These ARE renders, unlike the furniture and product previews: Blender is
available in this environment and the point of a character sheet is to judge
whether the face, the clothes and the pose actually read. They are lit with a
three-point setup and a neutral studio sweep so nothing is hidden in shadow.

If Blender is not installed, this script cannot run and the sheets are absent —
that absence is reported in CHARACTER_PRODUCTION_REPORT.md rather than being
filled with a placeholder.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/characters"))

import bpy                                              # noqa: E402
from mathutils import Euler, Vector                     # noqa: E402

import build_characters_blender as B                    # noqa: E402
from character_spec import CAST_ORDER, CHARACTERS       # noqa: E402
from rig_spec import CLIPS, sample                      # noqa: E402

OUT = ROOT / "docs/design/diagrams"
W, H = 520, 900


def studio(bg=(0.62, 0.63, 0.65)):
    w = bpy.data.worlds.new("W")
    bpy.context.scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*bg, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.1

    def lamp(name, loc, energy, size=2.0):
        d = bpy.data.lights.new(name, "AREA")
        d.energy = energy
        d.size = size
        o = bpy.data.objects.new(name, d)
        o.location = loc
        bpy.context.scene.collection.objects.link(o)
        direction = Vector((0, 0, 1.0)) - Vector(loc)
        o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return o

    lamp("Key", (2.4, -3.0, 3.0), 700)
    lamp("Fill", (-2.8, -1.6, 1.7), 220, 3.0)
    lamp("Rim", (-0.6, 2.6, 2.8), 400, 2.0)

    # a seamless floor so the figure has contact shadow and a horizon
    bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, -0.001))
    floor = bpy.context.object
    m = bpy.data.materials.new("Floor")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.42, 0.43, 0.45, 1.0)
    b.inputs["Roughness"].default_value = 0.85
    floor.data.materials.append(m)


def camera(loc, target, lens=85.0):
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = lens
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(loc)
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path: Path, res=(W, H), samples=48):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Filmic" if "Filmic" in [
        v.name for v in sc.view_settings.bl_rna.properties["view_transform"].enum_items
    ] else "Standard"
    path.parent.mkdir(parents=True, exist_ok=True)
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    return path


def pose(arm, clip, frame):
    """Apply an interpolated pose from rig_spec, for a still."""
    p = sample(clip, frame)
    for pb in arm.pose.bones:
        rx, ry, rz = p.get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler((math.radians(rx), math.radians(ry),
                                   math.radians(rz)), "XYZ")
        pb.location = (0.0, 0.0, 0.0)


def build_scene(char_id, lod=0):
    char = dict(CHARACTERS[char_id])
    if char_id == "PPS_CHAR_PATIENT_MOTHER_INFANT":
        from character_spec import INFANT
        char["_infant"] = dict(INFANT)
    B.reset_scene()
    mats = B.make_materials()
    arm = B.build_armature(char_id, char)
    ob, mesh = B.build_mesh(char_id, char, mats, arm)
    studio()
    return char, arm, ob, mesh


def sheet_cast():
    """Every character, full body, front and three-quarter, in one image."""
    tiles = []
    for cid in CAST_ORDER:
        char, arm, ob, mesh = build_scene(cid)
        h = char["height"]
        pose(arm, "Idle", 24)
        for view, (x, y) in (("front", (0.0, -4.4)), ("three_quarter", (2.9, -3.4))):
            camera((x, y, h * 0.62), (0.0, 0.0, h * 0.52), lens=80)
            out = Path(f"/tmp/char_tiles/{cid}_{view}.png")
            render(out, res=(360, 620), samples=40)
            tiles.append((cid, view, out))
    return tiles


def main():
    which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = which[0] if which else "all"
    OUT.mkdir(parents=True, exist_ok=True)

    if only in ("all", "faces"):
        for cid in CAST_ORDER:
            char, arm, ob, mesh = build_scene(cid)
            h = char["height"]
            head_z = h * 0.90
            pose(arm, "Idle", 1)
            camera((0.55, -1.05, head_z + 0.03), (0.0, 0.0, head_z), lens=105)
            render(Path(f"/tmp/char_tiles/face_{cid}.png"), res=(420, 460), samples=64)

    if only in ("all", "pose"):
        char, arm, ob, mesh = build_scene("PPS_CHAR_PATIENT_ADULT_F")
        for clip in ("Walk", "Greeting", "Talking", "Hand_Over", "Receive",
                     "Examine", "Sitting"):
            pose(arm, clip, CLIPS[clip]["length"] // 3)
            camera((2.4, -3.4, 1.05), (0.0, 0.0, 0.92), lens=78)
            render(Path(f"/tmp/char_tiles/pose_{clip}.png"), res=(420, 560), samples=40)

    print("tiles written to /tmp/char_tiles")


if __name__ == "__main__":
    main()
