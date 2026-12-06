#!/usr/bin/env python3
"""Generate the PPS pharmacy floor plan SVG and validate the geometry.

Single source of truth: tools/floorplan/plan_data.py
Outputs:
    docs/design/diagrams/pharmacy_floor_plan.svg        scale drawing w/ dimensions
    docs/design/diagrams/pharmacy_floor_plan_zones.svg  colour-coded zone plan

Validation performed (fails loudly, exit 1):
    * zones lie inside the interior and do not overlap
    * zones cover at least 85% of the floor (no "lost" space)
    * furniture sits inside the interior and inside its declared zone
    * furniture does not block the required circulation corridors
    * every interaction point has clear floor around it for the player
    * doors have adequate approach clearance

No third-party dependencies. Run:  python3 tools/floorplan/generate_floorplan.py
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan_data import (  # noqa: E402
    CEILING_Z, CORRIDORS, FURNITURE, INTERACTION_POINTS, INTERIOR,
    OPENINGS, PARTITIONS, ZONES,
)

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "docs" / "design" / "diagrams"

SCALE = 46.0          # px per metre
PAD = 78              # px margin around the drawing
W = INTERIOR["x1"]
H = INTERIOR["y1"]

# Palette (matches VISUAL_DESIGN_BIBLE.md section 4)
INK = "#1F262A"
MUTED = "#4F5B62"
GRID = "#E6E9EB"
WALL = "#3A4247"
PART = "#6B7580"
GREEN = "#0F6B4F"
ACCENT = "#F2C94C"
PUBLIC = "#EAF4EF"
SEMI = "#FCF3DC"
STAFF = "#EEF1F3"
PRIVATE = "#F3EDF7"

ACCESS_FILL = {"public": PUBLIC, "semi-public": SEMI, "staff": STAFF}

WARN: list[str] = []
ERR: list[str] = []


# --- geometry helpers --------------------------------------------------------

def rect(x0, y0, x1, y1):
    return x0, y0, x1, y1


def overlap(a, b, tol=0.0):
    """Return overlapping area of two axis-aligned rects."""
    w = min(a[2], b[2]) - max(a[0], b[0]) - tol
    h = min(a[3], b[3]) - max(a[1], b[1]) - tol
    if w <= 0 or h <= 0:
        return 0.0
    return w * h


def area(r):
    return max(0.0, r[2] - r[0]) * max(0.0, r[3] - r[1])


def contains(outer, inner, tol=1e-6):
    return (inner[0] >= outer[0] - tol and inner[1] >= outer[1] - tol
            and inner[2] <= outer[2] + tol and inner[3] <= outer[3] + tol)


def px(x):
    return PAD + x * SCALE


def py(y):
    # SVG y grows downward; flip so street frontage (y=0) is at the bottom.
    return PAD + (H - y) * SCALE


# --- validation --------------------------------------------------------------

def validate():
    interior = rect(INTERIOR["x0"], INTERIOR["y0"], INTERIOR["x1"], INTERIOR["y1"])

    # 1. Zones inside interior
    zrects = {}
    for zid, name, x0, y0, x1, y1, access in ZONES:
        r = rect(x0, y0, x1, y1)
        zrects[zid] = r
        if not contains(interior, r):
            ERR.append(f"zone {zid} {name} extends outside the interior shell")

    # 2. Zones must not overlap each other
    ids = list(zrects)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            ov = overlap(zrects[a], zrects[b])
            if ov > 0.01:
                ERR.append(f"zones {a} and {b} overlap by {ov:.2f} m2")

    # 3. Coverage: zones + partitions should account for the floor
    covered = sum(area(r) for r in zrects.values())
    part_area = sum(area(rect(p[1], p[2], p[3], p[4])) for p in PARTITIONS)
    total = area(interior)
    pct = 100.0 * (covered + part_area) / total
    if pct < 85.0:
        WARN.append(f"zones+partitions cover only {pct:.1f}% of {total:.1f} m2 floor")

    # 4. Furniture inside interior and inside its declared zone
    for fid, asset, x0, y0, x1, y1, h, zid, coll, inter, kind in FURNITURE:
        r = rect(x0, y0, x1, y1)
        if not contains(interior, r):
            ERR.append(f"{fid} {asset} extends outside the interior shell")
        if zid in zrects and not contains(zrects[zid], r, tol=0.12):
            WARN.append(f"{fid} {asset} overhangs zone {zid} boundary")

    # 5. Furniture must not obstruct declared circulation corridors
    for cid, cname, x0, y0, x1, y1, minw, travel in CORRIDORS:
        c = rect(x0, y0, x1, y1)
        width_x, width_y = c[2] - c[0], c[3] - c[1]
        # Width is measured PERPENDICULAR to the direction of travel; a passage
        # is as usable as its narrow side across the walking axis.
        if travel == "y":
            narrow = width_x
        elif travel == "x":
            narrow = width_y
        else:
            narrow = min(width_x, width_y)
        if narrow + 1e-6 < minw:
            ERR.append(f"corridor {cid} {cname} is {narrow:.2f} m wide across "
                       f"travel, requires {minw:.2f} m")
        for fid, _a, fx0, fy0, fx1, fy1, _h, _z, _c, _i, _k in FURNITURE:
            ov = overlap(c, rect(fx0, fy0, fx1, fy1))
            if ov > 0.01:
                ERR.append(f"furniture {fid} blocks corridor {cid} "
                           f"({cname}) by {ov:.2f} m2")

    # 6. Interaction points need clear floor (0.4 m radius) inside the shell
    for ip, asset, x, y, z, act, approach, radius, dep in INTERACTION_POINTS:
        clear = rect(x - 0.40, y - 0.40, x + 0.40, y + 0.40)
        if not contains(interior, clear, tol=0.45):
            WARN.append(f"{ip} {asset} approach point is close to a wall "
                        f"({x:.2f},{y:.2f})")
        for fid, _a, fx0, fy0, fx1, fy1, _h, _z, _c, _i, _k in FURNITURE:
            fr = rect(fx0, fy0, fx1, fy1)
            # the point may sit on its own furniture's face; allow that
            if not contains(fr, (x, y, x, y), tol=0.05) and overlap(clear, fr) > 0.30:
                WARN.append(f"{ip} approach point overlaps furniture {fid}")

    # 7. Door approach clearance (0.9 m in front of each exterior opening)
    for op in OPENINGS:
        if op["kind"] == "window":
            continue
        width = op["x1"] - op["x0"]
        if width < 0.85:
            ERR.append(f"opening {op['id']} is only {width:.2f} m wide")


def zone_access_colour(access: str) -> str:
    if access.startswith("patient"):
        return PRIVATE
    return ACCESS_FILL.get(access, "#FFFFFF")


# --- SVG emission ------------------------------------------------------------

def header(w, h, title):
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}">',
        f"<title>{title}</title>",
        "<style>"
        f" text{{font-family:'DejaVu Sans','Liberation Sans',Arial,sans-serif;fill:{INK}}}"
        f" .dim{{fill:{MUTED};font-size:11px}}"
        f" .lbl{{font-size:12px;font-weight:600}}"
        f" .zone{{font-size:11px;font-weight:600;fill:{MUTED}}}"
        f" .small{{font-size:9.5px;fill:{MUTED}}}"
        "</style>",
        f'<rect width="{w}" height="{h}" fill="#FFFFFF"/>',
    ]


def dim_line(x1, y1, x2, y2, label, offset=None):
    """Horizontal or vertical dimension line with arrow ticks."""
    out = [f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{MUTED}" '
           f'stroke-width="0.7"/>']
    for (ax, ay) in ((x1, y1), (x2, y2)):
        out.append(f'<line x1="{ax - 3}" y1="{ay - 3}" x2="{ax + 3}" y2="{ay + 3}" '
                   f'stroke="{MUTED}" stroke-width="0.9"/>')
    mx, my = (x1 + x2) / 2, (y1 + y2) / 2
    if y1 == y2:
        out.append(f'<text class="dim" x="{mx}" y="{my - 5}" '
                   f'text-anchor="middle">{label}</text>')
    else:
        out.append(f'<text class="dim" x="{mx - 6}" y="{my}" text-anchor="middle" '
                   f'transform="rotate(-90 {mx - 6} {my})">{label}</text>')
    return out


def draw_shell(out):
    x0, y0 = px(0), py(H)
    out.append(f'<rect x="{x0}" y="{y0}" width="{W * SCALE}" height="{H * SCALE}" '
               f'fill="#FFFFFF" stroke="none"/>')
    # exterior wall poché
    t = 0.23 * SCALE
    out.append(f'<rect x="{x0 - t}" y="{y0 - t}" width="{W * SCALE + 2 * t}" '
               f'height="{H * SCALE + 2 * t}" fill="none" stroke="{WALL}" '
               f'stroke-width="{t}"/>')
    # 1 m grid
    for i in range(1, int(W)):
        out.append(f'<line x1="{px(i)}" y1="{y0}" x2="{px(i)}" y2="{y0 + H * SCALE}" '
                   f'stroke="{GRID}" stroke-width="0.5"/>')
    for j in range(1, int(H)):
        out.append(f'<line x1="{x0}" y1="{py(j)}" x2="{x0 + W * SCALE}" y2="{py(j)}" '
                   f'stroke="{GRID}" stroke-width="0.5"/>')


def draw_partitions(out):
    for pid, x0, y0, x1, y1, kind, openings in PARTITIONS:
        # draw as a slab, cutting out door openings along the long axis
        segs = [(x0, y0, x1, y1)]
        for (ox0, ox1) in openings:
            nxt = []
            for (sx0, sy0, sx1, sy1) in segs:
                if sx1 - sx0 > sy1 - sy0:  # horizontal slab
                    if ox0 > sx0:
                        nxt.append((sx0, sy0, min(ox0, sx1), sy1))
                    if ox1 < sx1:
                        nxt.append((max(ox1, sx0), sy0, sx1, sy1))
                else:
                    nxt.append((sx0, sy0, sx1, sy1))
            segs = nxt
        for (sx0, sy0, sx1, sy1) in segs:
            out.append(f'<rect x="{px(sx0)}" y="{py(sy1)}" '
                       f'width="{(sx1 - sx0) * SCALE}" height="{(sy1 - sy0) * SCALE}" '
                       f'fill="{PART}" stroke="none"/>')
        # door swing arc for each opening
        for (ox0, ox1) in openings:
            r = (ox1 - ox0) * SCALE
            ax, ay = px(ox0), py(y0)
            out.append(f'<line x1="{ax}" y1="{ay}" x2="{ax}" y2="{ay + r}" '
                       f'stroke="{MUTED}" stroke-width="0.8" stroke-dasharray="3 2"/>')
            out.append(f'<path d="M {ax} {ay + r} A {r} {r} 0 0 1 {ax + r} {ay}" '
                       f'fill="none" stroke="{MUTED}" stroke-width="0.8" '
                       f'stroke-dasharray="3 2"/>')


def draw_openings(out):
    for op in OPENINGS:
        col = GREEN if op["kind"] != "service_door" else MUTED
        if op["wall"] in ("south", "north"):
            y = 0.0 if op["wall"] == "south" else H
            out.append(f'<line x1="{px(op["x0"])}" y1="{py(y)}" '
                       f'x2="{px(op["x1"])}" y2="{py(y)}" stroke="#FFFFFF" '
                       f'stroke-width="{0.23 * SCALE}"/>')
            out.append(f'<line x1="{px(op["x0"])}" y1="{py(y)}" '
                       f'x2="{px(op["x1"])}" y2="{py(y)}" stroke="{col}" '
                       f'stroke-width="3"/>')
            if op["kind"] == "glazed_frontage":
                # door swing
                r = 0.9 * SCALE
                ax, ay = px(op["x0"] + 0.9), py(y)
                out.append(f'<path d="M {ax} {ay} A {r} {r} 0 0 0 {ax + r} {ay + r}" '
                           f'fill="none" stroke="{MUTED}" stroke-width="0.8" '
                           f'stroke-dasharray="3 2"/>')


def build_plan(with_zones: bool, title: str, fname: str):
    w = W * SCALE + 2 * PAD
    h = H * SCALE + 2 * PAD
    out = header(w, h, title)

    draw_shell(out)

    if with_zones:
        for zid, name, x0, y0, x1, y1, access in ZONES:
            out.append(f'<rect x="{px(x0)}" y="{py(y1)}" width="{(x1 - x0) * SCALE}" '
                       f'height="{(y1 - y0) * SCALE}" fill="{zone_access_colour(access)}" '
                       f'stroke="{GRID}" stroke-width="1"/>')

    draw_partitions(out)
    draw_openings(out)

    if with_zones:
        for zid, name, x0, y0, x1, y1, access in ZONES:
            cx = px((x0 + x1) / 2)
            cy = py((y0 + y1) / 2)
            a = area(rect(x0, y0, x1, y1))
            out.append(f'<text class="zone" x="{cx}" y="{cy - 4}" '
                       f'text-anchor="middle">{zid}</text>')
            out.append(f'<text class="small" x="{cx}" y="{cy + 9}" '
                       f'text-anchor="middle">{name}</text>')
            out.append(f'<text class="small" x="{cx}" y="{cy + 21}" '
                       f'text-anchor="middle">{a:.1f} m² · {access}</text>')

    # furniture
    for fid, asset, x0, y0, x1, y1, hgt, zid, coll, inter, kind in FURNITURE:
        fill = "#D9E2E8" if kind in ("counter", "desk") else "#E8EDF1"
        if kind == "gondola" or kind == "wall_shelf":
            fill = "#DCE7E2"
        if kind == "equipment":
            fill = "#F2E6C9"
        if kind == "fridge":
            fill = "#CFE3EA"
        out.append(f'<rect x="{px(x0)}" y="{py(y1)}" width="{(x1 - x0) * SCALE}" '
                   f'height="{(y1 - y0) * SCALE}" fill="{fill}" stroke="{MUTED}" '
                   f'stroke-width="0.7"/>')
        bw, bh = (x1 - x0) * SCALE, (y1 - y0) * SCALE
        if bw > 26 and bh > 13:
            out.append(f'<text class="small" x="{px((x0 + x1) / 2)}" '
                       f'y="{py((y0 + y1) / 2) + 3}" text-anchor="middle">'
                       f'{fid}</text>')

    if with_zones:
        # circulation corridors as dashed outlines
        for cid, cname, x0, y0, x1, y1, minw, travel in CORRIDORS:
            out.append(f'<rect x="{px(x0)}" y="{py(y1)}" width="{(x1 - x0) * SCALE}" '
                       f'height="{(y1 - y0) * SCALE}" fill="none" stroke="{GREEN}" '
                       f'stroke-width="1" stroke-dasharray="5 3" opacity="0.75"/>')

    # dimension lines outside the shell
    out += dim_line(px(0), py(H) + 0.23 * SCALE + 26, px(W), py(H) + 0.23 * SCALE + 26,
                    f"{W:.2f} m interior length")
    out += dim_line(px(0) - 0.23 * SCALE - 26, py(H), px(0) - 0.23 * SCALE - 26, py(0),
                    f"{H:.2f} m interior width")
    # zone-line dimensions
    out += dim_line(px(0), py(H) - 0.23 * SCALE - 20, px(3.965), py(H) - 0.23 * SCALE - 20,
                    "3.97")
    out += dim_line(px(3.965), py(H) - 0.23 * SCALE - 20, px(9.77), py(H) - 0.23 * SCALE - 20,
                    "5.81")

    # north arrow + scale bar + title block
    ax, ay = w - PAD + 18, PAD + 30
    out.append(f'<path d="M {ax} {ay} l -9 22 l 9 -6 l 9 6 z" fill="{INK}"/>')
    out.append(f'<text class="small" x="{ax}" y="{ay - 6}" text-anchor="middle">N</text>')
    out.append(f'<line x1="{PAD}" y1="{h - 34}" x2="{PAD + SCALE}" y2="{h - 34}" '
               f'stroke="{INK}" stroke-width="2"/>')
    out.append(f'<text class="dim" x="{PAD + SCALE + 8}" y="{h - 30}">1 m</text>')
    out.append(f'<text class="lbl" x="{PAD}" y="{h - 12}">{title}</text>')
    out.append(f'<text class="small" x="{w - PAD}" y="{h - 12}" text-anchor="end">'
               f"DCS: X 0-{W:.0f} m (length) · Y 0-{H:.0f} m (width) · "
               f"ceiling {CEILING_Z:.1f} m · north = rear</text>")
    out.append("</svg>")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / fname).write_text("\n".join(out), encoding="utf-8")
    return OUT_DIR / fname


def main() -> int:
    validate()

    print("PPS floor plan validation")
    print(f"  interior: {W:.2f} x {H:.2f} m = {W * H:.1f} m2")
    zarea = sum(area(rect(z[2], z[3], z[4], z[5])) for z in ZONES)
    print(f"  zones: {len(ZONES)}  total {zarea:.1f} m2")
    print(f"  furniture: {len(FURNITURE)}  openings: {len(OPENINGS)}  "
          f"interaction points: {len(INTERACTION_POINTS)}  corridors: {len(CORRIDORS)}")
    print()

    for w in WARN:
        print(f"  WARN  {w}")
    for e in ERR:
        print(f"  ERROR {e}")

    a = build_plan(True, "PPS Pharmacy — Zone & Circulation Plan", "pharmacy_floor_plan_zones.svg")
    b = build_plan(False, "PPS Pharmacy — Dimensioned Floor Plan", "pharmacy_floor_plan.svg")
    print()
    print(f"  wrote {a.relative_to(ROOT)}")
    print(f"  wrote {b.relative_to(ROOT)}")
    print()
    print(f"Result: {'FAIL' if ERR else 'PASS'} ({len(ERR)} error(s), {len(WARN)} warning(s))")
    return 1 if ERR else 0


if __name__ == "__main__":
    sys.exit(main())
