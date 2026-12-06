#!/usr/bin/env python3
"""Render the PPS medicines + clinical equipment preview catalogue.

Produces, with no dependencies beyond the standard library:

    docs/design/diagrams/product_catalogue.png        medicine packaging, one
                                                      labelled cell per type
    docs/design/diagrams/equipment_catalogue.png      clinical equipment
    docs/design/diagrams/product_shelf_display.png    a merchandised shelf bay
                                                      populated with the pack
                                                      types, for size and
                                                      proportion checking

This is the preview catalogue PROMPT 07 asks for: it shows what each packaging
type looks like, that the types are distinguishable from each other, and that a
mixed shelf reads as a pharmacy shelf rather than a repeated box.

It reuses the furniture collection's software rasteriser (flat shading, one
light, painter's algorithm) — it is a geometry and silhouette check, NOT a
render, and must never be used to judge material quality or to read clinical
information off the art. By design there is nothing to read: every label is a
plain colour band over a blank data panel.

Run: python3 tools/products/render_catalogue.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/products"))
sys.path.insert(0, str(ROOT / "tools/furniture"))
from product_spec import ASSETS, MATERIALS                     # noqa: E402
import render_furniture as rf                                 # noqa: E402

# The furniture renderer resolves materials from the furniture + shell libraries;
# register ours in the same table so shading and glass look identical.
rf.FMAT.update(MATERIALS)

DIAGRAMS = ROOT / "docs/design/diagrams"
PACK_SHEET = "product_catalogue.png"
EQUIP_SHEET = "equipment_catalogue.png"
SHELF_VIEW = "product_shelf_display.png"


def quads_for_part(part):
    """Turn one spec part into (verts, normal, material) quads.

    Boxes are handled by the furniture renderer. Cylinders are expanded here
    because the product spec is the first collection to use them heavily.
    """
    shape = part.get("shape")
    if shape == "arc":
        cx, cy, r, t = part["cx"], part["cy"], part["r"], part.get("t", 0.0012)
        z0, z1, sides = part["z0"], part["z1"], max(2, part.get("sides", 8))
        mat = part["material"]
        a0, a1 = math.radians(part["a0"]), math.radians(part["a1"])
        angs = [a0 + (a1 - a0) * i / sides for i in range(sides + 1)]

        def P(a, rad, z):
            return (cx + rad * math.cos(a), cy + rad * math.sin(a), z)

        for i in range(sides):
            am = (angs[i] + angs[i + 1]) / 2
            n = (math.cos(am), math.sin(am), 0.0)
            yield ([P(angs[i], r, z0), P(angs[i + 1], r, z0),
                    P(angs[i + 1], r, z1), P(angs[i], r, z1)], n, mat)
        for a, sgn in ((a0, -1.0), (a1, 1.0)):
            n = (-math.sin(a) * sgn, math.cos(a) * sgn, 0.0)
            yield ([P(a, r, z0), P(a, r, z1), P(a, r - t, z1), P(a, r - t, z0)],
                   n, mat)
        return
    if shape == "tube":
        cx, cy, z, r = part["cx"], part["cy"], part["z"], part["r"]
        rx, ry = part["rx"], part["ry"]
        segs, sides, mat = part.get("segs", 24), part.get("sides", 8), part["material"]
        a0, a1 = math.radians(part.get("a0", 0.0)), math.radians(part.get("a1", 360.0))
        closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
        n_path = segs if closed else segs + 1

        def centre(i):
            a = a0 + (a1 - a0) * (i / segs)
            return (cx + rx * math.cos(a), cy + ry * math.sin(a), z), a

        def ring(i):
            c, a = centre(i)
            t = (-rx * math.sin(a), ry * math.cos(a))
            n = math.hypot(*t) or 1.0
            nx, ny = t[1] / n, -t[0] / n
            return [(c[0] + r * math.cos(2 * math.pi * j / sides) * nx,
                     c[1] + r * math.cos(2 * math.pi * j / sides) * ny,
                     c[2] + r * math.sin(2 * math.pi * j / sides))
                    for j in range(sides)]
        rings = [ring(i) for i in range(n_path)]
        for i in range(segs):
            ra, rb = rings[i], rings[(i + 1) % n_path]
            for j in range(sides):
                jn = (j + 1) % sides
                yield ([ra[j], rb[j], rb[jn], ra[jn]], (0.0, 0.0, 1.0), mat)
        return
    if shape == "disc":
        cx, cz, r, y = part["cx"], part["cz"], part["r"], part["cy"]
        sides, mat = part.get("sides", 12), part["material"]
        ring = [(cx + r * math.cos(2 * math.pi * i / sides),
                 cz + r * math.sin(2 * math.pi * i / sides)) for i in range(sides)]
        for i in range(1, sides - 1):
            yield ([(cx, y, cz), (ring[i][0], y, ring[i][1]),
                    (ring[i + 1][0], y, ring[i + 1][1])], (0.0, -1.0, 0.0), mat)
        return
    if shape != "cyl":
        yield from rf.quads_for(part)
        return
    axis, r, sides = part.get("axis", "z"), part["r"], part.get("sides", 12)
    a0, a1, b, c = part["a0"], part["a1"], part["b"], part["c"]
    mat = part["material"]

    def place(a, u, v):
        if axis == "z":
            return (u + b, v + c, a)
        if axis == "y":
            return (u + b, a, v + c)
        return (a, u + b, v + c)

    def normal(u, v):
        if axis == "z":
            return (u, v, 0.0)
        if axis == "y":
            return (u, 0.0, v)
        return (0.0, u, v)

    ring = [(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides))
            for i in range(sides)]
    for i in range(sides):
        ux, uy = ring[i]
        vx, vy = ring[(i + 1) % sides]
        nx, ny = (ux + vx) / 2, (uy + vy) / 2
        nn = math.hypot(nx, ny) or 1.0
        yield ([place(a0, ux, uy), place(a0, vx, vy), place(a1, vx, vy), place(a1, ux, uy)],
               normal(nx / nn, ny / nn), mat)
    for a, sign in ((a0, -1.0), (a1, 1.0)):
        verts = [place(a, ux, uy) for ux, uy in ring]
        for i in range(1, sides - 1):
            tri = [verts[0], verts[i], verts[i + 1]] if sign > 0 else \
                  [verts[0], verts[i + 1], verts[i]]
            yield (tri, normal(0.0, 0.0) if axis == "z" else
                   ((sign, 0.0, 0.0) if axis == "x" else (0.0, sign, 0.0)), mat)


def asset_quads(asset, translate=(0.0, 0.0, 0.0), explode=0.0):
    """All quads of one product asset, optionally with movable parts pulled out."""
    out = []
    size = asset["size"]
    centre = (size[0] / 2, size[1] / 2, size[2] / 2)
    for name, node in asset["nodes"].items():
        off = list(translate)
        if explode and name != "BODY":
            p = node["pivot"]
            for i in (0, 1, 2):
                d = p[i] - centre[i]
                if abs(d) < 1e-6:
                    continue
                off[i] += (1 if d > 0 else -1) * 0.55 * size[i] * explode
        for part in node["parts"]:
            for verts, n, mat in quads_for_part(part):
                out.append(([(v[0] + off[0], v[1] + off[1], v[2] + off[2]) for v in verts],
                            n, mat))
    return out


def catalogue(out_path, ids, title, subtitle, cols=4, cell_w=360, cell_h=300,
              explode=0.55):
    rows = math.ceil(len(ids) / cols)
    pad_top = 64
    W, H = cols * cell_w, pad_top + rows * cell_h + 24
    img = rf.background(W, H)
    rf.text(img, 18, 14, title, scale=3)
    rf.text(img, 18, 40, subtitle, scale=1, colour=(90, 96, 104))

    for i, aid in enumerate(ids):
        asset = ASSETS[aid]
        cx, cy = (i % cols) * cell_w, pad_top + (i // cols) * cell_h
        sx, sy, sz = asset["size"]
        radius = 0.5 * math.sqrt(sx * sx + sy * sy + sz * sz)
        # frame on the bounding sphere, from front-left and slightly above, so the
        # front face (the -Y label face) is the one the camera sees
        cam = (sx / 2 - radius * 1.9, sy / 2 - radius * 2.8, radius * 1.35 + sz * 0.7)
        target = (sx / 2, sy / 2, sz * 0.48)
        focal = min(cell_w, cell_h) * 1.15
        v = rf.View(cell_w, cell_h, cam, target, focal)
        v.draw(asset_quads(asset, explode=explode))
        for y in range(cell_h):
            img[cy + y][cx:cx + cell_w] = v.img[y]

        # label plate
        for y in range(cy + cell_h - 40, cy + cell_h - 4):
            for x in range(cx + 4, cx + cell_w - 4):
                img[y][x] = (238, 240, 243)
        label = aid.replace("PPS_PROD_", "").replace("PPS_", "")
        rf.text(img, cx + 10, cy + cell_h - 36, label[:40], scale=2)
        rf.text(img, cx + 10, cy + cell_h - 18,
                f"{sx * 1000:.0f} X {sy * 1000:.0f} X {sz * 1000:.0f} MM", scale=1,
                colour=(90, 96, 104))
        moving = len([n for n in asset["nodes"] if n != "BODY"])
        if moving:
            tag = f"{moving} MOVING"
            rf.text(img, cx + cell_w - 14 - 6 * len(tag), cy + cell_h - 18, tag,
                    scale=1, colour=(60, 96, 76))
        for x in range(cx, cx + cell_w):
            img[cy][x] = (216, 220, 226)
            img[cy + cell_h - 1][x] = (216, 220, 226)
        for y in range(cy, cy + cell_h):
            img[y][cx] = (216, 220, 226)

    rf.write_png(out_path, img)
    return out_path


def shelf_view(out_path):
    """A merchandised wall-shelf bay: the real test of packaging proportions.

    Uses the approved 1.80 m wall shelf (F06) shelf pitch — tiers at 0.40 / 0.90 /
    1.50 m — and lays stock out at a plausible facing and row depth. What this
    proves is that the pack types read as different objects at bay scale, which
    is the requirement in PROMPT 07 ("packaging must be visually
    distinguishable by type").
    """
    bay_w, bay_d = 0.62, 0.30
    tiers = (0.40, 0.90, 1.50)
    rows = [
        # (tier index, ids facing left to right across the bay)
        (0, ["PPS_PROD_BOTTLE_A", "PPS_PROD_CARTON_A", "PPS_PROD_SYRUP_BOTTLE",
             "PPS_PROD_CREAM_TUBE", "PPS_PROD_SACHET", "PPS_PROD_SUSPENSION_BOTTLE"]),
        (1, ["PPS_PROD_CARTON_B", "PPS_PROD_BOTTLE_CAPSULE", "PPS_PROD_EYEDROP",
             "PPS_PROD_BLISTER", "PPS_PROD_INHALER", "PPS_PROD_ORAL_SYRINGE"]),
        (2, ["PPS_PROD_DISPENSED_BAG", "PPS_PROD_MEASURING_SPOON",
             "PPS_PROD_STORAGE_CONTAINER", "PPS_PROD_CARTON_A"]),
    ]
    quads = []
    # the bay itself: decks, back and a top rail only. The end panels are left
    # out for the same reason the furniture room view drops the near walls: a
    # painter's algorithm cannot sort a long thin panel against the stock in
    # front of it, and an opaque end panel simply covers the bay.

    for z in tiers:
        quads += list(rf.quads_for({"x0": 0.0, "y0": 0.33, "z0": z - 0.025,
                                    "x1": bay_w, "y1": 0.33 + bay_d, "z1": z,
                                    "material": "PPS_MAT_LAMINATE_SHELF"})) \
            if "PPS_MAT_LAMINATE_SHELF" in MATERIALS else \
            list(rf.quads_for({"x0": 0.0, "y0": 0.33, "z0": z - 0.025,
                               "x1": bay_w, "y1": 0.33 + bay_d, "z1": z,
                               "material": "PPS_MAT_BOARD_CARTON"}))
    for spec in ({"x0": 0.0, "y0": 0.62, "z0": 0.0, "x1": bay_w, "y1": 0.64,
                  "z1": 1.80, "material": "PPS_MAT_BOARD_CARTON"},
                 {"x0": 0.0, "y0": 0.33, "z0": 1.77, "x1": bay_w, "y1": 0.64,
                  "z1": 1.80, "material": "PPS_MAT_BOARD_CARTON"}):
        quads += list(rf.quads_for(spec))

    stock = []
    for tier_i, ids in rows:
        z = tiers[tier_i]
        x = 0.03
        # cycle the tier's range until the facing is full: a merchandised shelf is
        # packed, and gaps would hide exactly the proportion comparison this view
        # exists to make
        i = 0
        while True:
            aid = ids[i % len(ids)]
            asset = ASSETS[aid]
            sx, sy = asset["size"][0], asset["size"][1]
            if x + sx > bay_w - 0.03:
                break
            # two facings deep, back row first so the painter's algorithm gets it right
            for depth in (1, 0):
                y = 0.33 + 0.045 + depth * (sy + 0.03)
                stock += asset_quads(asset, translate=(x, y, z))
            x += sx + 0.018
            i += 1

    # doll's-house framing: front-left, slightly above, looking across the bay
    cam = (0.06, -1.30, 1.30)
    target = (bay_w / 2, 0.50, 1.02)
    v = rf.View(1000, 1000, cam, target, 1000)
    # two passes, not one: the carcass first, then the stock, so a shelf deck can
    # never be painted over the packets standing on it
    v.draw(quads)
    v.draw(stock)
    rf.text(v.img, 16, 14, "PPS SHELF BAY - PACKAGING PROPORTIONS", scale=3)
    rf.text(v.img, 16, 40, "F06 1.80 M WALL SHELF, TIERS AT 0.40 / 0.90 / 1.50 M - "
                          "SHADED GEOMETRY CHECK, NOT A RENDER", scale=1,
            colour=(90, 96, 104))
    rf.write_png(out_path, v.img)
    return out_path


if __name__ == "__main__":
    pack = sorted(a for a, s in ASSETS.items() if s["category"] == "PROD")
    equip = sorted(a for a, s in ASSETS.items() if s["category"] in ("EQUIP", "ELEC"))

    p1 = catalogue(DIAGRAMS / PACK_SHEET, pack,
                   "PPS MEDICINES AND PACKAGING - PREVIEW CATALOGUE",
                   f"{len(pack)} TYPES - NO MEDICINE NAME, STRENGTH OR DOSE ON ANY LABEL - "
                   "FORM IS CARRIED BY GEOMETRY AND A BLANK DATA PANEL")
    print("wrote", p1.relative_to(ROOT))
    p2 = catalogue(DIAGRAMS / EQUIP_SHEET, equip,
                   "PPS CLINICAL EQUIPMENT - PREVIEW CATALOGUE",
                   f"{len(equip)} DEVICES - EVERY DISPLAY IS BLANK - ART IS NOT CLINICAL EVIDENCE")
    print("wrote", p2.relative_to(ROOT))
    p3 = shelf_view(DIAGRAMS / SHELF_VIEW)
    print("wrote", p3.relative_to(ROOT))
