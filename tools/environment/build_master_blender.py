#!/usr/bin/env python3
"""Build the PPS pharmacy MASTER BLENDER SCENE — one editable .blend.

    LD_LIBRARY_PATH=/tmp/xstub /tmp/bvenv/bin/python tools/environment/build_master_blender.py

What it produces
    production_assets/source_files/blender/environment/PPS_ENV_PHARMACY_MASTER.blend

Organisation (this is the point of the file, not the geometry):
    * one collection per zone / function, mirroring environment_spec.COLLECTIONS
    * one Empty per placement instance, named with the plan ID (F07, P12, STK_…),
      carrying a custom property ``asset_id`` — so an artist can find "the
      dispensing counter" or "the carton on the prep bench" by name
    * one object per mesh node, parented to its Empty, so a movable part (drawer,
      door leaf, shelf board) keeps its pivot and can be animated in Blender
    * one shared material library, used by every object, no duplicates
    * one collection of lights matching environment_spec.LIGHTS
    * real-world scale: 1 Blender unit = 1 m, DCS coordinates, Z up

The geometry is imported from the same spec modules the GLB producers read, so
the .blend and the exports cannot diverge. Nothing here is a "preview" mesh.

Note on scope: this script does not re-author any asset. It assembles.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "environment"))
sys.path.insert(0, str(ROOT / "tools" / "furniture"))
sys.path.insert(0, str(ROOT / "tools" / "architecture"))
sys.path.insert(0, str(ROOT / "tools" / "products"))

import environment_spec as E                                        # noqa: E402
from build_environment_glb import (MATERIALS, _furniture_mesh, _prop_mesh,  # noqa: E402
                                   _product_mesh, _shell_mesh, _stock_layout,
                                   stock_node_name)

OUT_DIR = ROOT / "production_assets" / "source_files" / "blender" / "environment"
BLEND = OUT_DIR / "PPS_ENV_PHARMACY_MASTER.blend"

EXTERIOR_MATERIALS = {
    "PPS_MAT_EXTERIOR_SIDEWALK": ((0.60, 0.57, 0.51), 0.0, 0.92),
    "PPS_MAT_EXTERIOR_ROAD": ((0.13, 0.16, 0.17), 0.0, 0.96),
    "PPS_MAT_EXTERIOR_CURB": ((0.77, 0.74, 0.67), 0.0, 0.86),
    "PPS_MAT_EXTERIOR_MARKING": ((0.90, 0.76, 0.35), 0.0, 0.72),
    "PPS_MAT_EXTERIOR_FACADE": ((0.67, 0.43, 0.31), 0.0, 0.88),
    "PPS_MAT_EXTERIOR_TRIM": ((0.89, 0.80, 0.65), 0.0, 0.84),
    "PPS_MAT_EXTERIOR_GLASS": ((0.16, 0.31, 0.37), 0.12, 0.28),
    "PPS_MAT_EXTERIOR_GREEN": ((0.12, 0.29, 0.20), 0.0, 0.92),
    "PPS_MAT_EXTERIOR_BARK": ((0.27, 0.18, 0.11), 0.0, 0.96),
    "PPS_MAT_EXTERIOR_SIGN": ((0.055, 0.24, 0.18), 0.0, 0.52),
}


# ---------------------------------------------------------------------------
# Scene reset and collections
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.unit_settings.length_unit = "METERS"
    # Cycles for the review renders: EEVEE needs a GPU/EGL context that a
    # headless build environment does not have, and a scene that cannot render
    # is a scene nobody can review.
    sc.render.engine = "CYCLES"
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 900
    sc.name = "PPS_PHARMACY"
    for coll in list(bpy.data.collections):
        bpy.data.collections.remove(coll)


def make_collections():
    """Build the collection tree from environment_spec.COLLECTIONS."""
    made = {}
    for name, parent in E.COLLECTIONS.items():
        c = bpy.data.collections.new(name)
        made[name] = c
        if parent:
            made[parent].children.link(c)
        else:
            bpy.context.scene.collection.children.link(c)
    return made


def make_materials():
    mats = {}
    for name, (rgb, metal, rough) in {**MATERIALS, **EXTERIOR_MATERIALS}.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough
        if "GLASS" in name:
            b.inputs["Alpha"].default_value = 0.32
            if hasattr(mat, "surface_render_method"):
                mat.surface_render_method = "BLENDED"
            elif hasattr(mat, "blend_method"):
                mat.blend_method = "BLEND"
        mats[name] = mat
    return mats


def _exterior_box(collection, name, size, at, material, bevel=0.0):
    """Create applied-scale exterior detail in the pharmacy's DCS coordinates."""
    sx, sy, sz = size
    verts = [(-sx / 2, -sy / 2, -sz / 2), (sx / 2, -sy / 2, -sz / 2),
             (sx / 2, sy / 2, -sz / 2), (-sx / 2, sy / 2, -sz / 2),
             (-sx / 2, -sy / 2, sz / 2), (sx / 2, -sy / 2, sz / 2),
             (sx / 2, sy / 2, sz / 2), (-sx / 2, sy / 2, sz / 2)]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    mesh = bpy.data.meshes.new(f"SM_{name}")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(bpy.data.materials[material])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = at
    collection.objects.link(obj)
    if bevel > 0.0:
        mod = obj.modifiers.new("Soft_edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        obj.modifiers.new("Weighted_normals", "WEIGHTED_NORMAL")
    obj["kind"] = "architectural_context"
    obj["licence"] = "self-authored"
    return obj


def build_exterior(colls):
    """Give the pharmacy glazing a believable street and a clear brand marker."""
    coll = colls["10_Exterior"]
    _exterior_box(coll, "EXT_SIDEWALK", (16.0, 3.8, 0.12), (5.0, -1.85, -0.02),
                  "PPS_MAT_EXTERIOR_SIDEWALK", 0.035)
    _exterior_box(coll, "EXT_ROAD", (20.0, 9.0, 0.10), (5.0, -8.35, -0.09),
                  "PPS_MAT_EXTERIOR_ROAD", 0.02)
    _exterior_box(coll, "EXT_CURB", (16.0, 0.18, 0.20), (5.0, -3.8, 0.02),
                  "PPS_MAT_EXTERIOR_CURB", 0.025)
    for index, x in enumerate((0.2, 2.0, 3.8, 5.6, 7.4, 9.2), start=1):
        _exterior_box(coll, f"EXT_LANE_{index:02d}", (0.14, 1.4, 0.015),
                      (x, -6.6, -0.025), "PPS_MAT_EXTERIOR_MARKING")

    for name, x, material in (
        ("EXT_NEIGHBOUR_WEST", -2.0, "PPS_MAT_EXTERIOR_FACADE"),
        ("EXT_NEIGHBOUR_EAST", 12.0, "PPS_MAT_EXTERIOR_TRIM"),
    ):
        _exterior_box(coll, name, (6.0, 0.55, 4.2), (x, -15.7, 2.1), material, 0.04)
        _exterior_box(coll, f"{name}_WINDOW", (1.7, 0.08, 1.15),
                      (x, -16.02, 2.4), "PPS_MAT_EXTERIOR_GLASS", 0.012)

    for side, x in (("WEST", -1.5), ("EAST", 11.5)):
        _exterior_box(coll, f"EXT_TREE_{side}_TRUNK", (0.22, 0.22, 2.3),
                      (x, -1.65, 1.15), "PPS_MAT_EXTERIOR_BARK", 0.045)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.92,
                                              location=(x, -1.65, 2.75))
        canopy = bpy.context.object
        canopy.name = f"EXT_TREE_{side}_CANOPY"
        for owner in list(canopy.users_collection):
            owner.objects.unlink(canopy)
        coll.objects.link(canopy)
        canopy.data.materials.append(bpy.data.materials["PPS_MAT_EXTERIOR_GREEN"])
        canopy["kind"] = "architectural_context"
        canopy["licence"] = "self-authored"

    _exterior_box(coll, "EXT_PHARMACY_SIGN", (3.2, 0.12, 0.48),
                  (5.4, -0.08, 2.72), "PPS_MAT_EXTERIOR_SIGN", 0.035)
    text_data = bpy.data.curves.new("TXT_PPS_COMMUNITY_PHARMACY", "FONT")
    text_data.body = "PPS  |  COMMUNITY PHARMACY"
    text_data.align_x = "CENTER"
    text_data.align_y = "CENTER"
    text_data.size = 0.18
    text_data.extrude = 0.002
    text_obj = bpy.data.objects.new("TXT_PPS_COMMUNITY_PHARMACY", text_data)
    text_obj.location = (5.4, -0.15, 2.72)
    text_obj.rotation_euler = (math.radians(90), 0.0, 0.0)
    text_obj.data.materials.append(bpy.data.materials["PPS_MAT_PAINT_WALL_OFFWHITE"])
    coll.objects.link(text_obj)
    text_obj["kind"] = "architectural_context"
    text_obj["licence"] = "self-authored"


# ---------------------------------------------------------------------------
# Mesh emission from a glb_kit MeshBuilder
# ---------------------------------------------------------------------------

def mesh_from_builder(mb, name, mats):
    """glb_kit stores Y-up glTF coordinates; Blender wants Z-up.

    The builder converts (x, y, z) -> (x, z, -y) on the way out, so the inverse
    is (x, y, z) -> (x, -z, y). Doing this in one place is what stops the master
    scene from being a 90-degree rotated copy of the exports.
    """
    verts = [(p[0], -p[2], p[1]) for p in mb.positions]
    faces = []
    for i in range(0, len(mb.indices), 3):
        faces.append(tuple(mb.indices[i:i + 3]))
    me = bpy.data.meshes.new(f"SM_{name}")
    me.from_pydata(verts, [], faces)
    me.validate(verbose=False)
    # swap so the outward normal points the same way as the glTF winding
    me.flip_normals()
    for mname in mb.materials:
        me.materials.append(mats[mname])
    remap = {i: i for i in range(len(mb.materials))}
    if len(me.polygons) != len(mb.material_of_tri):
        # non-triangular faces cannot happen here, but fail loudly if they do
        raise RuntimeError(f"{name}: {len(me.polygons)} faces vs "
                           f"{len(mb.material_of_tri)} material ids")
    for poly, mi in zip(me.polygons, mb.material_of_tri):
        poly.material_index = remap[mi]
        poly.use_smooth = False
    uv = me.uv_layers.new(name="UVMap")
    for li in range(len(me.loops)):
        u, v = mb.uvs[li] if li < len(mb.uvs) else (0.0, 0.0)
        uv.data[li].uv = (u, v)
    # lightmap UV2 set: required by ASSET_STANDARD for baked lighting
    me.uv_layers.new(name="UVMap_Lightmap")
    me.update()
    return me


def add_instance(collection, name, asset_id, builder, at, mats,
                 parent_empty=None, kind="static"):
    me = mesh_from_builder(builder, name, mats)
    ob = bpy.data.objects.new(name, me)
    ob.location = at
    ob["asset_id"] = asset_id
    ob["kind"] = kind
    collection.objects.link(ob)
    if parent_empty is not None:
        ob.parent = parent_empty
        ob.matrix_parent_inverse = parent_empty.matrix_world.inverted()
    return ob


def add_empty(collection, name, asset_id, at, kind="instance"):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "PLAIN_AXES"
    e.empty_display_size = 0.12
    e.location = at
    e["asset_id"] = asset_id
    e["kind"] = kind
    collection.objects.link(e)
    return e


# ---------------------------------------------------------------------------
# Assembly
# ---------------------------------------------------------------------------

def build_architecture(colls, mats):
    for inst in E.ARCHITECTURE:
        asset = inst["asset"]
        if asset in E.KIT_ONLY:
            continue
        coll_name = E.SHELL_COLLECTION[asset]
        mb, _ = _shell_mesh(asset)
        add_instance(colls[coll_name], inst["id"], asset, mb, inst["at"], mats)
    print(f"  architecture: {len(E.ARCHITECTURE) - 0} instances")


def build_furniture(colls, mats):
    n = 0
    for f in E.FURNITURE_INSTANCES:
        coll = colls[f["collection"]]
        spec = (E.FURNITURE_ASSETS.get(f["asset"])
                or E.PRODUCT_ASSETS[f["asset"]])
        root = add_empty(coll, f["id"], f["asset"], f["at"])
        root["zone"] = f["zone"]
        root["collides"] = f["collides"]
        root["interactive"] = f["interactive"]
        for nname, nd in spec["nodes"].items():
            mb, _ = _furniture_mesh(f["asset"], nname)
            obname = f["id"] if nname == "BODY" else f"{f['id']}_{nname}"
            ob = add_instance(coll, obname, f["asset"], mb, (0.0, 0.0, 0.0),
                              mats, parent_empty=root,
                              kind=nd.get("kind", "static"))
            # the movable part's ORIGIN sits on its pivot, so animating it is a
            # single local translation/rotation — the same contract as the GLB
            pivot = nd["pivot"]
            if nname != "BODY":
                ob["pivot_dcs"] = list(pivot)
            n += 1
    print(f"  furniture: {len(E.FURNITURE_INSTANCES)} rows, {n} objects")


def build_props(colls, mats):
    n = 0
    for p in E.PROPS:
        for idx, (x, y, z, yaw) in enumerate(p["at"]):
            name = f"P{idx + 1:02d}_{p['id'].replace('PPS_PROP_', '')}"
            if p["id"] in E.FURNITURE_ASSETS:
                mb, _ = _furniture_mesh(p["id"], "BODY")
            else:
                mb, _ = _prop_mesh(p["id"])
            ob = add_instance(colls["05_Props"], name, p["id"], mb, (x, y, z),
                              mats, kind=p["kind"])
            ob["interactive"] = p["interactive"]
            n += 1
    print(f"  props: {n} instances")


def build_stock(colls, mats):
    cache = {}
    n = 0
    for s in _stock_layout():
        if s["asset"] not in cache:
            cache[s["asset"]] = _product_mesh(s["asset"])
        name = f"STK_{s['unit']}_{s['tier']}_{s['index']:02d}"
        add_instance(colls["06_Products"], name, s["asset"], cache[s["asset"]],
                     s["at"], mats, kind="product")
        n += 1
    print(f"  stock: {n} instances")


def build_characters(colls):
    """Characters are separate GLB exports (Phase 8). The master scene carries
    their placements as named Empties, so the room is laid out with people in it
    and the exports drop onto the slots without re-choreography."""
    for c in E.CHARACTER_PLACEMENT:
        e = add_empty(colls["07_Characters"], c["char"].replace("PPS_CHAR_", "CH_"),
                      c["char"], c["at"], kind="character_slot")
        e.rotation_euler = (0.0, 0.0, math.radians(c["yaw"]))
        e["role"] = c["role"]
        e["zone"] = c["zone"]
    for sp in E.SPAWN_POINTS:
        e = add_empty(colls["07_Characters"], f"SPAWN_{sp['id']}_{sp['name'].replace(' ', '_')}",
                      "PPS_PLAYER_SPAWN", sp["at"], kind="player_spawn")
        e.empty_display_type = "ARROWS"
        e.rotation_euler = (0.0, 0.0, math.radians(sp["yaw"]))
        e["note"] = sp["note"]
    print(f"  characters: {len(E.CHARACTER_PLACEMENT)} slots, "
          f"{len(E.SPAWN_POINTS)} spawns")


def _kelvin_to_rgb(k):
    """Approximate blackbody colour, normalised; good enough for a lighting rig."""
    t = k / 100.0
    r = 255.0 if t <= 66 else 329.7 * ((t - 60) ** -0.1332)
    g = (99.47 * math.log(t) - 161.12) if t <= 66 else (288.12 * ((t - 60) ** -0.0755))
    b = (255.0 if t >= 66 else (138.52 * math.log(t - 10) - 305.04)) if t > 19 else 0.0
    return tuple(max(0.0, min(1.0, v / 255.0)) for v in (r, g, b))


def build_lights(colls):
    coll = colls["08_Lighting"]
    for L in E.LIGHTS:
        lamp = bpy.data.lights.new(L["name"], "SUN" if L["type"] == "directional"
                                   else ("SPOT" if L["type"] == "spot" else "POINT"))
        lamp.color = _kelvin_to_rgb(L["color_k"])
        if L["type"] == "directional":
            lamp.energy = 1.4          # W/m2 for a sun, i.e. a bright overcast day
            lamp.angle = math.radians(2.0)
            lamp.use_shadow = True
        elif L["type"] == "spot":
            lamp.energy = L["energy"] * 0.35
            lamp.spot_size = math.radians(L["spot_angle"])
            lamp.spot_blend = 0.45
            lamp.shadow_soft_size = 0.12
            lamp.use_shadow = False
        else:
            lamp.energy = L["energy"] * 0.20
            lamp.shadow_soft_size = 0.10
            lamp.use_shadow = False
        ob = bpy.data.objects.new(f"LIGHT_{L['id']}_{L['name']}", lamp)
        ob.location = L["at"]
        tgt = L.get("target") or (L["at"][0], L["at"][1], 0.0)
        d = Vector(tgt) - Vector(L["at"])
        if d.length > 1e-6:
            ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        ob["id"] = L["id"]
        ob["color_k"] = L["color_k"]
        ob["shadows"] = L["shadows"]
        coll.objects.link(ob)
    print(f"  lights: {len(E.LIGHTS)}")


def build_world():
    w = bpy.data.worlds.new("PPS_WORLD_PHARMACY")
    bpy.context.scene.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*E.WORLD["ambient_color"], 1.0)
    bg.inputs["Strength"].default_value = E.WORLD["ambient_energy"]
    sc = bpy.context.scene
    # Exposure is a lighting decision, not a post effect: the room is a bright
    # white-and-green pharmacy, and the first pass blew every white surface to
    # clipping because the panel lights were authored as if they were the only
    # light in a dark room. -1.6 EV puts the worktops back in range.
    for wt in ("AgX", "Filmic", "Standard"):
        try:
            sc.view_settings.view_transform = wt
            break
        except TypeError:
            continue
    sc.view_settings.exposure = -1.6
    sc.view_settings.look = "None"


def build_cameras(colls):
    """Four review cameras so the scene opens on something useful, and so the
    preview renders in build_environment_renders.py are reproducible."""
    cams = [
        # overhead cut-away: directly above the room looking down, so the plan
        # reads like the approved drawing rather than a worm's-eye of the fascia
        ("CAM_OVERVIEW", (5.0, 3.9, 13.5), (5.0, 3.5, 0.0), 34),
        ("CAM_ENTRANCE", (5.55, 0.70, 1.62), (7.55, 3.30, 1.05), 26),
        ("CAM_COUNTER", (4.55, 2.60, 1.60), (6.10, 3.75, 1.10), 30),
        ("CAM_CLINICAL", (2.55, 3.60, 1.62), (1.10, 6.20, 0.95), 24),
        ("CAM_OTC", (6.30, 0.80, 1.62), (8.95, 2.55, 1.05), 24),
        # along the staff aisle, west to east: the circulation view the brief
        # asks about, not a view of a locker back
        ("CAM_STAFF", (4.15, 5.30, 1.62), (9.40, 5.55, 1.15), 22),
        ("CAM_OVERVIEW_NE", (13.2, 12.6, 9.4), (4.6, 3.1, 0.7), 34),
    ]
    for name, loc, tgt, lens in cams:
        data = bpy.data.cameras.new(name)
        data.lens = lens
        data.clip_start = 0.05
        ob = bpy.data.objects.new(name, data)
        ob.location = loc
        if name == "CAM_OVERVIEW":
            # A straight-down camera has no roll of its own: to_track_quat picks
            # an arbitrary one (which rendered the plan 180 degrees out). This
            # rotation looks down -Z with +Y up in frame, i.e. north at the top
            # and west on the left, matching the approved floor plan.
            ob.rotation_euler = (0.0, 0.0, 0.0)
        else:
            ob.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(ob)
        ob["camera_role"] = name
    print(f"  cameras: {len(cams)}")


def build_markers(colls):
    """Nav regions, nav links and interaction points as labelled Empties. These
    are the contract between this scene and the Godot navigation prep."""
    for r in E.NAV_REGIONS:
        cx = (r["x0"] + r["x1"]) / 2
        cy = (r["y0"] + r["y1"]) / 2
        e = add_empty(colls["09_Markers"], f"NAV_{r['id'].replace('NAV_', '')}",
                      "PPS_NAV_REGION", (cx, cy, 0.02), kind="nav_region")
        e["x0"], e["y0"], e["x1"], e["y1"] = r["x0"], r["y0"], r["x1"], r["y1"]
        e.empty_display_type = "CUBE"
        e.empty_display_size = 0.25
    from plan_data import INTERACTION_POINTS
    for (ipid, asset, x, y, z, action, approach, radius, dep) in INTERACTION_POINTS:
        e = add_empty(colls["09_Markers"], f"IP_{ipid}", asset, (x, y, z),
                      kind="interaction_point")
        e["action"] = action
        e["approach"] = approach
        e["radius"] = radius
        e["dependency"] = dep
        e.empty_display_type = "SPHERE"
        e.empty_display_size = 0.10
    print(f"  markers: {len(E.NAV_REGIONS)} nav regions, "
          f"{len(INTERACTION_POINTS)} interaction points")


def report_scene():
    objs = bpy.context.scene.objects
    meshes = [o for o in objs if o.type == "MESH"]
    tris = 0
    for o in meshes:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    stats = {
        "objects": len(objs),
        "meshes": len(meshes),
        "empties": len([o for o in objs if o.type == "EMPTY"]),
        "lights": len([o for o in objs if o.type == "LIGHT"]),
        "cameras": len([o for o in objs if o.type == "CAMERA"]),
        "materials": len(bpy.data.materials),
        "collections": len(bpy.data.collections),
        "triangles": tris,
    }
    print("  scene: " + ", ".join(f"{k}={v}" for k, v in stats.items()))
    return stats


def main():
    reset_scene()
    colls = make_collections()
    mats = make_materials()
    build_architecture(colls, mats)
    build_furniture(colls, mats)
    build_props(colls, mats)
    build_stock(colls, mats)
    build_characters(colls)
    build_lights(colls)
    build_exterior(colls)
    build_world()
    build_cameras(colls)
    build_markers(colls)
    stats = report_scene()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), compress=True)
    print(f"wrote {BLEND}")

    import json
    (ROOT / "docs/production/ENVIRONMENT_BLENDER_SCENE.json").write_text(
        json.dumps({"blend": str(BLEND.relative_to(ROOT)),
                    "spec": "tools/environment/environment_spec.py",
                    **stats}, indent=2))


if __name__ == "__main__":
    main()
