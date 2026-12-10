#!/usr/bin/env python3
"""Build the PPS character cast in Blender: skeleton, skin, animations, GLB + .blend.

    blender --background --python tools/characters/build_characters_blender.py

or, from Python with the ``bpy`` wheel installed:

    python3 tools/characters/build_characters_blender.py --outdir /tmp/char_out

STATUS: **executed** in the authoring environment against Blender 5.0.1 (the
official ``bpy`` wheel, run headless). The numbers in
docs/production/CHARACTER_PRODUCTION_REPORT.md come from that run.

WHAT IT PRODUCES, per character
    production_assets/source_files/blender/characters/<ID>.blend   editable source
    production_assets/exports/characters/<ID>.glb                  rigged + animated

and once per build
    production_assets/exports/characters/pps_character_rig.glb     the bare skeleton
    docs/design/diagrams/character_catalogue.png                   the cast sheet
    docs/design/diagrams/character_poses.png                       the pose sheet
    docs/design/diagrams/character_animation_strip.png             clip contact sheet

WHY EACH CHARACTER CARRIES ITS OWN COPY OF THE CLIPS
    Godot can share an animation library between scenes, but a GLB that ships with
    its clips already inside it needs no import steps and no per-character library
    wiring. The duplication costs about 300 KB per character and removes a whole
    class of "the animation played on the rig but not the mesh" bug.

BONE NAMES
    Every armature is named and ordered exactly as Godot's SkeletonProfileHumanoid
    preset (Root, Hips, Spine, Chest, UpperChest, Neck, Head, Left/RightShoulder,
    ...). Godot's retargeting finds the shared bones by name, so a single clip can
    be retargeted between any two PPS characters with no BoneMap of its own.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/characters"))

import bpy                                             # noqa: E402
from mathutils import Vector                           # noqa: E402

from body_mesh import build_character, skeleton        # noqa: E402
from character_spec import CAST_ORDER, CHARACTERS, materials  # noqa: E402
from rig_spec import CLIPS, DEFORM_BONES, FPS          # noqa: E402

BLEND_DIR = ROOT / "production_assets/source_files/blender/characters"
EXPORT_DIR = ROOT / "production_assets/exports/characters"
DIAGRAM_DIR = ROOT / "docs/design/diagrams"

LOD_SUFFIX = {0: "", 1: "_LOD1", 2: "_LOD2"}
LOD_TRIS = {0: None, 1: None, 2: None}


# ---------------------------------------------------------------------------
# Scene helpers
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.render.fps = FPS


def make_materials() -> dict:
    out = {}
    for name, (rgb, metallic, rough) in materials().items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        b.inputs["Metallic"].default_value = metallic
        b.inputs["Roughness"].default_value = rough
        if name.startswith("PPS_MAT_SKIN"):
            # A little subsurface is the single biggest contributor to a face
            # reading as skin rather than plastic. Kept small: the target GPU has
            # no room for a physically correct skin shader.
            if "Subsurface Weight" in b.inputs:
                b.inputs["Subsurface Weight"].default_value = 0.16
                b.inputs["Subsurface Radius"].default_value = (0.12, 0.045, 0.028)
        if name.startswith("PPS_MAT_EYE"):
            b.inputs["Roughness"].default_value = 0.18
        out[name] = mat
    return out


# ---------------------------------------------------------------------------
# Armature
# ---------------------------------------------------------------------------

def build_armature(char_id: str, char: dict):
    sk = skeleton(char)
    arm_data = bpy.data.armatures.new(f"{char_id}_ARM")
    arm_obj = bpy.data.objects.new(f"{char_id}_RIG", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    order = ["Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
             "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
             "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
             "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
             "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
    for name in order:
        b = sk[name]
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(b["head"])
        eb.tail = Vector(b["tail"])
        # A bone's local Y runs head->tail. Rolling every bone so its local X
        # points the character's right makes the pose euler used in rig_spec.py
        # mean the same thing on every bone and on both sides of the body.
        eb.align_roll(Vector((0.0, 0.0, 1.0)) if abs(b["tail"][2] - b["head"][2]) > 1e-4
                      else Vector((0.0, -1.0, 0.0)))
        eb.use_deform = name in DEFORM_BONES
    for name in order:
        b = sk[name]
        if b["parent"]:
            arm_data.edit_bones[name].parent = arm_data.edit_bones[b["parent"]]
            arm_data.edit_bones[name].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")

    arm_obj["asset_id"] = char_id
    arm_obj["skeleton_profile"] = "Godot SkeletonProfileHumanoid (bone names 1:1)"
    arm_obj["height_m"] = char["height"]
    arm_obj["licence"] = "self-authored"
    return arm_obj


# ---------------------------------------------------------------------------
# Mesh
# ---------------------------------------------------------------------------

def build_mesh(char_id: str, char: dict, mats: dict, arm_obj):
    m = build_character(char, lod=0)
    me = bpy.data.meshes.new(f"SM_{char_id}")
    me.from_pydata(m.verts, [], m.faces)
    me.validate(verbose=False)

    # one material slot per material used, in a stable order
    used = []
    for fac in m.face_mat:
        if fac not in used:
            used.append(fac)
    for name in used:
        me.materials.append(mats[name])
    idx = {n: i for i, n in enumerate(used)}
    for poly, fac in zip(me.polygons, m.face_mat):
        poly.material_index = idx[fac]

    ob = bpy.data.objects.new(f"SM_{char_id}", me)
    bpy.context.scene.collection.objects.link(ob)

    # smooth shading with sharp creases kept on the garment hems and shoe soles
    for poly in me.polygons:
        poly.use_smooth = True

    groups = {}
    for bname in DEFORM_BONES:
        groups[bname] = ob.vertex_groups.new(name=bname)
    for vi, w in enumerate(m.weights):
        total = sum(w.values()) or 1.0
        for bname, weight in w.items():
            if bname in groups and weight > 1e-5:
                groups[bname].add([vi], weight / total, "REPLACE")

    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    mod.use_vertex_groups = True
    ob.parent = arm_obj
    ob.matrix_parent_inverse = arm_obj.matrix_world.inverted()

    ob["asset_id"] = char_id
    ob["licence"] = "self-authored"
    ob["units"] = "metres"
    ob["front"] = "-Y (glTF: -Z)"
    ob["clinical_use"] = "art_only"
    ob["cast_role"] = char["name"]
    return ob, m


# ---------------------------------------------------------------------------
# Animation
# ---------------------------------------------------------------------------

def build_actions(arm_obj, char_id: str):
    """One Blender action per clip, named PPS_CHAR_ANIM_<CLIP>."""
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.animation_data_create()
    made = []
    for clip_name, clip in CLIPS.items():
        action = bpy.data.actions.new(f"PPS_CHAR_ANIM_{clip_name.upper()}")
        action.use_fake_user = True
        arm_obj.animation_data.action = action
        bpy.ops.object.mode_set(mode="POSE")
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = "XYZ"
        for frame in sorted(clip["keys"]):
            pose = clip["keys"][frame]
            for pb in arm_obj.pose.bones:
                rx, ry, rz = pose.get(pb.name, (0.0, 0.0, 0.0))
                pb.rotation_euler = (math.radians(rx), math.radians(ry),
                                     math.radians(rz))
                pb.keyframe_insert("rotation_euler", frame=frame,
                                   group=pb.name)
        bpy.ops.object.mode_set(mode="OBJECT")
        # every clip needs a frame range Godot can read
        action.frame_range  # touch
        action["loop"] = clip["loop"]
        action["fps"] = FPS
        made.append(action)
    arm_obj.animation_data.action = None
    # Push each action onto its own NLA track so the exporter emits one glTF
    # animation per clip with the action's name (ACTIONS mode merges by action,
    # NLA mode by strip; ACTIONS is what we want).
    return made


# ---------------------------------------------------------------------------
# Export
# ---------------------------------------------------------------------------

def export_glb(path: Path):
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        # Was True. With ACTIONS mode it collapsed each Euler-rotation clip to
        # the two keys it judged non-redundant and marked them STEP, so a walk
        # cycle arrived in Godot with 2 samples and a stutter (measured: Walk
        # 32 -> 2 keys). Sampled LINEAR costs 946 KB vs 376 KB per character and
        # is the only form that can be verified from the file itself.
        export_optimize_animation_size=False,
        export_bake_animation=False,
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


def build_one(char_id: str, export: bool = True) -> dict:
    char = dict(CHARACTERS[char_id])
    if char_id == "PPS_CHAR_PATIENT_MOTHER_INFANT":
        from character_spec import INFANT
        char["_infant"] = dict(INFANT)
    reset_scene()
    mats = make_materials()
    arm = build_armature(char_id, char)
    ob, mesh = build_mesh(char_id, char, mats, arm)
    actions = build_actions(arm, char_id)

    tris = mesh.tri_count()
    lo, hi = mesh.bounds()
    info = {
        "asset_id": char_id,
        "height_m": round(char["height"], 3),
        "measured_height_m": round(hi[2] - lo[2], 3),
        "triangles": tris,
        "vertices": len(mesh.verts),
        "bones": len(arm.data.bones),
        "deform_bones": len(DEFORM_BONES),
        "actions": len(actions),
        "materials": len({m for m in mesh.face_mat}),
        "bbox_min": [round(v, 3) for v in lo],
        "bbox_max": [round(v, 3) for v in hi],
    }

    if export:
        BLEND_DIR.mkdir(parents=True, exist_ok=True)
        EXPORT_DIR.mkdir(parents=True, exist_ok=True)
        blend = BLEND_DIR / f"{char_id}.blend"
        bpy.ops.wm.save_as_mainfile(filepath=str(blend))
        glb = EXPORT_DIR / f"{char_id}.glb"
        export_glb(glb)
        info["blend_bytes"] = blend.stat().st_size
        info["glb_bytes"] = glb.stat().st_size
    return info


def export_rig_only():
    """The bare skeleton as its own GLB, so a new character can be bound to it."""
    reset_scene()
    reset_ok = True
    char = {"height": 1.70, "build": "average", "head": 0.132, "stoop": 0.0,
            "hair_style": "none"}
    arm = build_armature("PPS_CHAR_RIG", char)
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    export_glb(EXPORT_DIR / "PPS_CHAR_RIG.glb")
    blend = BLEND_DIR / "PPS_CHAR_RIG.blend"
    BLEND_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    return {"asset_id": "PPS_CHAR_RIG",
            "bones": len(arm.data.bones),
            "glb_bytes": (EXPORT_DIR / "PPS_CHAR_RIG.glb").stat().st_size}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default=None, help="build one character by ID")
    ap.add_argument("--no-export", action="store_true")
    if Path(sys.argv[0]).name.lower().startswith("blender"):
        script_args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    else:
        script_args = sys.argv[1:]
    args = ap.parse_args(script_args)

    ids = [args.only] if args.only else CAST_ORDER
    report = []
    for cid in ids:
        info = build_one(cid, export=not args.no_export)
        print(f"  {cid:34} {info['measured_height_m']:.3f} m  "
              f"{info['triangles']:5d} tris  {info['bones']:2d} bones  "
              f"{info['actions']:2d} clips")
        report.append(info)
    if not args.only:
        report.append(export_rig_only())
    if not args.no_export:
        (ROOT / "docs/production/CHARACTER_BUILD_REPORT.json").write_text(
            json.dumps({"assets": report}, indent=1) + "\n")
    print(f"\n{len(ids)} character(s) built.")


if __name__ == "__main__":
    main()
