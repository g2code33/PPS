#!/usr/bin/env python3
"""Build the PPS furniture collection in Blender — editable .blend sources.

    blender --background --python tools/furniture/build_furniture_blender.py

STATUS: NOT EXECUTED IN THE AUTHORING ENVIRONMENT. Blender is not installed
there and bpy cannot import (missing X11/GL libraries). This script is written,
reviewed and syntax-checked, but has never run. Treat first execution as a
test, and expect to adjust exporter argument names for your Blender version.
It is the authoritative source for .blend files, bevels, smart UVs and the
lightmap UV2 set; the GLB producer in the same folder is what has been tested.

What it does, per asset:
  * reads tools/furniture/furniture_spec.py (the same spec the GLB producer uses,
    so the two cannot diverge)
  * creates one collection per asset, with the BODY and every movable part in its
    own object, parented to an empty at the asset's base-centre origin
  * puts each movable object's ORIGIN ON ITS PIVOT (drawer front centre, hinge
    axis) so a Godot animation is a single translation or rotation
  * applies a small bevel, smart-UV unwraps, then adds a second UV set (UVMap_Lightmap)
  * writes <asset>.blend and <asset>.glb into production_assets/

Blender's coordinate convention: Z up, and the glTF exporter converts to Y up
automatically. Furniture is authored front-facing -Y, which the exporter maps to
front-facing -Z in Godot, matching ASSET_STANDARD.md s2.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/furniture"))
from furniture_spec import ASSETS, MATERIALS          # noqa: E402

BLEND_DIR = ROOT / "production_assets" / "source_files" / "blender" / "furniture"
GLB_DIR = ROOT / "assets"
CATEGORY_DIR = {"FURN": "furn", "SHELF": "shelf", "PROP": "prop"}

BEVEL_WIDTH = 0.0025        # 2.5 mm — reads as a manufactured edge, costs little
BEVEL_SEGMENTS = 2
LIGHTMAP_UV = "UVMap_Lightmap"


# ---------------------------------------------------------------------------
# Scene / material helpers
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def make_materials():
    """One shared Principled BSDF per PPS_MAT_*, so materials are reusable."""
    mats = {}
    for name, (rgb, metallic, roughness) in MATERIALS.items():
        mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "GLASS" in name:
            bsdf.inputs["Alpha"].default_value = 0.30 if "CLEAR" in name else 0.75
            # Blender 4.2+ replaced blend_method with surface_render_method
            if hasattr(mat, "blend_method"):
                mat.blend_method = "BLEND"
            elif hasattr(mat, "surface_render_method"):
                mat.surface_render_method = "BLENDED"
        mats[name] = mat
    return mats


def add_box(collection, name, part, origin, material):
    """A box part as a mesh object, positioned in the asset's local frame."""
    x0, y0, z0 = (part["x0"] - origin[0], part["y0"] - origin[1], part["z0"] - origin[2])
    x1, y1, z1 = (part["x1"] - origin[0], part["y1"] - origin[1], part["z1"] - origin[2])
    verts = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
             (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
             (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def add_prism(collection, name, part, origin, material):
    """A vertical n-gon prism: cylinder or column, always upright."""
    sides = part.get("sides", 10)
    r = part["r"]
    cx = part["cx"] - origin[0]
    cy = part["cy"] - origin[1]
    z0 = part["z0"] - origin[2]
    z1 = part["z1"] - origin[2]
    verts = [(cx + r * math.cos(2 * math.pi * i / sides),
              cy + r * math.sin(2 * math.pi * i / sides), z)
             for z in (z0, z1) for i in range(sides)]
    bottom = tuple(range(sides))
    top = tuple(range(sides, sides * 2))
    faces = [tuple(reversed(bottom)), top]
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + sides, i + sides))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def join_into(collection, parts, name, material, pivot=None):
    """Build every part of one node and join it into a single object."""
    objs = []
    for i, part in enumerate(parts):
        pname = f"{name}_P{i:03d}"
        if part.get("shape") == "prism":
            objs.append(add_prism(collection, pname, part, pivot or (0, 0, 0),
                                  material[part["material"]]))
        else:
            objs.append(add_box(collection, pname, part, pivot or (0, 0, 0),
                                material[part["material"]]))
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    joined.data.name = name
    for o in objs:
        o.select_set(False)
    return joined


def finish_mesh(obj, uv2: bool = True):
    """Bevel, smart UV, optional lightmap UV set, smooth-by-angle."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.005)
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = BEVEL_WIDTH
    mod.segments = BEVEL_SEGMENTS
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(35.0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth(use_auto_smooth=True, auto_smooth_angle=math.radians(35.0)) \
        if hasattr(bpy.ops.object, "shade_smooth_by_angle") else \
        bpy.ops.object.shade_flat()
    if uv2:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.lightmap_pack(PREF_CONTEXT="ALL_FACES", PREF_MARGIN_DIV=0.25)
        for i, layer in enumerate(obj.data.uv_layers):
            if i == 1:
                layer.name = LIGHTMAP_UV
        bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


# ---------------------------------------------------------------------------
# Main build
# ---------------------------------------------------------------------------

def build_asset(asset_id, spec, materials):
    reset_scene()
    scene = bpy.context.scene
    mats = make_materials()

    root = bpy.data.objects.new(f"SM_{asset_id}_ROOT", None)
    root.empty_display_size = 0.15
    scene.collection.objects.link(root)

    origin = spec["origin"]
    for nname, node in spec["nodes"].items():
        coll = bpy.data.collections.new(f"{asset_id}_{nname}")
        scene.collection.children.link(coll)
        pivot = node["pivot"]
        obj = join_into(coll, node["parts"],
                        f"SM_{asset_id}" if nname == "BODY" else f"SM_{asset_id}_{nname}",
                        mats, pivot=pivot if nname != "BODY" else None)
        # world position: node pivot relative to the asset origin
        obj.location = Vector((pivot[0] - origin[0],
                               pivot[1] - origin[1],
                               pivot[2] - origin[2])) if nname != "BODY" else Vector((0, 0, 0))
        obj.parent = root
        obj["part_kind"] = node.get("kind", "static")
        obj["pivot_local"] = list(pivot)
        if node.get("slide_axis"):
            obj["slide_axis"] = node["slide_axis"]
        if node.get("rotate_axis"):
            obj["rotate_axis"] = node["rotate_axis"]
        finish_mesh(obj)

    root.location = (0.0, 0.0, 0.0)
    root["asset_id"] = asset_id
    root["size_m"] = list(spec["size"])
    root["front"] = spec.get("front", "-y")
    root["units"] = "metres"
    root["licence"] = "self-authored"

    BLEND_DIR.mkdir(parents=True, exist_ok=True)
    blend_path = BLEND_DIR / f"{asset_id}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    out_dir = GLB_DIR / CATEGORY_DIR[spec["category"]]
    out_dir.mkdir(parents=True, exist_ok=True)
    glb_path = out_dir / f"{asset_id}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        export_apply=True,              # apply the bevel modifier
        export_yup=True,                # glTF is Y up
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_extras=True,             # carries the custom properties above
        export_cameras=False,
        export_lights=False,
        use_selection=False,
    )
    return blend_path, glb_path


def main():
    with_lights = "--no-previews" not in sys.argv
    total = 0
    for asset_id, spec in ASSETS.items():
        blend, glb = build_asset(asset_id, spec, None)
        total += 1
        print(f"  {asset_id:40} -> {blend.name}  +  {glb.relative_to(ROOT)}")
    print(f"\n{total} assets written.")
    if with_lights:
        print("Preview renders: none. Cameras and Cycles settings are deliberately "
              "not baked into the asset files — render the preview sheet from a "
              "separate scene file so the exports stay clean.")
    print("\nREMINDER: this script has never been executed. Check the exported GLBs "
          "with tools/furniture/verify_furniture.py before use.")


if __name__ == "__main__":
    main()
