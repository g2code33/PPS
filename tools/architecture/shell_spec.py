"""PPS architectural shell — geometry specification.

SINGLE SOURCE OF TRUTH for the shell geometry. Consumed by:
    tools/architecture/build_shell_glb.py      (pure-Python GLB producer, runs anywhere)
    tools/architecture/build_shell_blender.py  (Blender/bpy producer, produces .blend + .glb)
    tools/architecture/verify_shell.py         (validator + import report)

Both producers read the same part list, so the exported geometry cannot drift.

COORDINATES
    DCS (design coordinate system), metres:
        X 0..10 length west->east, Y 0..7 depth south->north, Z 0..3.2 height.
    Every part is an axis-aligned box in DCS. Curves and bevels are added by the
    producers where the material/role calls for them.

    Each ASSET has a local origin; parts are given in DCS and converted to local by
    subtracting the asset origin. See ASSET_STANDARD.md for origin conventions.

UNITS: metres throughout. glTF output is Y-up: (x, z, -y) from DCS.
"""

# --- Materials (PBR metallic-roughness; values from VISUAL_DESIGN_BIBLE s7) ---
# name -> (base_color_rgb_linear_ish, metallic, roughness)
MATERIALS = {
    "PPS_MAT_PAINT_WALL_OFFWHITE": ((0.94, 0.93, 0.90), 0.0, 0.85),
    "PPS_MAT_PAINT_WALL_GREEN":    ((0.059, 0.42, 0.31), 0.0, 0.80),
    "PPS_MAT_TILE_FLOOR_600":      ((0.60, 0.58, 0.55), 0.0, 0.35),
    "PPS_MAT_CEILING_MINERAL":     ((0.95, 0.95, 0.94), 0.0, 0.92),
    "PPS_MAT_METAL_BRUSHED":       ((0.72, 0.74, 0.75), 1.0, 0.40),
    "PPS_MAT_METAL_GALVANISED":    ((0.66, 0.68, 0.69), 1.0, 0.55),
    "PPS_MAT_VINYL_SKIRTING":      ((0.22, 0.23, 0.24), 0.0, 0.70),
    "PPS_MAT_PAINT_METAL_WHITE":   ((0.93, 0.93, 0.92), 0.0, 0.55),
    "PPS_MAT_GLASS_CLEAR":         ((0.82, 0.88, 0.90), 0.0, 0.06),
    "PPS_MAT_GLASS_FROSTED":       ((0.90, 0.93, 0.94), 0.0, 0.30),
    "PPS_MAT_PLASTIC_WHITE":       ((0.92, 0.92, 0.91), 0.0, 0.50),
}

# --- Shell constants (from the approved blueprint) ---------------------------
INTERIOR = {"x0": 0.0, "y0": 0.0, "x1": 10.0, "y1": 7.0}
CEILING_Z = 3.2
WALL_EXT = 0.23          # exterior wall thickness
WALL_PART = 0.115        # interior partition thickness

# Openings (DCS), from PHARMACY_FLOOR_PLAN.md s5
OPEN_SOUTH_FRONTAGE = {"x0": 3.900, "x1": 6.900, "z0": 0.0, "z1": 2.400}
OPEN_SOUTH_WINDOW   = {"x0": 0.600, "x1": 3.300, "z0": 0.900, "z1": 2.400}
OPEN_NORTH_SERVICE  = {"x0": 3.980, "x1": 4.880, "z0": 0.0, "z1": 2.100}
OPEN_CLINICAL_DOOR  = {"x0": 2.600, "x1": 3.500, "z0": 0.0, "z1": 2.100}


def box(x0, y0, z0, x1, y1, z1, material, role="solid", collide=True):
    """A part: axis-aligned box in DCS with a material and physics role."""
    return {"x0": x0, "y0": y0, "z0": z0, "x1": x1, "y1": y1, "z1": z1,
            "material": material, "role": role, "collide": collide}


def wall_with_openings(x0, x1, y, thickness, openings, material, top=None, name_hint=""):
    """Carve a wall run (along X) into solid segments around rectangular openings.

    openings: list of dicts with x0,x1,z0,z1 (a door opening has z0=0).
    Returns a list of boxes forming the wall: full-height side segments,
    plus lintels above and sills below each opening.
    """
    top = CEILING_Z if top is None else top
    parts = []
    cursor = x0
    for op in sorted(openings, key=lambda o: o["x0"]):
        if op["x0"] > cursor:
            parts.append(box(cursor, y, 0.0, op["x0"], y + thickness, top,
                             material, "wall"))
        # sill below the opening
        if op["z0"] > 0.0:
            parts.append(box(op["x0"], y, 0.0, op["x1"], y + thickness, op["z0"],
                             material, "wall"))
        # lintel above the opening
        if op["z1"] < top:
            parts.append(box(op["x0"], y, op["z1"], op["x1"], y + thickness,
                             top, material, "wall"))
        cursor = max(cursor, op["x1"])
    if cursor < x1:
        parts.append(box(cursor, y, 0.0, x1, y + thickness, top, material, "wall"))
    return parts


# =============================================================================
# ASSET DEFINITIONS
#   id: { "origin": (ox,oy,oz) DCS point that becomes local (0,0,0),
#         "collection": Blender collection name,
#         "parts": [box, ...] in DCS,
#         "category": asset register category,
#         "notes": str }
# =============================================================================

ASSETS = {}

# --------------------------------------------------------------------------
# FLOOR
# --------------------------------------------------------------------------
ASSETS["PPS_ENV_FLOOR"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_FLOOR",
    "category": "FLOOR",
    "notes": "Single ground plane, 10.0 x 7.0 m, origin at the SW interior corner. "
             "Tiles are represented by UV tiling on one surface, not by separate geometry.",
    "parts": [
        box(0.0, 0.0, -0.05, 10.0, 7.0, 0.0, "PPS_MAT_TILE_FLOOR_600", "floor"),
    ],
    "uv_scale": 1.0 / 0.6,  # one UV unit per 600 mm tile
}

# --------------------------------------------------------------------------
# WALL MODULES (kit pieces; own local origin at base-centre of the south face)
# --------------------------------------------------------------------------
for w, n in ((0.6, "PPS_ENV_MOD_WALL_600"), (1.2, "PPS_ENV_MOD_WALL_1200")):
    ASSETS[n] = {
        "origin": (w / 2.0, 0.0, 0.0),
        "collection": n,
        "category": "ARCH",
        "notes": f"Wall panel {w:.1f} m wide, {WALL_PART:.3f} m thick, 3.2 m high. "
                 "Origin at base-centre of the south face so panels tile on a 0.6/1.2 m grid.",
        "parts": [box(0.0, 0.0, 0.0, w, WALL_PART, CEILING_Z,
                      "PPS_MAT_PAINT_WALL_OFFWHITE", "wall")],
    }

ASSETS["PPS_ENV_MOD_WALL_DOOR"] = {
    "origin": (0.45, 0.0, 0.0),
    "collection": "PPS_ENV_MOD_WALL_DOOR",
    "category": "ARCH",
    "notes": "0.9 m wall module carrying a 0.9 x 2.1 m door opening with a lintel above.",
    "parts": [
        box(0.0, 0.0, 2.1, 0.9, WALL_PART, CEILING_Z, "PPS_MAT_PAINT_WALL_OFFWHITE", "wall"),
        box(0.0, 0.0, 0.0, 0.045, WALL_PART, 2.1, "PPS_MAT_PAINT_WALL_OFFWHITE", "jamb"),
        box(0.855, 0.0, 0.0, 0.9, WALL_PART, 2.1, "PPS_MAT_PAINT_WALL_OFFWHITE", "jamb"),
    ],
}

ASSETS["PPS_ENV_MOD_WALL_CORNER"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_MOD_WALL_CORNER",
    "category": "ARCH",
    "notes": "Inside-corner return, 0.6 x 0.6, so wall runs never overlap and z-fight.",
    "parts": [
        box(0.0, 0.0, 0.0, 0.6, WALL_PART, CEILING_Z, "PPS_MAT_PAINT_WALL_OFFWHITE", "wall"),
        box(0.0, 0.0, 0.0, WALL_PART, 0.6, CEILING_Z, "PPS_MAT_PAINT_WALL_OFFWHITE", "wall"),
    ],
}

# --------------------------------------------------------------------------
# SKIRTING + TRIMS
# --------------------------------------------------------------------------
ASSETS["PPS_ENV_MOD_SKIRTING_600"] = {
    "origin": (0.3, 0.0, 0.0),
    "collection": "PPS_ENV_MOD_SKIRTING_600",
    "category": "FLOOR",
    "notes": "100 mm vinyl skirting, 600 mm module. Sits proud of the wall by 12 mm.",
    "parts": [box(0.0, 0.0, 0.0, 0.6, 0.012, 0.10, "PPS_MAT_VINYL_SKIRTING", "trim")],
}

ASSETS["PPS_ENV_MOD_ELECTRICAL"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_MOD_ELECTRICAL",
    "category": "FLOOR",
    "notes": "A double socket plate (86 x 86 mm) plus a switch plate, used as fixed "
             "architectural detail on the rear band and counter wall.",
    "parts": [
        box(0.0, 0.0, 0.0, 0.086, 0.010, 0.086, "PPS_MAT_PLASTIC_WHITE", "detail"),
        box(0.12, 0.0, 0.0, 0.166, 0.010, 0.086, "PPS_MAT_PLASTIC_WHITE", "detail"),
    ],
}

# --------------------------------------------------------------------------
# EXTERIOR WALL ASSEMBLIES
# --------------------------------------------------------------------------
# South wall: frontage + window openings, thickness grows inward (Y 0 -> 0.23)
ASSETS["PPS_ENV_WALL_SOUTH"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_WALL_SOUTH",
    "category": "ARCH",
    "notes": "Street frontage with the 3.0 x 2.4 m glazed entrance and the 2.7 x 1.5 m "
             "shopfront window (sill 0.9 m).",
    "parts": wall_with_openings(
        WALL_EXT, INTERIOR["x1"] - WALL_EXT, 0.0, WALL_EXT,
        [OPEN_SOUTH_FRONTAGE, OPEN_SOUTH_WINDOW],
        "PPS_MAT_PAINT_WALL_OFFWHITE", top=CEILING_Z - 0.02),
}

# North wall: rear service door, thickness grows inward (Y 7.0-0.23 -> 7.0)
ASSETS["PPS_ENV_WALL_NORTH"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_WALL_NORTH",
    "category": "ARCH",
    "notes": "Rear wall with the 0.9 x 2.1 m goods/service door at X 3.98-4.88.",
    "parts": wall_with_openings(
        WALL_EXT, INTERIOR["x1"] - WALL_EXT, 7.0 - WALL_EXT, WALL_EXT,
        [OPEN_NORTH_SERVICE],
        "PPS_MAT_PAINT_WALL_OFFWHITE", top=CEILING_Z - 0.02),
}

# East and West walls: solid, run along Y
for side, xx, name in (("east", 10.0 - WALL_EXT, "PPS_ENV_WALL_EAST"),
                       ("west", 0.0, "PPS_ENV_WALL_WEST")):
    ASSETS[name] = {
        "origin": (0.0, 0.0, 0.0),
        "collection": name,
        "category": "ARCH",
        "notes": f"Solid {side} wall, {INTERIOR['y1']:.1f} m long, {WALL_EXT:.2f} m thick.",
        "parts": [box(xx, 0.0, 0.0, xx + WALL_EXT, 7.0, CEILING_Z - 0.02,
                      "PPS_MAT_PAINT_WALL_OFFWHITE", "wall")],
    }

# --------------------------------------------------------------------------
# INTERNAL PARTITIONS
# --------------------------------------------------------------------------
ASSETS["PPS_ENV_PARTITION_P1"] = {
    "origin": (3.85, 3.4, 0.0),
    "collection": "PPS_ENV_PARTITION_P1",
    "category": "ARCH",
    "notes": "Clinical room east partition. Green on the dispensing side (east face), "
             "pale neutral on the room side. The only full-height internal wall.",
    "parts": [
        box(3.850, 3.4, 0.0, 3.965, 7.0 - WALL_EXT, CEILING_Z - 0.02, "PPS_MAT_PAINT_WALL_OFFWHITE", "wall"),
    ],
}

ASSETS["PPS_ENV_PARTITION_P2"] = {
    "origin": (0.23, 3.285, 0.0),
    "collection": "PPS_ENV_PARTITION_P2",
    "category": "ARCH",
    "notes": "Clinical room south partition carrying door D1 (0.9 x 2.1 m at X 2.6-3.5).",
    "parts": wall_with_openings(
        0.23, 3.965, 3.285, WALL_PART, [OPEN_CLINICAL_DOOR],
        "PPS_MAT_PAINT_WALL_OFFWHITE", top=CEILING_Z - 0.05),
}

# --------------------------------------------------------------------------
# CEILING
# --------------------------------------------------------------------------
ASSETS["PPS_ENV_MOD_CEILING_600"] = {
    "origin": (0.3, 0.3, 0.0),
    "collection": "PPS_ENV_MOD_CEILING_600",
    "category": "FLOOR",
    "notes": "600 x 600 suspended ceiling tile with a 20 mm shadow gap. Instanced ~190 times.",
    "parts": [box(0.0, 0.0, CEILING_Z - 0.02, 0.58, 0.58, CEILING_Z,
                  "PPS_MAT_CEILING_MINERAL", "ceiling")],
}

ASSETS["PPS_ENV_CEILING"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_CEILING",
    "category": "FLOOR",
    "notes": "Ceiling field as a single slab plus a perimeter shadow gap. The tile grid is "
             "carried by UV tiling; individual tiles are a Godot instancing decision, not geometry.",
    "parts": [
        box(WALL_EXT, WALL_EXT, CEILING_Z - 0.02, INTERIOR["x1"] - WALL_EXT,
            INTERIOR["y1"] - WALL_EXT, CEILING_Z,
            "PPS_MAT_CEILING_MINERAL", "ceiling", False),
        # perimeter trim / shadow gap reveal
        box(WALL_EXT, WALL_EXT, CEILING_Z - 0.05, INTERIOR["x1"] - WALL_EXT, 0.28,
            CEILING_Z - 0.02, "PPS_MAT_PLASTIC_WHITE", "trim", False),
        box(WALL_EXT, 6.72, CEILING_Z - 0.05, INTERIOR["x1"] - WALL_EXT,
            INTERIOR["y1"] - WALL_EXT, CEILING_Z - 0.02, "PPS_MAT_PLASTIC_WHITE", "trim", False),
        box(WALL_EXT, 0.28, CEILING_Z - 0.05, 0.28, 6.72, CEILING_Z - 0.02,
            "PPS_MAT_PLASTIC_WHITE", "trim", False),
        box(9.72, 0.28, CEILING_Z - 0.05, INTERIOR["x1"] - WALL_EXT, 6.72,
            CEILING_Z - 0.02, "PPS_MAT_PLASTIC_WHITE", "trim", False),
    ],
}

ASSETS["PPS_ENV_CEILING_SOFFIT"] = {
    "origin": (4.0, 5.6, 2.6),
    "collection": "PPS_ENV_CEILING_SOFFIT",
    "category": "FLOOR",
    "notes": "Bulkhead over the dispensing run, Z 2.6-3.2, X 4.0-9.8. Carries the signage "
             "fascia and conceals the AC cassette. Green on the south (public) face.",
    "parts": [
        box(4.0, 5.0, 2.6, 9.77, 6.2, CEILING_Z - 0.02, "PPS_MAT_CEILING_MINERAL", "soffit", False),
        # public-facing fascia, green
        box(4.0, 5.0, 2.6, 9.77, 5.02, 2.75, "PPS_MAT_PAINT_WALL_GREEN", "detail"),
    ],
}

# --------------------------------------------------------------------------
# DOORS AND GLAZING
# --------------------------------------------------------------------------
ASSETS["PPS_ENV_DOOR_ENTRANCE"] = {
    "hinged": True,
    "origin": (4.8, 0.0, 0.0),   # hinge axis, west jamb
    "collection": "PPS_ENV_DOOR_ENTRANCE",
    "category": "DOOR",
    "notes": "0.9 x 2.4 m glazed leaf. Origin ON THE HINGE AXIS so it animates correctly. "
             "Frosted band 1.2-1.8 m. Frame 45 mm aluminium. Parts given in DCS.",
    "parts": [
        box(4.800, 0.000, 0.000, 4.845, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(5.655, 0.000, 0.000, 5.700, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(4.800, 0.000, 2.355, 5.700, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(4.800, 0.000, 0.000, 5.700, 0.050, 0.045, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(4.845, 0.020, 0.045, 5.655, 0.030, 1.200, "PPS_MAT_GLASS_CLEAR", "glass", False),
        box(4.845, 0.020, 1.800, 5.655, 0.030, 2.355, "PPS_MAT_GLASS_CLEAR", "glass", False),
        box(4.845, 0.020, 1.200, 5.655, 0.030, 1.800, "PPS_MAT_GLASS_FROSTED", "glass", False),
        box(4.900, 0.050, 1.000, 5.600, 0.075, 1.040, "PPS_MAT_METAL_BRUSHED", "hardware", False),
    ],
}


ASSETS["PPS_ENV_WINDOW_GLAZING"] = {
    "origin": (3.9, 0.0, 0.0),
    "collection": "PPS_ENV_WINDOW_GLAZING",
    "category": "DOOR",
    "notes": "Fixed shopfront glazing flanking the entrance leaf: X 3.90-4.80 and 5.70-6.90.",
    "parts": [
        box(3.900, 0.020, 0.000, 4.800, 0.030, 2.400, "PPS_MAT_GLASS_CLEAR", "glass", False),
        box(3.900, 0.000, 0.000, 3.945, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(4.755, 0.000, 0.000, 4.800, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(5.700, 0.020, 0.000, 6.900, 0.030, 2.400, "PPS_MAT_GLASS_CLEAR", "glass", False),
        box(5.700, 0.000, 0.000, 5.745, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(6.855, 0.000, 0.000, 6.900, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
    ],
}


ASSETS["PPS_ENV_WINDOW_WAITING"] = {
    "origin": (0.6, 0.0, 0.9),
    "collection": "PPS_ENV_WINDOW_WAITING",
    "category": "DOOR",
    "notes": "2.7 x 1.5 m shopfront window over the waiting area, sill 0.90 m, with a "
             "security grille on the street side.",
    "parts": [
        box(0.600, 0.020, 0.900, 3.300, 0.030, 2.400, "PPS_MAT_GLASS_CLEAR", "glass", False),
        box(0.600, 0.000, 0.900, 0.645, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(3.255, 0.000, 0.900, 3.300, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(0.600, 0.000, 2.355, 3.300, 0.050, 2.400, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(0.600, 0.000, 0.900, 3.300, 0.050, 0.945, "PPS_MAT_METAL_BRUSHED", "frame", False),
        box(0.950, -0.030, 0.945, 0.970, -0.010, 2.355, "PPS_MAT_METAL_GALVANISED", "grille", False),
        box(1.450, -0.030, 0.945, 1.470, -0.010, 2.355, "PPS_MAT_METAL_GALVANISED", "grille", False),
        box(1.950, -0.030, 0.945, 1.970, -0.010, 2.355, "PPS_MAT_METAL_GALVANISED", "grille", False),
        box(2.450, -0.030, 0.945, 2.470, -0.010, 2.355, "PPS_MAT_METAL_GALVANISED", "grille", False),
        box(2.950, -0.030, 0.945, 2.970, -0.010, 2.355, "PPS_MAT_METAL_GALVANISED", "grille", False),
    ],
}


ASSETS["PPS_ENV_DOOR_CLINICAL"] = {
    "hinged": True,
    "origin": (2.6, 3.285, 0.0),  # hinge axis, west jamb
    "collection": "PPS_ENV_DOOR_CLINICAL",
    "category": "DOOR",
    "notes": "Door D1: 0.9 x 2.1 m with a frosted glazing panel at 1.2-2.0 m so an occupant "
             "reads as a silhouette. Hinge on the west jamb, sits in partition P2.",
    "parts": [
        box(2.600, 3.340, 0.000, 3.500, 3.385, 1.200, "PPS_MAT_PAINT_METAL_WHITE", "door"),
        box(2.600, 3.340, 2.000, 3.500, 3.385, 2.100, "PPS_MAT_PAINT_METAL_WHITE", "door"),
        box(2.600, 3.340, 1.200, 2.660, 3.385, 2.000, "PPS_MAT_PAINT_METAL_WHITE", "door"),
        box(3.440, 3.340, 1.200, 3.500, 3.385, 2.000, "PPS_MAT_PAINT_METAL_WHITE", "door"),
        box(2.660, 3.350, 1.200, 3.440, 3.365, 2.000, "PPS_MAT_GLASS_FROSTED", "glass", False),
        box(3.360, 3.290, 1.000, 3.400, 3.450, 1.060, "PPS_MAT_METAL_BRUSHED", "hardware", False),
    ],
}


ASSETS["PPS_ENV_DOOR_STAFF"] = {
    "hinged": True,
    "origin": (3.98, 6.77, 0.0),  # hinge axis, west jamb; sits in the north wall
    "collection": "PPS_ENV_DOOR_STAFF",
    "category": "DOOR",
    "notes": "Rear service door, 0.9 x 2.1 m solid core, painted, lever handle.",
    "parts": [
        box(3.980, 6.790, 0.000, 4.880, 6.835, 2.100, "PPS_MAT_PAINT_METAL_WHITE", "door"),
        box(4.720, 6.720, 1.000, 4.760, 6.860, 1.060, "PPS_MAT_METAL_BRUSHED", "hardware", False),
        box(4.680, 6.835, 1.020, 4.720, 6.845, 1.100, "PPS_MAT_METAL_BRUSHED", "hardware", False),
    ],
}


ASSETS["PPS_ENV_SHUTTER"] = {
    "origin": (3.9, 0.0, 2.55),
    "collection": "PPS_ENV_SHUTTER",
    "category": "DOOR",
    "notes": "Retractable steel security shutter, rolled up inside its 300 mm head box. The "
             "head box is surface-mounted on the street face directly above the shopfront so "
             "the fixture reads from outside and does not sit buried inside the wall. "
             "Opening 3.0 m wide; housing projects 180 mm to the street. Z 2.550-2.850 keeps "
             "clear of the 2.400 m shopfront head.",
    "parts": [
        box(3.900, -0.180, 2.550, 6.900, 0.000, 2.850, "PPS_MAT_METAL_GALVANISED", "shutter", False),
    ],
}


ASSETS["PPS_ENV_DETAIL_SKIRTING_RUN"] = {
    "origin": (0.0, 0.0, 0.0),
    "collection": "PPS_ENV_DETAIL_SKIRTING_RUN",
    "category": "FLOOR",
    "notes": "Skirting runs for all four walls as four merged strips. Kept as one asset so "
             "a single instance covers the perimeter; the 600 mm module exists for irregular runs.",
    "parts": [
        box(WALL_EXT, WALL_EXT, 0.0, INTERIOR["x1"] - WALL_EXT, WALL_EXT + 0.012, 0.10,
            "PPS_MAT_VINYL_SKIRTING", "trim", False),
        box(WALL_EXT, 7.0 - WALL_EXT - 0.012, 0.0, INTERIOR["x1"] - WALL_EXT, 7.0 - WALL_EXT,
            0.10, "PPS_MAT_VINYL_SKIRTING", "trim", False),
        box(WALL_EXT, WALL_EXT + 0.012, 0.0, WALL_EXT + 0.012, 7.0 - WALL_EXT - 0.012, 0.10,
            "PPS_MAT_VINYL_SKIRTING", "trim", False),
        box(10.0 - WALL_EXT - 0.012, WALL_EXT + 0.012, 0.0, INTERIOR["x1"] - WALL_EXT,
            7.0 - WALL_EXT - 0.012, 0.10, "PPS_MAT_VINYL_SKIRTING", "trim", False),
    ],
}
