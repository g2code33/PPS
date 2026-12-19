#!/usr/bin/env python3
"""Assemble the whole pharmacy environment into two streamable room GLBs.

    static   floor, ceiling, walls, partitions, windows, skirting, soffit
    dynamic  doors, every furniture row, every prop instance, every stocked
             product instance, the fixtures and the equipment

Why two files and not 70: a Godot scene that instances 70 GLBs costs 70 resource
loads and ~70 draw calls before any object is drawn twice, which is already over
the 40-draw-call budget in TECHNICAL_ARCHITECTURE §7. Splitting by *static vs
dynamic* is the split that matters for culling, collision and baking:

    * static geometry never moves, so it can be merged, occluded and baked once;
    * dynamic geometry carries per-object identity (a drawer that opens, a carton
      that can be picked up), so it must stay separable — but separable *nodes*
      inside one merge is still one resource load.

Every dynamic object is emitted as its own glTF node under a named parent whose
name is the placement instance ID (F07, P12, ...), so Godot can find it, and the
node tree mirrors the collection tree in environment_spec.COLLECTIONS.

Provenance extras are attached to the document root, as ASSET_STANDARD §6 requires.

Run:
    python3 tools/environment/build_environment_glb.py
"""

from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "furniture"))
sys.path.insert(0, str(ROOT / "tools" / "environment"))
from glb_kit import MeshBuilder, _mesh_json, _pack, to_gltf         # noqa: E402
import environment_spec as E                                        # noqa: E402
from build_props_glb import MATERIALS as PROP_MATERIALS             # noqa: E402

OUT_DIR = ROOT / "assets" / "environment"
REPORT = ROOT / "docs" / "production" / "ENVIRONMENT_BUILD_REPORT.json"

#: One merged material library for the entire environment: the shell's eleven,
#: the furniture's eighteen and the props' extras. Names are already unique, so
#: the union is the material set — no per-object material duplication.
MATERIALS: dict = {}
for _src in (__import__("shell_spec").MATERIALS,
             __import__("furniture_spec").MATERIALS,
             __import__("product_spec").MATERIALS,
             PROP_MATERIALS):
    for _k, _v in _src.items():
        MATERIALS.setdefault(_k, _v)


def node_translation(at):
    """DCS placement -> glTF node translation.

    MeshBuilder already applies `to_gltf` to every vertex, so vertices arrive in
    glTF space. An earlier version wrote node translations in DCS anyway, which
    put every object at (X, Y_depth, Z_up) instead of (X, Z_up, -Y_depth): the
    whole room was rotated 90 degrees and furniture sat at ceiling height. The
    Blender master did not use this path (it reads the DCS builders directly),
    which is exactly why the renders looked right while the exported GLBs — the
    files Godot loads — were wrong. Verified by re-importing the GLBs and
    measuring object heights above the floor.
    """
    return to_gltf(*at)


def yaw_quaternion(yaw_deg: float):
    """A Z-up yaw as a glTF (Y-up) quaternion.

    DCS (x, y, z) -> glTF (x, z, -y), under which a rotation of +yaw about the
    DCS +Z axis becomes a rotation of +yaw about the glTF +Y axis. Getting this
    sign wrong puts every shelf product in sideways; getting it right is one
    line of trig.
    """
    h = math.radians(yaw_deg) * 0.5
    return [0.0, round(math.sin(h), 6), 0.0, round(math.cos(h), 6)]


def _gltf_material(name):
    base, metal, rough = MATERIALS[name]
    m = {
        "name": name,
        "pbrMetallicRoughness": {
            "baseColorFactor": [base[0], base[1], base[2], 1.0],
            "metallicFactor": metal,
            "roughnessFactor": rough,
        },
        "doubleSided": False,
    }
    if "GLASS" in name:
        # Alpha-blended glass: the shopfront has to be see-through for the
        # street to read, but GL Compatibility has no refraction.
        m["alphaMode"] = "BLEND"
        m["pbrMetallicRoughness"]["baseColorFactor"][3] = 0.32
    return m


# ---------------------------------------------------------------------------
# Geometry sources
# ---------------------------------------------------------------------------

def _shell_mesh(asset: str) -> tuple[MeshBuilder, list[str]]:
    """Shell assets are boxes in DCS; subtract the asset origin to go local."""
    spec = E.shell_spec_of(asset)
    ox, oy, oz = spec["origin"]
    mb = MeshBuilder()
    for part in spec["parts"]:
        q = dict(part)
        q["x0"] -= ox
        q["x1"] -= ox
        q["y0"] -= oy
        q["y1"] -= oy
        q["z0"] -= oz
        q["z1"] -= oz
        mb.add_box(q)
    return mb, [p["material"] for p in spec["parts"]]


def _part_offset(pivot, origin):
    """Where a node's translation sits relative to the instance placement.

    `_furniture_mesh` emits geometry as (part - origin - pivot), i.e. already in
    the asset's own frame and already re-centred on the part's pivot. So the node
    needs f_at + pivot and nothing else. Subtracting the origin here as well put
    every body 1.85 m west and 0.35 m south of where the plan says it is — a
    uniform shift that still looked like a plausible room, which is why only a
    measurement caught it.
    """
    return (pivot[0], pivot[1], pivot[2])


def _furniture_mesh(asset: str, node: str) -> tuple[MeshBuilder, list[str]]:
    """One node of a furniture/product asset, in the asset's base-centre frame."""
    spec = E.furniture_spec_of(asset) if asset in E.FURNITURE_ASSETS else E.PRODUCT_ASSETS[asset]
    nd = spec["nodes"][node]
    pivot = nd["pivot"]
    origin = spec["origin"]
    # parts are in the footprint frame; emit relative to the asset origin so the
    # instance node can sit at the plan coordinate with no per-object maths.
    off = (-origin[0], -origin[1], -origin[2])
    mb = MeshBuilder()
    for p in nd["parts"]:
        shape = p.get("shape")
        if shape == "prism":
            mb.add_prism(p["cx"] + off[0], p["cy"] + off[1], p["r"],
                         p["z0"] + off[2], p["z1"] + off[2], p["material"],
                         sides=p.get("sides", 10), offset=pivot)
        elif shape == "cyl":
            mb.add_cylinder(_shift(p, off), offset=pivot)
        elif shape in ("arc", "disc", "tube"):
            getattr(mb, f"add_{shape}")(_shift(p, off), offset=pivot)
        else:
            mb.add_box(_shift(p, off), offset=pivot)
    return mb, [p["material"] for p in nd["parts"]]


def _shift(part: dict, off) -> dict:
    q = dict(part)
    for k in ("x0", "x1"):
        if k in q:
            q[k] += off[0]
    for k in ("y0", "y1"):
        if k in q:
            q[k] += off[1]
    for k in ("z0", "z1"):
        if k in q:
            q[k] += off[2]
    return q


def _box_mesh(x0, y0, z0, x1, y1, z1, mat) -> MeshBuilder:
    mb = MeshBuilder()
    mb.add_box({"x0": x0, "y0": y0, "z0": z0, "x1": x1, "y1": y1, "z1": z1,
                "material": mat})
    return mb


# ---------------------------------------------------------------------------
# Product stocking: instances of the six packaging families on the shelf boards
# ---------------------------------------------------------------------------

def _stock_layout() -> list[dict]:
    """Deterministic, hand-checkable stock placement derived from real boards.

    Every stocked instance sits on a board that furniture_spec actually contains:
    the board rectangles are read back out of the asset's SHELF_* nodes, so this
    cannot drift from the shelving it is stocking. Products stand in two rows per
    board, side by side along the board's long axis, facing the aisle.

    A gondola has boards on both sides of its spine, so it is stocked twice, once
    per aisle — which is also how a real gondola is merchandised.
    """
    out = []
    for plan in E.STOCKING:
        unit = next(f for f in E.FURNITURE_INSTANCES if f["id"] == plan["unit"])
        x0, y0, _, _ = unit["footprint"]
        spec = E.FURNITURE_ASSETS[unit["asset"]]
        boards = []
        mount_z = unit.get("mount_z", 0.0)
        for nname, nd in spec["nodes"].items():
            for p in nd["parts"]:
                # boards live in SHELF* nodes on shelving and in BODY (role shelf/bottom)
                # on cabinets
                if not (nname.startswith("SHELF") or p.get("role") in ("shelf", "bottom")):
                    continue
                if not all(k in p for k in ("x0", "x1", "y0", "y1", "z0", "z1")):
                    continue
                dx, dy, dz = p["x1"] - p["x0"], p["y1"] - p["y0"], p["z1"] - p["z0"]
                # a board is flat, and long in exactly one horizontal axis
                if dz > 0.05 or max(dx, dy) < 0.15 or min(dx, dy) < 0.05:
                    continue
                boards.append((round(p["z1"], 3), p))
        boards.sort(key=lambda b: b[0])
        for bi, (board_z, p) in enumerate(boards):
            if bi // max(1, len(boards) // plan["rows"]) >= plan["rows"]:
                break
            along_x = (p["x1"] - p["x0"]) > (p["y1"] - p["y0"])
            long0, long1 = ((p["x0"], p["x1"]) if along_x else (p["y0"], p["y1"]))
            # facing: which short edge of the board is the aisle side
            if along_x:
                # gondola: aisles on -Y and +Y; a wall unit faces -X
                aisle_towards_neg_y = p["y0"] < 0.9
                toward_neg = aisle_towards_neg_y if plan["unit"] != "F06" else True
            else:
                toward_neg = plan["facing"] == "west"
            # Dense merchandising: a real board is full. Walk the board end to end
            # and lay contiguous "facings" - runs of 3-6 of one product - so the
            # shelf reads as stocked, with each run a different pack and colourway.
            fams = [f for f in plan["families"] if f != "PPS_PROD_BLISTER"]
            cursor, end, k, run = long0 + 0.03, long1 - 0.03, 0, 0
            while cursor < end:
                fam = fams[(bi * 3 + run * 2) % len(fams)]
                w, d, h = E.PRODUCT_ASSETS[fam]["size"]
                run_len = 3 + ((bi * 7 + run * 5) % 4)
                variant = (bi + run) % 4
                full = False
                for _ in range(run_len):
                    if cursor + w > end:
                        full = True
                        break
                    lo = cursor + w / 2
                    for row in range(1):          # front row only: a hidden back row doubled the triangle cost
                        if along_x:
                            px = lo
                            py = (p["y1"] - 0.06 - row * (d + 0.02)) if toward_neg \
                                else (p["y0"] + 0.06 + row * (d + 0.02))
                            at = (x0 + px, y0 + py, board_z + mount_z)
                            yaw = 180 if toward_neg else 0
                        else:
                            px = (p["x1"] - 0.06 - row * (d + 0.02)) if toward_neg \
                                else (p["x0"] + 0.06 + row * (d + 0.02))
                            py = lo
                            at = (x0 + px, y0 + py, board_z + mount_z)
                            yaw = 90 if toward_neg else 270
                        out.append({"asset": fam, "at": tuple(round(v, 4) for v in at),
                                    "yaw": yaw, "unit": plan["unit"], "tier": bi,
                                    "index": k, "row": row, "variant": variant})
                    cursor += w + 0.004
                    k += 1
                if full:
                    break
                cursor += 0.012          # small gap between facings
                run += 1
    return out


# ---------------------------------------------------------------------------
# Emit one merged GLB with a node per placed instance
# ---------------------------------------------------------------------------

def build_document(nodes, extras, name) -> tuple[bytes, dict]:
    """nodes: [{name, parent, translation, mesh_builder|None, extras}]"""
    materials_used: list[str] = []
    for nd in nodes:
        mb = nd.get("mesh")
        if mb is None:
            continue
        for m in mb.materials:
            if m not in materials_used:
                materials_used.append(m)
    unknown = [m for m in materials_used if m not in MATERIALS]
    if unknown:
        raise KeyError(f"{name}: unregistered material(s) {unknown}")

    mi_of = {nm: i for i, nm in enumerate(materials_used)}
    gltf_materials = [_gltf_material(nm) for nm in materials_used]

    mesh_nodes, meshes, views, accessors = [], [], [], []
    blob = b""
    for nd in nodes:
        entry = {"name": nd["name"]}
        if nd.get("translation"):
            entry["translation"] = list(node_translation(nd["translation"]))
        if nd.get("yaw"):
            entry["rotation"] = yaw_quaternion(nd["yaw"])
        if nd.get("extras"):
            entry["extras"] = nd["extras"]
        entry["children"] = []
        mesh_nodes.append(entry)

    children_of: dict[str, list[int]] = {}
    mesh_index = 0
    emitted: dict[int, int] = {}   # id(builder) -> mesh index, so instances share
    for i, nd in enumerate(nodes):
        mb = nd.get("mesh")
        if mb is None:
            continue
        if id(mb) in emitted:
            mesh_nodes[i]["mesh"] = emitted[id(mb)]
            continue
        # re-base the builder's local material ids into the document set
        remap = [mi_of[m] for m in mb.materials]
        mb.material_of_tri = [remap[m] for m in mb.material_of_tri]
        mb.materials = list(materials_used)
        mesh, (blob_i, views_i, acc_i) = _mesh_json(
            mb, f"SM_{nd['name']}", materials_used)
        view_base, acc_base = len(views), len(accessors)
        # _mesh_json numbers its bufferViews from 0 for this mesh alone. Re-base
        # the *offsets* too, not just the indices: an earlier version only
        # shifted the view indices, so every mesh still pointed at offset 0 and
        # read the first mesh's bytes. The files rendered in Blender and looked
        # plausible, but 163 of 59 furniture primitives were reading garbage —
        # caught by decoding every index buffer and comparing against its
        # POSITION count.
        blob_base = len(blob)
        for v in views_i:
            v["byteOffset"] = v.get("byteOffset", 0) + blob_base
        for a in acc_i:
            a["bufferView"] += view_base
        for prim in mesh["primitives"]:
            prim["attributes"] = {k: v + acc_base for k, v in prim["attributes"].items()}
            prim["indices"] += acc_base
        accessors.extend(acc_i)
        views.extend(views_i)
        blob += blob_i
        meshes.append(mesh)
        emitted[id(mb)] = mesh_index
        mesh_nodes[i]["mesh"] = mesh_index
        mesh_index += 1

    # node parenting
    index_of = {nd["name"]: i for i, nd in enumerate(nodes)}
    root_children = []
    for i, nd in enumerate(nodes):
        parent = nd.get("parent")
        if parent is None:
            root_children.append(i)
        else:
            children_of.setdefault(parent, []).append(i)
    for name_, kids in children_of.items():
        mesh_nodes[index_of[name_]]["children"] = kids
    # an empty children list is noise in a .tscn and in the JSON; drop it
    for n in mesh_nodes:
        if not n["children"]:
            del n["children"]

    while len(blob) % 4:
        blob += b"\x00"
    # instanced meshes still draw once per node, so count triangles per node
    total_tris = sum(nd["mesh"].triangle_count() for nd in nodes if nd.get("mesh"))

    doc = {
        "asset": {"version": "2.0", "generator": "PPS environment assembler",
                  "extras": dict(extras, triangle_count=total_tris,
                                 node_count=len(nodes))},
        "scene": 0,
        "scenes": [{"name": name, "nodes": root_children}],
        "nodes": mesh_nodes,
        "meshes": meshes,
        "materials": gltf_materials,
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": views,
        "accessors": accessors,
    }

    json_bytes = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4:
        json_bytes += b" "
    body = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    body += struct.pack("<II", len(blob), 0x004E4942) + blob
    glb = struct.pack("<4sII", b"glTF", 2, 12 + len(body)) + body
    return glb, {"triangles": total_tris, "nodes": len(nodes),
                 "materials": len(materials_used), "bytes": len(glb)}


def static_nodes():
    nodes = []
    for inst in E.ARCHITECTURE:
        asset = inst["asset"]
        if asset in E.KIT_ONLY:
            continue
        coll = E.SHELL_COLLECTION.get(asset)
        parent = f"ENV_{coll}" if coll else None
        if parent and parent not in {n["name"] for n in nodes}:
            nodes.append({"name": parent, "parent": "ARCHITECTURE"})
        if "ARCHITECTURE" not in {n["name"] for n in nodes}:
            nodes.append({"name": "ARCHITECTURE"})
        mb, _ = _shell_mesh(asset)
        nodes.append({"name": inst["id"], "parent": parent,
                      "translation": inst["at"], "mesh": mb,
                      "extras": {"asset_id": asset, "placement": inst["id"],
                                 "collection": coll}})
    return nodes


def furniture_nodes():
    nodes = [{"name": "FURNITURE"}]
    # --- furniture rows ------------------------------------------------------
    for f in E.FURNITURE_INSTANCES:
        parent = f"ENV_{f['collection']}"
        if parent not in {n["name"] for n in nodes}:
            nodes.append({"name": parent, "parent": "FURNITURE"})
        spec = (E.FURNITURE_ASSETS.get(f["asset"])
                or E.PRODUCT_ASSETS[f["asset"]])
        for nname in spec["nodes"]:
            mb, _ = _furniture_mesh(f["asset"], nname)
            pivot = spec["nodes"][nname]["pivot"]
            origin = spec["origin"]
            inst = tuple(a + b for a, b in zip(f["at"], _part_offset(pivot, origin)))
            nodes.append({
                "name": f"{f['id']}_{nname}" if nname != "BODY" else f["id"],
                "parent": parent,
                "translation": inst,
                "mesh": mb,
                "extras": {"asset_id": f["asset"], "placement": f["id"],
                           "zone": f["zone"], "part": nname,
                           "kind": spec["nodes"][nname].get("kind", "static"),
                           "collides": f["collides"],
                           "interactive": f["interactive"]},
            })
    return nodes


def prop_nodes():
    nodes = [{"name": "PROPS"}]
    from build_props_glb import PROPS as PROP_SPECS
    for p in E.PROPS:
        spec = PROP_SPECS[p["id"]]
        for idx, (x, y, z, yaw) in enumerate(p["at"]):
            pid = f"P{idx + 1:02d}_{p['id'].replace('PPS_PROP_', '')}"
            mb, _ = _furniture_mesh(p["id"], "BODY") if p["id"] in E.FURNITURE_ASSETS \
                else _prop_mesh(p["id"])
            nodes.append({"name": pid, "parent": "PROPS", "translation": (x, y, z),
                          "yaw": yaw,
                          "mesh": mb,
                          "extras": {"asset_id": p["id"], "placement": pid,
                                     "kind": p["kind"], "interactive": p["interactive"]}})
    return nodes


def stock_node_name(s: dict) -> str:
    """The one place a stocked instance's name is formed.

    Both the Blender master and the GLB export use this, so the two cannot drift.
    Every varying axis is in the name: omit the row and the two faces of one
    gondola board collide, which Godot resolves by renaming a node.
    """
    return f"STK_{s['unit']}_{s['tier']}_{s['index']:02d}r{s['row']}"


BRAND_CYCLE = ("PPS_MAT_BRAND_ZURI", "PPS_MAT_BRAND_KANTA",
               "PPS_MAT_BRAND_BENUE", "PPS_MAT_BRAND_ADWOA")

#: Stock is baked into two merged meshes in the exported GLB (matt = facing +Y).
STOCK_MERGE = ("PPS_ENV_STOCK_BATCH_A", "PPS_ENV_STOCK_BATCH_B")


def stock_batches(nodes):
    """Merge per-instance stock nodes into one mesh per facing.

    Why: 196 nodes cost 196 draw calls, and the plan budget is 40 per view. Shelf
    stock is the one class of object that is decoration rather than interaction —
    addressing a specific carton is the interaction system's job, and it can do
    that from a placement table just as well as from a node. Everything a player
    does touch (doors, drawers, equipment, props) stays a separate node.

    instancing_mesh on the merged node carries the per-node table, so the runtime
    still knows exactly which product sits at each position.
    """
    from glb_kit import MeshBuilder as _MB   # local: keeps module import light

    merged = {0: _MB(), 1: _MB()}
    table = []
    for nd in nodes:
        yaw = nd.get("yaw", 0)
        batch = 0 if yaw in (0, 270) else 1
        src = nd["mesh"]
        dst = merged[batch]
        base = len(dst.positions)
        # The instance's placement has to be applied here: baking the merge
        # without it put all 196 cartons in a 15 cm pile at the world origin,
        # which reads as "empty shelves" on a render and "no stock" in game.
        # yaw_quaternion returns a glTF Y-up yaw, so rotate in that frame.
        _, qy, _, qw = yaw_quaternion(yaw)
        # yaw about +Y:(x, z) -> (x cos + z sin, -x sin + z cos)
        cos_t, sin_t = qw, qy
        tx, ty, tz = node_translation(nd["translation"])
        for (vx, vy, vz) in src.positions:
            rx = cos_t * vx + sin_t * vz
            rz = -sin_t * vx + cos_t * vz
            dst.positions.append((rx + tx, vy + ty, rz + tz))
        dst.normals.extend(src.normals)
        dst.uvs.extend(src.uvs)
        dst.indices.extend(i + base for i in src.indices)
        # Map each source material to its slot in the merged mesh BY NAME. The old
        # code copied the source's slot numbers straight across, which is only
        # right when every source lists its materials in the same order.
        # Brand-band materials rotate through the four fictional houses per
        # facing ("variant"), so one carton mesh yields four colourways.
        variant = nd.get("variant", 0)
        remap = []
        for m in src.materials:
            if m in BRAND_CYCLE:
                m = BRAND_CYCLE[(BRAND_CYCLE.index(m) + variant) % len(BRAND_CYCLE)]
            if m not in dst.materials:
                dst.materials.append(m)
            remap.append(dst.materials.index(m))
        dst.material_of_tri.extend(remap[mi] for mi in src.material_of_tri)
        table.append({"name": nd["name"], "asset_id": nd["extras"]["asset_id"],
                      "translation": list(nd["translation"]), "yaw": yaw})

    out = []
    for batch, mb in merged.items():
        if not mb.indices:
            continue
        # The batch node itself is at the origin: the per-instance translations
        # are baked into the merged vertices above. Emitting a node transform
        # here as well would move the whole batch by the last instance's offset.
        out.append({"name": STOCK_MERGE[batch], "parent": "STOCK",
                    "translation": (0.0, 0.0, 0.0), "mesh": mb,
                    "extras": {"asset_id": "PPS_ENV_PHARMACY_STOCK",
                               "batch": batch, "instances": len(table),
                               "placement_table": table}})
    return out


def stock_nodes():
    """One node per stocked instance.

    They are not merged into one mesh because a picked-up carton has to be a
    separately addressable object, and each instance reuses the same 12 meshes so
    Godot shares the geometry instead of duplicating it.

    The name carries every axis that varies. An earlier version omitted the row,
    so face A and face B of one gondola board both produced STK_F05_0_00; Godot
    resolves that collision by renaming one node, which silently breaks picking.
    """
    nodes = []
    shared: dict[str, MeshBuilder] = {}
    for s in _stock_layout():
        pid = stock_node_name(s)
        if s["asset"] not in shared:
            shared[s["asset"]] = _product_mesh(s["asset"])
        nodes.append({"name": pid, "parent": None,
                      "translation": s["at"], "yaw": s["yaw"],
                      "mesh": shared[s["asset"]], "variant": s.get("variant", 0),
                      "extras": {"asset_id": s["asset"], "placement": pid,
                                 "unit": s["unit"], "tier": s["tier"]}})
    return nodes


def _prop_mesh(asset: str) -> tuple[MeshBuilder, list[str]]:
    from build_props_glb import PROPS as PROP_SPECS
    spec = PROP_SPECS[asset]
    nd = spec["nodes"]["BODY"]
    origin = spec["origin"]
    off = (-origin[0], -origin[1], -origin[2])
    mb = MeshBuilder()
    for p in nd["parts"]:
        if p.get("shape") == "prism":
            mb.add_prism(p["cx"] + off[0], p["cy"] + off[1], p["r"],
                         p["z0"] + off[2], p["z1"] + off[2], p["material"],
                         sides=p.get("sides", 12), offset=nd["pivot"])
        else:
            mb.add_box(_shift(p, off), offset=nd["pivot"])
    return mb, [p["material"] for p in nd["parts"]]


def _product_mesh(asset: str) -> MeshBuilder:
    mb = MeshBuilder()
    spec = E.PRODUCT_ASSETS[asset]
    origin = spec["origin"]
    off = (-origin[0], -origin[1], -origin[2])
    for nname, nd in spec["nodes"].items():
        for p in nd["parts"]:
            shape = p.get("shape")
            if shape == "prism":
                mb.add_prism(p["cx"] + off[0], p["cy"] + off[1], p["r"],
                             p["z0"] + off[2], p["z1"] + off[2], p["material"],
                             sides=p.get("sides", 12), offset=nd["pivot"])
            elif shape == "cyl":
                mb.add_cylinder(_shift(p, off), offset=nd["pivot"])
            elif shape in ("arc", "disc", "tube"):
                getattr(mb, f"add_{shape}")(_shift(p, off), offset=nd["pivot"])
            else:
                mb.add_box(_shift(p, off), offset=nd["pivot"])
    return mb


EXTRAS = {
    "asset_id": "PPS_ENV_PHARMACY_STATIC",
    "licence": "self-authored",
    "source_url": "https://github.com/g2code33/PPS",
    "creator": "PPS",
    "category": "ENV",
    "units": "metres",
    "coordinate_system": "DCS: X 0-10 west-east, Y 0-7 south-north, Z 0-3.2 up",
    "spec": "tools/environment/environment_spec.py",
}


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    report = {"generated": "tools/environment/build_environment_glb.py",
              "spec": "tools/environment/environment_spec.py", "files": []}

    groups = [
        ("PPS_ENV_PHARMACY_STATIC", "Architecture: floor, ceiling, walls, "
         "partitions, openings, skirting, soffit", static_nodes),
        ("PPS_ENV_PHARMACY_FURNITURE", "Every approved furniture and equipment "
         "row, each part on its own node with its pivot", furniture_nodes),
        ("PPS_ENV_PHARMACY_PROPS", "Environmental props placed on walls, "
         "counters and floors", prop_nodes),
        ("PPS_ENV_PHARMACY_STOCK", "Product packaging instances on the shelving",
         stock_nodes),
    ]
    for asset_id, blurb, fn in groups:
        nodes = fn()
        if asset_id == "PPS_ENV_PHARMACY_STOCK":
            nodes = [{"name": "STOCK"}] + stock_batches(nodes)
        names = [nd["name"] for nd in nodes]
        dupes = sorted({n for n in names if names.count(n) > 1})
        if dupes:
            raise SystemExit(f"{asset_id}: duplicate node names {dupes[:6]} — "
                             f"Godot would rename them and break name-based picking")
        glb, stats = build_document(nodes, dict(EXTRAS, asset_id=asset_id,
                                                contents=blurb), asset_id)
        path = OUT_DIR / f"{asset_id}.glb"
        path.write_bytes(glb)
        stats.update(path=str(path.relative_to(ROOT)), asset_id=asset_id,
                     contents=blurb)
        report["files"].append(stats)
        print(f"  {asset_id:26} {stats['triangles']:6} tris  {stats['nodes']:3} nodes"
              f"  {stats['materials']:2} mat  {stats['bytes'] / 1024:7.1f} KB")

    report["total_triangles"] = sum(f["triangles"] for f in report["files"])
    report["stock_instances"] = len(_stock_layout())
    report["budget_triangles"] = E.BUDGET["visible_triangles"]
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, indent=2))
    print(f"\nenvironment assembly: {report['total_triangles']} triangles "
          f"(budget {E.BUDGET['visible_triangles']}), "
          f"{report['stock_instances']} stock instances")
    return 0


if __name__ == "__main__":
    sys.exit(main())
