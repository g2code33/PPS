#!/usr/bin/env python3
"""Author the environmental props the environment needs but the register lists as
unbuilt: posters, notice board, queue posts, bins, trays, stationery, cartons.

Why a new producer rather than extending furniture_spec.py:

  * these are PROP-category assets (triangle ceiling 3 000, ≤1 000 typical) and
    they are scattered — a poster is 15 mm thick, a queue post is a 1 m pole.
    Furniture assets are dimensioned from approved footprints; these are
    dimensioned from the *wall or surface they hang on*.
  * they must be authored at the correct mounting height, which the furniture
    producer has no concept of.

What is generated here is deliberately simple: every prop is boxes, prisms and
tubes with the shared PPS_MAT_* library. No text, no clinical claim, no medicine
identity — a poster is a rectangle of paper, a label strip is a colour band.
Text belongs to the UI layer, where it can be localised and reviewed.

Run:
    python3 tools/environment/build_props_glb.py
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "furniture"))
from glb_kit import MeshBuilder, build_asset                  # noqa: E402

OUT_DIR = ROOT / "assets" / "prop"
REPORT = ROOT / "docs" / "production" / "PROP_BUILD_REPORT.json"


# ---------------------------------------------------------------------------
# Extra materials used only by props. Appended to the shared library so the
# whole environment still has ONE material set.
# ---------------------------------------------------------------------------
MATERIALS = {
    "PPS_MAT_PAPER_PRINT":       ((0.95, 0.94, 0.90), 0.0, 0.80),
    "PPS_MAT_CORK":              ((0.62, 0.46, 0.30), 0.0, 0.92),
    "PPS_MAT_TIMBER_FRAME":      ((0.42, 0.30, 0.20), 0.0, 0.65),
    "PPS_MAT_METAL_BRUSHED":     ((0.72, 0.74, 0.75), 1.0, 0.40),
    "PPS_MAT_PLASTIC_BLACK":     ((0.09, 0.09, 0.10), 0.0, 0.60),
    "PPS_MAT_PLASTIC_WHITE":     ((0.92, 0.92, 0.91), 0.0, 0.50),
    "PPS_MAT_PLASTIC_BLUE":      ((0.18, 0.35, 0.62), 0.0, 0.55),
    "PPS_MAT_PLASTIC_YELLOW":    ((0.86, 0.66, 0.12), 0.0, 0.55),
    "PPS_MAT_BOARD_KRAFT":       ((0.60, 0.45, 0.28), 0.0, 0.88),
    "PPS_MAT_FABRIC_BELT":       ((0.12, 0.12, 0.14), 0.0, 0.90),
    "PPS_MAT_GLASS_SCREEN":      ((0.10, 0.12, 0.16), 0.0, 0.12),
    "PPS_MAT_PAINT_METAL_WHITE": ((0.93, 0.93, 0.92), 0.0, 0.55),
    "PPS_MAT_ACRYLIC_GREEN":     ((0.06, 0.42, 0.28), 0.0, 0.45),
    "PPS_MAT_ACRYLIC_PRINT":     ((0.90, 0.91, 0.90), 0.0, 0.40),
    "PPS_MAT_LAMINATE_STAINLESS": ((0.78, 0.79, 0.80), 1.0, 0.30),
    "PPS_MAT_RUBBER":            ((0.13, 0.13, 0.14), 0.0, 0.95),
}


def B(x0, y0, z0, x1, y1, z1, material, role="solid"):
    if not (x1 > x0 and y1 > y0 and z1 > z0):
        raise ValueError(f"degenerate box {(x0, y0, z0)}-{(x1, y1, z1)}")
    return {"x0": x0, "y0": y0, "z0": z0, "x1": x1, "y1": y1, "z1": z1,
            "material": material, "role": role}


def P(cx, cy, r, z0, z1, material, sides=12, role="solid"):
    return {"shape": "prism", "cx": cx, "cy": cy, "r": r,
            "z0": z0, "z1": z1, "material": material, "sides": sides, "role": role}


def one(parts, size, notes, interactive, mount="floor", register_id=None):
    """Wrap a flat part list as a single-node asset on its base-centre origin."""
    ox, oy = size[0] / 2.0, size[1] / 2.0
    return {
        "size": size,
        "origin": (ox, oy, 0.0),
        "category": "PROP",
        "front": "-y",
        "placement": {"x0": 0.0, "y0": 0.0, "x1": size[0], "y1": size[1]},
        "collision": [],
        "mount": mount,
        "interactive": interactive,
        "notes": notes,
        "nodes": {"BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static",
                           "parts": parts}},
    }


# ---------------------------------------------------------------------------
# Prop geometry. Local frame: X = width, Y = depth (front is -Y), Z = up from
# the base of the prop. Mounting height is applied at placement time, so a wall
# poster is authored standing on its bottom edge.
# ---------------------------------------------------------------------------

def poster_frame():
    """A4-ish frame, 420 x 600 mm, with a 25 mm moulding and a paper face."""
    w, h, t = 0.42, 0.60, 0.015
    p = [
        B(0, 0, 0, w, t, h, "PPS_MAT_PAINT_METAL_WHITE", "frame_back"),
        B(0.025, -0.004, 0.025, w - 0.025, 0.004, h - 0.025,
          "PPS_MAT_PAPER_PRINT", "paper"),
        # moulding: four 25 mm strips standing 8 mm proud of the paper
        B(0, 0, 0, w, 0.008, 0.025, "PPS_MAT_PAINT_METAL_WHITE", "moulding"),
        B(0, 0, h - 0.025, w, 0.008, h, "PPS_MAT_PAINT_METAL_WHITE", "moulding"),
        B(0, 0, 0.025, 0.025, 0.008, h - 0.025, "PPS_MAT_PAINT_METAL_WHITE", "moulding"),
        B(w - 0.025, 0, 0.025, w, 0.008, h - 0.025,
          "PPS_MAT_PAINT_METAL_WHITE", "moulding"),
    ]
    return one(p, (w, t, h),
               "Health poster frame, 420 x 600 mm, 15 mm moulding in white, paper "
               "face left blank: printed artwork is a texture and a reviewed "
               "clinical claim, neither of which belongs in geometry.", True,
               mount="wall", register_id="PPS_PROP_POSTER_FRAME")


def notice_board():
    w, h, t = 0.60, 0.45, 0.03
    p = [
        B(0, 0, 0, w, t, h, "PPS_MAT_TIMBER_FRAME", "frame"),
        B(0.03, -0.006, 0.03, w - 0.03, 0.006, h - 0.03, "PPS_MAT_CORK", "cork"),
    ]
    # a few pinned notices, deliberately not aligned: the brief asks for
    # "slightly untidy" because a perfectly arranged board looks like a prop
    for (x, y, z, nw, nh, rot) in ((0.07, 0.0, 0.30, 0.13, 0.09, 0),
                                   (0.22, 0.0, 0.28, 0.11, 0.12, 0),
                                   (0.36, 0.0, 0.31, 0.16, 0.08, 0),
                                   (0.12, 0.0, 0.13, 0.20, 0.07, 0),
                                   (0.40, 0.0, 0.14, 0.10, 0.10, 0)):
        p.append(B(x, -0.010, z, x + nw, -0.006, z + nh,
                   "PPS_MAT_PAPER_PRINT", "notice"))
    return one(p, (w, t, h),
               "Community notice board, 600 x 450 mm: timber frame, cork face, "
               "five pinned notices at slightly uneven heights.", True, mount="wall")


def queue_post():
    p = [P(0.175, 0.175, 0.175, 0.0, 0.03, "PPS_MAT_RUBBER", 16, "base"),
         P(0.175, 0.175, 0.028, 0.03, 0.90, "PPS_MAT_METAL_BRUSHED", 12, "pole"),
         P(0.175, 0.175, 0.052, 0.90, 0.95, "PPS_MAT_PLASTIC_BLACK", 12, "head"),
         # belt cassette on the head, pointing along +Y (towards the partner post)
         B(0.145, 0.175, 0.885, 0.205, 0.30, 0.945, "PPS_MAT_PLASTIC_BLACK", "cassette"),
         B(0.160, 0.20, 0.895, 0.190, 0.30, 0.905, "PPS_MAT_FABRIC_BELT", "belt")]
    return one(p, (0.35, 0.30, 0.95),
               "Retractable-belt queue post, 350 mm base, 950 mm high, with a "
               "cassette head and 400 mm of belt. Two posts mark the counter "
               "approach (C4) without narrowing it.", False)


def magazine_rack():
    p = [
        B(0, 0, 0, 0.40, 0.30, 0.03, "PPS_MAT_TIMBER_FRAME", "base"),
        B(0, 0, 0.03, 0.02, 0.30, 0.60, "PPS_MAT_TIMBER_FRAME", "side"),
        B(0.38, 0, 0.03, 0.40, 0.30, 0.60, "PPS_MAT_TIMBER_FRAME", "side"),
        B(0, 0.28, 0.03, 0.40, 0.30, 0.60, "PPS_MAT_TIMBER_FRAME", "back"),
    ]
    for i, z in enumerate((0.10, 0.28, 0.46)):
        p.append(B(0.02, 0.02, z, 0.38, 0.26, z + 0.012,
                   "PPS_MAT_TIMBER_FRAME", "tier"))
        for k in range(3):
            x = 0.05 + k * 0.11
            p.append(B(x, 0.03, z + 0.012, x + 0.10, 0.055, z + 0.14,
                       "PPS_MAT_PAPER_PRINT", "magazine"))
    return one(p, (0.40, 0.30, 0.60),
               "Timber magazine rack, 400 x 300 x 600 mm, three tiers holding "
               "health leaflets and magazines.", False)


def bin_general():
    p = [P(0.14, 0.14, 0.13, 0.02, 0.44, "PPS_MAT_PLASTIC_BLACK", 16, "body"),
         P(0.14, 0.14, 0.145, 0.44, 0.47, "PPS_MAT_PLASTIC_BLACK", 16, "rim"),
         B(0.02, 0.255, 0.0, 0.10, 0.285, 0.03, "PPS_MAT_PLASTIC_BLACK", "pedal"),
         # liner showing at the rim, which is what makes a bin read as in use
         P(0.14, 0.14, 0.125, 0.40, 0.455, "PPS_MAT_PLASTIC_WHITE", 14, "liner")]
    return one(p, (0.28, 0.285, 0.47),
               "Pedal waste bin, 280 mm diameter, 470 mm high, with a liner "
               "showing at the rim.", False)


def bin_sharps():
    p = [B(0, 0, 0, 0.20, 0.20, 0.22, "PPS_MAT_PLASTIC_YELLOW", "body"),
         B(-0.005, -0.005, 0.22, 0.205, 0.205, 0.25, "PPS_MAT_PLASTIC_BLACK", "lid"),
         B(0.055, 0.048, 0.24, 0.145, 0.152, 0.252, "PPS_MAT_PLASTIC_WHITE", "aperture")]
    return one(p, (0.205, 0.205, 0.25),
               "Sharps container, 205 x 205 x 250 mm, yellow with a black lid and "
               "a drop aperture. ", True)


def dispensing_tray():
    p = [B(0, 0, 0, 0.28, 0.20, 0.006, "PPS_MAT_LAMINATE_STAINLESS", "floor"),
         B(0, 0, 0.006, 0.28, 0.012, 0.030, "PPS_MAT_LAMINATE_STAINLESS", "lip"),
         B(0, 0.188, 0.006, 0.28, 0.20, 0.040, "PPS_MAT_LAMINATE_STAINLESS", "lip"),
         B(0, 0, 0.006, 0.012, 0.20, 0.040, "PPS_MAT_LAMINATE_STAINLESS", "side"),
         B(0.268, 0, 0.006, 0.28, 0.20, 0.040, "PPS_MAT_LAMINATE_STAINLESS", "side"),
         B(0.30, 0.06, 0.0, 0.345, 0.075, 0.006, "PPS_MAT_PLASTIC_BLUE", "spatula")]
    return one(p, (0.345, 0.20, 0.04),
               "Stainless counting tray, 280 x 200 mm, with a pouring lip and a "
               "blue spatula resting alongside.", True)


def cash_tray():
    p = [B(0, 0, 0, 0.25, 0.18, 0.008, "PPS_MAT_PLASTIC_BLACK", "base")]
    for i in range(4):
        y = 0.02 + i * 0.042
        p.append(B(0.02, y, 0.008, 0.155, y + 0.006, 0.030,
                   "PPS_MAT_PLASTIC_BLACK", "divider"))
    p.append(B(0.165, 0.02, 0.008, 0.235, 0.075, 0.020, "PPS_MAT_PLASTIC_BLACK", "coin"))
    return one(p, (0.25, 0.18, 0.03),
               "Moulded note and coin tray, 250 x 180 mm, four note slots and a "
               "coin well.", False)


def prescription_pad():
    p = [B(0, 0, 0, 0.297, 0.210, 0.006, "PPS_MAT_PAPER_PRINT", "pad"),
         B(0, 0, 0.006, 0.297, 0.210, 0.008, "PPS_MAT_PAPER_PRINT", "pad")]
    return one(p, (0.297, 0.210, 0.008),
               "Prescription pad, A4 portrait, 60 sheets, blank except for a "
               "printed rule pattern. No medicine is named on it: the content "
               "comes from scenario data at run time.", True)


def reference_book():
    p = [B(0, 0, 0, 0.18, 0.25, 0.045, "PPS_MAT_PAPER_PRINT", "pages"),
         B(-0.004, -0.004, 0.0, 0.006, 0.254, 0.050, "PPS_MAT_PLASTIC_BLACK", "spine")]
    return one(p, (0.19, 0.254, 0.05),
               "Reference volume, 180 x 250 x 45 mm, dark spine. Three sit on the "
               "workstation shelf and one lies open on the counter.", True)


def case_notes():
    p = [B(0, 0, 0, 0.22, 0.30, 0.010, "PPS_MAT_BOARD_KRAFT", "folder"),
         B(0.02, 0.02, 0.010, 0.20, 0.28, 0.030, "PPS_MAT_PAPER_PRINT", "sheets"),
         B(0.10, 0.24, 0.030, 0.115, 0.29, 0.033, "PPS_MAT_PAPER_PRINT", "tab")]
    return one(p, (0.22, 0.30, 0.033),
               "Manila case-notes folder, 220 x 300 mm, with a printed index tab.", True)


def leaflet():
    p = [B(0, 0, 0, 0.105, 0.074, 0.002, "PPS_MAT_PAPER_PRINT", "fold_a"),
         B(0, 0.074, 0, 0.105, 0.148, 0.004, "PPS_MAT_PAPER_PRINT", "fold_b")]
    return one(p, (0.105, 0.148, 0.004),
               "Folded A5 patient leaflet, 105 x 148 mm, two folds. Blank: the "
               "text is a reviewed content asset, not geometry.", True)


def clock():
    p = [P(0.15, 0.15, 0.15, 0.0, 0.035, "PPS_MAT_PLASTIC_WHITE", 20, "case"),
         P(0.15, 0.15, 0.128, 0.034, 0.040, "PPS_MAT_PAPER_PRINT", 20, "face"),
         P(0.15, 0.15, 0.126, 0.040, 0.043, "PPS_MAT_GLASS_SCREEN", 20, "glass"),
         B(0.146, 0.150, 0.043, 0.154, 0.152, 0.075, "PPS_MAT_PLASTIC_BLACK", "hour"),
         B(0.150, 0.150, 0.043, 0.198, 0.157, 0.050, "PPS_MAT_PLASTIC_BLACK", "minute")]
    return one(p, (0.30, 0.30, 0.075),
               "Wall clock, 300 mm, white case, static hands at 10:10 — a plausible "
               "time, and a clock that ticks is out of scope.", False, mount="wall")


def stationery():
    p = [P(0.05, 0.05, 0.042, 0.0, 0.11, "PPS_MAT_PLASTIC_BLACK", 12, "pen_pot")]
    for i in range(4):
        p.append(P(0.05 + 0.018 * (i - 1.5), 0.05 + 0.012 * (i - 1.5), 0.004,
                   0.11, 0.20, "PPS_MAT_PLASTIC_BLUE", 6, "pen"))
    p.append(B(0.10, 0.03, 0.0, 0.22, 0.09, 0.045, "PPS_MAT_PLASTIC_BLACK", "stapler"))
    p.append(B(0.10, 0.10, 0.0, 0.19, 0.16, 0.010, "PPS_MAT_PLASTIC_YELLOW", "notes"))
    return one(p, (0.24, 0.17, 0.20),
               "Stationery set: pen pot with four pens, stapler and a sticky-note "
               "block. Cheap realism, instanced once per working surface.", False)


def stock_box():
    w, d, h = 0.40, 0.30, 0.28
    p = [B(0, 0, 0, w, d, h, "PPS_MAT_BOARD_KRAFT", "carton"),
         B(0.03, -0.004, 0.03, w - 0.03, 0.004, h - 0.03, "PPS_MAT_BOARD_KRAFT", "label")
         ]
    return one(p, (w, d, h),
               "Plain corrugated stock carton, 400 x 300 x 280 mm, with a printed "
               "label panel. No medicine identity on the outside.", True)


def temp_log():
    p = [B(0, 0, 0, 0.21, 0.297, 0.004, "PPS_MAT_BOARD_KRAFT", "clipboard"),
         B(0.008, 0.008, 0.004, 0.202, 0.289, 0.006, "PPS_MAT_PAPER_PRINT", "sheet"),
         B(0.085, 0.265, 0.006, 0.125, 0.288, 0.012, "PPS_MAT_METAL_BRUSHED", "clip")]
    return one(p, (0.21, 0.297, 0.012),
               "Temperature log on a clipboard, 210 x 297 mm, with a printed grid "
               "and a spring clip. The readings are recorded in-game, not drawn.", True)


PROPS = {
    "PPS_PROP_POSTER_FRAME": poster_frame(),
    "PPS_PROP_NOTICE_BOARD": notice_board(),
    "PPS_PROP_QUEUE_POST": queue_post(),
    "PPS_PROP_MAGAZINE_RACK": magazine_rack(),
    "PPS_PROP_BIN_GENERAL": bin_general(),
    "PPS_PROP_BIN_SHARPS": bin_sharps(),
    "PPS_PROP_DISPENSING_TRAY": dispensing_tray(),
    "PPS_PROP_CASH_TRAY": cash_tray(),
    "PPS_PROP_PRESCRIPTION_PAD": prescription_pad(),
    "PPS_PROP_REFERENCE_BOOK": reference_book(),
    "PPS_PROP_CASE_NOTES": case_notes(),
    "PPS_PROP_LEAFLET": leaflet(),
    "PPS_PROP_CLOCK": clock(),
    "PPS_PROP_STATIONERY": stationery(),
    "PPS_PROP_STOCK_BOX": stock_box(),
    "PPS_PROP_TEMP_LOG": temp_log(),
}


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    stats_all = []
    for asset_id, spec in PROPS.items():
        glb, stats = build_asset(asset_id, spec, MATERIALS)
        path = OUT_DIR / f"{asset_id}.glb"
        path.write_bytes(glb)
        stats["path"] = str(path.relative_to(ROOT))
        stats["size_m"] = list(spec["size"])
        stats["mount"] = spec["mount"]
        stats["interactive"] = spec["interactive"]
        stats_all.append(stats)
        print(f"  {asset_id:28} {stats['triangles']:5} tris  {stats['materials']:2} mat"
              f"  {stats['bytes'] / 1024:6.1f} KB")

    report = {
        "generated": "tools/environment/build_props_glb.py",
        "asset_count": len(stats_all),
        "total_triangles": sum(s["triangles"] for s in stats_all),
        "total_bytes": sum(s["bytes"] for s in stats_all),
        "assets": stats_all,
    }
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, indent=2))
    print(f"\n{len(stats_all)} props, {report['total_triangles']} triangles, "
          f"{report['total_bytes'] / 1024:.0f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
