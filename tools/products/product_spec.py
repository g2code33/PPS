"""PPS medicines, pharmaceutical packaging and clinical equipment — geometry spec.

Single source of truth for every `PPS_PROD_*` and `PPS_EQUIP_*` asset in the
pharmacy. Consumed by:

    tools/products/build_products_glb.py     (pure-Python GLB producer)
    tools/products/build_products_blender.py (Blender/bpy producer: .blend + UV2)
    tools/products/verify_products.py        (per-asset validator)
    tools/products/render_catalogue.py       (preview catalogue)

CLINICAL BOUNDARY — read this before changing anything here
    These are ART ASSETS. They carry NO medicine identity:

      * no generic or brand medicine name is printed on any label
      * no strength, dose, frequency, indication or warning appears on any label
      * no regulatory number, manufacturer licence or approval mark is reproduced

    Every label panel is a PLAIN COLOUR BLOCK, and the largest panel on every
    carton, bottle and tube is a blank white "data panel" reserved for the real
    text at runtime. Medicine identity comes from `data/medicines/*.tres`
    (CLINICAL_CONTENT_SPEC.md §2.1), which requires a named source and a
    pharmacist reviewer. Art must never become the source of a clinical fact.

    Dosage form is therefore communicated by GEOMETRY and a form-band colour,
    never by text — which is also how a person recognises packaging at a
    glance on a real shelf.

FICTIONAL BRANDS
    Four invented house brands give the shelf visual variety without borrowing
    anyone's identity: ZURI HEALTH, KANTA PHARMA, BENUE LABS, ADWOA PHARMA.
    They are documented as fictional in PRODUCT_PRODUCTION_REPORT.md. They are
    NOT real companies, and no real company's artwork, typeface or trade dress
    is reproduced.

COORDINATE FRAME
    Local, metres, Z up. X across the front face, Y depth (front face at -Y),
    Z up from the base. `origin` is the base-centre, so an object drops onto a
    shelf at y = 0 with no rotation — the same convention as the furniture.
    Shelf-standard bases (bottles, cartons, tubes) all sit on their base.

MOVABLE PARTS
    Anything a person opens, presses, slides or turns is a separate node with
    its own pivot:
        caps / lids / screw tops   pivot on the thread axis, rotate about Z
        flip-top lids              pivot on the hinge line, rotate about X
        doors / drawers            pivot on the hinge or slide axis
        buttons                    pivot on their own centre, translate along -Y
        sliding headpieces         translate along Z
        moving needles / probes    translate or rotate as noted

UNITS: metres, metric.
"""

from __future__ import annotations

import math

# Reuse the shared surface library so every asset in the pharmacy — shell,
# furniture and products — draws from one material set with one set of names.
from pathlib import Path as _Path
import sys as _sys

_sys.path.insert(0, str(_Path(__file__).resolve().parents[1] / "furniture"))
from furniture_spec import MATERIALS as _SHARED   # noqa: E402

MATERIALS = dict(_SHARED)
MATERIALS.update({
    # --- pharmaceutical packaging -----------------------------------------
    # Opaque white HDPE: the standard tablet/capsule bottle body
    "PPS_MAT_HDPE_WHITE":      ((0.94, 0.94, 0.92), 0.0, 0.42),
    # Amber PET: light-protective syrup and suspension bottles
    "PPS_MAT_PET_AMBER":       ((0.62, 0.32, 0.10), 0.0, 0.18),
    # Converted board for cartons; slightly warm white
    "PPS_MAT_BOARD_CARTON":    ((0.90, 0.89, 0.85), 0.0, 0.72),
    # Laminate tube stock (ABL/PE), soft sheen
    "PPS_MAT_LAMINATE_TUBE":   ((0.92, 0.92, 0.90), 0.0, 0.38),
    # PVC/aluminium blister: foil side is metallic, pocket side clear
    "PPS_MAT_BLISTER_FOIL":    ((0.78, 0.79, 0.80), 1.0, 0.28),
    "PPS_MAT_BLISTER_PVC":     ((0.88, 0.90, 0.91), 0.0, 0.14),
    # Foil laminate sachet
    "PPS_MAT_FOIL_LAMINATE":   ((0.80, 0.80, 0.78), 1.0, 0.35),
    # Kraft paper for the dispensed bag
    "PPS_MAT_PAPER_KRAFT":     ((0.74, 0.66, 0.53), 0.0, 0.85),
    # Eyedropper tip / soft plastic
    "PPS_MAT_PLASTIC_SOFT":    ((0.90, 0.91, 0.92), 0.0, 0.55),
    # --- fictional brand colourways (no real trade dress) -----------------
    "PPS_MAT_BRAND_ZURI":      ((0.09, 0.36, 0.62), 0.0, 0.60),
    "PPS_MAT_BRAND_KANTA":     ((0.72, 0.24, 0.16), 0.0, 0.60),
    "PPS_MAT_BRAND_BENUE":     ((0.16, 0.47, 0.33), 0.0, 0.60),
    "PPS_MAT_BRAND_ADWOA":     ((0.83, 0.55, 0.12), 0.0, 0.60),
    # White data panel: where the real label text is printed at runtime
    "PPS_MAT_DATA_PANEL":      ((0.97, 0.97, 0.96), 0.0, 0.72),
    # --- clinical equipment ------------------------------------------------
    # Medical-grade brushed stainless (instruments, scale platform)
    "PPS_MAT_STEEL_MEDICAL":   ((0.76, 0.78, 0.80), 1.0, 0.32),
    # Instrument housing plastic, off-white
    "PPS_MAT_EQUIP_HOUSING":   ((0.94, 0.94, 0.93), 0.0, 0.48),
    # LCD glass, dark when off; the screen plane is an emissive surface in engine
    "PPS_MAT_GLASS_SCREEN":    ((0.13, 0.15, 0.16), 0.0, 0.10),
    # Medical rubber: cuffs, tubing, feet, seals
    "PPS_MAT_RUBBER_BLACK":    ((0.12, 0.12, 0.13), 0.0, 0.88),
    # Cuff nylon, dark navy
    "PPS_MAT_NYLON_NAVY":      ((0.13, 0.18, 0.28), 0.0, 0.80),
    # Cold-chain blue for the insulated box
    "PPS_MAT_PLASTIC_BLUE":    ((0.12, 0.28, 0.55), 0.0, 0.45),
    # Clear instrument acrylic (stadiometer rule cover, gauge glass)
    "PPS_MAT_ACRYLIC_CLEAR":   ((0.86, 0.90, 0.92), 0.0, 0.08),
    # Rubber keys and buttons, mid grey so they read against white housings
    "PPS_MAT_KEY_RUBBER":      ((0.42, 0.44, 0.46), 0.0, 0.75),
})


# ---------------------------------------------------------------------------
# Part helpers. Local frame: X across, Y depth (front at -Y), Z up.
# ---------------------------------------------------------------------------

def B(x0, y0, z0, x1, y1, z1, material, role="solid"):
    if not (x1 > x0 and y1 > y0 and z1 > z0):
        raise ValueError(f"degenerate box ({x0},{y0},{z0})-({x1},{y1},{z1})")
    return {"x0": x0, "y0": y0, "z0": z0, "x1": x1, "y1": y1, "z1": z1,
            "material": material, "role": role}


def UP(cx, cy, r, z0, z1, material, sides=12, role="solid"):
    """Upright cylinder: bottle bodies, caps, spouts, columns."""
    return {"shape": "cyl", "axis": "z", "r": r, "a0": z0, "a1": z1,
            "b": cx, "c": cy, "material": material, "sides": sides, "role": role}


def ACROSS(cy, cz, r, x0, x1, material, sides=12, role="solid"):
    """Cylinder running left-right: inhaler mouthpiece, rolling parts."""
    return {"shape": "cyl", "axis": "x", "r": r, "a0": x0, "a1": x1,
            "b": cy, "c": cz, "material": material, "sides": sides, "role": role}


def DEPTH(cx, cz, r, y0, y1, material, sides=12, role="solid"):
    """Cylinder running front-back: gauge barrels, stethoscope chest piece."""
    return {"shape": "cyl", "axis": "y", "r": r, "a0": y0, "a1": y1,
            "b": cx, "c": cz, "material": material, "sides": sides, "role": role}


def ring_plate(cx, cy, r_out, r_in, z0, z1, material, sides=12, role="solid"):
    """An annulus approximated by n quad segments. Used for collars and lids."""
    parts = []
    step = 360.0 / sides
    for i in range(sides):
        a0 = math.radians(i * step)
        a1 = math.radians((i + 1) * step)
        # approximate each segment with a box, sized to the chord
        mx = cx + (r_out + r_in) / 2 * math.cos((a0 + a1) / 2)
        my = cy + (r_out + r_in) / 2 * math.sin((a0 + a1) / 2)
        w = (r_out - r_in)
        c = max(0.0015, 2 * r_out * math.sin(math.pi / sides) * 0.55)
        parts.append(B(mx - w / 2, my - c / 2, z0, mx + w / 2, my + c / 2, z1,
                       material, role))
    return parts


def TUBE(cx, cy, rx, ry, z, r, material, a0=0.0, a1=360.0, segs=24, sides=8,
         role="solid"):
    """A swept tube on an elliptical path: stethoscope tubing, cuff bands."""
    return {"shape": "tube", "cx": cx, "cy": cy, "rx": rx, "ry": ry, "z": z,
            "r": r, "a0": a0, "a1": a1, "segs": segs, "sides": sides,
            "material": material, "role": role}


def DISC(cx, cz, r, y, material, sides=12, role="solid", t=0.0012):
    """A thin round face at depth y: gauge dials, grilles, fan shrouds."""
    return {"shape": "disc", "cx": cx, "cz": cz, "r": r, "y": 0.0,
            "cz": cz, "r": r, "sides": sides, "material": material,
            "role": role, "t": t} if False else {
        "shape": "disc", "cx": cx, "cy": y, "cz": cz, "r": r,
        "sides": sides, "material": material, "role": role, "t": t}


def ARC(cx, cy, r, z0, z1, a0, a1, material, sides=8, role="data_panel", t=0.0012):
    """A curved panel on a round body: half-angle in degrees, centred on -Y.

    Angles are measured in the local XY plane with 0 = +X and -90 = -Y (the
    front). Pass a0/a1 directly for anything other than a centred front panel.
    """
    return {"shape": "arc", "cx": cx, "cy": cy, "r": r, "z0": z0, "z1": z1,
            "a0": a0, "a1": a1, "material": material, "sides": sides, "role": role,
            "t": t}


def front_panel(cx, cy, r, z0, z1, material, half_angle=38.0, sides=8):
    """The blank data panel that wraps the front of a round bottle."""
    return ARC(cx, cy, r + 0.0007, z0, z1, -90.0 - half_angle, -90.0 + half_angle,
               material, sides, "data_panel")


def label_band(cx, cy, r, z0, z1, material, sides=12, role="label"):
    """A slightly proud cylinder used as a wrap label on a round bottle."""
    return UP(cx, cy, r + 0.0006, z0, z1, material, sides, role)


ASSETS: dict[str, dict] = {}

# Fictional houses — see the module docstring. No real trade dress is used.
BRANDS = ("PPS_MAT_BRAND_ZURI", "PPS_MAT_BRAND_KANTA",
          "PPS_MAT_BRAND_BENUE", "PPS_MAT_BRAND_ADWOA")


# ===========================================================================
# 1. TABLET BOTTLE — PPS_PROD_BOTTLE_A
#    45 mm dia x 95 mm. Opaque white HDPE, child-resistant cap, wrap label.
#    The cap is a separate node: press down and turn (rotate about Z).
# ===========================================================================
ASSETS["PPS_PROD_BOTTLE_A"] = {
    "size": (0.0442, 0.045, 0.11),
    "origin": (0.0225, 0.0221, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 30, "zones": "Z3, Z9", "interaction": "IP07 pick up",
              "collision": "none (decorative prop, instanced)"},
    "collision": [],
    "notes": "Tablet bottle, 45 mm dia x 110 mm overall (95 mm body to the shoulder "
             "plus the cap), opaque white HDPE with a "
             "child-resistant cap and a wrap label. The cap is a separate node on "
             "the thread axis for the press-and-turn interaction. Label carries a plain "
             "brand band and a BLANK data panel: no medicine name, strength or dose is "
             "modelled into the art.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.0225, 0.0225, 0.0215, 0.0, 0.088, "PPS_MAT_HDPE_WHITE", 14),
            # base inset so the bottle reads as moulded, not a plain tube
            UP(0.0225, 0.0225, 0.0190, 0.0, 0.004, "PPS_MAT_HDPE_WHITE", 14),
            # shoulder taper, two steps
            UP(0.0225, 0.0225, 0.0205, 0.086, 0.090, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0225, 0.0225, 0.0170, 0.089, 0.093, "PPS_MAT_HDPE_WHITE", 14),
            # thread collar
            UP(0.0225, 0.0225, 0.0165, 0.093, 0.097, "PPS_MAT_HDPE_WHITE", 12),
            # wrap label, proud by 0.6 mm so it reads as separate material
            label_band(0.0225, 0.0225, 0.0215, 0.022, 0.072,
                       "PPS_MAT_BRAND_ZURI", 14),
            # blank data panel on the front face of the label
            front_panel(0.0225, 0.0224, 0.0221, 0.030, 0.064,
                        "PPS_MAT_DATA_PANEL"),
            # moulded dose graduations are NOT modelled: a graduated bottle would
            # imply a measured dose this asset is not qualified to state
        ]},
        "CAP": {"pivot": (0.0225, 0.0225, 0.110), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.0225, 0.0225, 0.0205, 0.095, 0.110, "PPS_MAT_PLASTIC_WHITE", 14),
            # knurled band, approximated by a slightly larger low collar
            UP(0.0225, 0.0225, 0.0212, 0.099, 0.106, "PPS_MAT_PLASTIC_WHITE", 14),
            # child-resistant arrow witness mark
            B(0.0195, 0.0005, 0.100, 0.0255, 0.0015, 0.106,
              "PPS_MAT_BRAND_ZURI", "detail"),
        ]},
    },
}


# ===========================================================================
# 2. CAPSULE BOTTLE — PPS_PROD_BOTTLE_CAPSULE
#    55 mm dia x 105 mm, wider than the tablet bottle so the shelf is not
#    uniform. Amber-tinted opaque body, larger cap.
# ===========================================================================
ASSETS["PPS_PROD_BOTTLE_CAPSULE"] = {
    "size": (0.0542, 0.0552, 0.118),
    "origin": (0.0275, 0.027, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 12, "zones": "Z3, Z9", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Capsule bottle, 55 mm dia x 118 mm overall — deliberately a different "
             "diameter and height to the tablet bottle so a shelf of stock is not "
             "one object repeated. Warm-toned HDPE body, larger child-resistant cap. "
             "Blank data panel; no capsule identity is modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.0275, 0.0275, 0.0265, 0.0, 0.100, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0275, 0.0275, 0.0240, 0.0, 0.004, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0275, 0.0275, 0.0250, 0.098, 0.102, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0275, 0.0275, 0.0205, 0.101, 0.105, "PPS_MAT_HDPE_WHITE", 12),
            label_band(0.0275, 0.0275, 0.0265, 0.020, 0.078,
                       "PPS_MAT_BRAND_KANTA", 14),
            front_panel(0.0275, 0.0272, 0.0271, 0.028, 0.070,
                        "PPS_MAT_DATA_PANEL"),
        ]},
        "CAP": {"pivot": (0.0275, 0.0275, 0.118), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.0275, 0.0275, 0.0250, 0.105, 0.118, "PPS_MAT_PLASTIC_WHITE", 14),
            UP(0.0275, 0.0275, 0.0258, 0.109, 0.115, "PPS_MAT_PLASTIC_WHITE", 14),
        ]},
    },
}


# ===========================================================================
# 3. SYRUP BOTTLE — PPS_PROD_SYRUP_BOTTLE
#    55 x 55 x 140 mm amber PET, with a measuring cup and an outer carton.
#    Taller than its shelf neighbours, which is the real reason a syrup
#    bottle is easy to find on a shelf.
# ===========================================================================
ASSETS["PPS_PROD_SYRUP_BOTTLE"] = {
    "size": (0.0542, 0.0552, 0.15),
    "origin": (0.0275, 0.027, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 18, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Syrup / oral liquid bottle, 55 mm dia x 150 mm overall (140 mm to the "
             "cap, 150 mm with the inverted cup on top), amber PET so the liquid "
             "colour reads through it, with a plain measuring cup inverted on the cap "
             "and a wrap label. Amber and height are the two cues that identify an oral "
             "liquid at a glance. No volume, strength or dosing information is modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.0275, 0.0275, 0.0265, 0.0, 0.118, "PPS_MAT_PET_AMBER", 14),
            UP(0.0275, 0.0275, 0.0235, 0.0, 0.005, "PPS_MAT_PET_AMBER", 14),
            # shoulder narrowing to the neck
            UP(0.0275, 0.0275, 0.0250, 0.116, 0.122, "PPS_MAT_PET_AMBER", 14),
            UP(0.0275, 0.0275, 0.0205, 0.121, 0.126, "PPS_MAT_PET_AMBER", 14),
            UP(0.0275, 0.0275, 0.0150, 0.125, 0.132, "PPS_MAT_PET_AMBER", 12),
            label_band(0.0275, 0.0275, 0.0265, 0.030, 0.100,
                       "PPS_MAT_BRAND_BENUE", 14),
            front_panel(0.0275, 0.0272, 0.0271, 0.040, 0.090,
                        "PPS_MAT_DATA_PANEL"),
        ]},
        "CAP": {"pivot": (0.0275, 0.0275, 0.132), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.0275, 0.0275, 0.0195, 0.132, 0.140, "PPS_MAT_PLASTIC_WHITE", 14),
            UP(0.0275, 0.0275, 0.0210, 0.133, 0.138, "PPS_MAT_PLASTIC_WHITE", 14),
        ]},
        # the measuring cup is inverted over the cap — a separate part so it can
        # be lifted off and used
        "MEASURING_CUP": {"pivot": (0.0275, 0.0275, 0.150), "kind": "lift_off_lid",
                          "parts": [
            UP(0.0275, 0.0275, 0.0255, 0.140, 0.148, "PPS_MAT_PLASTIC_SOFT", 14),
            UP(0.0275, 0.0275, 0.0230, 0.148, 0.150, "PPS_MAT_PLASTIC_SOFT", 14),
            # tick marks as thin raised ribs (no numbers: a number would be a dose)
            *[B(0.0275 + 0.020 * math.cos(a) - 0.0015,
                0.0275 + 0.020 * math.sin(a) - 0.0015, 0.1405,
                0.0275 + 0.020 * math.cos(a) + 0.0015,
                0.0275 + 0.020 * math.sin(a) + 0.0015, 0.1445,
                "PPS_MAT_PLASTIC_WHITE", "detail")
              for a in (0.0, 1.5708, 3.1416, 4.7124)],
        ]},
    },
}


# ===========================================================================
# 4. ORAL SUSPENSION BOTTLE — PPS_PROD_SUSPENSION_BOTTLE
#    Wide-mouth 65 mm dia x 85 mm opaque bottle with a screw cap; the wide
#    mouth is the shape cue for a powder-for-suspension / reconstitution product.
# ===========================================================================
ASSETS["PPS_PROD_SUSPENSION_BOTTLE"] = {
    "size": (0.0642, 0.0652, 0.093),
    "origin": (0.0325, 0.032, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 8, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Oral suspension bottle, 65 x 85 mm: a short, wide-mouth, opaque HDPE "
             "container of the kind a powder for oral suspension is dispensed in before "
             "reconstitution. Its width relative to its height is what distinguishes it "
             "from the syrup bottle. No product, strength or volume is modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.0325, 0.0325, 0.0315, 0.0, 0.070, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0325, 0.0325, 0.0285, 0.0, 0.005, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0325, 0.0325, 0.0305, 0.068, 0.074, "PPS_MAT_HDPE_WHITE", 14),
            UP(0.0325, 0.0325, 0.0270, 0.073, 0.078, "PPS_MAT_HDPE_WHITE", 12),
            label_band(0.0325, 0.0325, 0.0315, 0.014, 0.058,
                       "PPS_MAT_BRAND_ADWOA", 14),
            front_panel(0.0325, 0.0322, 0.0321, 0.020, 0.052,
                        "PPS_MAT_DATA_PANEL"),
        ]},
        "CAP": {"pivot": (0.0325, 0.0325, 0.093), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.0325, 0.0325, 0.0290, 0.078, 0.093, "PPS_MAT_PLASTIC_WHITE", 14),
            UP(0.0325, 0.0325, 0.0298, 0.080, 0.090, "PPS_MAT_PLASTIC_WHITE", 14),
        ]},
    },
}


# ===========================================================================
# 5. CREAM / OINTMENT TUBE — PPS_PROD_CREAM_TUBE
#    45 x 30 x 140 mm laminate tube, crimped base, screw cap. Stands upright.
# ===========================================================================
ASSETS["PPS_PROD_CREAM_TUBE"] = {
    "size": (0.045, 0.0298, 0.14),
    "origin": (0.0225, 0.0149, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 20, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Cream / ointment tube, 45 x 30 x 140 mm: flattened laminate tube with a "
             "crimped base and a screw cap. The flat-sided, tall silhouette is what "
             "identifies a topical tube on a shelf. Capacities and active ingredients "
             "are deliberately not modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # flattened tube body, tapering very slightly to the shoulder
            B(0.002, 0.0, 0.012, 0.043, 0.028, 0.108, "PPS_MAT_LAMINATE_TUBE", "tube"),
            B(0.005, 0.001, 0.104, 0.040, 0.027, 0.114,
              "PPS_MAT_LAMINATE_TUBE", "shoulder"),
            # crimped and sealed base
            B(0.000, 0.006, 0.000, 0.045, 0.024, 0.014,
              "PPS_MAT_LAMINATE_TUBE", "crimp"),
            # crimp ribs: four shallow slivers across the seal
            *[B(0.002, 0.0075 + i * 0.004, 0.0025, 0.043, 0.0095 + i * 0.004, 0.0115,
                "PPS_MAT_LAMINATE_TUBE", "detail") for i in range(4)],
            # neck
            # the cap is the widest part of the object, so it sets the depth:
            # centred at y = 0.015 to match the origin, not the tube's mid-plane
            UP(0.0225, 0.015, 0.0075, 0.112, 0.124, "PPS_MAT_LAMINATE_TUBE", 12),
            # printed face: brand band plus blank data panel
            B(0.004, 0.0002, 0.020, 0.041, 0.0014, 0.030,
              "PPS_MAT_BRAND_ZURI", "label"),
            B(0.006, 0.0002, 0.034, 0.039, 0.0014, 0.100,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            # same on the reverse face so a tube lying either way reads correctly
            B(0.004, 0.0286, 0.020, 0.041, 0.0298, 0.030,
              "PPS_MAT_BRAND_ZURI", "label"),
            B(0.006, 0.0286, 0.034, 0.039, 0.0298, 0.100,
              "PPS_MAT_DATA_PANEL", "data_panel"),
        ]},
        "CAP": {"pivot": (0.0225, 0.015, 0.140), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.0225, 0.015, 0.0090, 0.124, 0.140, "PPS_MAT_PLASTIC_WHITE", 12),
            UP(0.0225, 0.015, 0.0096, 0.127, 0.137, "PPS_MAT_PLASTIC_WHITE", 12),
        ]},
    },
}


# ===========================================================================
# 6. BLISTER PACK STRIP — PPS_PROD_BLISTER
#    90 x 55 x 5 mm, one strip of 10 cavities. Only visible when handled, so
#    the geometry stays cheap: pockets on the front, foil on the back.
# ===========================================================================
ASSETS["PPS_PROD_BLISTER"] = {
    "size": (0.090, 0.055, 0.0052),
    "origin": (0.045, 0.0275, 0.0),
    "category": "PROD",
    "front": "+z",
    "placement": None,
    "labelled": False,
    "usage": {"qty": 25, "zones": "behind counter", "interaction": "IP04 dispense",
              "collision": "none"},
    "collision": [],
    "notes": "Blister strip, 90 x 55 mm, 10 cavities in two rows of five, clear PVC "
             "pockets over aluminium foil backing. Laid flat: the pockets read from above. "
             "The strip is deliberately one unit — there is no per-tablet mesh, because "
             "popping a single tablet is a gameplay animation, not a static asset. No "
             "medicine name, strength or count is printed. There is no data panel: a "
             "strip's own print sits on the foil underside, and a proud panel on 0.8 mm "
             "foil would be geometry nobody can see. The runtime text for a stripped "
             "tablet belongs on the dispensing label, which is a separate object.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # foil backing
            B(0.0, 0.0, 0.0, 0.090, 0.055, 0.0012, "PPS_MAT_BLISTER_FOIL", "backing"),
            # clear PVC sheet
            B(0.001, 0.001, 0.0012, 0.089, 0.054, 0.0022,
              "PPS_MAT_BLISTER_PVC", "pvc"),
            # 10 pockets: shallow domes approximated by short cylinders
            *[UP(0.012 + c * 0.0165, 0.0145 + r * 0.0260, 0.0058, 0.0022, 0.0052,
                 "PPS_MAT_BLISTER_PVC", 10)
              for r in range(2) for c in range(5)],
            # foil break lines between the cavities
            *[B(0.004, 0.0272, 0.0012, 0.086, 0.0278, 0.0018,
                "PPS_MAT_BLISTER_FOIL", "detail")],
        ]},
    },
}


# ===========================================================================
# 7. MEDICINE CARTON — upright format, PPS_PROD_CARTON_A
#    75 x 30 x 110 mm. Six atlas regions of generic artwork are replaced here by
#    six colourway variants; the geometry is identical and the file is one.
# ===========================================================================
def _carton(w, d, h, band, panel_inset=0.006):
    """An upright litho-printed carton: brand band across the top, date panel
    across the bottom, blank data panel in the middle, and a printed back."""
    return [
        B(0.0, 0.0, 0.0, w, d, h, "PPS_MAT_BOARD_CARTON", "carton"),
        # brand band, wrapping the front and one side so it reads from an angle
        B(-0.0004, -0.0004, h - 0.026, w + 0.0004, 0.0022, h - 0.004, band, "label"),
        B(-0.0004, 0.0, h - 0.026, 0.0022, d + 0.0004, h - 0.004, band, "label"),
        # blank data panel: the largest printed area, reserved for runtime text
        B(panel_inset, -0.0008, 0.030, w - panel_inset, 0.0006, h - 0.032,
          "PPS_MAT_DATA_PANEL", "data_panel"),
        # batch / expiry panel at the foot — blank, never a printed date
        B(panel_inset, -0.0008, 0.008, w - panel_inset, 0.0006, 0.026,
          "PPS_MAT_DATA_PANEL", "data_panel"),
        # back face printed the same way so a carton facing either way is not blank
        B(panel_inset, d - 0.0006, 0.030, w - panel_inset, d + 0.0008, h - 0.032,
          "PPS_MAT_DATA_PANEL", "data_panel"),
        B(-0.0004, d - 0.0022, h - 0.026, w + 0.0004, d + 0.0004, h - 0.004,
          band, "label"),
        # top and bottom tuck flaps, slightly inset as a real carton is
        B(0.002, 0.002, h - 0.0008, w - 0.002, d - 0.002, h + 0.0004,
          "PPS_MAT_BOARD_CARTON", "flap"),
    ]


ASSETS["PPS_PROD_CARTON_A"] = {
    "size": (0.0758, 0.0316, 0.1104),
    "origin": (0.0375, 0.015, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 60, "zones": "Z3, Z9", "interaction": "IP07 pick up",
              "collision": "none (decorative when shelved)"},
    "collision": [],
    "notes": "Upright medicine carton, 75 x 30 x 110 mm, the most common shelf unit in "
             "the pharmacy (60 instances planned). Brand band top, blank data panel in "
             "the middle, blank batch/expiry panel at the foot — the panel that would "
             "carry a real date is deliberately empty. Six printed colourways come from "
             "material variants, not six meshes.",
    "nodes": {"BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static",
                       "parts": _carton(0.075, 0.030, 0.110, "PPS_MAT_BRAND_ZURI")}},
}


# ===========================================================================
# 8. MEDICINE CARTON — lying format, PPS_PROD_CARTON_B
#    110 x 40 x 75 mm. A different proportion, so a shelf of cartons is not
#    a grid of identical boxes.
# ===========================================================================
ASSETS["PPS_PROD_CARTON_B"] = {
    "size": (0.1108, 0.0416, 0.0754),
    "origin": (0.055, 0.02, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 40, "zones": "Z3, Z9", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Lying-format carton for a blister-packed product, 110 x 40 x 75 mm. "
             "The wide, low proportion is visually distinct from the upright carton so "
             "shelves do not read as one repeated box. Blank data panels throughout.",
    "nodes": {"BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static",
                       "parts": _carton(0.110, 0.040, 0.075, "PPS_MAT_BRAND_KANTA")}},
}


# ===========================================================================
# 9. SACHET — PPS_PROD_SACHET
#    100 x 10 x 120 mm foil-laminate, serrated tear edge at the top.
# ===========================================================================
ASSETS["PPS_PROD_SACHET"] = {
    "size": (0.1, 0.01, 0.12),
    "origin": (0.05, 0.005, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 20, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Foil-laminate sachet, 100 x 10 x 120 mm, standing on its base with a "
             "serrated tear line across the top and a printed face. The thin profile, "
             "the seal fins and the tear strip identify it as a single-dose sachet. The "
             "fins are folded INSIDE the declared 100 mm width so the sachet still fits "
             "a 0.10 m shelf pitch. Deliberately no 'ORS' or any other product name: "
             "which sachet this is must come from the medicine database.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # laminate core, with the printed faces as its outer skins, so the
            # object is exactly 10 mm deep with no floating overlay panels
            B(0.000, 0.0012, 0.000, 0.100, 0.0088, 0.120,
              "PPS_MAT_FOIL_LAMINATE", "sachet"),
            B(0.004, 0.0000, 0.092, 0.096, 0.0012, 0.104,
              "PPS_MAT_BRAND_BENUE", "label"),
            B(0.006, 0.0000, 0.014, 0.094, 0.0012, 0.086,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            B(0.004, 0.0088, 0.092, 0.096, 0.0100, 0.104,
              "PPS_MAT_BRAND_BENUE", "label"),
            B(0.006, 0.0088, 0.014, 0.094, 0.0100, 0.086,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            # seal fins, folded flat inside the 100 mm width
            B(0.002, 0.0016, 0.004, 0.006, 0.0084, 0.116,
              "PPS_MAT_FOIL_LAMINATE", "fin"),
            B(0.094, 0.0016, 0.004, 0.098, 0.0084, 0.116,
              "PPS_MAT_FOIL_LAMINATE", "fin"),
            # serrated tear band across the top, eight teeth
            *[B(0.006 + i * 0.0115, 0.0004, 0.108, 0.0145 + i * 0.0115, 0.0096,
                0.112, "PPS_MAT_FOIL_LAMINATE", "detail") for i in range(8)],
        ]},
    },
}


# ===========================================================================
# 10. EYE-DROP BOTTLE — PPS_PROD_EYEDROP
#     22 mm dia x 60 mm with a dropper tip and a ribbed cap.
#     The smallest object on the shelf, so it is also the cheapest mesh.
# ===========================================================================
ASSETS["PPS_PROD_EYEDROP"] = {
    "size": (0.0216, 0.0224, 0.06),
    "origin": (0.011, 0.0106, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 10, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Eye-drop bottle, 22 mm dia x 60 mm: a small flexible LDPE body with a "
             "tapered dropper tip and a tall ribbed cap. Scale and the dropper nozzle are "
             "the identifying cues. No volume or medicine name is modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.011, 0.011, 0.0102, 0.0, 0.042, "PPS_MAT_PLASTIC_SOFT", 10),
            UP(0.011, 0.011, 0.0092, 0.0, 0.003, "PPS_MAT_PLASTIC_SOFT", 10),
            # shoulder and dropper tip
            UP(0.011, 0.011, 0.0085, 0.041, 0.046, "PPS_MAT_PLASTIC_SOFT", 10),
            UP(0.011, 0.011, 0.0045, 0.045, 0.052, "PPS_MAT_PLASTIC_SOFT", 8),
            # wrap label
            label_band(0.011, 0.011, 0.0102, 0.010, 0.036,
                       "PPS_MAT_BRAND_ADWOA", 10),
            front_panel(0.011, 0.0109, 0.0108, 0.014, 0.033,
                        "PPS_MAT_DATA_PANEL", half_angle=52.0, sides=10),
        ]},
        "CAP": {"pivot": (0.011, 0.011, 0.060), "kind": "screw_cap",
                "rotate_axis": [0, 0, 1], "parts": [
            UP(0.011, 0.011, 0.0098, 0.052, 0.060, "PPS_MAT_PLASTIC_WHITE", 10),
            # ribbed grip, a low proud collar
            UP(0.011, 0.011, 0.0104, 0.054, 0.058, "PPS_MAT_PLASTIC_WHITE", 10),
        ]},
    },
}


# ===========================================================================
# 11. METERED-DOSE INHALER — PPS_PROD_INHALER
#     55 x 30 x 100 mm: pressurised canister in an L-shaped actuator.
#     The mouthpiece cap is a separate lift-off node.
# ===========================================================================
ASSETS["PPS_PROD_INHALER"] = {
    "size": (0.035, 0.0322, 0.1),
    "origin": (0.0375, 0.0161, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 6, "zones": "Z3", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Metered-dose inhaler, 55 x 30 x 100 mm: the L-shaped plastic actuator "
             "with a mouthpiece projecting from the front is the single most "
             "recognisable dosage-form silhouette in the pharmacy, so it carries that "
             "shape clearly. The pressurised canister is visible in the open top of the "
             "actuator. The whole object, including the mouthpiece, is held inside the "
             "declared 55 x 30 mm footprint, and the mouthpiece cap is a separate "
             "lift-off node. No drug, strength or dose count is modelled.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # barrel of the actuator, 35 mm wide, set back from the mouthpiece
            B(0.020, 0.012, 0.000, 0.055, 0.032, 0.078, "PPS_MAT_PLASTIC_WHITE", "barrel"),
            # mouthpiece projecting forward at the bottom, flush with the front face
            B(0.024, 0.000, 0.010, 0.051, 0.014, 0.034,
              "PPS_MAT_PLASTIC_WHITE", "mouthpiece_arm"),
            ACROSS(0.0115, 0.0110, 0.0100, 0.024, 0.051, "PPS_MAT_PLASTIC_WHITE", 12, "mouthpiece"),
            # pressurised aluminium canister standing in the barrel
            UP(0.0375, 0.022, 0.0102, 0.030, 0.096, "PPS_MAT_METAL_BRUSHED", 12, "canister"),
            UP(0.0375, 0.022, 0.0072, 0.096, 0.100, "PPS_MAT_METAL_BRUSHED", 10, "canister"),
            # valve stem into the actuator
            UP(0.0375, 0.022, 0.0035, 0.026, 0.031, "PPS_MAT_STEEL_MEDICAL", 8, "detail"),
            # blank data panel on the front of the barrel
            B(0.026, 0.0114, 0.040, 0.049, 0.0120, 0.070,
              "PPS_MAT_DATA_PANEL", "data_panel"),
        ]},
        "MOUTHPIECE_CAP": {"pivot": (0.0375, 0.000, 0.022), "kind": "lift_off_lid",
                           "parts": [
            B(0.023, 0.0000, 0.011, 0.052, 0.0020, 0.033,
              "PPS_MAT_PLASTIC_WHITE", "cap"),
        ]},
    },
}


# ===========================================================================
# 12. ORAL SYRINGE (medicine measuring device) — PPS_PROD_ORAL_SYRINGE
#     5 ml format: 12 mm dia x 95 mm barrel, plunger, tip cap.
# ===========================================================================
ASSETS["PPS_PROD_ORAL_SYRINGE"] = {
    "size": (0.030, 0.030, 0.095),
    "origin": (0.015, 0.015, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "labelled": False,
    "usage": {"qty": 6, "zones": "Z5, Z7", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Oral dosing syringe, 12 mm barrel x 95 mm overall including the plunger "
             "and the soft tip: clear barrel, white plunger, soft tip cap and a finger "
             "flange of 30 mm, which is what sets the footprint. This is the device a "
             "pharmacist uses for a small liquid dose, so it exists as an object — but "
             "it carries NO printed graduations. Graduated markings would state dosing "
             "information, and that must come from clinical data with a source, never "
             "from art. The plunger is a separate node that slides along Z.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            UP(0.015, 0.015, 0.0060, 0.008, 0.088, "PPS_MAT_ACRYLIC_CLEAR", 12, "barrel"),
            # soft tip, standing on the floor plane
            UP(0.015, 0.015, 0.0030, 0.000, 0.008, "PPS_MAT_PLASTIC_SOFT", 8, "tip"),
            # finger flange at the top, 30 mm across: the object's full width
            B(0.000, 0.000, 0.087, 0.030, 0.030, 0.092,
              "PPS_MAT_PLASTIC_WHITE", "flange"),
            # barrel ribs: a measurement cue that carries no numbers
            *[UP(0.015, 0.015, 0.0063, z, z + 0.0015, "PPS_MAT_PLASTIC_WHITE", 12, "rib")
              for z in (0.030, 0.045, 0.060, 0.075)],
        ]},
        "PLUNGER": {"pivot": (0.015, 0.015, 0.095), "kind": "sliding_plunger",
                    "slide_axis": [0, 0, -1], "parts": [
            UP(0.015, 0.015, 0.0053, 0.020, 0.090, "PPS_MAT_PLASTIC_WHITE", 12, "rod"),
            B(0.003, 0.008, 0.089, 0.027, 0.022, 0.095,
              "PPS_MAT_PLASTIC_WHITE", "thumb_pad"),
            UP(0.015, 0.015, 0.0058, 0.018, 0.026, "PPS_MAT_RUBBER_BLACK", 12, "seal"),
        ]},
    },
}


# ===========================================================================
# 13. DISPENSING SPOON — PPS_PROD_MEASURING_SPOON
#     5 ml double-ended spoon: bowl at one end, small bowl at the other.
# ===========================================================================
ASSETS["PPS_PROD_MEASURING_SPOON"] = {
    "size": (0.03, 0.13, 0.01),
    "origin": (0.015, 0.065, 0.0),
    "category": "PROD",
    "front": "+z",
    "placement": None,
    "labelled": False,
    "usage": {"qty": 4, "zones": "Z5", "interaction": "IP07 pick up",
              "collision": "none"},
    "collision": [],
    "notes": "Double-ended medicine spoon, 130 x 30 x 12 mm: a 5 ml bowl at one end and "
             "a smaller bowl at the other, on a flat white handle, lying flat so it reads "
             "from above. The 12 mm height is the bowl rim standing off the table — the "
             "bowls are shallow open dishes, not solids. No measurement figure is printed "
             "anywhere on it, for the same reason as the syringe.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # handle, between the two bowls
            B(0.011, 0.034, 0.000, 0.019, 0.096, 0.0035,
              "PPS_MAT_PLASTIC_WHITE", "handle"),
            # large bowl: floor plate plus an open rim
            B(0.000, 0.000, 0.000, 0.030, 0.034, 0.0025,
              "PPS_MAT_PLASTIC_WHITE", "bowl_floor"),
            *ring_plate(0.015, 0.017, 0.0150, 0.0125, 0.0025, 0.0100,
                        "PPS_MAT_PLASTIC_WHITE", 14, "bowl_rim"),
            # small bowl at the far end
            B(0.006, 0.096, 0.000, 0.024, 0.130, 0.0025,
              "PPS_MAT_PLASTIC_WHITE", "bowl_floor"),
            *ring_plate(0.015, 0.113, 0.0090, 0.0068, 0.0025, 0.0080,
                        "PPS_MAT_PLASTIC_WHITE", 12, "bowl_rim"),
            # a small pour notch at the near end, inside the 130 mm length
            B(0.013, 0.0000, 0.0025, 0.017, 0.0022, 0.0060,
              "PPS_MAT_PLASTIC_WHITE", "detail"),
            B(0.013, 0.1278, 0.0025, 0.017, 0.1300, 0.0055,
              "PPS_MAT_PLASTIC_WHITE", "detail"),
        ]},
    },
}


# ===========================================================================
# 14. DIGITAL BLOOD PRESSURE MONITOR — PPS_EQUIP_BP_MONITOR
#     0.30 x 0.40 x 0.30 m including the coiled cuff. The unit sits on F14.
#     Screen is a separate emissive node; the START button is a separate node.
# ===========================================================================
ASSETS["PPS_EQUIP_BP_MONITOR"] = {
    "size": (0.217, 0.1195, 0.109),
    "origin": (0.1875, 0.0703, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": {"id": "F15", "x0": 2.500, "y0": 6.350, "x1": 2.800, "y1": 6.750},
    "collision": [B(0.000, 0.035, 0.000, 0.120, 0.145, 0.085,
                    "PPS_MAT_EQUIP_HOUSING")],
    "notes": "Digital upper-arm blood pressure monitor laid out complete on the F15 "
             "footprint: the 120 x 110 x 85 mm unit, its coiled cuff wound into a flat "
             "roll beside it, and the connecting tube. It is laid out rather than "
             "assembled because F15 reserves a 0.30 x 0.40 m table area for the whole "
             "apparatus, and a monitor with its cuff stowed is what a clinic table "
             "actually looks like. Layout follows a consumer upper-arm monitor: one "
             "large START/STOP button and two setting keys. The LCD is a separate node "
             "and reads BLANK — the reading comes from scenario data "
             "(CLINICAL_CONTENT_SPEC.md), never from this mesh. The cuff is a separate "
             "node because it goes on a patient's arm.",
    "usage": {"qty": 1, "zones": "Z7, on F14", "interaction": "IP12 measure BP",
              "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # unit housing, standing upright at the back so its WIDE front face
            # carries the screen — a 120 x 80 face, not the 120 x 20 end
            B(0.085, 0.0200, 0.000, 0.205, 0.1300, 0.085,
              "PPS_MAT_EQUIP_HOUSING", "housing"),
            B(0.088, 0.0200, 0.000, 0.202, 0.0260, 0.081,
              "PPS_MAT_EQUIP_HOUSING", "front_apron"),
            # recessed bezel with the blank LCD behind it
            B(0.098, 0.0188, 0.042, 0.192, 0.0200, 0.076,
              "PPS_MAT_PLASTIC_BLACK", "bezel"),
            # tube socket low on the left face
            ACROSS(0.016, 0.090, 0.0055, 0.079, 0.086,
                   "PPS_MAT_PLASTIC_BLACK", 10, "tube_socket"),
            # four feet
            B(0.091, 0.0260, 0.0, 0.101, 0.0360, 0.0010, "PPS_MAT_RUBBER", "foot"),
            B(0.189, 0.0260, 0.0, 0.199, 0.0360, 0.0010, "PPS_MAT_RUBBER", "foot"),
            B(0.091, 0.1140, 0.0, 0.101, 0.1240, 0.0010, "PPS_MAT_RUBBER", "foot"),
            B(0.189, 0.1140, 0.0, 0.199, 0.1240, 0.0010, "PPS_MAT_RUBBER", "foot"),
            # two setting keys to the right of the screen
            *[B(0.1965, 0.0196, 0.046 + i * 0.014, 0.2025, 0.0208, 0.055 + i * 0.014,
                "PPS_MAT_KEY_RUBBER", "button") for i in (0, 1)],
            # connecting tube from the unit across to the cuff bundle
            ACROSS(0.016, 0.105, 0.0040, 0.086, 0.196,
                   "PPS_MAT_RUBBER_BLACK", 8, "tube"),
            B(0.162, 0.099, 0.008, 0.170, 0.115, 0.020,
              "PPS_MAT_RUBBER_BLACK", "tube"),
            # the cuff, bundled beside the unit: a rolled band, twice round
            TUBE(0.235, 0.072, 0.048, 0.040, 0.014, 0.013,
                 "PPS_MAT_NYLON_NAVY", segs=20, sides=8, role="cuff"),
            TUBE(0.235, 0.072, 0.048, 0.040, 0.030, 0.013,
                 "PPS_MAT_NYLON_NAVY", segs=20, sides=8, role="cuff"),
            # the cuff's own hook-and-loop closure tab, folded under the bundle
            B(0.190, 0.026, 0.000, 0.280, 0.118, 0.006,
              "PPS_MAT_NYLON_NAVY", "closure"),
        ]},
        "SCREEN": {"pivot": (0.145, 0.0200, 0.059), "kind": "screen_surface",
                   "parts": [
            B(0.102, 0.0192, 0.046, 0.188, 0.0200, 0.072,
              "PPS_MAT_GLASS_SCREEN", "lcd"),
        ]},
        "START_BUTTON": {"pivot": (0.145, 0.0200, 0.022), "kind": "push_button",
                         "slide_axis": [0, -1, 0], "parts": [
            B(0.118, 0.0176, 0.012, 0.172, 0.0200, 0.032,
              "PPS_MAT_KEY_RUBBER", "button"),
        ]},
    },
}


# ===========================================================================
# 15. MANUAL BLOOD PRESSURE APPARATUS — PPS_EQUIP_BP_MANUAL
#     0.28 x 0.10 x 0.08 m: aneroid gauge, inflation bulb, control valve,
#     cuff and tubing, laid out in a tray. The brief asks for both digital and manual.
# ===========================================================================
ASSETS["PPS_EQUIP_BP_MANUAL"] = {
    "size": (0.28, 0.1, 0.0812),
    "origin": (0.14, 0.05, 0.0),
    "category": "EQUIP",
    "front": "+z",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z7, on F14", "interaction": "IP12",
              "collision": "none"},
    "collision": [],
    "notes": "Aneroid sphygmomanometer, 280 x 100 x 80 mm, laid out in an instrument "
             "tray: a circular gauge lying FACE UP so its needle is visible, an inflation "
             "bulb with a screw control valve, and a folded navy cuff. The gauge dial is "
             "BLANK — no graduations and no numbers are modelled, because a printed scale "
             "is a clinical instrument reading that this asset cannot validate. The needle "
             "is a separate node that rotates about Z, and the valve knob rotates about "
             "its own axis.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # gauge, face up: case, dial face, glass, crown
            UP(0.033, 0.050, 0.0330, 0.012, 0.030, "PPS_MAT_STEEL_MEDICAL", 16, "gauge_case"),
            DISC(0.033, 0.050, 0.0300, 0.0298, "PPS_MAT_EQUIP_HOUSING", 16, "dial_face"),
            DISC(0.033, 0.050, 0.0312, 0.0308, "PPS_MAT_ACRYLIC_CLEAR", 16, "gauge_glass"),
            # stem into the system
            ACROSS(0.050, 0.014, 0.0045, 0.066, 0.083,
                   "PPS_MAT_STEEL_MEDICAL", 10, "stem"),
            # inflation bulb, standing clear of the gauge to the right
            ACROSS(0.050, 0.014, 0.0125, 0.096, 0.180, "PPS_MAT_RUBBER_BLACK", 12, "bulb"),
            ACROSS(0.050, 0.014, 0.0065, 0.090, 0.097, "PPS_MAT_RUBBER_BLACK", 10, "bulb_neck"),
            ACROSS(0.050, 0.014, 0.0065, 0.179, 0.186, "PPS_MAT_RUBBER_BLACK", 10, "bulb_neck"),
            # control valve body, with a knurled knob on top
            UP(0.118, 0.014, 0.0075, 0.020, 0.038, "PPS_MAT_STEEL_MEDICAL", 10, "valve_body"),
            # tubing runs, stepped in three short lengths
            ACROSS(0.050, 0.008, 0.0035, 0.056, 0.092, "PPS_MAT_RUBBER_BLACK", 8, "tubing"),
            B(0.180, 0.020, 0.004, 0.216, 0.034, 0.010,
              "PPS_MAT_RUBBER_BLACK", "tubing"),
            # folded cuff at the far end, flat in the tray
            B(0.196, 0.000, 0.000, 0.280, 0.100, 0.012, "PPS_MAT_NYLON_NAVY", "cuff"),
            B(0.202, 0.008, 0.012, 0.274, 0.092, 0.014, "PPS_MAT_NYLON_NAVY", "cuff"),
            # hook-and-loop closure strip across the folded cuff
            B(0.210, 0.018, 0.0138, 0.266, 0.052, 0.0146,
              "PPS_MAT_KEY_RUBBER", "closure"),
        ]},
        "NEEDLE": {"pivot": (0.033, 0.050, 0.0312), "kind": "gauge_needle",
                   "rotate_axis": [0, 0, 1], "parts": [
            B(0.0320, 0.0500, 0.0312, 0.0340, 0.0772, 0.0320,
              "PPS_MAT_PLASTIC_BLACK", "needle"),
            DISC(0.033, 0.050, 0.0034, 0.0324, "PPS_MAT_PLASTIC_BLACK", 10, "hub"),
        ]},
        "VALVE_KNOB": {"pivot": (0.118, 0.014, 0.038), "kind": "rotary_valve",
                       "rotate_axis": [0, 0, 1], "parts": [
            UP(0.118, 0.014, 0.0068, 0.038, 0.048, "PPS_MAT_STEEL_MEDICAL", 12, "knob"),
            UP(0.118, 0.014, 0.0076, 0.040, 0.046, "PPS_MAT_STEEL_MEDICAL", 12, "knurl"),
        ]},
    },
}


# ===========================================================================
# 16. STETHOSCOPE — PPS_EQUIP_STETHOSCOPE
#     0.30 x 0.20 x 0.05 m coiled. Chest piece, binaurals, eartips, tubing.
# ===========================================================================
ASSETS["PPS_EQUIP_STETHOSCOPE"] = {
    "size": (0.289, 0.202, 0.05),
    "origin": (0.1555, 0.1, 0.0),
    "category": "EQUIP",
    "front": "+z",
    "placement": {"id": "F09", "x0": 0.400, "y0": 4.300, "x1": 1.400, "y1": 5.000},
    "collision": [],
    "notes": "Stethoscope, laid out flat and coiled once, 300 x 200 x 50 mm: a dual-head "
             "chest piece, navy tubing in a single wide loop, and two binaural tubes "
             "meeting at a Y-connector with soft eartips. Laid on a work surface it is the "
             "strongest single signal that the room is a clinical workplace. Purely "
             "decorative — it has no interaction, which is correct: an auscultation "
             "simulation is out of scope.",
    "usage": {"qty": 1, "zones": "Z8, desk", "interaction": "none (visual only)",
              "collision": "none"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # chest piece at the left end of the loop
            # chest piece, lying flat: an 11 mm disc, bell side down, diaphragm up
            UP(0.048, 0.100, 0.0300, 0.000, 0.011, "PPS_MAT_STEEL_MEDICAL", 16, "bell"),
            UP(0.048, 0.100, 0.0250, 0.011, 0.0125, "PPS_MAT_STEEL_MEDICAL", 16, "diaphragm"),
            UP(0.048, 0.100, 0.0306, 0.0090, 0.0135,
               "PPS_MAT_RUBBER_BLACK", 16, "diaphragm_rim"),
            # the chest-piece stem rises to the tubing plane
            UP(0.048, 0.100, 0.0080, 0.011, 0.050, "PPS_MAT_STEEL_MEDICAL", 8, "stem"),
            # tubing loop, an oval of 16 short segments
            TUBE(0.150, 0.100, 0.132, 0.094, 0.0070, 0.0070,
                 "PPS_MAT_NYLON_NAVY", segs=28, sides=8, role="tubing"),
            # short link from the chest piece into the tubing loop
            B(0.048, 0.094, 0.009, 0.070, 0.110, 0.016,
              "PPS_MAT_NYLON_NAVY", "tubing"),
            # Y-connector at the right of the loop
            UP(0.282, 0.100, 0.0072, 0.000, 0.024, "PPS_MAT_STEEL_MEDICAL", 10, "y_piece"),
            # binaural tubes, splayed to the two eartips
            B(0.282, 0.096, 0.004, 0.300, 0.104, 0.022,
              "PPS_MAT_STEEL_MEDICAL", "binaural"),
            B(0.282, 0.086, 0.004, 0.300, 0.094, 0.022,
              "PPS_MAT_STEEL_MEDICAL", "binaural"),
            # eartips, splayed east, as a laid-out pair
            ACROSS(0.100, 0.014, 0.0055, 0.290, 0.300, "PPS_MAT_PLASTIC_SOFT", 8, "eartip"),
            ACROSS(0.090, 0.014, 0.0055, 0.290, 0.300, "PPS_MAT_PLASTIC_SOFT", 8, "eartip"),
            B(0.288, 0.096, 0.001, 0.300, 0.104, 0.014,
              "PPS_MAT_PLASTIC_SOFT", "eartip"),
            B(0.288, 0.082, 0.001, 0.300, 0.090, 0.014,
              "PPS_MAT_PLASTIC_SOFT", "eartip"),
        ]},
    },
}


# ===========================================================================
# 17. DIGITAL THERMOMETER — PPS_EQUIP_THERMOMETER
#     18 mm dia x 140 mm pen-style, with a probe cover.
# ===========================================================================
ASSETS["PPS_EQUIP_THERMOMETER"] = {
    "size": (0.14, 0.0176, 0.018),
    "origin": (0.07, 0.009, 0.0),
    "category": "EQUIP",
    "front": "+z",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z7, on F14", "interaction": "measure temperature",
              "collision": "none"},
    "collision": [],
    "notes": "Pen-style digital thermometer, 140 mm long x 18 mm dia, authored LYING "
             "FLAT on X so it sits on a table without a stand. Housing with a small "
             "LCD window, one button, and a metal probe under a clear probe cover. The "
             "probe cover is a separate lift-off node (it is replaced between patients in "
             "real use). The LCD is blank; a temperature reading is scenario data.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # housing, lying along Z with the display facing +Z would be wrong;
            # a pen thermometer lies flat, so this one is authored lying down:
            # main body along X
            ACROSS(0.009, 0.009, 0.0088, 0.040, 0.140, "PPS_MAT_EQUIP_HOUSING", 12, "body"),
            # display window on the top face
            B(0.060, 0.0020, 0.0150, 0.100, 0.0080, 0.0178,
              "PPS_MAT_GLASS_SCREEN", "lcd"),
            B(0.056, 0.0012, 0.0140, 0.104, 0.0020, 0.0182,
              "PPS_MAT_PLASTIC_BLACK", "bezel"),
            # single button
            B(0.110, 0.0030, 0.0160, 0.124, 0.0150, 0.0180,
              "PPS_MAT_KEY_RUBBER", "button"),
            # metal probe shaft
            ACROSS(0.009, 0.009, 0.0035, 0.000, 0.040, "PPS_MAT_STEEL_MEDICAL", 10, "probe"),
        ]},
        "PROBE_COVER": {"pivot": (0.000, 0.009, 0.009), "kind": "lift_off_lid",
                        "parts": [
            ACROSS(0.009, 0.009, 0.0052, 0.000, 0.042,
                   "PPS_MAT_ACRYLIC_CLEAR", 10, "cover"),
        ]},
    },
}


# ===========================================================================
# 18. WEIGHING SCALE — PPS_EQUIP_WEIGHING_SCALE
#     0.50 x 0.60 x 0.12 m low-profile platform with a raised display column.
# ===========================================================================
ASSETS["PPS_EQUIP_WEIGHING_SCALE"] = {
    "size": (0.5, 0.6, 0.1202),
    "origin": (0.25, 0.3, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": {"id": "F12", "x0": 3.100, "y0": 5.500, "x1": 3.600, "y1": 6.100},
    "collision": [B(0.0, 0.0, 0.0, 0.500, 0.600, 0.120,
                    "PPS_MAT_STEEL_MEDICAL")],
    "notes": "Low-profile standing weighing scale, 500 x 600 x 120 mm, on the approved "
             "F12 footprint, with a raised display column at the back so a standing "
             "patient can read their own weight. The platform has a textured foothold "
             "area so the player can see where to stand. The LCD is blank; a weight is "
             "scenario data and a paediatric dose depends on it, so it must never be "
             "invented by art.",
    "usage": {"qty": 1, "zones": "Z7, floor", "interaction": "IP13 measure weight",
              "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # base frame and platform
            B(0.0, 0.0, 0.0, 0.500, 0.600, 0.052, "PPS_MAT_PLASTIC_WHITE", "base"),
            B(0.006, 0.006, 0.052, 0.494, 0.594, 0.064,
              "PPS_MAT_STEEL_MEDICAL", "platform"),
            # foothold texture: raised strips so the standing area is obvious
            *[B(0.090, 0.120 + i * 0.070, 0.064, 0.410, 0.150 + i * 0.070, 0.0665,
                "PPS_MAT_RUBBER_BLACK", "foothold") for i in range(5)],
            # display head, raised just clear of the platform at the rear so a
            # standing patient can still see it. F12 reserves only 0.12 m of
            # height, so the head is a low, tilted console, not a column.
            B(0.180, 0.556, 0.064, 0.320, 0.600, 0.096,
              "PPS_MAT_STEEL_MEDICAL", "riser"),
            B(0.150, 0.540, 0.096, 0.350, 0.600, 0.120,
              "PPS_MAT_EQUIP_HOUSING", "display_head"),
            # blank LCD facing up and toward the patient
            B(0.165, 0.5480, 0.1200, 0.335, 0.5880, 0.1202,
              "PPS_MAT_GLASS_SCREEN", "lcd"),
            # levelling feet
            *[B(x - 0.014, y - 0.014, 0.0000, x + 0.014, y + 0.014, 0.0012,
                "PPS_MAT_RUBBER", "foot")
              for x, y in ((0.040, 0.040), (0.460, 0.040),
                           (0.040, 0.560), (0.460, 0.560))],
        ]},
        # the display head tilts so the operator or the patient can read it
        "DISPLAY_TILT": {"pivot": (0.250, 0.598, 0.096), "kind": "tilt_display",
                         "rotate_axis": [1, 0, 0], "parts": [
            B(0.150, 0.540, 0.096, 0.350, 0.598, 0.120,
              "PPS_MAT_EQUIP_HOUSING", "display_head"),
        ]},
    },
}


# ===========================================================================
# 19. HEIGHT-MEASURING DEVICE — PPS_EQUIP_STADIOMETER
#     0.10 x 0.10 x 2.05 m wall-mounted rule with a sliding headpiece.
#     The headpiece is the one part that must animate.
# ===========================================================================
ASSETS["PPS_EQUIP_STADIOMETER"] = {
    "size": (0.100, 0.100, 2.050),
    "origin": (0.05, 0.05, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": {"id": "F13", "x0": 3.300, "y0": 6.900, "x1": 3.400, "y1": 7.000},
    "collision": [B(0.0, 0.0, 0.0, 0.100, 0.100, 2.050,
                    "PPS_MAT_ALUMINIUM_RULE")],
    "notes": "Wall-mounted stadiometer, 100 x 100 x 2050 mm on the approved F13 "
             "footprint: an aluminium rule on a wall bracket with a sliding headpiece "
             "that is lowered onto the patient's crown. The HEADPIECE is a separate node "
             "that translates along Z — it is the only part of this asset that moves, and "
             "it is the whole interaction. The rule carries GRADUATION TICKS but no "
             "numbers: a printed height scale would be a measurement this asset cannot "
             "validate.",
    "usage": {"qty": 1, "zones": "Z7, north wall",
              "interaction": "IP14 measure height", "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # wall bracket feet
            B(0.030, 0.060, 0.000, 0.070, 0.095, 0.040,
              "PPS_MAT_STEEL_MEDICAL", "foot"),
            B(0.030, 0.060, 2.010, 0.070, 0.095, 2.050,
              "PPS_MAT_STEEL_MEDICAL", "foot"),
            # vertical rule
            B(0.036, 0.040, 0.040, 0.064, 0.062, 2.010,
              "PPS_MAT_STEEL_MEDICAL", "rule"),
            # graduation ticks every 100 mm on the front face, 20 mm long
            *[B(0.036, 0.0394, z, 0.052, 0.0400, z + 0.0015,
                "PPS_MAT_KEY_RUBBER", "tick")
              for z in [0.10 + i * 0.10 for i in range(9)]],
            *[B(0.036, 0.0394, z, 0.046, 0.0400, z + 0.0015,
                "PPS_MAT_KEY_RUBBER", "tick")
              for z in [0.15 + i * 0.10 for i in range(9)]],
            # base platform the patient stands on
            B(0.000, 0.000, 0.000, 0.100, 0.100, 0.006,
              "PPS_MAT_STEEL_MEDICAL", "base_plate"),
        ]},
        "HEADPIECE": {"pivot": (0.050, 0.050, 1.200), "kind": "sliding_headpiece",
                      "slide_axis": [0, 0, -1], "parts": [
            # slider collar around the rule
            B(0.028, 0.032, 1.186, 0.072, 0.070, 1.214,
              "PPS_MAT_EQUIP_HOUSING", "collar"),
            # the horizontal arm that rests on the crown
            B(0.000, 0.000, 1.186, 0.100, 0.014, 1.200,
              "PPS_MAT_EQUIP_HOUSING", "arm"),
            # arm underside at exactly 1.200 m: the origin is the measuring plane
            B(0.000, 0.014, 1.190, 0.100, 0.030, 1.200,
              "PPS_MAT_EQUIP_HOUSING", "arm_web"),
        ]},
    },
}


# ===========================================================================
# 20. GLUCOMETER — PPS_EQUIP_GLUCOMETER
#     55 x 20 x 100 mm pocket meter with a strip port and a test-strip vial.
# ===========================================================================
ASSETS["PPS_EQUIP_GLUCOMETER"] = {
    "size": (0.0912, 0.027, 0.126),
    "origin": (0.0456, 0.0097, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z7, on F14", "interaction": "measure blood glucose",
              "collision": "box"},
    "collision": [B(0.0, 0.0, 0.0, 0.055, 0.020, 0.100, "PPS_MAT_EQUIP_HOUSING")],
    "notes": "Pocket blood-glucose meter, 55 x 20 x 100 mm, with a strip port at the top, "
             "one button and a small colour LCD. Shape and port position follow a "
             "consumer meter. The LCD is blank and the colour-coded bands are NOT "
             "modelled: a red/green result band is a clinical interpretation, and that "
             "belongs to scoring logic with a cited reference, not to a texture. A "
             "companion test-strip vial is included as a separate node.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.0, 0.055, 0.020, 0.100, "PPS_MAT_EQUIP_HOUSING", "housing"),
            B(0.003, -0.0008, 0.004, 0.052, 0.0006, 0.096,
              "PPS_MAT_EQUIP_HOUSING", "front_apron"),
            # strip port at the top edge
            B(0.020, 0.004, 0.096, 0.035, 0.016, 0.103,
              "PPS_MAT_PLASTIC_BLACK", "strip_port"),
            # screen bezel and blank LCD
            B(0.008, -0.0016, 0.058, 0.047, 0.0004, 0.088,
              "PPS_MAT_PLASTIC_BLACK", "bezel"),
            # single button
            B(0.020, -0.0016, 0.032, 0.035, 0.0004, 0.044,
              "PPS_MAT_KEY_RUBBER", "button"),
            # battery door
            B(0.012, 0.0194, 0.010, 0.043, 0.0206, 0.052,
              "PPS_MAT_PLASTIC_BLACK", "battery_door"),
            # the strip vial standing beside the meter
            UP(0.078, 0.010, 0.0125, 0.000, 0.048, "PPS_MAT_PLASTIC_WHITE", 12, "vial"),
            UP(0.078, 0.010, 0.0110, 0.000, 0.003, "PPS_MAT_PLASTIC_WHITE", 12, "vial_base"),
            label_band(0.078, 0.010, 0.0125, 0.010, 0.034,
                       "PPS_MAT_BRAND_ADWOA", 12),
            front_panel(0.078, 0.010, 0.0131, 0.012, 0.032,
                        "PPS_MAT_DATA_PANEL", half_angle=62.0, sides=10),
        ]},
        "SCREEN": {"pivot": (0.0275, -0.0022, 0.073), "kind": "screen_surface", "parts": [
            B(0.011, -0.0022, 0.061, 0.044, -0.0014, 0.085,
              "PPS_MAT_GLASS_SCREEN", "lcd"),
        ]},
        # a test strip inserted in the port, so the meter reads as in use
        "TEST_STRIP": {"pivot": (0.0275, 0.010, 0.096), "kind": "inserted_consumable",
                       "slide_axis": [0, 0, 1], "parts": [
            B(0.023, 0.006, 0.096, 0.032, 0.014, 0.126,
              "PPS_MAT_BLISTER_PVC", "strip"),
            B(0.023, 0.006, 0.120, 0.032, 0.014, 0.126,
              "PPS_MAT_BRAND_ADWOA", "strip_pad"),
        ]},
        # companion vial of strips, standing beside the meter
        "STRIP_VIAL_CAP": {"pivot": (0.078, 0.010, 0.056), "kind": "screw_cap",
                           "rotate_axis": [0, 0, 1], "parts": [
            UP(0.078, 0.010, 0.0132, 0.048, 0.056, "PPS_MAT_PLASTIC_WHITE", 12, "cap"),
        ]},
    },
}


# ===========================================================================
# 21. PULSE OXIMETER — PPS_EQUIP_PULSE_OXIMETER
#     60 x 35 x 35 mm fingertip clip, spring-loaded.
# ===========================================================================
ASSETS["PPS_EQUIP_PULSE_OXIMETER"] = {
    "size": (0.060, 0.035, 0.035),
    "origin": (0.030, 0.0175, 0.0),
    "category": "EQUIP",
    "front": "+x",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z7, on F14", "interaction": "measure SpO2",
              "collision": "none"},
    "collision": [],
    "notes": "Fingertip pulse oximeter, 60 x 35 x 35 mm: a two-part spring clip with an "
             "OLED window on the lower jaw's top face and a rubber finger well in the "
             "mouth. The upper jaw is a separate node that rotates on the hinge at the "
             "closed end, so the clip opens the way a real one does — it is the one "
             "object here whose interaction is a squeeze rather than a turn. The display "
             "is blank: SpO2 and pulse rate are scenario data, and a value shown on this "
             "mesh would be a clinical claim made by art.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # lower jaw, with the finger well in its open (far) end
            B(0.000, 0.000, 0.000, 0.060, 0.035, 0.016,
              "PPS_MAT_EQUIP_HOUSING", "lower_jaw"),
            B(0.016, 0.007, 0.013, 0.052, 0.028, 0.019,
              "PPS_MAT_RUBBER_BLACK", "finger_well"),
            # hinge block at the closed end
            B(0.000, 0.000, 0.012, 0.014, 0.035, 0.026,
              "PPS_MAT_EQUIP_HOUSING", "hinge_block"),
            # blank OLED window on the lower jaw's top face
            B(0.017, 0.006, 0.0158, 0.049, 0.029, 0.0166,
              "PPS_MAT_GLASS_SCREEN", "oled"),
        ]},
        # the upper jaw lifts about the hinge axis at the closed end
        "UPPER_JAW": {"pivot": (0.000, 0.0175, 0.020), "kind": "spring_clip",
                      "rotate_axis": [0, 1, 0], "parts": [
            B(0.000, 0.000, 0.020, 0.056, 0.035, 0.035,
              "PPS_MAT_EQUIP_HOUSING", "upper_jaw"),
            B(0.016, 0.007, 0.0165, 0.052, 0.028, 0.0205,
              "PPS_MAT_RUBBER_BLACK", "pad"),
            # brand mark on the top face, a plain colour block not a logo
            B(0.020, 0.012, 0.0346, 0.042, 0.024, 0.0350,
              "PPS_MAT_BRAND_ZURI", "label"),
        ]},
    },
}


# ===========================================================================
# 22. MEDICINE STORAGE CONTAINER — PPS_PROD_STORAGE_CONTAINER
#     0.16 x 0.12 x 0.10 m stackable clear-front bin for shelf stock.
# ===========================================================================
ASSETS["PPS_PROD_STORAGE_CONTAINER"] = {
    "size": (0.16, 0.1208, 0.1),
    "origin": (0.08, 0.0596, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 12, "zones": "Z3, Z9", "interaction": "open, pick",
              "collision": "none"},
    "collision": [],
    "notes": "Medicine storage container, 160 x 120 x 100 mm: a stackable open-front "
             "shelf bin with a clear front lip and a label window, the container a real "
             "pharmacy uses to keep loose stock tidy. The front lip is a separate node "
             "because it is what gets opened. The label window is BLANK: contents are a "
             "stock record, not a printed label on the art.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # open-top, open-front bin: floor, back, two sides
            B(0.0, 0.0, 0.0, 0.160, 0.120, 0.004, "PPS_MAT_ACRYLIC_CLEAR", "floor"),
            B(0.0, 0.112, 0.004, 0.160, 0.120, 0.100, "PPS_MAT_ACRYLIC_CLEAR", "back"),
            B(0.000, 0.004, 0.004, 0.004, 0.120, 0.100, "PPS_MAT_ACRYLIC_CLEAR", "side"),
            B(0.156, 0.004, 0.004, 0.160, 0.120, 0.100, "PPS_MAT_ACRYLIC_CLEAR", "side"),
            # stacking lugs on the base
            B(0.010, 0.010, 0.0000, 0.040, 0.030, 0.0008, "PPS_MAT_ACRYLIC_CLEAR", "lug"),
            B(0.120, 0.010, 0.0000, 0.150, 0.030, 0.0008, "PPS_MAT_ACRYLIC_CLEAR", "lug"),
            # blank label window on the front lip
            B(0.030, -0.0008, 0.040, 0.130, 0.0010, 0.076,
              "PPS_MAT_DATA_PANEL", "data_panel"),
        ]},
        "FRONT_LIP": {"pivot": (0.004, 0.000, 0.030), "kind": "hinged_lid",
                      "rotate_axis": [1, 0, 0], "parts": [
            # a clear front wall that swings down out of the way to reach stock
            B(0.004, 0.000, 0.030, 0.156, 0.004, 0.100,
              "PPS_MAT_ACRYLIC_CLEAR", "lip"),
        ]},
    },
}


# ===========================================================================
# 23. DISPENSED-MEDICINE BAG — PPS_PROD_DISPENSED_BAG
#     0.18 x 0.09 x 0.24 m kraft paper carrier with a folded gusset and handles.
# ===========================================================================
ASSETS["PPS_PROD_DISPENSED_BAG"] = {
    "size": (0.18, 0.0908, 0.24),
    "origin": (0.09, 0.0446, 0.0),
    "category": "PROD",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 5, "zones": "Z5, Z6", "interaction": "hand over at IP04",
              "collision": "none"},
    "collision": [],
    "notes": "Dispensed-medicine carrier bag, 180 x 90 x 240 mm: kraft paper with a "
             "folded side gusset and two twisted-paper handles, standing open. This is "
             "the object the pharmacist hands across the counter at the end of a "
             "dispense, so it is modelled standing, not folded flat. Blank on both faces "
             "— a printed bag would name a pharmacy and a patient, both of which are "
             "runtime data. The near handle is a separate node so it can flex as the bag "
             "is picked up.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # front and back panels
            B(0.0, 0.0, 0.0, 0.180, 0.003, 0.200, "PPS_MAT_PAPER_KRAFT", "panel"),
            B(0.0, 0.087, 0.0, 0.180, 0.090, 0.200, "PPS_MAT_PAPER_KRAFT", "panel"),
            # base, with the gusset fold
            B(0.0, 0.0, 0.0, 0.180, 0.090, 0.004, "PPS_MAT_PAPER_KRAFT", "base"),
            B(0.004, 0.030, 0.004, 0.176, 0.060, 0.006,
              "PPS_MAT_PAPER_KRAFT", "gusset"),
            # side gussets, angled inward at the top
            B(0.0, 0.003, 0.0, 0.006, 0.087, 0.200, "PPS_MAT_PAPER_KRAFT", "gusset"),
            B(0.174, 0.003, 0.0, 0.180, 0.087, 0.200, "PPS_MAT_PAPER_KRAFT", "gusset"),
            # reinforced turn-over at the mouth
            B(0.0, 0.0, 0.196, 0.180, 0.090, 0.200, "PPS_MAT_PAPER_KRAFT", "mouth"),
            # blank note panel on the front — where a pharmacy prints the patient note
            B(0.020, -0.0008, 0.080, 0.160, 0.0004, 0.170,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            # the far twisted-paper handle: two legs standing on the mouth edges
            # with a grip bar across them. A bar on its own reads as floating; the
            # legs are what tell the eye the loop goes over the mouth.
            B(0.138, 0.002, 0.200, 0.150, 0.010, 0.234, "PPS_MAT_PAPER_KRAFT", "handle"),
            B(0.138, 0.080, 0.200, 0.150, 0.088, 0.234, "PPS_MAT_PAPER_KRAFT", "handle"),
            B(0.138, 0.002, 0.234, 0.150, 0.088, 0.240, "PPS_MAT_PAPER_KRAFT", "handle"),
        ]},
        # the near handle is a separate node so it can flex, and rotate it about
        # the X axis through its front leg's foot — this one folds down
        "HANDLE_NEAR": {"pivot": (0.036, 0.006, 0.200), "kind": "flex_handle",
                        "rotate_axis": [1, 0, 0], "parts": [
            B(0.030, 0.002, 0.200, 0.042, 0.010, 0.234,
              "PPS_MAT_PAPER_KRAFT", "handle"),
            B(0.030, 0.080, 0.200, 0.042, 0.088, 0.234,
              "PPS_MAT_PAPER_KRAFT", "handle"),
            B(0.030, 0.002, 0.234, 0.042, 0.088, 0.240,
              "PPS_MAT_PAPER_KRAFT", "handle"),
        ]},
    },
}


# ===========================================================================
# 24. PHARMACEUTICAL REFRIGERATOR — PPS_EQUIP_REFRIGERATOR
#     0.65 x 0.70 x 1.70 m on F23: glazed door, wire shelves, control panel.
# ===========================================================================
ASSETS["PPS_EQUIP_REFRIGERATOR"] = {
    "size": (0.650, 0.700, 1.700),
    "origin": (0.325, 0.350, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": {"id": "F23", "x0": 8.450, "y0": 6.300, "x1": 9.100, "y1": 7.000},
    "collision": [B(0.0, 0.0, 0.0, 0.650, 0.700, 1.700,
                    "PPS_MAT_EQUIP_HOUSING")],
    "notes": "Pharmaceutical refrigerator on the approved F23 footprint, 650 x 700 x "
             "1700 mm, with its glazed door INSIDE that 700 mm: the door, its frame and "
             "the handle are all part of the cabinet depth, not additions to it, so the "
             "asset drops into the plan footprint exactly. Three wire shelves, an "
             "internal circulation fan shroud and a front control panel. The glazed door "
             "is the point of the object — a cold-chain cabinet exists so you can see "
             "what is inside without opening it. Shelves are deliberately EMPTY of "
             "product: stock is a runtime inventory, and the cold-chain contents are a "
             "gameplay decision. The door is a separate hinged node; the display is blank "
             "and carries no temperature, because a displayed temperature would be a "
             "cold-chain claim that this art asset cannot support.",
    "usage": {"qty": 1, "zones": "Z9, NE corner", "interaction": "IP10 cold chain",
              "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # carcass: sides, back, top, base plinth — all behind the door plane
            B(0.0, 0.040, 0.100, 0.030, 0.700, 1.660, "PPS_MAT_EQUIP_HOUSING", "carcass"),
            B(0.620, 0.040, 0.100, 0.650, 0.700, 1.660, "PPS_MAT_EQUIP_HOUSING", "carcass"),
            B(0.030, 0.660, 0.100, 0.620, 0.700, 1.660, "PPS_MAT_EQUIP_HOUSING", "carcass"),
            B(0.0, 0.040, 1.620, 0.650, 0.700, 1.700, "PPS_MAT_EQUIP_HOUSING", "carcass"),
            B(0.0, 0.040, 0.0, 0.650, 0.700, 0.100, "PPS_MAT_EQUIP_HOUSING", "plinth"),
            # compressor grille across the plinth face
            *[B(0.060, 0.0392, 0.014 + i * 0.016, 0.590, 0.0404, 0.026 + i * 0.016,
                "PPS_MAT_KEY_RUBBER", "grille") for i in range(4)],
            # interior liner, pale so the cavity reads through the glass
            B(0.030, 0.040, 0.100, 0.620, 0.050, 1.620,
              "PPS_MAT_PLASTIC_WHITE", "liner"),
            B(0.030, 0.040, 0.100, 0.620, 0.650, 0.112,
              "PPS_MAT_PLASTIC_WHITE", "liner"),
            # three wire shelves
            *[B(0.036, 0.050, z, 0.614, 0.640, z + 0.008,
                "PPS_MAT_STEEL_MEDICAL", "shelf") for z in (0.420, 0.800, 1.180)],
            *[B(0.036, 0.050, z - 0.120, 0.044, 0.640, z,
                "PPS_MAT_STEEL_MEDICAL", "shelf_post") for z in (0.420, 0.800, 1.180)],
            # fan shroud inside the back
            B(0.100, 0.050, 0.900, 0.240, 0.080, 1.040,
              "PPS_MAT_PLASTIC_WHITE", "fan_shroud"),
            # control panel on the top front, above the door
            B(0.230, 0.030, 1.630, 0.420, 0.040, 1.690,
              "PPS_MAT_PLASTIC_BLACK", "control_panel"),
            # door gasket line, so the glazed door reads as a separate plane
            B(0.028, 0.032, 0.100, 0.622, 0.040, 1.616,
              "PPS_MAT_RUBBER_BLACK", "gasket"),
        ]},
        # the door swings on the left-hand hinge: x = 0.028, at the foot of the door
        "DOOR": {"pivot": (0.028, 0.008, 0.100), "kind": "hinged_door",
                 "rotate_axis": [0, 0, 1], "parts": [
            # frameless glazed door in an aluminium frame
            B(0.028, 0.008, 0.100, 0.622, 0.032, 1.616,
              "PPS_MAT_STEEL_MEDICAL", "door_frame"),
            B(0.052, 0.0105, 0.124, 0.598, 0.0115, 1.592,
              "PPS_MAT_GLASS_SCREEN", "door_glass"),
            # handle, proud of the frame but inside the 700 mm cabinet depth
            B(0.560, 0.000, 1.100, 0.596, 0.008, 1.470,
              "PPS_MAT_STEEL_MEDICAL", "handle"),
            # blank temperature display bezel on the door
            B(0.250, 0.0070, 1.560, 0.400, 0.0080, 1.596,
              "PPS_MAT_DATA_PANEL", "data_panel"),
        ]},
        # the fan turns whenever the compressor runs
        "FAN": {"pivot": (0.170, 0.065, 0.970), "kind": "rotary_fan",
                "rotate_axis": [0, 1, 0], "parts": [
            DISC(0.170, 0.970, 0.056, 0.062, "PPS_MAT_PLASTIC_BLACK", 12, "hub"),
            *[B(0.170 + 0.054 * math.cos(a) - 0.008,
                0.062, 0.970 + 0.054 * math.sin(a) - 0.008,
                0.170 + 0.054 * math.cos(a) + 0.008, 0.068,
                0.970 + 0.054 * math.sin(a) + 0.008,
                "PPS_MAT_PLASTIC_BLACK", "blade")
              for a in [i * (2 * math.pi / 5) for i in range(5)]],
        ]},
    },
}


# ===========================================================================
# 25. VACCINE CARRIER / COLD BOX — PPS_EQUIP_COLD_BOX
#     0.30 x 0.25 x 0.20 m insulated box with a lift-off lid and carry handle.
# ===========================================================================
ASSETS["PPS_EQUIP_COLD_BOX"] = {
    "size": (0.3, 0.252, 0.24),
    "origin": (0.15, 0.124, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z9, on F22", "interaction": "IP10 cold chain",
              "collision": "box"},
    "collision": [B(0.0, 0.0, 0.0, 0.300, 0.250, 0.200, "PPS_MAT_PLASTIC_BLUE")],
    "notes": "Vaccine carrier cold box, 300 x 250 x 200 mm: a thick insulated wall in "
             "cold-chain blue, a lift-off lid and a folding carry handle. Wall thickness "
             "is modelled rather than implied, because the insulation is the whole point "
             "of the object. The lid is a separate node; the coolant packs inside are "
             "not modelled (they are consumables). No temperature label is applied.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.000, 0.300, 0.250, 0.020, "PPS_MAT_PLASTIC_BLUE", "wall"),
            B(0.0, 0.000, 0.020, 0.022, 0.250, 0.170, "PPS_MAT_PLASTIC_BLUE", "wall"),
            B(0.278, 0.000, 0.020, 0.300, 0.250, 0.170, "PPS_MAT_PLASTIC_BLUE", "wall"),
            B(0.022, 0.000, 0.020, 0.278, 0.022, 0.170, "PPS_MAT_PLASTIC_BLUE", "wall"),
            B(0.022, 0.228, 0.020, 0.278, 0.250, 0.170, "PPS_MAT_PLASTIC_BLUE", "wall"),
            # inner liner, pale, so the cavity reads
            B(0.022, 0.022, 0.020, 0.278, 0.228, 0.026,
              "PPS_MAT_PLASTIC_WHITE", "liner"),
            B(0.022, 0.022, 0.026, 0.026, 0.228, 0.170,
              "PPS_MAT_PLASTIC_WHITE", "liner"),
            # lid seat lip
            B(0.016, 0.016, 0.170, 0.284, 0.234, 0.180, "PPS_MAT_PLASTIC_BLUE", "lip"),
            # latches on the front
            B(0.060, -0.002, 0.140, 0.096, 0.004, 0.182, "PPS_MAT_KEY_RUBBER", "latch"),
            B(0.204, -0.002, 0.140, 0.240, 0.004, 0.182, "PPS_MAT_KEY_RUBBER", "latch"),
        ]},
        "LID": {"pivot": (0.150, 0.125, 0.180), "kind": "lift_off_lid", "parts": [
            B(0.0, 0.0, 0.180, 0.300, 0.250, 0.196, "PPS_MAT_PLASTIC_BLUE", "lid"),
            B(0.012, 0.012, 0.196, 0.288, 0.238, 0.200, "PPS_MAT_PLASTIC_BLUE", "lid_crown"),
            # folding carry handle, arching over the lid
            B(0.128, 0.100, 0.200, 0.172, 0.150, 0.206, "PPS_MAT_KEY_RUBBER", "handle_base"),
            B(0.132, 0.110, 0.200, 0.146, 0.140, 0.238, "PPS_MAT_KEY_RUBBER", "handle_arm"),
            B(0.154, 0.110, 0.200, 0.168, 0.140, 0.238, "PPS_MAT_KEY_RUBBER", "handle_arm"),
            B(0.132, 0.112, 0.230, 0.168, 0.138, 0.240, "PPS_MAT_KEY_RUBBER", "grip"),
            # blank data window on the lid
            B(0.070, 0.030, 0.1995, 0.230, 0.200, 0.2000,
              "PPS_MAT_DATA_PANEL", "data_panel"),
        ]},
    },
}


# ===========================================================================
# 26. HAND SANITISER DISPENSER — PPS_EQUIP_HAND_SANITISER
#     0.10 x 0.08 x 0.25 m wall-mounted push-pump unit, two instances.
# ===========================================================================
ASSETS["PPS_EQUIP_HAND_SANITISER"] = {
    "size": (0.068, 0.078, 0.25),
    "origin": (0.042, 0.041, 0.0),
    "category": "EQUIP",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 2, "zones": "Z7 door, Z5", "interaction": "hygiene, no IP",
              "collision": "none"},
    "collision": [],
    "notes": "Wall-mounted hand-sanitiser dispenser, 100 x 80 x 250 mm: a slim reservoir "
             "with a push-pump head and a drip tray, on a steel wall bracket. It is "
             "wall-mounted, so the +Y face of its own box is the wall: place the origin "
             "flush against the mounting surface at the required height and it hangs "
             "forward into the room. The MOUNT_PLATE node is the part that is fixed to "
             "the wall, so it is authored separately from the parts that get cleaned. "
             "The pump head is a separate node that travels down when pressed. Blank "
             "front — no product name or alcohol percentage is printed.",
    "nodes": {
        # +Y is the wall. Mounted on the Z7 door reveal and at the counter in Z5.
        "MOUNT_PLATE": {"pivot": (0.042, 0.080, 0.125), "kind": "static", "parts": [
            B(0.010, 0.072, 0.030, 0.074, 0.080, 0.220,
              "PPS_MAT_STEEL_MEDICAL", "wall_plate"),
            B(0.016, 0.062, 0.060, 0.068, 0.072, 0.200,
              "PPS_MAT_STEEL_MEDICAL", "bracket"),
        ]},
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # reservoir, tapering slightly toward the base
            B(0.008, 0.004, 0.020, 0.076, 0.064, 0.190,
              "PPS_MAT_ACRYLIC_CLEAR", "reservoir"),
            B(0.014, 0.010, 0.006, 0.070, 0.058, 0.022,
              "PPS_MAT_ACRYLIC_CLEAR", "base"),
            # blank label panel on the front
            B(0.020, 0.0030, 0.060, 0.064, 0.0040, 0.150,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            # pump housing at the top
            B(0.018, 0.006, 0.190, 0.066, 0.062, 0.216,
              "PPS_MAT_PLASTIC_WHITE", "pump_housing"),
            # drip tray under the nozzle
            B(0.024, 0.002, 0.000, 0.060, 0.030, 0.006,
              "PPS_MAT_PLASTIC_WHITE", "drip_tray"),
        ]},
        "PUMP": {"pivot": (0.042, 0.020, 0.216), "kind": "push_pump",
                 "slide_axis": [0, 0, -1], "parts": [
            ACROSS(0.020, 0.216, 0.0090, 0.026, 0.042,
                   "PPS_MAT_PLASTIC_WHITE", 10, "nozzle"),
            B(0.030, 0.012, 0.216, 0.054, 0.036, 0.250,
              "PPS_MAT_PLASTIC_WHITE", "pump_head"),
        ]},
    },
}


# ===========================================================================
# 27. COMPUTER MONITOR — PPS_EQUIP_MONITOR
#     On F20 (the workstation desk), 0.55 x 0.18 x 0.42 m including the stand.
# ===========================================================================
ASSETS["PPS_EQUIP_MONITOR"] = {
    "size": (0.44, 0.166, 0.42),
    "origin": (0.275, 0.113, 0.0),
    "category": "ELEC",
    "front": "-y",
    "placement": {"id": "F20", "x0": 7.100, "y0": 6.550, "x1": 7.700, "y1": 6.750},
    "collision": [B(0.060, 0.060, 0.000, 0.490, 0.180, 0.420,
                    "PPS_MAT_EQUIP_HOUSING")],
    "notes": "Desktop monitor on the approved F20 footprint, 550 x 180 x 420 mm: a "
             "23-inch-class panel on a height-adjustable stand. The screen is a separate "
             "node, BLANK. It is the screen the medicine database and the patient record "
             "will render onto; painting a mock dispensing UI onto the mesh would freeze "
             "an interface that has not been designed. Stand base shown flat on the desk.",
    "usage": {"qty": 1, "zones": "Z8, on F19", "interaction": "IP06 workstation",
              "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # stand base and column
            B(0.155, 0.030, 0.000, 0.395, 0.150, 0.014,
              "PPS_MAT_STEEL_MEDICAL", "base"),
            B(0.259, 0.100, 0.014, 0.291, 0.130, 0.230,
              "PPS_MAT_STEEL_MEDICAL", "column"),
            # panel bezel
            B(0.055, 0.090, 0.150, 0.495, 0.180, 0.420,
              "PPS_MAT_PLASTIC_BLACK", "bezel"),
            # rear bulge for the electronics
            B(0.180, 0.150, 0.220, 0.370, 0.196, 0.380,
              "PPS_MAT_PLASTIC_BLACK", "rear_cover"),
        ]},
        "SCREEN": {"pivot": (0.275, 0.090, 0.285), "kind": "screen_surface", "parts": [
            B(0.065, 0.0894, 0.160, 0.485, 0.0900, 0.410,
              "PPS_MAT_GLASS_SCREEN", "panel"),
        ]},
    },
}


# ===========================================================================
# 28. PC TOWER — PPS_EQUIP_PC_TOWER
#     0.18 x 0.40 x 0.40 m, under the workstation desk.
# ===========================================================================
ASSETS["PPS_EQUIP_PC_TOWER"] = {
    "size": (0.1804, 0.4065, 0.4),
    "origin": (0.0898, 0.1968, 0.0),
    "category": "ELEC",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z8, under desk", "interaction": "none",
              "collision": "box"},
    "collision": [B(0.0, 0.0, 0.0, 0.180, 0.400, 0.400, "PPS_MAT_PLASTIC_BLACK")],
    "notes": "Desktop PC tower, 180 x 400 x 400 mm, standing under F19: a black "
             "mid-tower with a front intake grille, a single power button and a rear "
             "connector field. Deliberately generic — it is the least visible object in "
             "the room and does not need to be a specific product. Power button is a "
             "separate node.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.0, 0.180, 0.400, 0.400, "PPS_MAT_PLASTIC_BLACK", "case"),
            # side panel seam
            B(-0.0004, 0.010, 0.020, 0.0004, 0.390, 0.380,
              "PPS_MAT_PLASTIC_BLACK", "panel"),
            # front intake grille
            *[B(0.016, -0.0016, 0.030 + i * 0.028, 0.164, 0.0004, 0.050 + i * 0.028,
                "PPS_MAT_KEY_RUBBER", "grille") for i in range(11)],
            # rear connector field
            B(0.010, 0.3960, 0.040, 0.170, 0.3992, 0.300,
              "PPS_MAT_KEY_RUBBER", "rear_panel"),
            B(0.014, 0.3930, 0.300, 0.060, 0.3968, 0.340,
              "PPS_MAT_STEEL_MEDICAL", "psu"),
            # rubber feet
            *[B(x, y, 0.0, x + 0.020, y + 0.020, 0.002, "PPS_MAT_RUBBER", "foot")
              for x, y in ((0.008, 0.010), (0.152, 0.010),
                           (0.008, 0.370), (0.152, 0.370))],
        ]},
        "POWER_BUTTON": {"pivot": (0.090, 0.0, 0.360), "kind": "push_button",
                         "slide_axis": [0, -1, 0], "parts": [
            UP(0.090, 0.002, 0.0075, 0.352, 0.368, "PPS_MAT_KEY_RUBBER", 12, "button"),
            UP(0.090, 0.002, 0.0085, 0.356, 0.364, "PPS_MAT_STEEL_MEDICAL", 12, "ring"),
        ]},
    },
}


# ===========================================================================
# 29. DESK TELEPHONE — PPS_EQUIP_PHONE
#     0.20 x 0.18 x 0.08 m keypad phone with a handset on a cradle.
# ===========================================================================
ASSETS["PPS_EQUIP_PHONE"] = {
    "size": (0.200, 0.180, 0.080),
    "origin": (0.1, 0.09, 0.0),
    "category": "ELEC",
    "front": "-y",
    "placement": None,
    "usage": {"qty": 1, "zones": "Z8, on F19", "interaction": "answer the phone",
              "collision": "box"},
    "collision": [B(0.0, 0.0, 0.0, 0.200, 0.180, 0.080, "PPS_MAT_PLASTIC_BLACK")],
    "notes": "Desk telephone, 200 x 180 x 80 mm: a wedge base with a 12-key keypad, a "
             "small LCD and a handset resting on a cradle. The handset is a separate node "
             "so it can be lifted to the ear — answering a call is a scenario action. The "
             "LCD is blank; the keypad carries no letters printed as text.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # wedge base
            B(0.0, 0.0, 0.0, 0.200, 0.180, 0.030, "PPS_MAT_PLASTIC_BLACK", "base"),
            B(0.0, 0.010, 0.030, 0.200, 0.180, 0.046, "PPS_MAT_PLASTIC_BLACK", "base"),
            # keypad keys, 3 x 4
            *[B(0.024 + c * 0.026, 0.030 + r * 0.024, 0.046,
                0.046 + c * 0.026, 0.050 + r * 0.024, 0.054,
                "PPS_MAT_KEY_RUBBER", "key")
              for r in range(4) for c in range(3)],
            # LCD window above the keypad
            B(0.110, 0.040, 0.044, 0.186, 0.100, 0.047,
              "PPS_MAT_GLASS_SCREEN", "lcd"),
            # handset cradle prongs
            B(0.014, 0.140, 0.046, 0.034, 0.166, 0.058, "PPS_MAT_PLASTIC_BLACK", "cradle"),
            B(0.166, 0.140, 0.046, 0.186, 0.166, 0.058, "PPS_MAT_PLASTIC_BLACK", "cradle"),
        ]},
        "HANDSET": {"pivot": (0.100, 0.160, 0.080), "kind": "lift_off_handset",
                    "parts": [
            # handset laid across the cradle: earpiece left, mouthpiece right
            B(0.020, 0.146, 0.058, 0.062, 0.176, 0.080, "PPS_MAT_PLASTIC_BLACK", "earcup"),
            B(0.062, 0.156, 0.062, 0.138, 0.168, 0.074, "PPS_MAT_PLASTIC_BLACK", "grip"),
            B(0.138, 0.146, 0.058, 0.180, 0.176, 0.080, "PPS_MAT_PLASTIC_BLACK", "mouthcup"),
            # coiled cord, short runs to the base
            B(0.176, 0.170, 0.040, 0.182, 0.180, 0.062, "PPS_MAT_PLASTIC_BLACK", "cord"),
        ]},
    },
}


# ===========================================================================
# 30. LABEL PRINTER — PPS_EQUIP_LABEL_PRINTER
#     0.20 x 0.25 x 0.15 m: dispensing-label printer on the counter staff side.
# ===========================================================================
ASSETS["PPS_EQUIP_LABEL_PRINTER"] = {
    "size": (0.2, 0.2508, 0.222),
    "origin": (0.1, 0.1246, 0.0),
    "category": "ELEC",
    "front": "-y",
    "placement": {"id": "F07", "on": "surface", "x0": 7.300, "y0": 3.500,
                  "x1": 7.500, "y1": 3.750},
    "collision": [B(0.0, 0.0, 0.0, 0.200, 0.250, 0.150, "PPS_MAT_EQUIP_HOUSING")],
    "notes": "Dispensing-label printer, 200 x 250 x 150 mm, on the staff side of the "
             "counter: a compact unit with a hinged top cover over the label roll, a "
             "front label slot and a blank panel where its own status display sits. The "
             "cover is a separate node because opening it to change the roll is a real "
             "maintenance action. The printed label is NOT modelled — a printed "
             "dispensing label carries the patient name and directions, which are runtime "
             "data held in the prescription record.",
    "usage": {"qty": 1, "zones": "counter staff side, X 7.3",
              "interaction": "IP04 label dispense", "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            B(0.0, 0.0, 0.0, 0.200, 0.250, 0.108, "PPS_MAT_EQUIP_HOUSING", "chassis"),
            # front label slot
            B(0.030, -0.0008, 0.062, 0.170, 0.0020, 0.070,
              "PPS_MAT_PLASTIC_BLACK", "label_slot"),
            # status panel, blank
            B(0.040, -0.0008, 0.016, 0.160, 0.0012, 0.048,
              "PPS_MAT_DATA_PANEL", "data_panel"),
            # hinge barrel at the rear
            B(0.020, 0.236, 0.108, 0.180, 0.250, 0.118,
              "PPS_MAT_PLASTIC_BLACK", "hinge"),
            # internal label roll, visible when the cover is open
            ACROSS(0.125, 0.170, 0.0520, 0.040, 0.160,
                   "PPS_MAT_PAPER_KRAFT", 14, "roll"),
            ACROSS(0.125, 0.170, 0.0110, 0.036, 0.044,
                   "PPS_MAT_PLASTIC_BLACK", 10, "roll_core"),
            ACROSS(0.125, 0.170, 0.0110, 0.156, 0.164,
                   "PPS_MAT_PLASTIC_BLACK", 10, "roll_core"),
        ]},
        "COVER": {"pivot": (0.100, 0.250, 0.112), "kind": "hinged_lid",
                  "rotate_axis": [1, 0, 0], "parts": [
            B(0.006, 0.040, 0.108, 0.194, 0.250, 0.150,
              "PPS_MAT_EQUIP_HOUSING", "cover"),
            # transparent inspection window over the roll
            B(0.050, 0.100, 0.1490, 0.150, 0.200, 0.1500,
              "PPS_MAT_ACRYLIC_CLEAR", "window"),
        ]},
    },
}


# ===========================================================================
# 31. BARCODE SCANNER — PPS_EQUIP_BARCODE_SCANNER
#     0.07 x 0.10 x 0.16 m hands-free presentation stand + scanner head.
# ===========================================================================
ASSETS["PPS_EQUIP_BARCODE_SCANNER"] = {
    "size": (0.070, 0.100, 0.160),
    "origin": (0.035, 0.05, 0.0),
    "category": "ELEC",
    "front": "-y",
    "placement": {"id": "F07", "on": "surface", "x0": 6.850, "y0": 3.500,
                  "x1": 6.920, "y1": 3.600},
    "collision": [B(0.0, 0.0, 0.0, 0.070, 0.100, 0.160, "PPS_MAT_PLASTIC_BLACK")],
    "notes": "Hands-free presentation barcode scanner, 70 x 100 x 160 mm: a weighted "
             "stand with a hooded scan head aimed up at the presented pack. Reading a "
             "barcode is meant to be the player's stock-identification action, so the "
             "scanner exists as a real object rather than a menu button — but no laser "
             "beam or scan effect is baked into the mesh; that is a Godot-side effect. "
             "The head tilts on the stand.",
    "usage": {"qty": 1, "zones": "counter staff side", "interaction": "IP04 scan",
              "collision": "box"},
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # weighted base
            B(0.000, 0.000, 0.000, 0.070, 0.100, 0.022, "PPS_MAT_PLASTIC_BLACK", "base"),
            B(0.010, 0.014, 0.022, 0.060, 0.086, 0.028,
              "PPS_MAT_PLASTIC_BLACK", "base_cap"),
            # upright stem
            B(0.026, 0.052, 0.028, 0.044, 0.078, 0.120,
              "PPS_MAT_PLASTIC_BLACK", "stem"),
        ]},
        "HEAD": {"pivot": (0.035, 0.060, 0.120), "kind": "tilt_head",
                 "rotate_axis": [1, 0, 0], "parts": [
            # hooded head with the window facing up and forward
            B(0.006, 0.030, 0.120, 0.064, 0.086, 0.160,
              "PPS_MAT_PLASTIC_BLACK", "head"),
            B(0.014, 0.034, 0.1580, 0.056, 0.082, 0.1600,
              "PPS_MAT_GLASS_SCREEN", "window"),
            B(0.010, 0.084, 0.130, 0.060, 0.092, 0.156,
              "PPS_MAT_KEY_RUBBER", "bumper"),
        ]},
    },
}


# ===========================================================================
# 32. CEILING AC CASSETTE — PPS_EQUIP_AC_CASSETTE
#     0.60 x 0.60 x 0.25 m, hanging in the soffit band at Z 2.6.
# ===========================================================================
ASSETS["PPS_EQUIP_AC_CASSETTE"] = {
    "size": (0.600, 0.600, 0.250),
    "origin": (0.3, 0.3, 0.0),
    "category": "ELEC",
    "front": "down",
    "placement": None,
    "usage": {"qty": 1, "zones": "soffit band Z 2.6", "interaction": "none",
              "collision": "none"},
    "collision": [],
    "notes": "Ceiling air-conditioning cassette, 600 x 600 x 250 mm, sitting in the soffit "
             "band at Z 2.600. The local origin follows the house convention — base centre "
             "at the floor plane of the object's own box — so the GRILLE face is Z = 0 and "
             "the chassis rises to Z = 0.250. To hang it, place the origin at Z 2.350, "
             "which puts the grille flush with the 2.600 soffit. Four louvred outlets and "
             "a central intake grille are geometry, not texture. Purely architectural — "
             "no interaction.",
    "nodes": {
        "BODY": {"pivot": (0.0, 0.0, 0.0), "kind": "static", "parts": [
            # chassis rising from the grille plane
            B(0.0, 0.0, 0.000, 0.600, 0.600, 0.230,
              "PPS_MAT_EQUIP_HOUSING", "chassis"),
            # fascia panel at the bottom, slightly proud
            B(0.004, 0.004, 0.000, 0.596, 0.596, 0.010,
              "PPS_MAT_PLASTIC_WHITE", "fascia"),
            # central intake grille
            B(0.170, 0.170, 0.010, 0.430, 0.430, 0.014,
              "PPS_MAT_KEY_RUBBER", "intake_grille"),
            *[B(0.180 + i * 0.024, 0.180, 0.014, 0.190 + i * 0.024, 0.420, 0.016,
                "PPS_MAT_KEY_RUBBER", "grille_bar") for i in range(10)],
            # four louvred outlet slots around the intake
            *[B(0.030, 0.030 + i * 0.030, 0.010, 0.150, 0.048 + i * 0.030, 0.012,
                "PPS_MAT_PLASTIC_WHITE", "louvre") for i in range(4)],
            *[B(0.450, 0.030 + i * 0.030, 0.010, 0.570, 0.048 + i * 0.030, 0.012,
                "PPS_MAT_PLASTIC_WHITE", "louvre") for i in range(4)],
            *[B(0.160 + i * 0.030, 0.030, 0.010, 0.178 + i * 0.030, 0.150, 0.012,
                "PPS_MAT_PLASTIC_WHITE", "louvre") for i in range(4)],
            *[B(0.160 + i * 0.030, 0.450, 0.010, 0.178 + i * 0.030, 0.570, 0.012,
                "PPS_MAT_PLASTIC_WHITE", "louvre") for i in range(4)],
            # mounting drop rods up into the ceiling void, above the chassis
            *[UP(x, y, 0.0080, 0.230, 0.250, "PPS_MAT_STEEL_MEDICAL", 8, "rod")
              for x, y in ((0.080, 0.080), (0.520, 0.080),
                           (0.080, 0.520), (0.520, 0.520))],
        ]},
    },
}
