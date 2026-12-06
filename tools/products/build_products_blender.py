#!/usr/bin/env python3
"""Build the PPS medicines + clinical equipment collection in Blender.

    blender --background --python tools/products/build_products_blender.py

STATUS: NEVER EXECUTED. Blender is not installed in the authoring environment
and ``import bpy`` fails there (no X11/GL libraries), so this script is written,
reviewed and syntax-checked but has never run. Treat the first execution as a
test and expect to adjust exporter argument names for your Blender version.
It is the authoritative source for the editable ``.blend`` files, the bevels,
the smart UV unwrap and the lightmap UV2 set. The tested, reproducible GLB
producer is ``tools/products/build_products_glb.py``; both read the same
``product_spec.py``, so their geometry cannot diverge.

What it does, per asset:
  * reads tools/products/product_spec.py
  * creates one collection per asset, with the BODY and every movable part as
    its own object, parented to an empty at the asset's base-centre origin
  * puts each movable object's ORIGIN ON ITS PIVOT (thread axis, hinge line,
    slide start) and records part_kind / slide_axis / rotate_axis as custom
    properties, so a Godot animation is one translation or one rotation
  * splits materials per face, so a carton keeps its board, brand band and blank
    data panel as three material slots on one object
  * applies a small bevel (2 mm products, 1 mm packaging), smart-UV unwraps,
    then adds a second UV set (UVMap_Lightmap)
  * writes <asset>.blend into production_assets/source_files/blender/products/
    and <asset>.glb into assets/pack, assets/equip or assets/elec

THE CLINICAL BOUNDARY IS IN THE GEOMETRY, NOT IN THIS SCRIPT. No texture is
generated and no text is baked: every label is a plain material band, and the
white PPS_MAT_DATA_PANEL slot is left blank for runtime text from
data/medicines/*.tres. Do not "improve" the sources by printing product names,
strengths or doses into them.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/products"))
sys.path.insert(0, str(ROOT / "tools/furniture"))
from product_spec import ASSETS, MATERIALS          # noqa: E402

BLEND_DIR = ROOT / "production_assets" / "source_files" / "blender" / "products"
GLB_DIR = ROOT / "assets"
CATEGORY_DIR = {"PROD": "pack", "EQUIP": "equip", "ELEC": "elec"}

BEVEL_WIDTH = {"PROD": 0.0010, "EQUIP": 0.0020, "ELEC": 0.0020}
BEVEL_SEGMENTS = 2
LIGHTMAP_UV = "UVMap_Lightmap"


# ---------------------------------------------------------------------------
# Geometry: one pure-Python generator per part shape, in the asset local frame
# ---------------------------------------------------------------------------

def part_mesh(part):
    """(verts, faces) for one spec part in the asset's local metres frame.

    Mirrors the geometry in tools/furniture/glb_kit.py exactly — including the
    arc/disc/tube primitives added for the packaging collection — so the Blender
    source and the tested GLB describe the same object.
    """
    shape = part.get("shape")

    if shape == "cyl":
        axis, r, sides = part.get("axis", "z"), part["r"], part.get("sides", 12)
        a0, a1, b, c = part["a0"], part["a1"], part["b"], part["c"]

        def place(a, u, v):
            if axis == "z":
                return (u + b, v + c, a)
            if axis == "y":
                return (u + b, a, v + c)
            return (a, u + b, v + c)

        ring = [(r * math.cos(2 * math.pi * i / sides),
                 r * math.sin(2 * math.pi * i / sides)) for i in range(sides)]
        verts, faces = [], []
        for a in (a0, a1):
            for u, v in ring:
                verts.append(place(a, u, v))
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, j, j + sides, i + sides))
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range(sides, sides * 2)))
        return verts, faces

    if shape == "prism":
        cx, cy, r = part["cx"], part["cy"], part["r"]
        z0, z1, sides = part["z0"], part["z1"], part.get("sides", 10)
        verts = [(cx + r * math.cos(2 * math.pi * i / sides),
                  cy + r * math.sin(2 * math.pi * i / sides), z) for z in (z0, z1)
                 for i in range(sides)]
        faces = [tuple(reversed(range(sides))), tuple(range(sides, sides * 2))]
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, j, j + sides, i + sides))
        return verts, faces

    if shape == "arc":
        cx, cy, r = part["cx"], part["cy"], part["r"]
        t = part.get("t", 0.0012)
        z0, z1, sides = part["z0"], part["z1"], max(2, part.get("sides", 8))
        a0, a1 = math.radians(part["a0"]), math.radians(part["a1"])
        angs = [a0 + (a1 - a0) * i / sides for i in range(sides + 1)]
        verts, faces = [], []
        # outer, inner, top, bottom rings as four vertex bands
        for rad in (r, r - t):
            for z in (z0, z1):
                for a in angs:
                    verts.append((cx + rad * math.cos(a), cy + rad * math.sin(a), z))
        n = sides + 1

        def idx(band, i):
            return band * 2 * n + i

        for i in range(sides):                       # outer wall
            faces.append((idx(0, i), idx(0, i + 1), 2 * n + i + 1, 2 * n + i))
        for i in range(sides):                       # inner wall
            faces.append((idx(1, i), 2 * n + n + i, 2 * n + n + i + 1, idx(1, i + 1)))
        for i in range(sides):                       # top rim
            faces.append((2 * n + i, 2 * n + i + 1, 2 * n + n + i + 1, 2 * n + n + i))
        for i in range(sides):                       # bottom rim
            faces.append((i, n + i, n + i + 1, i + 1))
        faces.append((0, n, 2 * n + n, 2 * n))                    # start cap
        faces.append((sides, 2 * n + sides,
                      2 * n + n + sides, n + sides))              # end cap
        return verts, faces

    if shape == "disc":
        cx, cz, r, y = part["cx"], part["cz"], part["r"], part["cy"]
        sides = part.get("sides", 12)
        ring = [(cx + r * math.cos(2 * math.pi * i / sides),
                 cz + r * math.sin(2 * math.pi * i / sides)) for i in range(sides)]
        verts = [(u, y, v) for u, v in ring]
        faces = [tuple(range(sides))]
        return verts, faces

    if shape == "tube":
        cx, cy, z, r = part["cx"], part["cy"], part["z"], part["r"]
        rx, ry = part["rx"], part["ry"]
        segs, sides = max(3, part.get("segs", 24)), max(3, part.get("sides", 8))
        a0, a1 = math.radians(part.get("a0", 0.0)), math.radians(part.get("a1", 360.0))
        closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
        n_path = segs if closed else segs + 1
        verts = []
        for i in range(n_path):
            a = a0 + (a1 - a0) * i / segs
            px, py = cx + rx * math.cos(a), cy + ry * math.sin(a)
            tx, ty = -rx * math.sin(a), ry * math.cos(a)
            nn = math.hypot(tx, ty) or 1.0
            nx, ny = ty / nn, -tx / nn
            for j in range(sides):
                ang = 2 * math.pi * j / sides
                verts.append((px + r * math.cos(ang) * nx,
                              py + r * math.cos(ang) * ny,
                              z + r * math.sin(ang)))
        faces = []
        for i in range(segs):
            a, b = i * sides, ((i + 1) % n_path) * sides
            for j in range(sides):
                jn = (j + 1) % sides
                faces.append((a + j, b + j, b + jn, a + jn))
        return verts, faces

    # box
    x0, y0, z0, x1, y1, z1 = (part["x0"], part["y0"], part["z0"],
                              part["x1"], part["y1"], part["z1"])
    verts = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
             (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
             (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)]
    return verts, faces


# ---------------------------------------------------------------------------
# Scene / material helpers
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def make_materials(mats):
    for name, (rgb, metallic, roughness) in MATERIALS.items():
        mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "GLASS" in name:
            bsdf.inputs["Alpha"].default_value = 0.30 if "CLEAR" in name else 0.75
            if hasattr(mat, "blend_method"):
                mat.blend_method = "BLEND"
            elif hasattr(mat, "surface_render_method"):
                mat.surface_render_method = "BLENDED"
        mats[name] = mat
    return mats


def node_object(collection, name, node, mats, pivot, origin):
    """One object per spec node, with per-face material slots, origin on the pivot.

    Parts are authored in the asset frame; the node's object is placed at its
    pivot and its vertices are re-expressed relative to that pivot, so rotating
    or sliding the object in Godot moves it about the right point.
    """
    verts_all, faces_all, face_mat = [], [], []
    for part in node["parts"]:
        v, f = part_mesh(part)
        base = len(verts_all)
        verts_all.extend([(x - pivot[0], y - pivot[1], z - pivot[2]) for x, y, z in v])
        for face in f:
            faces_all.append(tuple(base + i for i in face))
            face_mat.append(part["material"])

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts_all, [], faces_all)
    mesh.validate()
    mat_index = {}
    for mname in face_mat:
        if mname not in mat_index:
            mat_index[mname] = len(mat_index)
            mesh.materials.append(mats[mname])
    for i, poly in enumerate(mesh.polygons):
        poly.material_index = mat_index[face_mat[i]]
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = Vector((pivot[0] - origin[0], pivot[1] - origin[1],
                           pivot[2] - origin[2]))
    return obj


def finish_mesh(obj, bevel):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.005)
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = BEVEL_SEGMENTS
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(35.0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth() if hasattr(obj.data, "use_auto_smooth") \
        else bpy.ops.object.shade_flat()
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

def build_asset(asset_id, spec, mats):
    reset_scene()
    scene = bpy.context.scene
    make_materials(mats)
    origin = spec["origin"]

    root = bpy.data.objects.new(f"SM_{asset_id}_ROOT", None)
    root.empty_display_size = 0.08
    scene.collection.objects.link(root)

    for nname, node in spec["nodes"].items():
        coll = bpy.data.collections.new(f"{asset_id}_{nname}")
        scene.collection.children.link(coll)
        name = f"SM_{asset_id}" if nname == "BODY" else f"SM_{asset_id}_{nname}"
        pivot = node["pivot"] if nname != "BODY" else (origin[0], origin[1], 0.0)
        obj = node_object(coll, name, node, mats, pivot, origin)
        obj.parent = root
        obj["part_kind"] = node.get("kind", "static")
        obj["pivot_local"] = list(node["pivot"])
        if node.get("slide_axis"):
            obj["slide_axis"] = node["slide_axis"]
        if node.get("rotate_axis"):
            obj["rotate_axis"] = node["rotate_axis"]
        finish_mesh(obj, BEVEL_WIDTH[spec["category"]])

    root.location = (0.0, 0.0, 0.0)
    root["asset_id"] = asset_id
    root["size_m"] = list(spec["size"])
    root["front"] = spec.get("front", "-y")
    root["units"] = "metres"
    root["licence"] = "self-authored"
    root["clinical_use"] = "art_only"   # never a source of clinical fact

    BLEND_DIR.mkdir(parents=True, exist_ok=True)
    blend_path = BLEND_DIR / f"{asset_id}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    out_dir = GLB_DIR / CATEGORY_DIR[spec["category"]]
    out_dir.mkdir(parents=True, exist_ok=True)
    glb_path = out_dir / f"{asset_id}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_extras=True,
        export_cameras=False,
        export_lights=False,
        use_selection=False,
    )
    return blend_path, glb_path


def main():
    mats = {}
    total = 0
    for asset_id, spec in ASSETS.items():
        blend, glb = build_asset(asset_id, spec, mats)
        total += 1
        print(f"  {asset_id:34} -> {blend.name}  +  {glb.relative_to(ROOT)}")
    print(f"\n{total} assets written.")
    print("Preview images are rendered separately by tools/products/render_catalogue.py "
          "so no camera or render settings end up inside the asset files.")
    print("\nREMINDER: this script has never been executed here. Check the exported "
          "GLBs with tools/products/verify_products.py before use.")


if __name__ == "__main__":
    main()
