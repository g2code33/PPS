#!/usr/bin/env python3
"""Render the player's eye-level views from the exported GLBs.

Why this exists
---------------
No Godot binary is reachable here, so the first-person and third-person camera
setups cannot be seen through the engine. But the two things that decide whether
a camera setup is *right* — what the eye sees at 1.62 m, and whether the
third-person boom keeps a character readable in a 3.2 m room — depend only on
the geometry and the camera transform. Both are renderable from the same GLBs
that Godot will import, using the same camera numbers that
`tools/player/world_spec.py` writes into the scene.

That is not a substitute for running the game. It is a way of not shipping a
camera nobody has ever looked through.

Outputs to docs/design/diagrams/player/:
  fp_entrance.png          first person, standing at the shopfront
  fp_counter.png           first person, at the counter
  tp_behind.png            third person, default boom, player at the counter
  tp_wall.png              third person, back to the wall (boom must shorten)
  tp_aisle.png             third person in the 1.1 m staff aisle (tightest boom)

Usage:
    blender --background --python tools/player/render_player_views.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "player"))

import world_spec as W  # noqa: E402

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = ROOT / "docs" / "design" / "diagrams" / "player"
ENV = ROOT / "assets" / "environment"
CHAR = ROOT / "production_assets" / "exports" / "characters" / "PPS_CHAR_PATIENT_ADULT_M.glb"

GLBS = [
    ENV / "PPS_ENV_PHARMACY_STATIC.glb",
    ENV / "PPS_ENV_PHARMACY_FURNITURE.glb",
    ENV / "PPS_ENV_PHARMACY_PROPS.glb",
    ENV / "PPS_ENV_PHARMACY_STOCK.glb",
]

#: name -> (DCS standing position, DCS look target, perspective, boom)
VIEWS = {
    "fp_entrance": ((5.40, 1.35), (7.20, 4.20), "fp", 0.0),
    "fp_counter": ((5.60, 3.00), (5.60, 4.60), "fp", 0.0),
    "tp_behind": ((5.60, 2.90), (5.60, 4.60), "tp", W.CAMERA["tp_distance"]),
    "tp_wall": ((7.20, 0.60), (7.20, 3.20), "tp", W.CAMERA["tp_distance"]),
    "tp_aisle": ((8.30, 4.70), (5.60, 4.70), "tp", W.CAMERA["tp_distance"]),
}

RES = (1100, 620)
SAMPLES = 40


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_glb(path: Path):
    bpy.ops.import_scene.gltf(filepath=str(path))


def setup_world(strength=0.55):
    world = bpy.data.worlds.new("W")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.62, 0.66, 0.70, 1.0)
    bg.inputs[1].default_value = strength


def add_lights():
    """One sun through the glazing, matching the master scene's single caster."""
    data = bpy.data.lights.new("SUN", type="SUN")
    data.energy = 1.4
    data.angle = math.radians(6)
    data.color = (1.0, 0.97, 0.92)
    ob = bpy.data.objects.new("SUN", data)
    ob.rotation_euler = (math.radians(52), 0, math.radians(35))
    bpy.context.scene.collection.objects.link(ob)

    for name, dcs, energy in (("Ceil_1", (4.6, 2.0, 3.1), 60.0),
                              ("Ceil_2", (6.5, 2.0, 3.1), 60.0),
                              ("Ceil_3", (5.0, 5.6, 3.1), 50.0)):
        ld = bpy.data.lights.new(name, type="POINT")
        ld.energy = energy
        ld.color = (1.0, 0.98, 0.95)
        lo = bpy.data.objects.new(name, ld)
        lo.location = (dcs[0], dcs[1], dcs[2])
        bpy.context.scene.collection.objects.link(lo)


def add_camera(name, loc, target, lens):
    data = bpy.data.cameras.new(name)
    data.lens = lens
    data.clip_start = 0.03
    ob = bpy.data.objects.new(name, data)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)
    return ob


def boom_camera(loc, target, boom, lens, margin=None):
    """Third-person camera with the rig's collision probe.

    CameraRig._resolve_boom shortens the boom when anything is between the pivot
    and the wanted eye position. The first version of this renderer skipped that
    step, and the tp_wall view duly put the camera on the far side of the
    shopfront glazing, looking at the room through frosted glass — a picture of
    the bug the probe exists to prevent, not of the rig. So cast the ray.
    """
    tgt = Vector(target)
    eye = Vector(loc)
    forward = (tgt - eye).normalized()
    want = eye - forward * boom
    margin = 0.20 if margin is None else margin
    hit, point = scene_ray(eye, want - eye)
    if hit:
        # stop `margin` short of the surface, as the rig does
        travelled = (point - eye).length - margin
        if travelled < boom:
            want = eye + (want - eye).normalized() * max(travelled, 0.0)
    return want, tgt


def scene_ray(origin, direction):
    """Closest *room* hit along a ray, in Blender's frame. (hit, point).

    The character is skipped: the boom starts at the pivot, which is inside the
    character's own torso, so an unfiltered ray hits the player immediately and
    shortens the boom to zero (a black frame).
    """
    origin = Vector(origin)
    direction = Vector(direction)
    remaining = direction.length
    step = direction.normalized()
    pos = origin.copy()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for _ in range(8):
        hit, loc, _n, _i, obj, _m = bpy.context.scene.ray_cast(
            depsgraph, pos, step, distance=remaining)
        if not hit:
            return False, pos
        if not is_character(obj):
            return True, Vector(loc)
        # step just past the character surface and keep looking
        travelled = (Vector(loc) - pos).length + 0.01
        remaining -= travelled
        if remaining <= 0.0:
            return False, pos
        pos = pos + step * travelled
    return False, pos


def is_character(obj):
    """True for anything belonging to the character (skipped by the probe).

    Matches by ancestor rather than by name: the imported character is an
    armature with mesh children, and the children do not all carry the root
    name. Name matching alone let the torso through and the boom collapsed.
    """
    node = obj
    for _ in range(16):
        if node is None:
            return False
        if node.name.startswith(("PPS_CHAR", "PLAYER", "Armature")):
            return True
        node = node.parent
    return False


def main():
    # Optional positional args name views to render, so one frame can be
    # re-rendered without paying for the whole set.
    only = [a for a in sys.argv[1:] if not a.startswith("-")]
    OUT.mkdir(parents=True, exist_ok=True)
    reset()
    for g in GLBS:
        import_glb(g)
    import_glb(CHAR)

    setup_world()
    add_lights()

    # the character stands where the player stands, facing the view direction
    char = next(o for o in bpy.data.objects if o.name.startswith("PPS_CHAR_"))
    rig_objs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    root = rig_objs[0] if rig_objs else char

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.render.resolution_x, sc.render.resolution_y = RES
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = -1.2
    # the ceiling is not modelled in these views, but the soffit can occlude
    for o in bpy.data.objects:
        if o.name.startswith(("ENV_CEILING", "ENV_SOFFIT", "ENV_SHUTTER")):
            o.hide_render = True

    for name, (dcs_stand, dcs_target, mode, boom) in VIEWS.items():
        if only and name not in only:
            continue
        # The GLBs place everything in what is already Blender's frame after a
        # Y-up glTF import: DCS (x, y, z) -> Blender (x, y, z) with y = DCS y and
        # z = height. So a DCS point needs no rotation here.
        #
        # The first version converted to Godot space and then applied a second
        # Y-up->Z-up rotation, which is the coordinate equivalent of converting
        # celsius to fahrenheit twice: the camera ended up near the ceiling
        # behind the shopfront glazing, photographing the fascia.
        def b(x: float, y: float, height: float) -> Vector:
            return Vector((x, y, height))

        sp = Vector((dcs_stand[0], dcs_stand[1], 0.0))
        tp = Vector((dcs_target[0], dcs_target[1], 0.0))
        eye_gltf = sp + Vector((0.0, 0.0, W.PLAYER["eye_height"]))
        pivot = sp + Vector((0.0, 0.0, W.PLAYER["tp_pivot_height"]))
        tgt = tp + Vector((0.0, 0.0, 1.05))

        # stand the character on the spot, facing the target
        face = math.atan2(tp.y - sp.y, tp.x - sp.x) - math.pi / 2.0
        if root is not None:
            root.location = Vector((sp.x, sp.y, 0.0))
            root.rotation_euler = (root.rotation_euler.x, root.rotation_euler.z, face)
        # the first-person body is not visible to its own camera
        for o in bpy.data.objects:
            if o.name.startswith(("PPS_CHAR_", "SM_PPS_CHAR_")):
                o.hide_render = (mode == "fp")

        if mode == "fp":
            # 18 mm on a 36 mm sensor is ~90 degrees horizontal, close to the
            # 75 degree vertical FOV the rig uses at 16:9.
            cam = add_camera(f"CAM_{name}", eye_gltf, tgt, 18.0)
        else:
            # The rig orbits a pivot pushed shoulder_offset to the player's left,
            # which is what keeps the head off the centre line. Rendering from the
            # bare pivot put the back of the tête in the middle of the frame.
            fwd2 = Vector((tgt.x - pivot.x, tgt.y - pivot.y, 0.0))
            side = Vector((fwd2.y, -fwd2.x, 0.0))
            if side.length > 1e-6:
                side = side.normalized() * W.CAMERA["shoulder_offset"]
            cam_loc, cam_tgt = boom_camera(pivot + side, tgt, boom, 0.0)
            cam = add_camera(f"CAM_{name}", cam_loc, cam_tgt, 22.0)

        sc.camera = cam
        sc.render.filepath = str(OUT / f"{name}.png")
        bpy.ops.render.render(write_still=True)
        print(f"  rendered {name} ({mode}) -> {sc.render.filepath}")
        bpy.data.objects.remove(cam, do_unlink=True)

    print(f"\nwrote player views to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
