#!/usr/bin/env python3
"""Build the PPS architectural shell in Blender and export editable sources + GLB.

RUN WITH BLENDER (not with plain Python):
    blender --background --python tools/architecture/build_shell_blender.py

Produces, for every asset in tools/architecture/shell_spec.py:
    production_assets/source_files/blender/<asset_id>.blend   editable source
    assets/<category>/<asset_id>.glb                          runtime export
    docs/design/diagrams/render_<group>.png                   preview render

It reads the SAME spec file as the pure-Python GLB producer, so the two cannot
diverge. Units are metres, origin placement follows ASSET_STANDARD.md, and every
asset keeps its own collection and its own file — nothing is merged into one mesh.

WHY THIS EXISTS: this script could not be executed in the environment where it was
written (no Blender executable obtainable). It is written defensively and reviewed,
but it has NOT been run. Treat the pure-Python GLBs in assets/ as the verified
artefacts until this script has been executed on the owner's machine and its output
compared against them.
"""

import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

# --- locate the spec -------------------------------------------------------
_HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(_HERE))
from shell_spec import ASSETS, MATERIALS, CEILING_Z  # noqa: E402

ROOT = _HERE.parents[1]
BLEND_DIR = ROOT / "production_assets" / "source_files" / "blender"
ASSET_DIR = ROOT / "assets"
RENDER_DIR = ROOT / "docs" / "design" / "diagrams"
CATEGORY_DIR = {"ARCH": "architecture", "FLOOR": "floor", "DOOR": "doors"}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def get_material(name):
    """Create (or fetch) a Principled BSDF material matching ASSET_STANDARD."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    base, metal, rough = MATERIALS[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (base[0], base[1], base[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if "Glass" in name:
        # glazing is alpha, not transmission, for HD 520 performance
        bsdf.inputs["Alpha"].default_value = 0.25 if "CLEAR" in name else 0.75
        # Blender 4.2+ replaced blend_method with surface_render_method; support both
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        elif hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
    mat.diffuse_color = (base[0], base[1], base[2], 1.0)
    return mat


def box_mesh(name, p, origin):
    """Create a beveled box mesh from a spec part, offset by the asset origin."""
    x0, y0, z0 = (p["x0"] - origin[0], p["y0"] - origin[1], p["z0"] - origin[2])
    x1, y1, z1 = (p["x1"] - origin[0], p["y1"] - origin[1], p["z1"] - origin[2])
    cx, cy, cz = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    sx, sy, sz = (x1 - x0, y1 - y0, z1 - z0)

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        v.co.x += cx
        v.co.y += cy
        v.co.z += cz
    # bevel: the single highest-value realism operation on hard-surface furniture
    smallest = min(sx, sy, sz)
    if smallest > 0.02:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(0.004, smallest * 0.1),
                        segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(get_material(p["material"]))
    return obj


def smart_uv(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def smart_uv2(obj):
    """Lightmap UVs for anything that will receive baked lighting."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    try:
        bpy.ops.uv.lightmap_pack(PREF_CONTEXT="ALL_OBJECTS", PREF_MARGIN_DIV=0.2)
    except Exception:
        bpy.ops.uv.pack_islands(margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def build_asset(asset_id, spec):
    clear_scene()
    origin = spec["origin"]
    coll = bpy.data.collections.new(spec["collection"])
    bpy.context.scene.collection.children.link(coll)
    bpy.context.view_layer.active_layer_collection = \
        bpy.context.view_layer.layer_collection.children[spec["collection"]]

    objs = []
    for i, part in enumerate(spec["parts"]):
        role = part.get("role", "solid")
        name = f"SM_{asset_id}" if i == 0 else f"SM_{asset_id}_{role}{i:02d}"
        objs.append(box_mesh(name, part, origin))

    # join into one mesh per asset (one material slot set, one draw group)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = f"SM_{asset_id}"
    obj.data.name = f"SM_{asset_id}"

    smart_uv(obj)
    if spec["category"] in ("ARCH", "FLOOR", "DOOR"):
        smart_uv2(obj)

    # provenance, mirrored into the file so the register and the asset agree
    obj["asset_id"] = asset_id
    obj["licence"] = "self-authored"
    obj["source_url"] = "https://github.com/g2code33/PPS"
    obj["creator"] = "PPS"
    obj["category"] = spec["category"]
    obj["units"] = "metres"

    # collision proxy: a simple box, NOT a trimesh of the visual mesh
    if spec["category"] in ("ARCH", "FLOOR", "DOOR") and asset_id not in (
            "PPS_ENV_WINDOW_GLAZING", "PPS_ENV_WINDOW_WAITING", "PPS_ENV_SHUTTER"):
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        proxy = bpy.context.active_object
        proxy.name = f"UCX_{asset_id}"
        bbox = [obj.matrix_world @ Vector(cn) for cn in obj.bound_box]
        lo = Vector((min(v.x for v in bbox), min(v.y for v in bbox), min(v.z for v in bbox)))
        hi = Vector((max(v.x for v in bbox), max(v.y for v in bbox), max(v.z for v in bbox)))
        proxy.location = (lo + hi) / 2
        proxy.scale = ((hi - lo) / 2)
        proxy.display_type = "WIRE"
        proxy.hide_render = True
        proxy.data.materials.append(get_material("PPS_MAT_PLASTIC_WHITE"))

    return obj


def export_glb(asset_id, spec):
    out_dir = ASSET_DIR / CATEGORY_DIR[spec["category"]]
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / f"{asset_id}.glb"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(out),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_extras=True,
        export_draco_mesh_compression_enable=False,
    )
    return out


def save_blend(asset_id):
    BLEND_DIR.mkdir(parents=True, exist_ok=True)
    path = BLEND_DIR / f"{asset_id}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    return path


def setup_preview_lighting():
    """A neutral three-point-ish setup only for the preview renders."""
    bpy.ops.object.light_add(type="AREA", location=(6, -6, 6))
    key = bpy.context.active_object
    key.data.energy = 2500
    key.data.size = 6
    key.rotation_euler = (0.9, 0.0, 0.7)

    bpy.ops.object.light_add(type="AREA", location=(-4, 5, 4))
    fill = bpy.context.active_object
    fill.data.energy = 900
    fill.data.size = 8
    fill.rotation_euler = (1.0, 0.0, -2.4)

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.60, 0.66, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    bpy.context.scene.world = world


def render_preview(name, cam_loc, cam_target, out_path, res=(1280, 720)):
    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.active_object
    direction = Vector(cam_target) - Vector(cam_loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 24
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.film_transparent = False
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    return out_path


def main():
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    built = 0
    for asset_id, spec in ASSETS.items():
        build_asset(asset_id, spec)
        blend = save_blend(asset_id)
        glb = export_glb(asset_id, spec)
        built += 1
        print(f"  built {asset_id}: {blend.name}, {glb.name}")

    # ---- assembled shell preview -----------------------------------------
    # Rebuild every asset at its DCS position into one scene, for a visual check.
    clear_scene()
    for asset_id, spec in ASSETS.items():
        origin = spec["origin"]
        for i, part in enumerate(spec["parts"]):
            box_mesh(f"{asset_id}_{i}", part, (0.0, 0.0, 0.0))
    setup_preview_lighting()

    render_preview("overview", (14.5, -9.0, 6.5), (5.0, 3.5, 1.2),
                   RENDER_DIR / "render_shell_overview.png")
    render_preview("interior", (5.2, 2.2, 1.62), (5.2, 5.5, 1.5),
                   RENDER_DIR / "render_shell_interior.png")
    print(f"\n{built} assets built; previews in {RENDER_DIR}")


if __name__ == "__main__":
    main()
