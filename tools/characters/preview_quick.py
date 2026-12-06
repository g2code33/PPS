#!/usr/bin/env python3
"""Fast single-view previews used while iterating on the face and silhouette.

    blender --background --python tools/characters/preview_quick.py -- <char_id> <out.png> [subsurf]

Not part of the deliverable pipeline; the sheets in render_characters.py are.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/characters"))

import bpy
from mathutils import Vector

import build_characters_blender as B
import character_spec
from character_spec import CHARACTERS, INFANT


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    cid = args[0] if args else "PPS_CHAR_PHARMACIST"
    out = Path(args[1]) if len(args) > 1 else Path("/tmp/q.png")
    subsurf = len(args) > 2 and args[2] in ("1", "body", "mid")
    char = dict(CHARACTERS[cid])
    if cid.endswith("MOTHER_INFANT"):
        char["_infant"] = dict(INFANT)
    # refresh modules so a long-lived Blender session never previews stale code
    import importlib
    import body_mesh, rig_spec
    for mod in (character_spec, body_mesh, rig_spec):
        importlib.reload(mod)
    B.build_character = body_mesh.build_character
    B.reset_scene()
    mats = B.make_materials()
    arm = B.build_armature(cid, char)
    ob, mesh = B.build_mesh(cid, char, mats, arm)
    # Subdivision is ON by default for previews: judging a face on faceted
    # polygons tells you about the polygons, not about the face.
    m = ob.modifiers.new("Sub", "SUBSURF")
    m.levels = 1 if subsurf else 0
    m.render_levels = 1

    w = bpy.data.worlds.new("W")
    bpy.context.scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.56, 0.58, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    for name, loc, e in (("K", (2.0, -2.6, 2.4), 500), ("F", (-2.4, -2.0, 1.6), 180),
                         ("R", (-0.4, 2.2, 2.4), 300)):
        d = bpy.data.lights.new(name, "AREA")
        d.energy = e
        d.size = 2.0
        o = bpy.data.objects.new(name, d)
        o.location = loc
        bpy.context.scene.collection.objects.link(o)
        o.rotation_euler = (Vector((0, 0, 1.2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    h = char["height"]
    cam_data = bpy.data.cameras.new("C")
    cam_data.lens = 85
    cam = bpy.data.objects.new("C", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    if len(args) > 2 and args[2] == "mid":
        cam.location = (0.35, -1.35, h * 0.62)
        target = Vector((0, 0, h * 0.56))
        res = (700, 620)
    elif len(args) > 2 and args[2] == "body":
        cam.location = (0.0, -4.2, h * 0.55)
        target = Vector((0, 0, h * 0.52))
        res = (380, 780)
    else:
        cam.location = (0.18, -0.78, h * 0.928)
        target = Vector((0, 0, h * 0.912))
        res = (760, 820)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    print("wrote", out)


if __name__ == "__main__":
    main()
