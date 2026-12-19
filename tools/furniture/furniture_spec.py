"""PPS pharmacy furniture — geometry specification (single source of truth).

Consumed by:
    tools/furniture/build_furniture_glb.py       (pure-Python GLB producer)
    tools/furniture/build_furniture_blender.py   (Blender/bpy producer: .blend + .glb)
    tools/furniture/verify_furniture.py          (per-asset validator)
    tools/furniture/check_placement.py           (room-level clearance check)

Both producers read this same data, so the exported geometry cannot drift.

DIMENSIONS AND POSITIONS
    Every footprint is copied from tools/floorplan/plan_data.py's FURNITURE table
    (the approved placement plan) and every height from
    docs/design/PHARMACY_FURNITURE_PLACEMENT.md. Nothing here invents a size.
    Where this file and the plan disagree, the plan wins and this file is wrong.

COORDINATE FRAME
    Every asset is authored AXIS-ALIGNED IN ROOM ORIENTATION: local X is room X
    (west->east), local Y is room Y (south->north), local Z is up, metres. The
    asset's local origin (0,0,0) sits at the south-west corner of its approved
    footprint, at finished floor level. Its "origin" entry is the base-centre of
    that footprint, per ASSET_STANDARD.md s2, so in Godot an asset drops in with
    a single translation and NO rotation.

    This is a deliberate change from authoring in each object's own long-axis
    frame: it removes every 90-degree placement rotation, which is where the
    previous pipeline produced its worst bug (assets placed at the wrong end of
    the building). "front" records which way the user-facing side points, as a
    room direction, for interaction code.

ORIGINS FOR MOVABLE PARTS
    drawers             pivot on the drawer-front centre; slide along +Y (out)
                        or -Y (out, for south-facing drawer banks)
    hinged doors        pivot on the hinge axis at the door's outer edge, z = 0;
                        the axis is vertical, so the node rotates about local Z
    removable shelves   pivot at the shelf-board centre so it lifts straight up
    trays / seats       pivot on their rotational axis (office chair swivel)

UNITS: metres, metric. Triangle budgets from ASSET_STANDARD.md s4.1.
"""

from __future__ import annotations

import math

# ---------------------------------------------------------------------------
# MATERIALS
#   name -> (base_color rgb, metallic, roughness)
#   Values from docs/design/VISUAL_DESIGN_BIBLE.md s7 and
#   docs/design/PHARMACY_ARCHITECTURAL_MODULES.md s6. The eleven PPS_MAT_*
#   shell materials are reused verbatim (same names, same values, so the shell
#   and the furniture share one material library). New furniture surfaces are
#   appended below them.
# ---------------------------------------------------------------------------
MATERIALS = {
    # --- shared with the architectural shell (identical values) ------------
    "PPS_MAT_PAINT_WALL_OFFWHITE": ((0.94, 0.93, 0.90), 0.0, 0.85),
    "PPS_MAT_METAL_BRUSHED":       ((0.72, 0.74, 0.75), 1.0, 0.40),
    "PPS_MAT_METAL_GALVANISED":    ((0.66, 0.68, 0.69), 1.0, 0.55),
    "PPS_MAT_PAINT_METAL_WHITE":   ((0.93, 0.93, 0.92), 0.0, 0.55),
    "PPS_MAT_GLASS_CLEAR":         ((0.82, 0.88, 0.90), 0.0, 0.06),
    "PPS_MAT_GLASS_FROSTED":       ((0.90, 0.93, 0.94), 0.0, 0.30),
    "PPS_MAT_PLASTIC_WHITE":       ((0.92, 0.92, 0.91), 0.0, 0.50),
    # --- furniture surfaces -----------------------------------------------
    "PPS_MAT_LAMINATE_COUNTER":    ((0.86, 0.85, 0.82), 0.0, 0.55),
    "PPS_MAT_LAMINATE_CARCASS":    ((0.80, 0.81, 0.79), 0.0, 0.60),
    "PPS_MAT_LAMINATE_STAINLESS":  ((0.78, 0.79, 0.80), 1.0, 0.30),
    "PPS_MAT_METAL_POWDER":        ((0.88, 0.89, 0.88), 0.0, 0.45),
    "PPS_MAT_FABRIC_SEAT":         ((0.10, 0.32, 0.26), 0.0, 0.90),
    "PPS_MAT_TIMBER_FRAME":        ((0.42, 0.30, 0.20), 0.0, 0.65),
    "PPS_MAT_PLASTIC_BLACK":       ((0.09, 0.09, 0.10), 0.0, 0.60),
    "PPS_MAT_RUBBER":              ((0.13, 0.13, 0.14), 0.0, 0.95),
    "PPS_MAT_SHELF_BOARD":         ((0.89, 0.89, 0.86), 0.0, 0.55),
    "PPS_MAT_LABEL_STRIP":         ((0.95, 0.95, 0.93), 0.0, 0.70),
    "PPS_MAT_CERAMIC_WHITE":       ((0.93, 0.93, 0.92), 0.0, 0.20),
    # Backing board of the display gondola; the colour that makes products read
    "PPS_MAT_BOARD_PALE":          ((0.91, 0.90, 0.87), 0.0, 0.70),
}


# ---------------------------------------------------------------------------
# Part helpers. All return parts in the asset's local (room-aligned) frame.
# ---------------------------------------------------------------------------

def B(x0, y0, z0, x1, y1, z1, material, role="solid"):
    """Axis-aligned box part."""
    if not (x1 > x0 and y1 > y0 and z1 > z0):
        raise ValueError(f"degenerate box ({x0},{y0},{z0})-({x1},{y1},{z1})")
    return {"x0": x0, "y0": y0, "z0": z0, "x1": x1, "y1": y1, "z1": z1,
            "material": material, "role": role}


def P(cx, cy, r, z0, z1, material, sides=10, role="solid"):
    """Vertical n-gon prism part (leg, column, gas lift, tap, castor)."""
    return {"shape": "prism", "cx": cx, "cy": cy, "r": r, "z0": z0, "z1": z1,
            "material": material, "sides": sides, "role": role}


def slab(x0, y0, x1, y1, z_top, thickness, material, role="worktop"):
    """Horizontal slab whose TOP face is at z_top."""
    return B(x0, y0, z_top - thickness, x1, y1, z_top, material, role)


def plinth(x0, y0, x1, y1, z1=0.10, inset=0.05, material="PPS_MAT_METAL_BRUSHED"):
    """Aluminium kickplate, recessed under a carcass (MODULES s2.3)."""
    return B(x0 + inset, y0 + inset, 0.0, x1 - inset, y1 - inset, z1, material, "kick")


def carcass(x0, y0, x1, y1, z0, z1, material="PPS_MAT_LAMINATE_CARCASS", wall=0.018):
    """Four vertical panels forming an open box. Front stays open."""
    return [
        B(x0, y0, z0, x0 + wall, y1, z1, material, "carcass"),
        B(x1 - wall, y0, z0, x1, y1, z1, material, "carcass"),
        B(x0 + wall, y0, z0, x1 - wall, y0 + wall, z1, material, "carcass"),
        B(x0 + wall, y1 - wall, z0, x1 - wall, y1, z1, material, "carcass"),
    ]


def legs4(x0, y0, x1, y1, z_top, r=0.016, inset=0.05,
          material="PPS_MAT_METAL_BRUSHED", sides=8):
    """Four round legs with rubber feet."""
    out = []
    for cx in (x0 + inset, x1 - inset):
        for cy in (y0 + inset, y1 - inset):
            out.append(P(cx, cy, r, 0.012, z_top, material, sides, "leg"))
            out.append(P(cx, cy, r * 1.15, 0.0, 0.012, "PPS_MAT_RUBBER", sides, "foot"))
    return out


def tube_frame(x0, y0, x1, y1, z_top, r=0.014,
               material="PPS_MAT_METAL_BRUSHED", sides=8, rail_drop=0.09):
    """Rectangular tube frame: four legs plus a perimeter rail under the top."""
    out = legs4(x0, y0, x1, y1, z_top, r=r, material=material, sides=sides)
    z0, z1 = z_top - rail_drop, z_top - rail_drop + 0.03
    out += [
        B(x0, y0, z0, x1, y0 + r * 2, z1, material, "rail"),
        B(x0, y1 - r * 2, z0, x1, y1, z1, material, "rail"),
        B(x0, y0, z0, x0 + r * 2, y1, z1, material, "rail"),
        B(x1 - r * 2, y0, z0, x1, y1, z1, material, "rail"),
    ]
    return out


def pull_handle(cx, y_face, z, half=0.10, proud=0.022,
                material="PPS_MAT_METAL_BRUSHED"):
    """Horizontal bar pull standing proud of a front face at y_face (-Y side)."""
    return [B(cx - half, y_face - proud, z - 0.006, cx + half, y_face, z + 0.006,
              material, "hardware")]


def drawer(x0, x1, z0, z1, y_face, depth, pull=-1):
    """One drawer: front panel plus an open box, pivoted on the front centre.

    pull = -1 slides out towards -Y (south), +1 towards +Y (north).

    The drawer BOX sits inside the carcass and the front panel sits on the
    opening, so at rest the whole part is within the approved footprint and a
    single translation along the pull axis opens it. Building the box outward
    from the face instead would make every closed drawer stick 0.5 m into the
    room — which is exactly what an earlier version of this helper did.
    """
    if pull < 0:
        panel = (y_face - 0.018, y_face)
        inner_y0, inner_y1 = y_face, y_face + depth - 0.018
    else:
        panel = (y_face, y_face + 0.018)
        inner_y0, inner_y1 = y_face - depth + 0.018, y_face
    parts = [
        B(x0, panel[0], z0, x1, panel[1], z1, "PPS_MAT_LAMINATE_CARCASS", "front"),
        B(x0 + 0.012, inner_y0, z0 + 0.012, x1 - 0.012, inner_y1,
          z0 + 0.026, "PPS_MAT_PAINT_METAL_WHITE", "drawer_base"),
        B(x0 + 0.012, inner_y0, z0 + 0.012, x0 + 0.024, inner_y1,
          z1 - 0.05, "PPS_MAT_PAINT_METAL_WHITE", "drawer_side"),
        B(x1 - 0.024, inner_y0, z0 + 0.012, x1 - 0.012, inner_y1,
          z1 - 0.05, "PPS_MAT_PAINT_METAL_WHITE", "drawer_side"),
        B(x0 + 0.012, inner_y0, z0 + 0.012, x1 - 0.012, inner_y0 + 0.012,
          z1 - 0.05, "PPS_MAT_PAINT_METAL_WHITE", "drawer_back"),
    ] + pull_handle((x0 + x1) / 2, panel[0] if pull < 0 else panel[1],
                    (z0 + z1) / 2)
    return {"pivot": ((x0 + x1) / 2, y_face, (z0 + z1) / 2),
            "parts": parts, "slide_axis": [0, pull, 0], "kind": "drawer"}


def hinged_leaf(x0, x1, z0, z1, y_face, hinge="left",
                material="PPS_MAT_LAMINATE_CARCASS", opens="-y"):
    """A hinged door leaf standing at y_face.

    hinge="left"  -> pivot on x0, leaf swings anticlockwise about +Z
    hinge="right" -> pivot on x1, leaf swings clockwise
    opens="-y"    -> the leaf swings out towards the south; "+y" towards the north
    The pivot is the vertical hinge axis at z = 0 (ASSET_STANDARD s2).
    """
    if opens == "-y":
        parts = [B(x0, y_face - 0.018, z0, x1, y_face, z1, material, "door")]
        handle_y, out = y_face - 0.018, -1
    else:
        parts = [B(x0, y_face, z0, x1, y_face + 0.018, z1, material, "door")]
        handle_y, out = y_face + 0.018, 1
    handle_x = x1 - 0.08 if hinge == "left" else x0 + 0.08
    parts += [B(handle_x - 0.05, handle_y - 0.022 * (out > 0), (z0 + z1) / 2 + 0.32,
                handle_x + 0.05, handle_y + 0.022 * (out < 0), (z0 + z1) / 2 + 0.332,
                "PPS_MAT_METAL_BRUSHED", "hardware")]
    px = x0 if hinge == "left" else x1
    return {"pivot": (px, y_face, 0.0), "parts": parts,
            "rotate_axis": [0, 0, 1], "kind": "hinged_door", "hinge": hinge,
            "opens": opens}


def shelf_board(x0, y0, x1, y1, z, material="PPS_MAT_SHELF_BOARD", t=0.020,
                label_edge="south", lip=True):
    """A shelf board with an optional shelf-edge label strip (MODULES s2.3)."""
    out = [B(x0, y0, z, x1, y1, z + t, material, "shelf")]
    if label_edge == "south":
        out.append(B(x0, y0 - 0.006, z + 0.002, x1, y0, z + t - 0.002,
                     "PPS_MAT_LABEL_STRIP", "label"))
    elif label_edge == "north":
        out.append(B(x0, y1, z + 0.002, x1, y1 + 0.006, z + t - 0.002,
                     "PPS_MAT_LABEL_STRIP", "label"))
    elif label_edge == "west":
        out.append(B(x0 - 0.006, y0, z + 0.002, x0, y1, z + t - 0.002,
                     "PPS_MAT_LABEL_STRIP", "label"))
    # retaining lip on the front edge so stock cannot walk off the board
    h = 0.012
    if not lip:
        return out
    if label_edge == "south":
        out.append(B(x0, y0, z + t, x1, y0 + 0.008, z + t + h, material, "lip"))
    elif label_edge == "north":
        out.append(B(x0, y1 - 0.008, z + t, x1, y1, z + t + h, material, "lip"))
    elif label_edge == "west":
        out.append(B(x0, y0, z + t, x0 + 0.008, y1, z + t + h, material, "lip"))
    return out


def upright(cx, cy, z0, z1, w=0.030, d=0.040, material="PPS_MAT_METAL_POWDER"):
    """A slotted steel shelf upright with its foot plate."""
    return [B(cx - w / 2, cy - d / 2, z0, cx + w / 2, cy + d / 2, z1,
              material, "upright"),
            B(cx - w / 2 - 0.012, cy - d / 2 - 0.012, 0.0,
              cx + w / 2 + 0.012, cy + d / 2 + 0.012, 0.012,
              "PPS_MAT_RUBBER", "foot")]


ASSETS: dict[str, dict] = {}


# ===========================================================================
# 1. DISPENSING COUNTER — F07, the hero object
#    X 4.00-7.70 (3.70 wide) · Y 3.40-4.10 (0.70) · 1.05 m
#    Public face south (y=0 locally); staff side north (y=0.70).
# ===========================================================================
_W, _D, _H = 3.70, 0.70, 1.05


def fielded_front(x0, x1, z0=0.14, z1=0.97):
    """Raised, fielded panelling for a public counter face.

    The recessed "shadow-gap" insets this replaces sat BEHIND the 18 mm front panel,
    so the public face rendered as one blank slab. Everything here lives in the
    20 mm worktop overhang zone (y 0 .. 0.012) so the approved footprint holds:
    a dark timber frame stands 8 mm proud of the carcass and a lighter field panel
    4 mm proud of that, giving real shadow lines under raking light.
    """
    return [
        B(x0, 0.004, z0, x1, 0.012, z1, "PPS_MAT_TIMBER_FRAME", "front_frame"),
        B(x0 + 0.07, 0.0, z0 + 0.07, x1 - 0.07, 0.004, z1 - 0.07,
          "PPS_MAT_SHELF_BOARD", "front_field"),
    ]


def _dispensing_counter():
    """Staff access is from the NORTH face; the public sees a clean panelled front.

    This is the realistic arrangement for a serving counter: drawers and cupboard
    doors must open on the staff side, or the pharmacist would have to walk round
    to the queue to get a bag. Only the worktop nosing faces the public.
    """
    p = []
    p.append(B(0.0, 0.0, 0.0, _W, _D, 0.10, "PPS_MAT_LAMINATE_CARCASS", "plinth"))
    p.append(plinth(0.0, 0.0, _W, _D))
    # --- public face: a clean panelled front, 18 mm, full height
    p.append(B(0.0, 0.012, 0.10, _W, 0.030, 1.01, "PPS_MAT_LAMINATE_CARCASS", "front_panel"))
    # three fielded panels (see fielded_front) so the front is not one blank slab
    for px in (0.05, 1.275, 2.50):
        p += fielded_front(px, px + 1.19)
    # brushed-steel kick plate protects the plinth from shoes and mop buckets
    p.append(B(0.0, 0.0, 0.0, _W, 0.012, 0.10, "PPS_MAT_METAL_BRUSHED", "kick_plate"))
    # --- end panels
    # --- west bay: three lockable drawers, opening north onto the staff side
    p.append(B(0.038, 0.02, 0.10, 1.37, _D - 0.04, 0.60,
               "PPS_MAT_LAMINATE_CARCASS", "drawer_bank"))
    p.append(B(1.355, 0.02, 0.10, 1.373, _D - 0.02, 1.01,
               "PPS_MAT_LAMINATE_CARCASS", "divider"))
    # --- centre bay: open bag shelf, two tiers, open to the staff side
    p.append(B(1.373, 0.02, 0.10, 2.373, _D - 0.04, 0.12,
               "PPS_MAT_LAMINATE_CARCASS", "bay_floor"))
    p += shelf_board(1.373, 0.02, 2.373, _D - 0.04, 0.44, label_edge=None)
    p.append(B(2.355, 0.02, 0.10, 2.373, _D - 0.02, 1.01,
               "PPS_MAT_LAMINATE_CARCASS", "divider"))
    # --- east bay: two-door cupboard, one internal shelf, opening north
    p.append(B(2.373, 0.02, 0.10, _W - 0.038, _D - 0.04, 0.60,
               "PPS_MAT_LAMINATE_CARCASS", "cupboard"))
    p += shelf_board(2.373, 0.03, _W - 0.04, _D - 0.05, 0.42, label_edge=None)
    # --- worktop, 40 mm, 20 mm overhang on the public and staff sides
    # worktop sits exactly on the approved 3.70 x 0.70 footprint; the carcass is
    # inset 20 mm behind it, which gives the same nosing read without growing the
    # object past the dimension the placement plan approved
    p.append(slab(0.0, 0.0, _W, _D, _H, 0.04, "PPS_MAT_LAMINATE_COUNTER"))
    p.append(B(0.0, 0.02, _H - 0.045, _W, 0.05, _H - 0.035,
               "PPS_MAT_LAMINATE_COUNTER", "nosing"))
    # --- raised staff transaction shelf at 1.45 m, 0.30 m deep, at the back
    p.append(slab(0.0, _D - 0.28, _W, _D, 1.45, 0.04,
                  "PPS_MAT_LAMINATE_COUNTER"))
    for sx in (0.02, _W / 2 - 0.02, _W - 0.06):
        p.append(B(sx, _D - 0.06, 1.05, sx + 0.02, _D - 0.02, 1.41,
                   "PPS_MAT_LAMINATE_CARCASS", "shelf_support"))
    # --- IP03 prescription-intake and IP02 handover markers on the public nosing
    p.append(B(0.10, 0.0195, _H - 0.043, 0.70, 0.022, _H - 0.035,
               "PPS_MAT_LABEL_STRIP", "detail"))
    p.append(B(1.10, 0.0195, _H - 0.043, 1.30, 0.022, _H - 0.035,
               "PPS_MAT_LABEL_STRIP", "detail"))
    # staff-side cable grommet for the label printer (room X 7.30 -> local 3.30)
    p.append(P(3.30, _D - 0.14, 0.032, _H - 0.004, _H + 0.002,
               "PPS_MAT_PLASTIC_BLACK", 10, "detail"))
    return p


ASSETS["PPS_FURN_DISPENSING_COUNTER"] = {
    "size": (3.70, 0.70, 1.45),
    "plan_height": 1.05,
    "above_plan_height": "raised staff transaction shelf at 1.45 m, a specified feature",
    "origin": (1.85, 0.35, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F07", "x0": 4.000, "y0": 3.400, "x1": 7.700, "y1": 4.100},
    "collision": [B(0.0, 0.0, 0.0, 3.70, 0.70, 1.05, "PPS_MAT_LAMINATE_CARCASS")],
    "notes": "Dispensing counter, 3.70 m run at 1.05 m, clean panelled public face "
             "south. Raised staff transaction shelf at 1.45 m along the back edge. "
             "Three lockable drawers west, open bag shelf centre, two-door cupboard "
             "east, all opening on the STAFF side and each on its own pivot. IP02 "
             "(serve, room X 5.20) and IP03 (prescription intake, X 4.10) are marked "
             "on the nosing. F07.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": _dispensing_counter()},
        "DRAWER_01": drawer(0.03, 0.46, 0.63, 0.99, y_face=0.66, depth=0.50, pull=1),
        "DRAWER_02": drawer(0.48, 0.91, 0.63, 0.99, y_face=0.66, depth=0.50, pull=1),
        "DRAWER_03": drawer(0.93, 1.35, 0.63, 0.99, y_face=0.66, depth=0.50, pull=1),
        "CUPBOARD_DOOR_A": hinged_leaf(2.380, 3.020, 0.12, 1.00, y_face=0.662,
                                       hinge="left", opens="+y"),
        "CUPBOARD_DOOR_B": hinged_leaf(3.025, 3.675, 0.12, 1.00, y_face=0.662,
                                       hinge="right", opens="+y"),
    },
}


# ===========================================================================
# 2. COUNTER END RETURN — F08
#    X 8.60-9.77 (1.17) · Y 3.40-4.10 (0.70) · 1.05 m. Forms the staff gate.
# ===========================================================================
ASSETS["PPS_FURN_COUNTER_END_RETURN"] = {
    "size": (1.17, 0.70, 1.05),
    "origin": (0.585, 0.35, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F08", "x0": 8.600, "y0": 3.400, "x1": 9.770, "y1": 4.100},
    "collision": [B(-0.02, -0.02, 0.0, 1.19, 0.72, 1.05, "PPS_MAT_LAMINATE_CARCASS")],
    "notes": "Counter end return, 1.17 m, closing the dispensing run to the east wall and "
             "forming one side of the 0.90 m staff gate at X 7.70-8.60. Two-door "
             "cupboard; deliberately no raised shelf so staff walk through here. F08.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.0, 1.17, 0.70, 0.10, "PPS_MAT_LAMINATE_CARCASS", "plinth"),
            plinth(0.0, 0.0, 1.17, 0.70),
            B(0.0, 0.012, 0.10, 1.17, 0.030, 1.01, "PPS_MAT_LAMINATE_CARCASS", "front_panel"),
            *fielded_front(0.05, 1.12),
            B(0.0, 0.0, 0.0, 1.17, 0.012, 0.10, "PPS_MAT_METAL_BRUSHED", "kick_plate"),
            B(0.0, 0.682, 0.10, 1.17, 0.70, 1.01, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
            B(0.0, 0.04, 0.10, 1.17, 0.682, 0.12, "PPS_MAT_LAMINATE_CARCASS", "bay_floor"),
            *shelf_board(0.018, 0.04, 1.152, 0.682, 0.45, label_edge=None),
            slab(0.0, 0.0, 1.17, 0.70, 1.05, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
            B(0.0, 0.02, 1.005, 1.17, 0.05, 1.015,
              "PPS_MAT_LAMINATE_COUNTER", "nosing"),
            # east end capping against the wall
            B(1.15, 0.0, 0.10, 1.17, 0.70, 1.05, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
        ]},
        "CUPBOARD_DOOR_A": hinged_leaf(0.02, 0.575, 0.12, 1.00, y_face=0.662,
                                       hinge="left", opens="+y"),
        "CUPBOARD_DOOR_B": hinged_leaf(0.580, 1.152, 0.12, 1.00, y_face=0.662,
                                       hinge="right", opens="+y"),
    },
}


# ===========================================================================
# 3. COUNTER BAY MODULE — 1.2 m kit piece, three variants (MODULES s2.2)
#    Registered as PPS_FURN_MOD_COUNTER_1200; the three files are variants A/B/C.
# ===========================================================================
def _counter_bay(variant):
    body = [
        B(0.0, 0.0, 0.0, 1.20, 0.70, 0.10, "PPS_MAT_LAMINATE_CARCASS", "plinth"),
        plinth(0.0, 0.0, 1.20, 0.70),
        B(0.0, 0.0, 0.10, 0.018, 0.70, 1.01, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
        B(1.182, 0.0, 0.10, 1.20, 0.70, 1.01, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
        B(0.018, 0.682, 0.10, 1.182, 0.70, 1.01, "PPS_MAT_LAMINATE_CARCASS", "back_panel"),
        slab(0.0, 0.0, 1.20, 0.70, 1.05, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
        B(0.0, 0.02, 1.005, 1.20, 0.05, 1.015,
          "PPS_MAT_LAMINATE_COUNTER", "nosing"),
    ]
    nodes = {"BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": body}}
    if variant == "drawers":
        body.append(B(0.018, 0.018, 0.10, 1.182, 0.66, 0.60,
                      "PPS_MAT_LAMINATE_CARCASS", "drawer_bank"))
        nodes["DRAWER_01"] = drawer(0.03, 1.17, 0.63, 0.99, y_face=0.66,
                                    depth=0.50, pull=1)
    elif variant == "open":
        body.append(B(0.018, 0.04, 0.10, 1.182, 0.682, 0.12,
                      "PPS_MAT_LAMINATE_CARCASS", "bay_floor"))
        body += shelf_board(0.018, 0.04, 1.182, 0.66, 0.45, label_edge=None)
    elif variant == "cupboard":
        body.append(B(0.018, 0.018, 0.10, 1.182, 0.66, 0.60,
                      "PPS_MAT_LAMINATE_CARCASS", "cupboard"))
        body += shelf_board(0.018, 0.03, 1.182, 0.65, 0.44, label_edge=None)
        nodes["CUPBOARD_DOOR_A"] = hinged_leaf(0.022, 0.595, 0.12, 1.00,
                                              y_face=0.662, hinge="left", opens="+y")
        nodes["CUPBOARD_DOOR_B"] = hinged_leaf(0.600, 1.178, 0.12, 1.00,
                                              y_face=0.662, hinge="right", opens="+y")
    else:
        raise ValueError(variant)
    return nodes


for _variant, _suffix in (("drawers", "DRAWERS"), ("open", "OPEN"),
                          ("cupboard", "CUPBOARD")):
    ASSETS[f"PPS_FURN_MOD_COUNTER_1200_{_suffix}"] = {
        "size": (1.20, 0.70, 1.05),
        "origin": (0.60, 0.35, 0.0),
        "category": "FURN",
        "front": "-y",
        "placement": None,
        "kit_of": "PPS_FURN_MOD_COUNTER_1200",
        "collision": [B(0.0, 0.0, 0.0, 1.20, 0.70, 1.05, "PPS_MAT_LAMINATE_CARCASS")],
        "notes": f"Counter bay module, 1.2 m run, {_variant} interior — variant "
                 f"{_suffix[0]} of PPS_FURN_MOD_COUNTER_1200. Butts to the next bay on "
                 "a 1.2 m grid; a run end takes PPS_FURN_COUNTER_END_RETURN. Kit piece, "
                 "not placed directly in the room.",
        "nodes": _counter_bay(_variant),
    }


# ===========================================================================
# 4. CONSULTATION DESK — F09
#    X 0.40-1.40 (1.00) · Y 4.30-5.00 (0.70) · 0.75 m. Free-standing.
# ===========================================================================
ASSETS["PPS_FURN_CONSULT_DESK"] = {
    "size": (1.00, 0.70, 0.75),
    "origin": (0.50, 0.35, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F09", "x0": 0.400, "y0": 4.300, "x1": 1.400, "y1": 5.000},
    "collision": [B(0.0, 0.0, 0.0, 1.00, 0.70, 0.75, "PPS_MAT_LAMINATE_COUNTER")],
    "notes": "Consultation desk, 1.00 x 0.70 x 0.75 m, free-standing so the patient and "
             "the pharmacist sit on opposite sides. Laminate top on a steel tube frame, "
             "one lockable drawer. Positions IP11 consult point on its east side. F09.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            slab(0.0, 0.0, 1.00, 0.70, 0.75, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
            *tube_frame(0.03, 0.03, 0.97, 0.67, 0.71, material="PPS_MAT_PLASTIC_BLACK"),
            B(0.03, 0.03, 0.66, 0.97, 0.67, 0.71, "PPS_MAT_PLASTIC_BLACK", "apron"),
            # modesty panel on the patient side so the drawer mechanism is not visible
            B(0.04, 0.03, 0.32, 0.96, 0.045, 0.66, "PPS_MAT_METAL_POWDER", "modesty"),
        ]},
        # drawer opens towards the pharmacist, who sits on the north side
        "DRAWER_01": drawer(0.52, 0.94, 0.50, 0.68, y_face=0.655, depth=0.40, pull=1),
    },
}


# ===========================================================================
# 5. PHARMACIST WORKSTATION DESK — F19
#    X 6.70-8.20 (1.50) · Y 6.35-7.00 (0.65) · 0.75 m, against the rear wall.
# ===========================================================================
ASSETS["PPS_FURN_WORKSTATION_DESK"] = {
    "size": (1.50, 0.65, 0.95),
    "plan_height": 0.75,
    "above_plan_height": "200 mm monitor riser, a specified feature",
    "origin": (0.75, 0.325, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F19", "x0": 6.700, "y0": 6.350, "x1": 8.200, "y1": 7.000},
    "collision": [B(0.0, 0.0, 0.0, 1.50, 0.65, 0.75, "PPS_MAT_LAMINATE_COUNTER")],
    "notes": "Pharmacist workstation desk, 1.50 x 0.65 x 0.75 m against the rear wall. "
             "200 mm monitor riser, two cable grommets and a two-drawer pedestal on the "
             "east end. Carries IP06 (computer) and the telephone at room X 8.00. F19.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            slab(0.0, 0.0, 1.50, 0.65, 0.75, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
            # pedestal carcass, east 0.45 m, closed by the drawers
            B(1.05, 0.02, 0.0, 1.50, 0.65, 0.02, "PPS_MAT_METAL_POWDER", "plinth"),
            B(1.05, 0.02, 0.02, 1.068, 0.65, 0.71, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
            B(1.482, 0.02, 0.02, 1.50, 0.65, 0.71, "PPS_MAT_LAMINATE_CARCASS", "end_panel"),
            B(1.068, 0.632, 0.02, 1.482, 0.65, 0.71, "PPS_MAT_LAMINATE_CARCASS", "back_panel"),
            B(1.068, 0.02, 0.02, 1.482, 0.632, 0.05, "PPS_MAT_LAMINATE_CARCASS", "bay_floor"),
            # leg frame for the open half
            *legs4(0.04, 0.04, 1.03, 0.61, 0.71, r=0.018,
                   material="PPS_MAT_METAL_POWDER"),
            B(0.0, 0.04, 0.66, 0.02, 0.61, 0.71, "PPS_MAT_METAL_POWDER", "apron"),
            # cable grommets in the back edge of the top
            *[B(gx - 0.035, 0.575, 0.749, gx + 0.035, 0.615, 0.752,
                "PPS_MAT_PLASTIC_BLACK", "detail") for gx in (0.52, 0.94)],
            # 200 mm monitor riser: 30 mm shelf on two steel cheeks
            B(0.30, 0.30, 0.75, 1.00, 0.63, 0.78, "PPS_MAT_LAMINATE_CARCASS", "riser"),
            B(0.33, 0.32, 0.78, 0.35, 0.61, 0.95, "PPS_MAT_METAL_POWDER", "riser_cheek"),
            B(0.95, 0.32, 0.78, 0.97, 0.61, 0.95, "PPS_MAT_METAL_POWDER", "riser_cheek"),
            B(0.35, 0.58, 0.78, 0.97, 0.61, 0.95, "PPS_MAT_METAL_POWDER", "riser_back"),
        ]},
        "DRAWER_01": drawer(1.07, 1.48, 0.46, 0.68, y_face=0.632, depth=0.40, pull=1),
        "DRAWER_02": drawer(1.07, 1.48, 0.16, 0.44, y_face=0.632, depth=0.40, pull=1),
    },
}


# ===========================================================================
# 6. MEASUREMENT TABLE — F14, north wall of the clinical room
#    X 2.20-3.05 (0.85) · Y 6.30-6.85 (0.55) · 0.75 m
# ===========================================================================
ASSETS["PPS_FURN_MEASURE_TABLE"] = {
    "size": (0.85, 0.55, 0.78),
    "plan_height": 0.75,
    "above_plan_height": "30 mm raised back lip, a specified feature",
    "origin": (0.425, 0.275, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F14", "x0": 2.200, "y0": 6.300, "x1": 3.050, "y1": 6.850},
    "collision": [B(0.0, 0.0, 0.0, 0.85, 0.55, 0.75, "PPS_MAT_LAMINATE_COUNTER")],
    "notes": "Clinical measurement table, 0.85 x 0.55 x 0.75 m, wipe-clean laminated top "
             "with a 30 mm raised back lip. Carries the BP monitor (F15) and the small "
             "instruments. Deliberately no drawers: nothing on it should be a place to "
             "put paperwork down. F14.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            slab(0.0, 0.0, 0.85, 0.55, 0.75, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
            *tube_frame(0.03, 0.03, 0.82, 0.52, 0.71, material="PPS_MAT_METAL_BRUSHED"),
            B(0.0, 0.52, 0.75, 0.85, 0.55, 0.78, "PPS_MAT_LAMINATE_COUNTER", "lip"),
        ]},
    },
}


# ===========================================================================
# 7. PREPARATION BENCH — F16, standing height 0.90 m, rear wall
#    X 5.10-6.55 (1.45) · Y 6.40-7.00 (0.60)
# ===========================================================================
ASSETS["PPS_FURN_PREP_BENCH"] = {
    "size": (1.45, 0.60, 1.20),
    "plan_height": 0.90,
    "above_plan_height": "300 mm splashback, a specified feature",
    "origin": (0.725, 0.30, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F16", "x0": 5.100, "y0": 6.400, "x1": 6.550, "y1": 7.000},
    "collision": [B(0.0, 0.0, 0.0, 1.45, 0.60, 0.90,
                    "PPS_MAT_LAMINATE_STAINLESS")],
    "notes": "Preparation and counting bench at 0.90 m standing height, 1.45 x 0.60 m. "
             "Stainless worktop, 300 mm stainless splashback against the rear wall, one "
             "open under-shelf with a removable tray. Hygiene surface, so no joins on "
             "the working plane. F16.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            slab(0.0, 0.0, 1.45, 0.60, 0.90, 0.04, "PPS_MAT_LAMINATE_STAINLESS"),
            # 40 mm stainless upstand at the front edge so spills stay on the bench
            B(0.0, 0.0, 0.90, 1.45, 0.02, 0.94, "PPS_MAT_LAMINATE_STAINLESS", "upstand"),
            *tube_frame(0.03, 0.03, 1.42, 0.57, 0.86,
                        material="PPS_MAT_METAL_BRUSHED"),
            B(0.03, 0.03, 0.28, 1.42, 0.57, 0.30,
              "PPS_MAT_METAL_POWDER", "under_shelf"),
            B(0.0, 0.575, 0.90, 1.45, 0.60, 1.20, "PPS_MAT_LAMINATE_STAINLESS",
              "splashback"),
        ]},
        # removable tray on the under-shelf, lifts straight up
        "TRAY_01": {
            "pivot": (0.725, 0.30, 0.315), "kind": "removable_tray",
            "parts": [
                B(0.16, 0.10, 0.30, 1.29, 0.50, 0.315,
                  "PPS_MAT_PLASTIC_WHITE", "tray_floor"),
                B(0.16, 0.10, 0.315, 1.29, 0.115, 0.345,
                  "PPS_MAT_PLASTIC_WHITE", "tray_side"),
                B(0.16, 0.485, 0.315, 1.29, 0.50, 0.345,
                  "PPS_MAT_PLASTIC_WHITE", "tray_side"),
                B(0.16, 0.115, 0.315, 0.175, 0.485, 0.345,
                  "PPS_MAT_PLASTIC_WHITE", "tray_side"),
                B(1.275, 0.115, 0.315, 1.29, 0.485, 0.345,
                  "PPS_MAT_PLASTIC_WHITE", "tray_side"),
            ]},
    },
}


# ===========================================================================
# 8. WAITING BENCH — F01, three-seat, west wall, facing east
#    footprint X 0.30-0.83 (0.53) · Y 0.60-2.50 (1.90) · 0.85 m
#    Authored in room orientation: long axis on Y, seats face +X (east).
# ===========================================================================
ASSETS["PPS_FURN_WAITING_BENCH"] = {
    "size": (0.53, 1.90, 0.85),
    "origin": (0.265, 0.95, 0.0),
    "category": "FURN",
    "front": "+x",
    "placement": {"id": "F01", "x0": 0.300, "y0": 0.600, "x1": 0.830, "y1": 2.500},
    "collision": [B(0.0, 0.0, 0.0, 0.53, 1.90, 0.85, "PPS_MAT_TIMBER_FRAME")],
    "notes": "Three-seat waiting bench, 1.90 x 0.53 m, timber frame with three separate "
             "padded cushions, against the west wall facing east into the waiting area. "
             "IP15 talk-to-waiting-patient point at its centre. F01.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # two end frames at the ends of the 1.90 m run
            B(0.02, 0.02, 0.0, 0.10, 0.07, 0.44, "PPS_MAT_TIMBER_FRAME", "end_frame"),
            B(0.43, 0.02, 0.0, 0.51, 0.07, 0.44, "PPS_MAT_TIMBER_FRAME", "end_frame"),
            B(0.02, 1.83, 0.0, 0.10, 1.88, 0.44, "PPS_MAT_TIMBER_FRAME", "end_frame"),
            B(0.43, 1.83, 0.0, 0.51, 1.88, 0.44, "PPS_MAT_TIMBER_FRAME", "end_frame"),
            # stretchers
            B(0.02, 0.07, 0.09, 0.10, 1.83, 0.14, "PPS_MAT_TIMBER_FRAME", "stretcher"),
            B(0.43, 0.07, 0.09, 0.51, 1.83, 0.14, "PPS_MAT_TIMBER_FRAME", "stretcher"),
            B(0.06, 0.07, 0.38, 0.455, 1.83, 0.44, "PPS_MAT_TIMBER_FRAME", "seat_rail"),
            # back panel against the wall, 0.44 -> 0.85 m
            B(0.02, 0.02, 0.44, 0.07, 1.88, 0.85, "PPS_MAT_TIMBER_FRAME", "back_panel"),
            B(0.02, 0.30, 0.44, 0.072, 1.80, 0.83, "PPS_MAT_FABRIC_SEAT", "back_pad"),
            # three seat cushions, 0.60 m pitch with a 20 mm gap
            B(0.075, 0.09, 0.44, 0.455, 0.69, 0.52, "PPS_MAT_FABRIC_SEAT", "cushion"),
            B(0.075, 0.71, 0.44, 0.455, 1.31, 0.52, "PPS_MAT_FABRIC_SEAT", "cushion"),
            B(0.075, 1.33, 0.44, 0.455, 1.83, 0.52, "PPS_MAT_FABRIC_SEAT", "cushion"),
        ]},
    },
}


# ===========================================================================
# 9. WAITING CHAIR — F02/F03/F04, three seats in a row facing the counter
#    footprint 0.52 x 0.50 x 0.85 m, front faces +Y (north, towards the counter)
# ===========================================================================
def _waiting_chair():
    return {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # moulded one-piece shell: seat pad + backrest as two boards on a frame
            B(0.03, 0.03, 0.42, 0.49, 0.47, 0.46, "PPS_MAT_PLASTIC_WHITE", "seat_shell"),
            B(0.05, 0.05, 0.46, 0.47, 0.46, 0.49, "PPS_MAT_FABRIC_SEAT", "seat_pad"),
            # backrest, raked back 60 mm over its height (two stacked boards)
            B(0.04, 0.015, 0.49, 0.48, 0.045, 0.72, "PPS_MAT_PLASTIC_WHITE", "backrest"),
            B(0.06, 0.02, 0.60, 0.46, 0.048, 0.82, "PPS_MAT_FABRIC_SEAT", "back_pad"),
            # four tapered legs with rubber feet
            *[P(cx, cy, 0.014, 0.012, 0.44, "PPS_MAT_METAL_POWDER", 8, "leg")
              for cx in (0.075, 0.445) for cy in (0.09, 0.41)],
            *[P(cx, cy, 0.016, 0.0, 0.012, "PPS_MAT_RUBBER", 8, "foot")
              for cx in (0.075, 0.445) for cy in (0.09, 0.41)],
            # side stretchers
            B(0.060, 0.09, 0.16, 0.073, 0.41, 0.185, "PPS_MAT_METAL_POWDER", "stretcher"),
            B(0.447, 0.09, 0.16, 0.460, 0.41, 0.185, "PPS_MAT_METAL_POWDER", "stretcher"),
        ]},
    }


ASSETS["PPS_FURN_WAITING_CHAIR"] = {
    "size": (0.52, 0.50, 0.85),
    "origin": (0.26, 0.25, 0.0),
    "category": "FURN",
    "front": "+y",
    "placement": {"id": "F02", "x0": 1.600, "y0": 0.400, "x1": 2.120, "y1": 0.900,
                  "instances": [
                      {"id": "F02", "x0": 1.600, "y0": 0.400, "x1": 2.120, "y1": 0.900},
                      {"id": "F03", "x0": 1.600, "y0": 1.300, "x1": 2.120, "y1": 1.800},
                      {"id": "F04", "x0": 1.600, "y0": 2.200, "x1": 2.120, "y1": 2.700},
                  ]},
    "collision": [B(0.0, 0.0, 0.0, 0.52, 0.50, 0.85, "PPS_MAT_PLASTIC_WHITE")],
    "notes": "Waiting chair, 0.52 x 0.50 x 0.85 m: moulded shell, padded seat and back, "
             "steel legs. Instanced three times at 0.90 m pitch facing the counter "
             "(F02/F03/F04). Deliberately no arms, so it stacks and so a seated patient "
             "can turn to speak.",
    "nodes": _waiting_chair(),
}


# ===========================================================================
# 10. CONSULTATION CHAIR — F10/F11, one each side of the consult desk.
#     0.50 x 0.54 x 0.90 m with arms. F10 faces south, F11 faces north; one
#     asset, rotated 180 degrees at placement (recorded in the placement data).
# ===========================================================================
def _consult_chair():
    legs = []
    for cx in (0.065, 0.435):
        for cy in (0.075, 0.465):
            legs.append(P(cx, cy, 0.016, 0.012, 0.44, "PPS_MAT_METAL_BRUSHED", 8, "leg"))
            legs.append(P(cx, cy, 0.018, 0.0, 0.012, "PPS_MAT_RUBBER", 8, "foot"))
    return {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # upholstered seat, 90 mm thick, on a steel sub-frame
            B(0.03, 0.04, 0.36, 0.47, 0.52, 0.40, "PPS_MAT_METAL_BRUSHED", "seat_frame"),
            B(0.025, 0.035, 0.40, 0.475, 0.525, 0.49, "PPS_MAT_FABRIC_SEAT", "seat_pad"),
            # backrest, tilted back by stepping the boards (no rotation needed)
            B(0.05, 0.50, 0.46, 0.45, 0.51, 0.62, "PPS_MAT_METAL_BRUSHED", "back_frame"),
            B(0.04, 0.485, 0.60, 0.46, 0.50, 0.86, "PPS_MAT_FABRIC_SEAT", "back_pad"),
            B(0.04, 0.50, 0.86, 0.46, 0.53, 0.90, "PPS_MAT_METAL_BRUSHED", "back_top"),
            *legs,
            # arms: an upright and a 40 mm cap each side
            B(0.0, 0.10, 0.44, 0.03, 0.16, 0.66, "PPS_MAT_METAL_BRUSHED", "arm_post"),
            B(0.0, 0.44, 0.44, 0.03, 0.50, 0.66, "PPS_MAT_METAL_BRUSHED", "arm_post"),
            B(0.0, 0.10, 0.66, 0.055, 0.53, 0.69, "PPS_MAT_TIMBER_FRAME", "arm_cap"),
            B(0.445, 0.10, 0.44, 0.475, 0.16, 0.66, "PPS_MAT_METAL_BRUSHED", "arm_post"),
            B(0.445, 0.44, 0.44, 0.475, 0.50, 0.66, "PPS_MAT_METAL_BRUSHED", "arm_post"),
            B(0.445, 0.10, 0.66, 0.50, 0.53, 0.69, "PPS_MAT_TIMBER_FRAME", "arm_cap"),
        ]},
    }


ASSETS["PPS_FURN_CONSULT_CHAIR"] = {
    "size": (0.50, 0.54, 0.90),
    "origin": (0.25, 0.27, 0.0),
    "category": "FURN",
    "front": "+y",
    "placement": {"id": "F10", "x0": 0.500, "y0": 5.080, "x1": 1.000, "y1": 5.620,
                  "rotation": 180,
                  "instances": [
                      {"id": "F10", "x0": 0.500, "y0": 5.080, "x1": 1.000, "y1": 5.620,
                       "rotation": 180},
                      {"id": "F11", "x0": 0.500, "y0": 3.560, "x1": 1.000, "y1": 4.100,
                       "rotation": 0},
                  ]},
    "collision": [B(0.0, 0.0, 0.0, 0.50, 0.54, 0.90, "PPS_MAT_FABRIC_SEAT")],
    "notes": "Consultation chair with arms, 0.50 x 0.54 x 0.90 m, upholstered seat and "
             "back on a steel frame. Two instances face each other across the consult "
             "desk (F10 rotated 180 degrees, F11 as authored). Arms matter here: a "
             "seated patient rests on them while a cuff is fitted.",
    "nodes": _consult_chair(),
}


# ===========================================================================
# 11. PATIENT MEASUREMENT CHAIR — F24, beside the measurement table.
#     0.50 x 0.50 x 0.90 m. No arms: a BP cuff needs a free upper arm, and a
#     supported arm is what gives a valid reading, hence the 0.69 m armrest
#     height being wrong for this chair — it uses a plain side-table instead.
# ===========================================================================
ASSETS["PPS_FURN_MEASURE_CHAIR"] = {
    "size": (0.50, 0.50, 0.90),
    "origin": (0.25, 0.25, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F24", "x0": 2.300, "y0": 5.600, "x1": 2.800, "y1": 6.100},
    "collision": [B(0.0, 0.0, 0.0, 0.50, 0.50, 0.90, "PPS_MAT_FABRIC_SEAT")],
    "notes": "Patient measurement chair, 0.50 x 0.50 x 0.90 m, beside the measurement "
             "table. Tall seat and a firm back so the patient sits upright for a blood "
             "pressure reading; deliberately no arms, so the cuff is not obstructed and "
             "the arm can be supported on the table edge instead. F24.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # chair-height seat at 0.45 m, slightly higher than soft lounge seating
            B(0.03, 0.03, 0.42, 0.47, 0.47, 0.45, "PPS_MAT_METAL_BRUSHED", "seat_frame"),
            B(0.025, 0.02, 0.45, 0.475, 0.48, 0.55, "PPS_MAT_FABRIC_SEAT", "seat_pad"),
            # upright back, because a reclined posture distorts a BP reading
            B(0.04, 0.465, 0.55, 0.46, 0.49, 0.88, "PPS_MAT_FABRIC_SEAT", "back_pad"),
            B(0.04, 0.475, 0.55, 0.46, 0.485, 0.88, "PPS_MAT_METAL_BRUSHED", "back_frame"),
            B(0.04, 0.44, 0.88, 0.46, 0.485, 0.90, "PPS_MAT_METAL_BRUSHED", "back_top"),
            *[P(cx, cy, 0.016, 0.012, 0.42, "PPS_MAT_METAL_BRUSHED", 8, "leg")
              for cx in (0.07, 0.43) for cy in (0.08, 0.42)],
            *[P(cx, cy, 0.018, 0.0, 0.012, "PPS_MAT_RUBBER", 8, "foot")
              for cx in (0.07, 0.43) for cy in (0.08, 0.42)],
            B(0.055, 0.08, 0.14, 0.07, 0.42, 0.165, "PPS_MAT_METAL_BRUSHED", "stretcher"),
            B(0.43, 0.08, 0.14, 0.445, 0.42, 0.165, "PPS_MAT_METAL_BRUSHED", "stretcher"),
        ]},
    },
}


# ===========================================================================
# 12. STAFF / TASK CHAIR — F21, the only swivelling object in the room
#     0.60 x 0.60 x 1.00 m. Seat and backrest rotate on the gas lift.
# ===========================================================================
ASSETS["PPS_FURN_OFFICE_CHAIR"] = {
    "size": (0.60, 0.60, 1.00),
    "origin": (0.30, 0.30, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F21", "x0": 7.050, "y0": 5.700, "x1": 7.650, "y1": 6.300},
    "collision": [B(0.0, 0.0, 0.0, 0.60, 0.60, 1.00, "PPS_MAT_FABRIC_SEAT")],
    "notes": "Pharmacist task chair, 0.60 x 0.60 x 1.00 m: five-star base with castors, "
             "gas lift, mesh back. The only object in the pharmacy that swivels — its "
             "SEAT node is pivoted on the lift axis so a future animation is a single "
             "Y-axis rotation. F21.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # five-star base: five radial spokes with castors under the tips
            *[B(0.30 + 0.230 * math.cos(a) - 0.022,
                0.30 + 0.230 * math.sin(a) - 0.022, 0.030,
                0.30 + 0.230 * math.cos(a) + 0.022,
                0.30 + 0.230 * math.sin(a) + 0.022, 0.055,
                "PPS_MAT_PLASTIC_BLACK", "spoke")
              for a in [i * 1.2566370614359172 for i in range(5)]],
            *[P(0.30 + 0.230 * math.cos(a),
                0.30 + 0.230 * math.sin(a), 0.028, 0.0, 0.032,
                "PPS_MAT_RUBBER", 8, "castor")
              for a in [i * 1.2566370614359172 for i in range(5)]],
            P(0.30, 0.30, 0.050, 0.055, 0.090, "PPS_MAT_METAL_BRUSHED", 10, "hub"),
            # gas lift
            P(0.30, 0.30, 0.027, 0.090, 0.400, "PPS_MAT_METAL_BRUSHED", 12, "gas_lift"),
            P(0.30, 0.30, 0.033, 0.400, 0.450, "PPS_MAT_PLASTIC_BLACK", 12, "collar"),
        ]},
        # the swivelling upper assembly: one pivot on the lift axis
        "SEAT": {"pivot": (0.30, 0.30, 0.450), "kind": "swivel_seat",
                 "rotate_axis": [0, 0, 1], "parts": [
            B(0.115, 0.115, 0.450, 0.485, 0.485, 0.480,
              "PPS_MAT_PLASTIC_BLACK", "seat_plate"),
            B(0.09, 0.075, 0.460, 0.51, 0.515, 0.520,
              "PPS_MAT_FABRIC_SEAT", "seat_pad"),
            # backrest stem and mesh back, 0.52 -> 1.00 m
            B(0.255, 0.495, 0.480, 0.345, 0.520, 0.760,
              "PPS_MAT_PLASTIC_BLACK", "back_stem"),
            B(0.115, 0.500, 0.700, 0.485, 0.545, 0.980,
              "PPS_MAT_FABRIC_SEAT", "back_mesh"),
            B(0.115, 0.500, 0.980, 0.485, 0.560, 1.000,
              "PPS_MAT_PLASTIC_BLACK", "back_top"),
            # arms, one each side
            B(0.055, 0.115, 0.520, 0.09, 0.16, 0.640,
              "PPS_MAT_PLASTIC_BLACK", "arm_post"),
            B(0.045, 0.10, 0.640, 0.10, 0.50, 0.670,
              "PPS_MAT_PLASTIC_BLACK", "arm_cap"),
            B(0.51, 0.115, 0.520, 0.545, 0.16, 0.640,
              "PPS_MAT_PLASTIC_BLACK", "arm_post"),
            B(0.50, 0.10, 0.640, 0.555, 0.50, 0.670,
              "PPS_MAT_PLASTIC_BLACK", "arm_cap"),
        ]},
    },
}


# ===========================================================================
# 13. STAFF LOCKER — F18, two-door, Z10
#     0.55 x 0.65 x 1.80 m. Doors hinge on their outer edges, opening west.
# ===========================================================================
ASSETS["PPS_FURN_STAFF_LOCKER"] = {
    "size": (0.55, 0.65, 1.80),
    "origin": (0.275, 0.325, 0.0),
    "category": "FURN",
    "front": "-x",
    "placement": {"id": "F18", "x0": 6.000, "y0": 5.250, "x1": 6.550, "y1": 5.900},
    "collision": [B(0.0, 0.0, 0.0, 0.55, 0.65, 1.80, "PPS_MAT_PAINT_METAL_WHITE")],
    "notes": "Two-door steel staff locker, 0.55 x 0.65 x 1.80 m, free-standing at the "
             "north end of Z10 with its doors facing west into the staff aisle. Vent "
             "slots and a padlock hasp on each door; a top shelf and a shoe shelf inside. "
             "F18.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # carcass: back, two sides, top, bottom and a centre mullion. The body
            # starts at x = 0.018 so the closed doors are INSIDE the 0.55 m depth
            # that the placement plan approved.
            B(0.532, 0.0, 0.08, 0.55, 0.65, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "back"),
            B(0.018, 0.0, 0.08, 0.55, 0.02, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(0.018, 0.63, 0.08, 0.55, 0.65, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(0.018, 0.0, 1.78, 0.55, 0.65, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "top"),
            B(0.018, 0.0, 0.08, 0.55, 0.65, 0.10, "PPS_MAT_PAINT_METAL_WHITE", "floor_panel"),
            B(0.018, 0.318, 0.10, 0.532, 0.332, 1.78, "PPS_MAT_PAINT_METAL_WHITE", "mullion"),
            B(0.03, 0.02, 0.0, 0.53, 0.63, 0.08, "PPS_MAT_PAINT_METAL_WHITE", "plinth"),
            # internal shelves, 1 per side: a top shelf and a shoe shelf
            *shelf_board(0.02, 0.02, 0.53, 0.315, 1.55, label_edge=None),
            *shelf_board(0.02, 0.335, 0.53, 0.63, 1.55, label_edge=None),
            *shelf_board(0.02, 0.02, 0.53, 0.315, 0.16,
                         material="PPS_MAT_METAL_GALVANISED", label_edge=None),
            *shelf_board(0.02, 0.335, 0.53, 0.63, 0.16,
                         material="PPS_MAT_METAL_GALVANISED", label_edge=None),
        ]},
        # doors open WEST (front = -x), hinged on the outer Y edges
        "DOOR_LEFT": {
            "pivot": (0.0, 0.02, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1],
            "parts": [
                B(0.0, 0.028, 0.12, 0.018, 0.318, 1.76,
                  "PPS_MAT_PAINT_METAL_WHITE", "door"),
                # vent slots, as shallow recesses in the door face
                *[B(0.014, 0.085 + i * 0.020, 1.30, 0.018, 0.255, 1.335,
                    "PPS_MAT_PLASTIC_BLACK", "vent") for i in range(4)],
                B(0.006, 0.255, 1.10, 0.018, 0.290, 1.16,
                  "PPS_MAT_METAL_BRUSHED", "hasp"),
                B(0.002, 0.262, 1.12, 0.006, 0.283, 1.15,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
            ]},
        "DOOR_RIGHT": {
            "pivot": (0.0, 0.632, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1],
            "parts": [
                B(0.0, 0.332, 0.12, 0.018, 0.632, 1.76,
                  "PPS_MAT_PAINT_METAL_WHITE", "door"),
                *[B(0.014, 0.395 + i * 0.020, 1.30, 0.018, 0.565, 1.335,
                    "PPS_MAT_PLASTIC_BLACK", "vent") for i in range(4)],
                B(0.006, 0.372, 1.10, 0.018, 0.407, 1.16,
                  "PPS_MAT_METAL_BRUSHED", "hasp"),
                B(0.002, 0.379, 1.12, 0.006, 0.400, 1.15,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
            ]},
    },
}


# ===========================================================================
# 14. OTC MEDICINE DISPLAY GONDOLA — F05, Z3
#     Footprint 0.90 (X) x 1.60 (Y), height 1.50 m. Double-sided, tiered.
#     Tier heights are the approved 0.40 / 0.90 / 1.50 m schedule. Boards are
#     removable nodes so a future interaction can take one out.
# ===========================================================================
_GONDOLA_TIERS = (0.40, 0.90, 1.50)
ASSETS["PPS_FURN_MEDICINE_SHELF"] = {
    "size": (0.90, 1.60, 1.50),
    "origin": (0.45, 0.80, 0.0),
    "category": "SHELF",
    "front": "±y",
    "placement": {"id": "F05", "x0": 7.400, "y0": 0.700, "x1": 8.300, "y1": 2.300},
    "collision": [B(0.0, 0.0, 0.0, 0.90, 1.60, 1.50, "PPS_MAT_METAL_POWDER")],
    "notes": "OTC medicine display gondola, 0.90 x 1.60 x 1.50 m, double-sided with "
             "tiers at the approved 0.40 / 0.90 / 1.50 m and a shelf-edge label strip "
             "on both faces. Six shelf boards are separate nodes so stock and labels "
             "can be handled independently. IP07 select-medicine point on its west "
             "side. F05.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # central spine, so both faces are separate selling surfaces
            B(0.435, 0.03, 0.10, 0.465, 1.57, 1.50,
              "PPS_MAT_BOARD_PALE", "spine"),
            # plinth and kick
            B(0.03, 0.03, 0.0, 0.87, 1.57, 0.10, "PPS_MAT_METAL_POWDER", "plinth"),
            plinth(0.03, 0.03, 0.87, 1.57, z1=0.06),
            # end frames: uprights and top cap, front and back on each end
            *upright(0.075, 0.065, 0.10, 1.50),
            *upright(0.075, 1.535, 0.10, 1.50),
            *upright(0.825, 0.065, 0.10, 1.50),
            *upright(0.825, 1.535, 0.10, 1.50),
            B(0.045, 0.03, 1.47, 0.855, 1.57, 1.50,
              "PPS_MAT_METAL_POWDER", "top_cap"),
            # end gables close each end of the gondola
            B(0.030, 0.03, 0.10, 0.045, 1.57, 1.47, "PPS_MAT_METAL_POWDER", "end_panel"),
            B(0.855, 0.03, 0.10, 0.870, 1.57, 1.47, "PPS_MAT_METAL_POWDER", "end_panel"),
            # header band on the end of the top cap, inside the 1.50 m height
            B(0.05, 0.03, 1.44, 0.85, 1.57, 1.49,
              "PPS_MAT_LABEL_STRIP", "header"),
            # shelf ledger rails the boards sit on
            B(0.03, 0.055, 0.395, 0.87, 0.075, 0.415, "PPS_MAT_METAL_POWDER", "ledger"),
            B(0.03, 1.525, 0.395, 0.87, 1.545, 0.415, "PPS_MAT_METAL_POWDER", "ledger"),
            B(0.03, 0.055, 0.895, 0.87, 0.075, 0.915, "PPS_MAT_METAL_POWDER", "ledger"),
            B(0.03, 1.525, 0.895, 0.87, 1.545, 0.915, "PPS_MAT_METAL_POWDER", "ledger"),
        ]},
        # six removable shelf boards: three tiers x two faces
        **{
            f"SHELF_{face}_T{i}": {
                "pivot": (0.45, 0.42 if face == "S" else 1.18, z),
                "kind": "removable_shelf",
                "parts": (shelf_board(0.03, 0.055, 0.87, 0.42, z, label_edge="south")
                          if face == "S" else
                          shelf_board(0.03, 1.18, 0.87, 1.545, z, label_edge="north")),
            }
            for i, z in enumerate((0.10, 0.60, 1.10), start=1)
            for face in ("S", "N")
        },
    },
}


# ===========================================================================
# 15. WALL DISPLAY SHELF — F06, east wall of Z3
#     0.35 (X, projecting west) x 2.20 (Y) x 1.80 m. Four tiers, wall-mounted.
# ===========================================================================
ASSETS["PPS_FURN_SHELF_WALL"] = {
    "size": (0.352, 2.20, 1.80),
    "origin": (0.176, 1.10, 0.0),
    "category": "SHELF",
    "front": "-x",
    "placement": {"id": "F06", "x0": 9.420, "y0": 0.700, "x1": 9.770, "y1": 2.900},
    "collision": [B(0.0, 0.0, 0.30, 0.35, 2.20, 1.80, "PPS_MAT_METAL_POWDER")],
    "notes": "Wall-mounted medicine display shelf, 2.20 m long, 0.35 m deep, four tiers "
             "to 1.80 m on two slotted uprights fixed to the east wall. The top tier is "
             "at the edge of comfortable reach and so is specified for low-turnover "
             "stock. No floor legs: it is a wall fixture, so its collision proxy starts "
             "at 0.30 m and people walk under the lower tiers. IP08 on its west side. F06.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # wall plate and two uprights
            B(0.320, 0.04, 0.30, 0.340, 2.16, 1.80, "PPS_MAT_METAL_POWDER", "wall_plate"),
            *upright(0.325, 0.06, 0.30, 1.80),
            *upright(0.325, 2.14, 0.30, 1.80),
            # four tier ledgers at 0.35 / 0.80 / 1.25 / 1.70
            *[B(0.03, 0.03, z - 0.025, 0.33, 2.17, z,
                "PPS_MAT_METAL_POWDER", "ledger") for z in (0.375, 0.825, 1.275, 1.725)],
            # end stops, so nothing slides off the open ends
            B(0.0, 0.045, 0.35, 0.03, 0.075, 1.76, "PPS_MAT_METAL_POWDER", "end_stop"),
            B(0.0, 2.125, 0.35, 0.03, 2.155, 1.76, "PPS_MAT_METAL_POWDER", "end_stop"),
        ]},
        **{
            f"SHELF_T{i}": {
                "pivot": (0.175, 1.10, z),
                "kind": "removable_shelf",
                "parts": shelf_board(0.015, 0.045, 0.325, 2.155, z + 0.01,
                                     label_edge="west"),
            }
            for i, z in enumerate((0.375, 0.825, 1.275, 1.725), start=1)
        },
    },
}


# ===========================================================================
# 16. STORAGE / BACKSTOCK SHELVING — F22, east wall of Z9
#     0.50 (X) x 1.20 (Y) x 1.95 m, four tiers, galvanised, heavier duty.
# ===========================================================================
ASSETS["PPS_FURN_STORAGE_SHELF"] = {
    "size": (0.50, 1.20, 1.95),
    "origin": (0.25, 0.60, 0.0),
    "category": "SHELF",
    "front": "-x",
    "placement": {"id": "F22", "x0": 9.270, "y0": 5.350, "x1": 9.770, "y1": 6.550},
    "collision": [B(0.0, 0.0, 0.0, 0.50, 1.20, 1.95, "PPS_MAT_METAL_GALVANISED")],
    "notes": "Backstock shelving, 0.50 x 1.20 x 1.95 m, four tiers to 1.95 m, "
             "galvanised steel, 150 kg per tier. Staff-only: the top tier is at the "
             "upper reach limit, which is acceptable for stock retrieved occasionally. "
             "IP09 retrieval point on its west face. F22.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # four corner uprights, floor to 1.95, on rubber feet
            *[upright(cx, cy, 0.012, 1.95, w=0.035, d=0.05,
                      material="PPS_MAT_METAL_GALVANISED")
              for cx in (0.065, 0.435) for cy in (0.065, 1.135)],
            # Back sheet only. An earlier version also put a full-height "tie" plate on the
            # west face, which is this unit's open front (front = -x): it walled the
            # stock in, so the shelf rendered empty. The ledgers below carry the racking.
            B(0.417, 0.065, 0.012, 0.435, 1.135, 1.95,
              "PPS_MAT_METAL_GALVANISED", "tie"),
            *[B(0.065, 0.065, z - 0.03, 0.435, 1.135, z,
                "PPS_MAT_METAL_GALVANISED", "ledger")
              for z in (0.16, 0.72, 1.28, 1.84)],
        ]},
        **{
            f"SHELF_T{i}": {
                "pivot": (0.25, 0.60, z),
                "kind": "removable_shelf",
                "parts": shelf_board(0.04, 0.07, 0.46, 1.13, z,
                                     material="PPS_MAT_METAL_GALVANISED",
                                     label_edge="west", t=0.025),
            }
            for i, z in enumerate((0.16, 0.72, 1.28, 1.84), start=1)
        },
    },
}


# ===========================================================================
# 17. SHELF BAY MODULE — 600 mm kit, three height variants (MODULES s2.2)
#     Registered as PPS_FURN_MOD_SHELF_600. Files: _1500 / _1800 / _1950.
# ===========================================================================
def _shelf_bay(height, tiers, material):
    body = [
        *[upright(cx, cy, 0.012, height, w=0.032, d=0.045, material=material)
          for cx in (0.052, 0.548) for cy in (0.058, 0.342)],
        *[B(0.052, 0.058, z - 0.028, 0.548, 0.342, z, material, "ledger")
          for z in tiers],
    ]
    return {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": body},
        **{
            f"SHELF_T{i}": {"pivot": (0.30, 0.20, z), "kind": "removable_shelf",
                            "parts": shelf_board(0.035, 0.06, 0.565, 0.34, z,
                                                 material="PPS_MAT_SHELF_BOARD",
                                                 label_edge="south",
                                                 lip=(z + 0.020 + 0.012 <= height + 1e-9))}
            for i, z in enumerate([t - 0.02 for t in tiers], start=1)
        },
    }


for _h, _tiers, _suffix, _mat in (
        (1.50, (0.40, 0.90, 1.50), "1500", "PPS_MAT_METAL_POWDER"),
        (1.80, (0.40, 0.90, 1.50, 1.80), "1800", "PPS_MAT_METAL_POWDER"),
        (1.95, (0.40, 0.90, 1.50, 1.95), "1950", "PPS_MAT_METAL_GALVANISED")):
    ASSETS[f"PPS_FURN_MOD_SHELF_600_{_suffix}"] = {
        "size": (0.60, 0.40, _h),
        "origin": (0.30, 0.20, 0.0),
        "category": "SHELF",
        "front": "-y",
        "placement": None,
        "kit_of": "PPS_FURN_MOD_SHELF_600",
        "collision": [B(0.0, 0.0, 0.0, 0.60, 0.40, _h, "PPS_MAT_METAL_POWDER")],
        "notes": f"Shelf bay module, 0.6 m wide, {_h:.2f} m high, {len(_tiers)} tiers — "
                 f"height variant {_suffix} of PPS_FURN_MOD_SHELF_600. Every shelf in "
                 "the pharmacy is this kit: the display gondola, wall shelf and "
                 "backstock rack are assemblies of it. Boards are separate nodes so "
                 "they stay replaceable.",
        "nodes": _shelf_bay(_h, _tiers, _mat),
    }


# ===========================================================================
# 18. SHELF UPRIGHT + BRACKET — the shared component (MODULES s2.3)
# ===========================================================================
ASSETS["PPS_FURN_SHELF_UPRIGHT"] = {
    "size": (0.058, 0.082, 1.95),
    "origin": (0.0233, 0.0558, 0.0),
    "category": "SHELF",
    "front": "-y",
    "placement": None,
    "kit_of": "PPS_FURN_MOD_SHELF_UPRIGHT",
    "collision": [],
    "notes": "Slotted steel shelf upright with a foot plate and three shelf brackets — "
             "the single component every shelf unit in the building is built from. A "
             "component, not a standalone object; it has no collision of its own "
             "because it is always part of a larger, collidable assembly.",
    "nodes": {"BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
        *upright(0.0225, 0.05, 0.012, 1.95, w=0.032, d=0.045),
        *[B(0.0225, 0.05, z, 0.052, 0.096, z + 0.006,
            "PPS_MAT_METAL_BRUSHED", "bracket") for z in (0.40, 0.90, 1.50)],
    ]}},
}


# ===========================================================================
# 19. LOCKABLE STORAGE CABINET — PPS_FURN_STORAGE_CABINET
#     Not in the F-series placement table: the brief requires it and
#     ENVIRONMENT_PRODUCTION_PLAN s2.8 lists it as a lockable cabinet for Z9.
#     Placed against the south face of the backstock rack in Z9, clear of
#     corridor C6 (staff aisle) and of the refrigerator door swing.
#     1.00 (X) x 0.55 (Y) x 1.80 m.
# ===========================================================================
ASSETS["PPS_FURN_STORAGE_CABINET"] = {
    "size": (0.78, 0.45, 1.80),
    "origin": (0.39, 0.225, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F25", "x0": 8.320, "y0": 5.230, "x1": 9.100, "y1": 5.680,
                  "provisional": True},
    "collision": [B(0.0, 0.0, 0.0, 0.78, 0.45, 1.80, "PPS_MAT_PAINT_METAL_WHITE")],
    "notes": "Lockable storage cabinet, 0.78 x 0.45 x 1.80 m, steel, two lockable doors "
             "with a three-point lock and a padlock hasp, four adjustable shelves. For "
             "restricted stock and paperwork that must not be on open shelving. Its "
             "position is PROVISIONAL: it is not in the approved F-series placement "
             "table and needs the owner's sign-off (see the report's outstanding "
             "issues). The cabinet itself is dimensioned and validated like every "
             "other asset.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # carcass, open to the front (-Y). Body starts at y = 0.018 so the
            # closed doors sit INSIDE the approved 0.45 m depth.
            B(0.0, 0.432, 0.06, 0.78, 0.45, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "back"),
            B(0.0, 0.018, 0.06, 0.02, 0.45, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(0.76, 0.018, 0.06, 0.78, 0.45, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(0.0, 0.018, 1.78, 0.78, 0.45, 1.80, "PPS_MAT_PAINT_METAL_WHITE", "top"),
            B(0.0, 0.018, 0.06, 0.78, 0.45, 0.08,
              "PPS_MAT_PAINT_METAL_WHITE", "floor_panel"),
            B(0.0, 0.018, 0.0, 0.78, 0.45, 0.06, "PPS_MAT_METAL_BRUSHED", "plinth"),
            B(0.385, 0.018, 0.08, 0.395, 0.432, 1.78,
              "PPS_MAT_PAINT_METAL_WHITE", "mullion"),
            # four adjustable shelves
            *[B(0.02, 0.04, z, 0.76, 0.432, z + 0.025,
                "PPS_MAT_SHELF_BOARD", "shelf") for z in (0.30, 0.72, 1.14, 1.56)],
            # contents label holder on the centre stile
            B(0.33, 0.016, 1.20, 0.45, 0.018, 1.28, "PPS_MAT_LABEL_STRIP", "label"),
        ]},
        # doors open towards -Y (front), hinged on their outer edges
        "DOOR_LEFT": {
            "pivot": (0.005, 0.018, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1], "parts": [
                B(0.005, 0.0, 0.10, 0.385, 0.018, 1.76,
                  "PPS_MAT_PAINT_METAL_WHITE", "door"),
                B(0.330, 0.010, 0.92, 0.360, 0.018, 1.02,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
                B(0.345, 0.010, 1.02, 0.360, 0.018, 1.40,
                  "PPS_MAT_METAL_BRUSHED", "shoot_bolt"),
                B(0.345, 0.010, 0.56, 0.360, 0.018, 0.92,
                  "PPS_MAT_METAL_BRUSHED", "shoot_bolt"),
                B(0.320, 0.010, 0.60, 0.370, 0.018, 0.66,
                  "PPS_MAT_METAL_BRUSHED", "hasp"),
            ]},
        "DOOR_RIGHT": {
            "pivot": (0.775, 0.018, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1], "parts": [
                B(0.395, 0.0, 0.10, 0.775, 0.018, 1.76,
                  "PPS_MAT_PAINT_METAL_WHITE", "door"),
                B(0.420, 0.010, 0.92, 0.450, 0.018, 1.02,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
                B(0.420, 0.010, 1.02, 0.435, 0.018, 1.40,
                  "PPS_MAT_METAL_BRUSHED", "shoot_bolt"),
                B(0.420, 0.010, 0.56, 0.435, 0.018, 0.92,
                  "PPS_MAT_METAL_BRUSHED", "shoot_bolt"),
                B(0.410, 0.010, 0.60, 0.460, 0.018, 0.66,
                  "PPS_MAT_METAL_BRUSHED", "hasp"),
            ]},
    },
}


# ===========================================================================
# 20. WALL CABINET — PPS_FURN_WALL_CABINET, glazed, over the counter
#     Wall-mounted at 1.55-2.35 m on the partition P1 face in Z6, so it is
#     above the staff aisle's 1.10 m clearance band and out of head strike.
#     Not in the F-series table: the directive requires lockable cabinets and
#     ENVIRONMENT_PRODUCTION_PLAN s2.3 specifies a wall-mounted glass cabinet.
# ===========================================================================
ASSETS["PPS_FURN_WALL_CABINET"] = {
    "size": (1.20, 0.322, 0.80),
    "origin": (0.60, 0.161, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F26", "x0": 4.200, "y0": 4.150, "x1": 5.400, "y1": 4.450,
                  "z0": 1.850, "provisional": True},
    "collision": [B(0.0, 0.0, 1.85, 1.20, 0.30, 2.65, "PPS_MAT_PAINT_METAL_WHITE")],
    "notes": "Wall-mounted 1.20 m glazed cabinet for reference texts and dispensing "
             "consumables, 1.85-2.65 m, 0.30 m deep, with two glass doors and an "
             "internal shelf. Mounted above the staff aisle so it never blocks head "
             "room. Its position is PROVISIONAL: not in the approved F-series table, "
             "needs owner sign-off.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # carcass, open to the front (-Y)
            B(0.0, 0.282, 0.0, 1.20, 0.30, 0.80, "PPS_MAT_PAINT_METAL_WHITE", "back"),
            B(0.0, 0.018, 0.0, 0.018, 0.30, 0.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(1.182, 0.018, 0.0, 1.20, 0.30, 0.80, "PPS_MAT_PAINT_METAL_WHITE", "side"),
            B(0.0, 0.018, 0.0, 1.20, 0.30, 0.018, "PPS_MAT_PAINT_METAL_WHITE", "bottom"),
            B(0.0, 0.018, 0.782, 1.20, 0.30, 0.80, "PPS_MAT_PAINT_METAL_WHITE", "top"),
            B(0.018, 0.04, 0.36, 1.182, 0.282, 0.38, "PPS_MAT_SHELF_BOARD", "shelf"),
            # two wall brackets, so it does not read as floating
            B(0.15, 0.282, 0.10, 0.18, 0.30, 0.70, "PPS_MAT_METAL_POWDER", "bracket"),
            B(1.02, 0.282, 0.10, 1.05, 0.30, 0.70, "PPS_MAT_METAL_POWDER", "bracket"),
        ]},
        "DOOR_LEFT": {
            "pivot": (0.0, 0.018, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1], "parts": [
                B(0.0, 0.0, 0.018, 0.018, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_stile"),
                B(0.577, 0.0, 0.018, 0.595, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_stile"),
                B(0.0, 0.0, 0.018, 0.595, 0.018, 0.036,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_rail"),
                B(0.0, 0.0, 0.764, 0.595, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_rail"),
                B(0.018, 0.004, 0.036, 0.577, 0.012, 0.764,
                  "PPS_MAT_GLASS_CLEAR", "glass"),
                B(0.520, 0.000, 0.38, 0.570, 0.010, 0.42,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
            ]},
        "DOOR_RIGHT": {
            "pivot": (1.20, 0.018, 0.0), "kind": "hinged_door",
            "rotate_axis": [0, 0, 1], "parts": [
                B(1.182, 0.0, 0.018, 1.20, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_stile"),
                B(0.605, 0.0, 0.018, 0.623, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_stile"),
                B(0.605, 0.0, 0.018, 1.20, 0.018, 0.036,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_rail"),
                B(0.605, 0.0, 0.764, 1.20, 0.018, 0.782,
                  "PPS_MAT_PAINT_METAL_WHITE", "door_rail"),
                B(0.623, 0.004, 0.036, 1.182, 0.012, 0.764,
                  "PPS_MAT_GLASS_CLEAR", "glass"),
                B(0.630, 0.000, 0.38, 0.680, 0.010, 0.42,
                  "PPS_MAT_METAL_BRUSHED", "handle"),
            ]},
    },
}


# ===========================================================================
# 21. REFRIGERATOR HOUSING — PPS_FURN_FRIDGE_HOUSING
#     The brief asks for refrigerator housing / placement fixtures "where
#     specified". The approved plan specifies a pharmaceutical refrigerator
#     (PPS_EQUIP_REFRIGERATOR, F23) with a 0.30 m gap to the east wall and a
#     door swinging west. It does NOT specify a built-in housing, and a housing
#     would obstruct that door swing and the temperature log. So instead of
#     inventing an enclosure, this asset provides the two fixtures the
#     specification implies:
#        * a 0.30 m anti-vibration / levelling plinth the fridge stands on,
#          which is what keeps a cold-chain unit level and off the floor,
#        * a wall cleat for the temperature-log clip beside the door.
#     The refrigerator model itself belongs to the equipment batch, not here.
# ===========================================================================
ASSETS["PPS_FURN_FRIDGE_HOUSING"] = {
    "size": (0.70, 0.75, 1.44),
    "plan_height": 0.11,
    "above_plan_height": "temperature-log cleat rising from the plinth to 1.44 m",
    "origin": (0.35, 0.375, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": {"id": "F23a", "x0": 8.450, "y0": 6.250, "x1": 9.150, "y1": 7.000,
                  "provisional": True},
    "collision": [],
    "notes": "Refrigerator placement fixture: a 0.70 x 0.75 x 0.10 m levelling and "
             "anti-vibration plinth that the pharmaceutical refrigerator (F23, an "
             "equipment asset) stands on, keeping the unit level and off the floor for "
             "cleaning. Includes a clip cleat for the temperature log on the wall beside "
             "the door. No collision: the refrigerator above it carries the collision. "
             "Deliberately NOT a built-in enclosure — an enclosure would obstruct the "
             "door swing that the approved plan requires.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.0, 0.70, 0.75, 0.10, "PPS_MAT_PLASTIC_BLACK", "plinth"),
            # 10 mm levelling lip around the top edge, so the unit beds into it
            B(0.0, 0.0, 0.095, 0.70, 0.012, 0.11, "PPS_MAT_RUBBER", "lip"),
            B(0.0, 0.738, 0.095, 0.70, 0.75, 0.11, "PPS_MAT_RUBBER", "lip"),
            B(0.0, 0.012, 0.095, 0.012, 0.738, 0.11, "PPS_MAT_RUBBER", "lip"),
            B(0.688, 0.012, 0.095, 0.70, 0.738, 0.11, "PPS_MAT_RUBBER", "lip"),
            # four levelling feet, adjustable, under the plinth
            *[P(cx, cy, 0.028, 0.0, 0.02, "PPS_MAT_METAL_BRUSHED", 10, "level_foot")
              for cx in (0.07, 0.63) for cy in (0.08, 0.67)],
        ]},
        # temperature-log clip cleat on a thin post off the plinth. Its own node
        # because a future interaction may move it, and because it is not part of
        # the plinth slab.
        "LOG_CLEAT": {"pivot": (0.65, 0.734, 0.05), "kind": "wall_fixing", "parts": [
            B(0.635, 0.720, 0.11, 0.665, 0.748, 1.30,
              "PPS_MAT_METAL_POWDER", "cleat_post"),
            B(0.600, 0.700, 1.30, 0.700, 0.748, 1.44,
              "PPS_MAT_METAL_POWDER", "log_cleat"),
        ]},
    },
}


# ===========================================================================
# 22. HAND-WASH SINK UNIT — PPS_PROP_SINK, F17, beside the prep bench
#     0.60 x 0.55 x 0.90 m. Stainless basin, mixer tap, splashback.
# ===========================================================================
ASSETS["PPS_PROP_SINK"] = {
    "size": (0.60, 0.55, 1.20),
    "plan_height": 0.90,
    "above_plan_height": "300 mm splashback, a specified feature",
    "origin": (0.30, 0.275, 0.0),
    "category": "PROP",
    "front": "-y",
    "placement": {"id": "F17", "x0": 5.150, "y0": 6.450, "x1": 5.750, "y1": 7.000},
    "collision": [B(0.0, 0.0, 0.0, 0.60, 0.55, 0.90, "PPS_MAT_LAMINATE_STAINLESS")],
    "notes": "Hand-wash basin unit, 0.60 x 0.55 x 0.90 m, beside the preparation bench: "
             "stainless basin set into a stainless surround, mixer tap with a lever "
             "handle, 300 mm splashback and a soap dispenser. Positioned for the "
             "dispensing hygiene procedure (IP18), not as a general-purpose sink. F17.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # Carcass, open at the top: four panels and a floor. Deliberately not a
            # solid block, so the basin well below is genuinely open and nothing is
            # buried inside another volume.
            B(0.0, 0.0, 0.0, 0.60, 0.02, 0.86, "PPS_MAT_LAMINATE_STAINLESS", "end_panel"),
            B(0.0, 0.53, 0.0, 0.60, 0.55, 0.86, "PPS_MAT_LAMINATE_STAINLESS", "end_panel"),
            B(0.02, 0.02, 0.0, 0.04, 0.53, 0.86, "PPS_MAT_LAMINATE_STAINLESS", "side_panel"),
            B(0.56, 0.02, 0.0, 0.58, 0.53, 0.86, "PPS_MAT_LAMINATE_STAINLESS", "side_panel"),
            B(0.02, 0.02, 0.0, 0.58, 0.53, 0.02, "PPS_MAT_LAMINATE_STAINLESS", "cabinet_floor"),
            B(0.04, 0.02, 0.02, 0.56, 0.53, 0.06, "PPS_MAT_METAL_BRUSHED", "kick"),
            # 40 mm stainless worktop, as a FRAME around the basin opening
            B(0.02, 0.02, 0.86, 0.58, 0.13, 0.90, "PPS_MAT_LAMINATE_STAINLESS", "rim"),
            B(0.02, 0.46, 0.86, 0.58, 0.53, 0.90, "PPS_MAT_LAMINATE_STAINLESS", "rim"),
            B(0.02, 0.13, 0.86, 0.10, 0.46, 0.90, "PPS_MAT_LAMINATE_STAINLESS", "rim"),
            B(0.52, 0.13, 0.86, 0.58, 0.46, 0.90, "PPS_MAT_LAMINATE_STAINLESS", "rim"),
            # basin well: four walls down to a floor at 0.62, open at the top
            *[B(x0, y0, 0.62, x1, y1, 0.86, "PPS_MAT_CERAMIC_WHITE", "basin_wall")
              for x0, y0, x1, y1 in ((0.10, 0.13, 0.52, 0.155),
                                     (0.10, 0.435, 0.52, 0.46),
                                     (0.10, 0.155, 0.135, 0.435),
                                     (0.485, 0.155, 0.52, 0.435))],
            B(0.135, 0.155, 0.62, 0.485, 0.435, 0.655, "PPS_MAT_CERAMIC_WHITE", "basin_floor"),
            P(0.31, 0.36, 0.022, 0.655, 0.66, "PPS_MAT_METAL_BRUSHED", 10, "waste"),
            # mixer tap: barrel, spout and lever
            P(0.31, 0.495, 0.018, 0.90, 1.06, "PPS_MAT_METAL_BRUSHED", 10, "tap"),
            B(0.292, 0.22, 1.036, 0.328, 0.495, 1.06, "PPS_MAT_METAL_BRUSHED", "spout"),
            B(0.292, 0.22, 0.99, 0.328, 0.245, 1.036, "PPS_MAT_METAL_BRUSHED", "spout"),
            B(0.292, 0.495, 1.06, 0.328, 0.545, 1.075, "PPS_MAT_METAL_BRUSHED", "lever"),
            # soap dispenser on the rim, west of the tap
            P(0.48, 0.495, 0.021, 0.90, 1.06, "PPS_MAT_PLASTIC_WHITE", 10, "dispenser"),
            # splashback against the rear wall
            B(0.0, 0.53, 0.90, 0.60, 0.55, 1.20, "PPS_MAT_LAMINATE_STAINLESS", "splashback"),
            # tiled band behind the tap, between sink and splashback
            B(0.06, 0.505, 0.90, 0.54, 0.53, 1.18, "PPS_MAT_PAINT_WALL_OFFWHITE", "tile"),
        ]},
    },
}


# ===========================================================================
# 23. DESK KIT MODULE — 1.2 m bay shared by the consult desk and the
#     workstation (MODULES s2.2). Plain variant only; the specific desks add
#     their own drawer and riser on top.
# ===========================================================================
ASSETS["PPS_FURN_MOD_DESK_1200"] = {
    "size": (1.20, 0.65, 0.75),
    "origin": (0.60, 0.325, 0.0),
    "category": "FURN",
    "front": "-y",
    "placement": None,
    "kit_of": "PPS_FURN_MOD_DESK_1200",
    "collision": [B(0.0, 0.0, 0.0, 1.20, 0.65, 0.75, "PPS_MAT_LAMINATE_COUNTER")],
    "notes": "Desk bay kit, 1.20 x 0.65 x 0.75 m: laminate top on a steel tube frame "
             "with a modesty panel and a cable tray. The consult desk, workstation desk "
             "and measurement table are all this construction in different sizes.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            slab(0.0, 0.0, 1.20, 0.65, 0.75, 0.04, "PPS_MAT_LAMINATE_COUNTER"),
            *tube_frame(0.03, 0.03, 1.17, 0.62, 0.71,
                        material="PPS_MAT_PLASTIC_BLACK"),
            B(0.03, 0.03, 0.66, 1.17, 0.62, 0.71, "PPS_MAT_PLASTIC_BLACK", "apron"),
            B(0.04, 0.02, 0.30, 1.16, 0.035, 0.38, "PPS_MAT_METAL_POWDER", "modesty"),
            # cable tray slung under the back edge
            B(0.10, 0.55, 0.60, 1.10, 0.62, 0.64, "PPS_MAT_METAL_POWDER", "cable_tray"),
        ]},
    },
}


# ---------------------------------------------------------------------------
# Normalisation
#   Part lists are written with *-splats, and a splatted helper that itself
#   returns a list can nest one level. Nothing downstream should have to care,
#   so every node's parts are flattened once, here, at import time.
# ---------------------------------------------------------------------------
def _flatten_parts(value):
    out = []
    for item in value:
        if isinstance(item, dict):
            out.append(item)
        elif isinstance(item, (list, tuple)):
            out.extend(_flatten_parts(item))
        else:
            raise TypeError(f"unexpected part entry {item!r}")
    return out


for _aid, _spec in ASSETS.items():
    for _node in _spec["nodes"].values():
        _node["parts"] = _flatten_parts(_node["parts"])
    if "collision" in _spec:
        _spec["collision"] = _flatten_parts(_spec["collision"])
