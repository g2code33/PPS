"""Minimal, dependency-free glTF 2.0 writer for the PPS furniture pipeline.

Deliberately more capable than the shell writer in tools/architecture/:

  * MULTIPLE NODES per asset, so drawers, hinged doors and other movable
    components stay as separate objects with their own pivot (required by the
    directive: "separate components that may need animation or interaction").
  * PRISMS as well as boxes, so legs, columns and gas lifts can be round.
  * METRE-SCALE UVs (1 UV unit = 1 metre) so tiling textures authored at a real
    world size repeat correctly on every piece of furniture.

There are no third-party dependencies. GLB is written by hand.

COORDINATES
    Input parts are in the asset's *footprint* frame: X along the asset's width,
    Y along its depth, Z up, all metres, with the part coordinates measured from
    the footprint's south-west floor corner. Each asset declares an ``origin``
    in that same frame (base-centre by ASSET_STANDARD.md s2). Geometry is
    emitted as ``part - pivot`` and the node carries ``pivot - origin`` as its
    translation, which is what gives a hinged door its hinge-axis pivot.

    glTF is Y-up: (x, y, z)_footprint -> (x, z, -y)_glTF.
"""

from __future__ import annotations

import json
import math
import struct
from dataclasses import dataclass, field

FLOAT = 5126
UNSIGNED_SHORT = 5123
ARRAY_BUFFER = 34962
ELEMENT_ARRAY_BUFFER = 34963
TRIANGLES = 4

# Box faces: corner order 0..7 =
#   (x0y0z0) (x1y0z0) (x1y1z0) (x0y1z0) (x0y0z1) (x1y0z1) (x1y1z1) (x0y1z1)
# Each face is an outward-wound quad plus its normal.
FACE_QUADS = [
    ((0, 3, 2, 1), (0, 0, -1)),
    ((4, 5, 6, 7), (0, 0, 1)),
    ((0, 1, 5, 4), (0, -1, 0)),
    ((2, 3, 7, 6), (0, 1, 0)),
    ((1, 2, 6, 5), (1, 0, 0)),
    ((3, 0, 4, 7), (-1, 0, 0)),
]


def to_gltf(x, y, z):
    """Footprint frame (X, Y depth, Z up) -> glTF (Y up, -Z forward)."""
    return (x, z, -y)


_AXIS_ORD = {"x": 0, "y": 1, "z": 2}
_CROSS = {"x": (1, 2), "y": (0, 2), "z": (0, 1)}


def _other(axis, which):
    """The two cross-section axes of a cylinder, by index 0/1."""
    return _CROSS[axis][which]


@dataclass
class MeshBuilder:
    """Accumulates quads into one mesh, tracking a material per triangle."""

    positions: list = field(default_factory=list)
    normals: list = field(default_factory=list)
    uvs: list = field(default_factory=list)
    indices: list = field(default_factory=list)
    material_of_tri: list = field(default_factory=list)
    materials: list = field(default_factory=list)

    # --- helpers ---------------------------------------------------------
    def mat_index(self, name: str) -> int:
        if name not in self.materials:
            self.materials.append(name)
        return self.materials.index(name)

    def add_quad(self, a, b, c, d, normal, mi, uvs=None):
        """Append a quad (four 3-tuples, outward-wound) with a planar UV set.

        This is the ONE place geometry enters the buffer, so it is also the one
        place the Z-up footprint frame becomes the Y-up glTF frame. Converting
        only the node translations and not the vertices (as an earlier version
        did) produced meshes rotated 90 degrees relative to their own pivots.
        """
        base = len(self.positions)
        n_gl = to_gltf(*normal)
        for p in (a, b, c, d):
            self.positions.append(to_gltf(*p))
            self.normals.append(n_gl)
        if uvs is None:
            uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        self.uvs.extend(uvs)
        self.indices.extend((base, base + 1, base + 2, base, base + 2, base + 3))
        self.material_of_tri.extend((mi, mi))

    # --- primitives ------------------------------------------------------
    def add_box(self, p: dict, offset=(0.0, 0.0, 0.0)):
        x0, y0, z0 = (p["x0"] - offset[0], p["y0"] - offset[1], p["z0"] - offset[2])
        x1, y1, z1 = (p["x1"] - offset[0], p["y1"] - offset[1], p["z1"] - offset[2])
        if x1 <= x0 or y1 <= y0 or z1 <= z0:
            raise ValueError(f"degenerate box {p} after offset {offset}")
        corners = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        mi = self.mat_index(p["material"])
        for quad, normal in FACE_QUADS:
            # metre-scale planar UVs: project onto the two axes perp. to the normal
            uv_quad = []
            for ci in quad:
                ux, uy, uz = corners[ci]
                if normal[0]:
                    uv_quad.append((uy, uz))
                elif normal[1]:
                    uv_quad.append((ux, uz))
                else:
                    uv_quad.append((ux, uy))
            self.add_quad(*[corners[i] for i in quad], normal=normal, mi=mi, uvs=uv_quad)

    def add_cylinder(self, part, offset=(0.0, 0.0, 0.0)):
        """A capped n-gon cylinder along any axis.

        ``axis`` defaults to "z" (bottles, legs, columns). "x" and "y" are for
        things that lie down or run sideways: stethoscope tubing, an inhaler
        mouthpiece, a rolling pin, a pressure gauge.
        """
        axis = part.get("axis", "z")
        r = part["r"]
        sides = part.get("sides", 10)
        mi = self.mat_index(part["material"])
        a0, a1 = part["a0"], part["a1"]
        b, c = part["b"] - offset[_other(axis, 0)], part["c"] - offset[_other(axis, 1)]
        a0 -= offset[{"x": 0, "y": 1, "z": 2}[axis]]
        a1 -= offset[{"x": 0, "y": 1, "z": 2}[axis]]
        if a1 <= a0:
            raise ValueError(f"degenerate cylinder {part}")
        circumference = 2 * math.pi * r
        ring = [(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides))
                for i in range(sides)]

        def place(a, u, v):
            """Axis ordinate a, and the two cross-section ordinates."""
            if axis == "z":
                return (u + b, v + c, a)
            if axis == "y":
                return (u + b, a, v + c)
            return (a, u + b, v + c)

        def normal_for(nu, nv):
            if axis == "z":
                return (nu, nv, 0.0)
            if axis == "y":
                return (nu, 0.0, nv)
            return (0.0, nu, nv)

        for i in range(sides):
            ux, uy = ring[i]
            vx, vy = ring[(i + 1) % sides]
            nx, ny = (ux + vx) / 2, (uy + vy) / 2
            nn = math.hypot(nx, ny) or 1.0
            nx, ny = nx / nn, ny / nn
            # the y axis maps the ring plane through place() with a reversed
            # handedness, so its quads must be emitted in the opposite order
            quad = ((a0, ux, uy), (a0, vx, vy), (a1, vx, vy), (a1, ux, uy))
            if axis == "y":
                quad = tuple(reversed(quad))
            self.add_quad(
                *[place(*q) for q in quad],
                normal=normal_for(nx, ny), mi=mi,
                uvs=[(circumference * i / sides, a0),
                     (circumference * (i + 1) / sides, a0),
                     (circumference * (i + 1) / sides, a1),
                     (circumference * i / sides, a1)]
                if axis != "y" else
                [(circumference * i / sides, a1),
                 (circumference * (i + 1) / sides, a1),
                 (circumference * (i + 1) / sides, a0),
                 (circumference * i / sides, a0)])
        for a, sign in ((a0, -1.0), (a1, 1.0)):
            base = len(self.positions)
            for ux, uy in ring:
                self.positions.append(to_gltf(*place(a, ux, uy)))
                self.normals.append(to_gltf(*normal_for(0.0, 0.0)[:0] + (
                    (0.0, 0.0, sign) if axis == "z" else
                    ((sign, 0.0, 0.0) if axis == "x" else (0.0, sign, 0.0)))))
                self.uvs.append((ux, uy))
            # Cap winding depends on the axis: place() maps the ring's (u, v)
            # plane onto different world planes, so a reversed frame needs
            # reversed triangles. (Found by verify_products.py: an entire
            # y-axis cylinder exported inside-out.)
            flip = (sign > 0) != (axis == "y")
            for i in range(1, sides - 1):
                if flip:
                    self.indices.extend((base, base + i, base + i + 1))
                else:
                    self.indices.extend((base, base + i + 1, base + i))
                self.material_of_tri.append(mi)

    def add_tube(self, part, offset=(0.0, 0.0, 0.0)):
        """A swept tube along an ellipse in the XY plane, centred at (cx, cy).

        Tubing is the one thing a box cannot represent: a chain of short boxes
        reads as a row of beads (which is exactly how the first stethoscope
        render looked). This sweeps a closed n-gon cross-section along the
        elliptical path instead, with caps at the ends when the path is an arc.
        """
        cx = part["cx"] - offset[0]
        cy = part["cy"] - offset[1]
        z = part["z"] - offset[2]
        rx, ry, r = part["rx"], part["ry"], part["r"]
        segs = max(3, part.get("segs", 24))
        sides = max(3, part.get("sides", 8))
        a0 = math.radians(part.get("a0", 0.0))
        a1 = math.radians(part.get("a1", 360.0))
        closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
        mi = self.mat_index(part["material"])
        n_path = segs if closed else segs + 1

        def centre(i):
            a = a0 + (a1 - a0) * (i / segs)
            return (cx + rx * math.cos(a), cy + ry * math.sin(a), z)

        def tangent(i):
            a = a0 + (a1 - a0) * (i / segs)
            t = (-rx * math.sin(a), ry * math.cos(a), 0.0)
            n = math.hypot(t[0], t[1]) or 1.0
            return (t[0] / n, t[1] / n, 0.0)

        def ring(i):
            c, t = centre(i), tangent(i)
            # the tube lies in the XY plane, so its cross-section is spanned by Z
            # and the in-plane normal (perpendicular to the tangent)
            nx, ny = t[1], -t[0]
            return [(c[0] + r * math.cos(2 * math.pi * j / sides) * nx,
                     c[1] + r * math.cos(2 * math.pi * j / sides) * ny,
                     c[2] + r * math.sin(2 * math.pi * j / sides))
                    for j in range(sides)]

        rings = [ring(i) for i in range(n_path)]
        for i in range(segs):
            ra = rings[i]
            rb = rings[(i + 1) % n_path]
            t = tangent(i)
            nx, ny = t[1], -t[0]
            for j in range(sides):
                jn = (j + 1) % sides
                ang = 2 * math.pi * (j + 0.5) / sides
                nrm = (math.cos(ang) * nx, math.cos(ang) * ny, math.sin(ang))
                self.add_quad(ra[j], rb[j], rb[jn], ra[jn], normal=nrm, mi=mi)
        if not closed:
            for idx, sign in ((0, -1.0), (n_path - 1, 1.0)):
                t = tangent(idx)
                nrm = (t[0] * sign, t[1] * sign, 0.0)
                base = len(self.positions)
                for q in rings[idx]:
                    self.positions.append(to_gltf(*q))
                    self.normals.append(to_gltf(*nrm))
                    self.uvs.append((q[0], q[2]))
                for j in range(1, sides - 1):
                    if sign > 0:
                        self.indices.extend((base, base + j, base + j + 1))
                    else:
                        self.indices.extend((base, base + j + 1, base + j))
                    self.material_of_tri.append(mi)

    def add_disc(self, part, offset=(0.0, 0.0, 0.0)):
        """A flat n-gon disc facing -Y (or +Y with ``flip``), with a thickness.

        Cheap round parts that face the camera: a gauge dial, a speaker grille,
        a fan shroud. Two faces and no side wall would be a single-sided plane,
        so this emits a thin closed disc.
        """
        cx = part["cx"] - offset[0]
        cy = part["cy"] - offset[1]
        cz = part["cz"] - offset[2]
        r = part["r"]
        t = part.get("t", 0.0012)
        sides = part.get("sides", 12)
        mi = self.mat_index(part["material"])
        ring = [(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides))
                for i in range(sides)]
        for sign in (-1.0, 1.0):
            y = cy + sign * t / 2
            base = len(self.positions)
            for u, v in ring:
                self.positions.append(to_gltf(cx + u, y, cz + v))
                self.normals.append(to_gltf(0.0, sign, 0.0))
                self.uvs.append((u, v))
            for i in range(1, sides - 1):
                if sign < 0:
                    self.indices.extend((base, base + i, base + i + 1))
                else:
                    self.indices.extend((base, base + i + 1, base + i))
                self.material_of_tri.append(mi)

    def add_arc(self, part, offset=(0.0, 0.0, 0.0)):
        """A curved label panel: a vertical sector of an annulus, about Z.

        Needed because a flat box cannot lie on a round bottle: a rectangular
        panel either sinks into the curve at its edges or floats off it in the
        middle. This emits a genuinely curved band with a real thickness, so a
        wrap label and its data panel sit ON the bottle.
        """
        cx = part["cx"] - offset[0]
        cy = part["cy"] - offset[1]
        z0 = part["z0"] - offset[2]
        z1 = part["z1"] - offset[2]
        r = part["r"]
        t = part.get("t", 0.0012)
        sides = max(2, part.get("sides", 8))
        mi = self.mat_index(part["material"])
        a0 = math.radians(part["a0"])
        a1 = math.radians(part["a1"])
        if z1 <= z0:
            raise ValueError(f"degenerate arc {part}")
        angs = [a0 + (a1 - a0) * i / sides for i in range(sides + 1)]

        def P(a, rad, z):
            return (cx + rad * math.cos(a), cy + rad * math.sin(a), z)

        def N(a, sign):
            return (sign * math.cos(a), sign * math.sin(a), 0.0)

        # outer face
        for i in range(sides):
            am = (angs[i] + angs[i + 1]) / 2
            self.add_quad(P(angs[i], r, z0), P(angs[i + 1], r, z0),
                          P(angs[i + 1], r, z1), P(angs[i], r, z1),
                          normal=N(am, 1.0), mi=mi)
        # inner face, wound the other way
        for i in range(sides):
            am = (angs[i] + angs[i + 1]) / 2
            self.add_quad(P(angs[i], r - t, z0), P(angs[i], r - t, z1),
                          P(angs[i + 1], r - t, z1), P(angs[i + 1], r - t, z0),
                          normal=N(am, -1.0), mi=mi)
        # top and bottom rims
        for z, nz in ((z1, 1.0), (z0, -1.0)):
            for i in range(sides):
                p0, p1 = P(angs[i], r, z), P(angs[i + 1], r, z)
                q0, q1 = P(angs[i], r - t, z), P(angs[i + 1], r - t, z)
                quad = [p0, p1, q1, q0] if nz > 0 else [q0, q1, p1, p0]
                self.add_quad(*quad, normal=(0.0, 0.0, nz), mi=mi)
        # the two end faces. The outward direction at a0 is -tangent and at a1
        # is +tangent, and the winding has to match or the face is inside-out
        # (found by verify_products.py: 8 flipped triangles per arc).
        for a, sgn in ((a0, -1.0), (a1, 1.0)):
            tang = (-math.sin(a) * sgn, math.cos(a) * sgn, 0.0)
            p0, p1 = P(a, r, z0), P(a, r, z1)
            q0, q1 = P(a, r - t, z0), P(a, r - t, z1)
            quad = [q0, q1, p1, p0] if sgn > 0 else [p0, p1, q1, q0]
            self.add_quad(*quad, normal=tang, mi=mi)

    def add_prism(self, cx, cy, r, z0, z1, mat, sides=10, offset=(0.0, 0.0, 0.0),
                  role="solid"):
        """Vertical n-gon prism (legs, columns, gas lifts, taps, basin bowls)."""
        cx -= offset[0]
        cy -= offset[1]
        z0 -= offset[2]
        z1 -= offset[2]
        if z1 <= z0:
            raise ValueError("degenerate prism")
        mi = self.mat_index(mat)
        ring = [(cx + r * math.cos(2 * math.pi * i / sides),
                 cy + r * math.sin(2 * math.pi * i / sides)) for i in range(sides)]
        circumference = 2 * math.pi * r
        for i in range(sides):
            ax, ay = ring[i]
            bx, by = ring[(i + 1) % sides]
            nx, ny = (ax + bx) / 2 - cx, (ay + by) / 2 - cy
            nn = math.hypot(nx, ny) or 1.0
            nx, ny = nx / nn, ny / nn
            u0 = circumference * i / sides
            u1 = circumference * (i + 1) / sides
            self.add_quad(
                (ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1),
                normal=(nx, ny, 0.0), mi=mi,
                uvs=[(u0, z0), (u1, z0), (u1, z1), (u0, z1)])
        # caps
        for z, nz in ((z0, (0, 0, -1)), (z1, (0, 0, 1))):
            base = len(self.positions)
            nz_gl = to_gltf(*nz)
            for i in range(sides):
                px, py = ring[i]
                self.positions.append(to_gltf(px, py, z))
                self.normals.append(nz_gl)
                self.uvs.append(((px - cx), (py - cy)))
            for i in range(1, sides - 1):
                if nz[2] > 0:
                    self.indices.extend((base, base + i, base + i + 1))
                else:
                    self.indices.extend((base, base + i + 1, base + i))
                self.material_of_tri.append(mi)

    def triangle_count(self) -> int:
        return len(self.indices) // 3

    def bbox(self):
        xs = [p[0] for p in self.positions]
        ys = [p[1] for p in self.positions]
        zs = [p[2] for p in self.positions]
        return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def _pack(values):
    flat = []
    for v in values:
        flat.extend(v if isinstance(v, (tuple, list)) else (v,))
    return struct.pack("<%df" % len(flat), *flat)


def _mesh_json(mb: MeshBuilder, name: str, materials: list) -> tuple[dict, bytes]:
    """Serialise one MeshBuilder into (glTF mesh dict, binary blob)."""
    blob = b""
    views, accessors, prims = [], [], []

    def add_view(data: bytes, target):
        nonlocal blob
        views.append({"buffer": 0, "byteOffset": len(blob),
                      "byteLength": len(data), "target": target})
        blob += data
        while len(blob) % 4:
            blob += b"\x00"
        return len(views) - 1

    for mi, mname in enumerate(mb.materials):
        tri_rows = [t for t, m in enumerate(mb.material_of_tri) if m == mi]
        if not tri_rows:
            continue
        # compact the vertex set for this primitive
        remap, pos, nrm, uv, idx = {}, [], [], [], []
        for t in tri_rows:
            for k in range(3):
                vi = mb.indices[t * 3 + k]
                if vi not in remap:
                    remap[vi] = len(pos)
                    pos.append(mb.positions[vi])
                    nrm.append(mb.normals[vi])
                    uv.append(mb.uvs[vi])
                idx.append(remap[vi])
        if len(pos) > 65535:
            raise ValueError(f"{name}: primitive exceeds 16-bit index range")

        v_pos = add_view(_pack(pos), ARRAY_BUFFER)
        v_nrm = add_view(_pack(nrm), ARRAY_BUFFER)
        v_uv = add_view(_pack(uv), ARRAY_BUFFER)
        v_idx = add_view(struct.pack("<%dH" % len(idx), *idx), ELEMENT_ARRAY_BUFFER)

        a_pos = len(accessors)
        accessors.append({"bufferView": v_pos, "componentType": FLOAT,
                          "count": len(pos), "type": "VEC3",
                          "min": [min(p[i] for p in pos) for i in range(3)],
                          "max": [max(p[i] for p in pos) for i in range(3)]})
        accessors.append({"bufferView": v_nrm, "componentType": FLOAT,
                          "count": len(nrm), "type": "VEC3"})
        accessors.append({"bufferView": v_uv, "componentType": FLOAT,
                          "count": len(uv), "type": "VEC2"})
        accessors.append({"bufferView": v_idx, "componentType": UNSIGNED_SHORT,
                          "count": len(idx), "type": "SCALAR"})
        prims.append({"attributes": {"POSITION": a_pos, "NORMAL": a_pos + 1,
                                     "TEXCOORD_0": a_pos + 2},
                      "indices": a_pos + 3,
                      "material": materials.index(mname), "mode": TRIANGLES})
    return {"name": name, "primitives": prims}, (blob, views, accessors)


def build_asset(asset_id: str, spec: dict, materials: dict) -> tuple[bytes, dict]:
    """Write a multi-node GLB for one furniture asset.

    spec["nodes"] maps NODE_NAME -> {"pivot": (x,y,z), "parts": [...], "kind": str}.
    "BODY" is the static part of the asset; every other node is a separate object
    (drawer, hinged door, removable shelf, ...) pivoted at its hinge or slide point.
    """
    origin = spec["origin"]
    node_names = list(spec["nodes"])
    assert "BODY" in node_names, f"{asset_id}: every asset needs a BODY node"

    # global material list for the asset = union over nodes, order-stable
    all_materials: list = []
    for nname in node_names:
        for p in spec["nodes"][nname]["parts"]:
            if p["material"] not in all_materials:
                all_materials.append(p["material"])
    unknown = [m for m in all_materials if m not in materials]
    if unknown:
        raise KeyError(f"{asset_id}: unregistered material(s) {unknown}")

    gltf_materials = []
    for name in all_materials:
        base, metal, rough = materials[name]
        gltf_materials.append({
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": [base[0], base[1], base[2], 1.0],
                "metallicFactor": metal,
                "roughnessFactor": rough,
            },
            "doubleSided": False,
        })

    # ---- build meshes, nodes, buffer ------------------------------------
    nodes_out, meshes, views, accessors = [], [], [], []
    blob = b""
    root_children = []
    body_node_index = None
    total_tris = 0
    for nname in node_names:
        nd = spec["nodes"][nname]
        pivot = nd["pivot"]
        mb = MeshBuilder()
        for p in nd["parts"]:
            shape = p.get("shape")
            if shape == "prism":
                mb.add_prism(p["cx"], p["cy"], p["r"], p["z0"], p["z1"],
                             p["material"], sides=p.get("sides", 10), offset=pivot)
            elif shape == "cyl":
                mb.add_cylinder(p, offset=pivot)
            elif shape == "arc":
                mb.add_arc(p, offset=pivot)
            elif shape == "disc":
                mb.add_disc(p, offset=pivot)
            elif shape == "tube":
                mb.add_tube(p, offset=pivot)
            else:
                mb.add_box(p, offset=pivot)
        mesh, (blob_i, views_i, acc_i) = _mesh_json(
            mb, f"SM_{asset_id}_{nname}" if nname != "BODY" else f"SM_{asset_id}",
            all_materials)
        accessor_base = len(accessors)
        view_base = len(views)
        for a in acc_i:
            # acc_i's bufferView index is local to this node's own chunk; re-base
            # it, or every node past the first reads the first node's geometry.
            # (This was a real serialisation bug: movable drawers and doors were
            # exporting the body's vertices.)
            a["bufferView"] += view_base
        accessors.extend(acc_i)
        for pr in mesh["primitives"]:                      # re-base accessor ids
            for k in ("POSITION",):
                pr["attributes"][k] += accessor_base
            pr["attributes"]["NORMAL"] += accessor_base
            pr["attributes"]["TEXCOORD_0"] += accessor_base
            pr["indices"] += accessor_base
        for v in views_i:
            v["byteOffset"] += len(blob)
            views.append(v)
        blob += blob_i
        if len(blob) % 4:
            blob += b"\x00" * (4 - len(blob) % 4)

        tris = mb.triangle_count()
        total_tris += tris
        meshes.append(mesh)

        node_name = f"SM_{asset_id}" if nname == "BODY" else f"SM_{asset_id}_{nname}"
        tx, ty, tz = to_gltf(pivot[0] - origin[0], pivot[1] - origin[1],
                             pivot[2] - origin[2])
        node = {"name": node_name, "mesh": len(meshes) - 1,
                "translation": [round(tx, 6), round(ty, 6), round(tz, 6)],
                "extras": {"part_kind": nd.get("kind", "static"),
                           "pivot_footprint": [round(v, 4) for v in pivot]}}
        nodes_out.append(node)
        if nname == "BODY":
            body_node_index = len(nodes_out) - 1
        else:
            root_children.append(len(nodes_out) - 1)

    # root node first in the array
    extras = {
        "asset_id": asset_id,
        "licence": "self-authored",
        "source_url": "https://github.com/g2code33/PPS",
        "creator": "PPS",
        "category": spec.get("category", "FURN"),
        "units": "metres",
        "footprint_origin": [round(v, 4) for v in origin],
        "size_m": [round(v, 3) for v in spec["size"]],
        "front": spec.get("front", "-y"),
        "movable_parts": [i + 1 for i in root_children],
        # PROMPT 07 boundary, stamped on every asset so the claim travels with
        # the file: these are art assets, never a source of clinical fact.
        "clinical_use": "art_only",
        "notes": spec.get("notes", ""),
    }
    # Every node index shifts by one when the root is inserted at position 0.
    # The body's index is looked up rather than assumed to be 0: a spec may list
    # its mount plate or another static node before BODY, and assuming "1" then
    # made the root its own child and orphaned a real node.
    assert body_node_index is not None, f"{asset_id}: no BODY node"
    root = {"name": f"SM_{asset_id}_ROOT",
            "children": [body_node_index + 1] + [i + 1 for i in root_children],
            "extras": extras}
    nodes_out.insert(0, root)

    doc = {
        "asset": {"version": "2.0", "generator": "PPS build_furniture_glb.py",
                  "extras": extras},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes_out,
        "meshes": meshes,
        "materials": gltf_materials,
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": views,
        "accessors": accessors,
    }

    js = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    while len(js) % 4:
        js += b" "
    bin_chunk = blob
    while len(bin_chunk) % 4:
        bin_chunk += b"\x00"
    total = 12 + 8 + len(js) + 8 + len(bin_chunk)
    glb = struct.pack("<4sII", b"glTF", 2, total)
    glb += struct.pack("<II", len(js), 0x4E4F534A) + js
    glb += struct.pack("<II", len(bin_chunk), 0x004E4942) + bin_chunk

    stats = {"asset_id": asset_id, "triangles": total_tris, "nodes": len(nodes_out),
             "movable_parts": len(root_children), "materials": len(gltf_materials),
             "bytes": total, "parts": sum(len(spec["nodes"][n]["parts"])
                                          for n in node_names)}
    return glb, stats
