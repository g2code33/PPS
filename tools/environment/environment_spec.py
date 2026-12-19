"""PPS pharmacy environment — assembly specification (single source of truth).

Consumed by
    tools/environment/build_environment_glb.py     (assembly GLBs, no Blender needed)
    tools/environment/build_master_blender.py      (the Blender master scene)
    tools/environment/build_environment_godot.py   (the Godot environment scene)
    tools/environment/verify_environment.py        (placement, clearance, nav, budget)

Everything here is *derived*, not invented:

    architecture   tools/architecture/shell_spec.py      (23 assets, their origins)
    furniture      tools/floorplan/plan_data.FURNITURE    (approved footprints)
                   tools/furniture/furniture_spec.py      (asset sizes and origins)
    products       tools/products/product_spec.py         (packaging families)
    props          docs/production/MASTER_ASSET_INVENTORY.md  (PROP rows)
    characters     tools/characters/character_spec.py     (the cast)
    zones, corridors, interaction points   tools/floorplan/plan_data.py

Why a block-in file rather than hand-placed objects: 24 furniture rows, 9 prop
families, ~370 product instances and 10 lights have to agree with the plan to the
centimetre across three consumers (Blender, GLB, Godot). Typing those numbers
three times is how the previous pipeline placed assets at the wrong end of the
building; deriving them once is how this one cannot.

DESIGN COORDINATE SYSTEM (DCS), identical to the architecture and floor plan
    X 0..10 west->east, Y 0..7 south->north (street to rear), Z 0..3.2 up.
    Origin = south-west interior corner at finished floor level.

Godot conversion (TECHNICAL_ARCHITECTURE.md):
    Godot X = DCS X - 5.0        Godot Y = DCS Z        Godot Z = 3.5 - DCS Y
"""

from __future__ import annotations

import sys
from pathlib import Path

_HERE = Path(__file__).resolve().parent
_ROOT = _HERE.parents[1]
for _p in ("architecture", "furniture", "products", "floorplan", "characters"):
    sys.path.insert(0, str(_ROOT / "tools" / _p))

from shell_spec import ASSETS as SHELL_ASSETS                 # noqa: E402
from furniture_spec import ASSETS as FURNITURE_ASSETS         # noqa: E402
from product_spec import ASSETS as PRODUCT_ASSETS              # noqa: E402
from plan_data import (CORRIDORS, FURNITURE, INTERACTION_POINTS,  # noqa: E402
                       LIGHTING, ZONES)

# ---------------------------------------------------------------------------
# 1. Collections — the Blender scene and the Godot scene use the same tree
# ---------------------------------------------------------------------------
#: name -> parent collection ("" = scene root). Order is presentation order.
COLLECTIONS = {
    "01_Architecture": "",
    "SHELL_Walls": "01_Architecture",
    "SHELL_Floor_Ceiling": "01_Architecture",
    "SHELL_Openings": "01_Architecture",
    "02_Furniture": "",
    "FURN_Public": "02_Furniture",
    "FURN_Dispensing": "02_Furniture",
    "FURN_Clinical": "02_Furniture",
    "FURN_Staff": "02_Furniture",
    "FURN_Storage": "02_Furniture",
    "03_Fixtures": "",
    "FIX_Shelving": "03_Fixtures",
    "04_Equipment": "",
    "05_Props": "",
    "06_Products": "",
    "07_Characters": "",
    "08_Lighting": "",
    "09_Markers": "",
    "10_Exterior": "",
}

#: Zone -> furniture collection. Keeps each zone's contents separable in both the
#: .blend outliner and the Godot scene tree, which is what makes a 60-object room
#: editable instead of a flat list.
ZONE_COLLECTION = {
    "Z1": "FURN_Public",
    "Z2": "FURN_Public",
    "Z3": "FIX_Shelving",
    "Z4": "FURN_Public",
    "Z5": "FURN_Dispensing",
    "Z6": "FURN_Dispensing",
    "Z7": "FURN_Clinical",
    "Z8": "FURN_Staff",
    "Z9": "FURN_Storage",
    "Z10": "FURN_Staff",
}

#: Which shell assets belong in which architecture collection.
SHELL_COLLECTION = {
    "PPS_ENV_FLOOR": "SHELL_Floor_Ceiling",
    "PPS_ENV_CEILING": "SHELL_Floor_Ceiling",
    "PPS_ENV_CEILING_SOFFIT": "SHELL_Floor_Ceiling",
    "PPS_ENV_DETAIL_SKIRTING_RUN": "SHELL_Floor_Ceiling",
    "PPS_ENV_WALL_SOUTH": "SHELL_Walls",
    "PPS_ENV_WALL_NORTH": "SHELL_Walls",
    "PPS_ENV_WALL_EAST": "SHELL_Walls",
    "PPS_ENV_WALL_WEST": "SHELL_Walls",
    "PPS_ENV_PARTITION_P1": "SHELL_Walls",
    "PPS_ENV_PARTITION_P2": "SHELL_Walls",
    "PPS_ENV_DOOR_ENTRANCE": "SHELL_Openings",
    "PPS_ENV_DOOR_STAFF": "SHELL_Openings",
    "PPS_ENV_DOOR_CLINICAL": "SHELL_Openings",
    "PPS_ENV_WINDOW_GLAZING": "SHELL_Openings",
    "PPS_ENV_WINDOW_WAITING": "SHELL_Openings",
    "PPS_ENV_SHUTTER": "SHELL_Openings",
}

#: Kit modules are not placed in the room; they exist for future re-modelling.
#: Listed explicitly so the validator can prove they are *deliberately* absent
#: from the assembled room rather than forgotten.
KIT_ONLY = (
    "PPS_ENV_MOD_WALL_600", "PPS_ENV_MOD_WALL_1200", "PPS_ENV_MOD_WALL_DOOR",
    "PPS_ENV_MOD_WALL_CORNER", "PPS_ENV_MOD_SKIRTING_600",
    "PPS_ENV_MOD_CEILING_600", "PPS_ENV_MOD_ELECTRICAL",
)


# ---------------------------------------------------------------------------
# 2. Architectural instances
# ---------------------------------------------------------------------------
#: id -> asset, DCS position of the asset's ORIGIN, yaw about Z in degrees.
ARCHITECTURE = [
    {"id": "ENV_FLOOR", "asset": "PPS_ENV_FLOOR", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_CEILING", "asset": "PPS_ENV_CEILING", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_SOFFIT", "asset": "PPS_ENV_CEILING_SOFFIT", "at": (4.0, 5.6, 2.6), "yaw": 0},
    {"id": "ENV_SKIRTING", "asset": "PPS_ENV_DETAIL_SKIRTING_RUN", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_WALL_S", "asset": "PPS_ENV_WALL_SOUTH", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_WALL_N", "asset": "PPS_ENV_WALL_NORTH", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_WALL_E", "asset": "PPS_ENV_WALL_EAST", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_WALL_W", "asset": "PPS_ENV_WALL_WEST", "at": (0.0, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_PART_P1", "asset": "PPS_ENV_PARTITION_P1", "at": (3.85, 3.4, 0.0), "yaw": 0},
    {"id": "ENV_PART_P2", "asset": "PPS_ENV_PARTITION_P2", "at": (0.23, 3.285, 0.0), "yaw": 0},
    # openings: door leaves sit on their own hinge origins
    {"id": "ENV_DOOR_ENTRANCE", "asset": "PPS_ENV_DOOR_ENTRANCE", "at": (4.8, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_DOOR_CLINICAL", "asset": "PPS_ENV_DOOR_CLINICAL", "at": (2.6, 3.285, 0.0), "yaw": 0},
    {"id": "ENV_DOOR_STAFF", "asset": "PPS_ENV_DOOR_STAFF", "at": (3.98, 6.77, 0.0), "yaw": 0},
    {"id": "ENV_WINDOW_FRONTAGE", "asset": "PPS_ENV_WINDOW_GLAZING", "at": (3.9, 0.0, 0.0), "yaw": 0},
    {"id": "ENV_WINDOW_WAITING", "asset": "PPS_ENV_WINDOW_WAITING", "at": (0.6, 0.0, 0.9), "yaw": 0},
    {"id": "ENV_SHUTTER", "asset": "PPS_ENV_SHUTTER", "at": (3.9, 0.0, 2.55), "yaw": 0},
]

#: Door leaves that must be able to swing: (instance id, hinge axis, open angle).
#: The entrance and clinical leaves are recorded so the Godot scene can animate
#: them and so navigation can be validated with the door open *and* closed.
DOOR_LEAVES = [
    {"instance": "ENV_DOOR_ENTRANCE", "hinge": "west_edge", "width": 1.8, "swing_deg": 90,
     "approach": "C1"},
    {"instance": "ENV_DOOR_CLINICAL", "hinge": "west_edge", "width": 0.9, "swing_deg": 90,
     "approach": "C5"},
    {"instance": "ENV_DOOR_STAFF", "hinge": "west_edge", "width": 0.9, "swing_deg": 90,
     "approach": "C9"},
]


# ---------------------------------------------------------------------------
# 3. Furniture instances — one per approved plan row
# ---------------------------------------------------------------------------
def _furniture_instances():
    out = []
    for (fid, asset, x0, y0, x1, y1, height, zone, collides, interactive, kind) in FURNITURE:
        # The plan's rows mix furniture with equipment: F12-F15 are clinical
        # devices from the product collection, not furniture. Resolve against
        # both specs rather than assuming one.
        spec = FURNITURE_ASSETS.get(asset) or PRODUCT_ASSETS.get(asset)
        if spec is None:
            raise KeyError(f"{fid}: {asset} is in neither furniture_spec nor product_spec")
        ox, oy, _oz = spec["origin"]
        out.append({
            "id": fid,
            "asset": asset,
            "at": (round(x0 + ox, 4), round(y0 + oy, 4), 0.0),
            "yaw": 0,
            "zone": zone,
            "collection": ZONE_COLLECTION[zone],
            "kind": kind,
            "footprint": (x0, y0, x1, y1),
            "collides": bool(collides),
            "interactive": bool(interactive),
            "height": height,
            "asset_kind": "furniture" if asset in FURNITURE_ASSETS else "equipment",
        })
    return out


FURNITURE_INSTANCES = _furniture_instances()

#: Glazed wall cabinets on the north wall of the staff area, above the prep bench
#: and workstation, stocked so the dispensary reads as a working pharmacy. These
#: are NOT in the approved F-series table: positions are PROVISIONAL and need owner
#: sign-off (same status furniture_spec already records for PPS_FURN_WALL_CABINET).
#: Back to the wall (y = 7.0 less the 0.23 wall thickness), doors facing south.
WALL_CABINET_Z = 1.75   # clears the 1.70 m refrigerator below W03
for _i, _x0 in enumerate((5.15, 6.40, 7.65), start=1):
    _o = FURNITURE_ASSETS["PPS_FURN_WALL_CABINET"]["origin"]
    FURNITURE_INSTANCES.append({
        "id": f"W{_i:02d}", "asset": "PPS_FURN_WALL_CABINET",
        "at": (round(_x0 + _o[0], 4), round(6.77 - 0.322 + _o[1], 4), WALL_CABINET_Z),
        "yaw": 0, "zone": "Z9", "collection": ZONE_COLLECTION["Z9"],
        "kind": "wall_cabinet",
        "footprint": (_x0, 6.77 - 0.322, _x0 + 1.2, 6.77),
        "collides": False, "interactive": False, "height": 0.8,
        "asset_kind": "furniture", "mount_z": WALL_CABINET_Z,
    })

#: Notes on orientation. Every furniture asset is authored in room orientation
#: (front axis recorded per asset in furniture_spec), so placement yaw is 0 for
#: the whole set — the "no per-object rotation" rule from furniture_spec's
#: module docstring. The one exception is recorded here if it ever appears.
FURNITURE_ROTATED = {}


# ---------------------------------------------------------------------------
# 4. Fixtures: shelving that carries stock, and its stocking plan
# ---------------------------------------------------------------------------
#: Which shelf units are stocked with product packaging, how many per board, and
#: which product families are allowed on that unit. This is the difference
#: between a pharmacy and an empty room: shelf density is an instancing problem.
#:
#: Placement is NOT guessed from the footprint. The board rectangles are read back
#: out of furniture_spec's own SHELF_* nodes, so stock stands on real boards and
#: faces the aisle the board opens onto. The first attempt laid stock along the
#: unit's long axis and floated it in mid-air in front of the gondola.
STOCKING = [
    {"unit": "F05", "rows": 3, "per_row": 7, "facing": "east",
     "families": ["PPS_PROD_CARTON_A", "PPS_PROD_BOTTLE_A", "PPS_PROD_BLISTER",
                  "PPS_PROD_SYRUP_BOTTLE", "PPS_PROD_CREAM_TUBE"]},
    {"unit": "F06", "rows": 4, "per_row": 9, "facing": "west",
     "families": ["PPS_PROD_CARTON_B", "PPS_PROD_BOTTLE_CAPSULE",
                  "PPS_PROD_SACHET", "PPS_PROD_EYEDROP", "PPS_PROD_INHALER"]},
    *[{"unit": f"W{i:02d}", "rows": 2, "per_row": 0, "facing": "south",
       "families": fams}
      for i, fams in ((1, ["PPS_PROD_CARTON_A", "PPS_PROD_BOTTLE_A", "PPS_PROD_CARTON_B"]),
                      (2, ["PPS_PROD_SYRUP_BOTTLE", "PPS_PROD_CARTON_A", "PPS_PROD_CREAM_TUBE"]),
                      (3, ["PPS_PROD_BOTTLE_CAPSULE", "PPS_PROD_CARTON_B", "PPS_PROD_SUSPENSION_BOTTLE"]))],
    {"unit": "F22", "rows": 4, "per_row": 5, "facing": "west",
     "families": ["PPS_PROD_CARTON_A", "PPS_PROD_CARTON_B",
                  "PPS_PROD_SUSPENSION_BOTTLE", "PPS_PROD_STORAGE_CONTAINER"]},
]

#: Tier heights (metres above floor) for each stocked unit, measured from the
#: furniture spec's shelf pivots so the stock sits ON the boards, not in the air.
SHELF_TIERS = {
    "F05": [0.10, 0.60, 1.10],
    "F06": [0.375, 0.825, 1.275, 1.725],
    "F22": [0.16, 0.72, 1.28, 1.84],
}


# ---------------------------------------------------------------------------
# 5. Environmental props (register PROP rows) — newly authored for this phase
# ---------------------------------------------------------------------------
#: Each prop is authored procedurally by build_environment_glb.py from boxes,
#: prisms and tubes, self-authored, and is placed here in DCS with its own
#: origin = base-centre. `mount` describes how it hangs off a wall.
PROPS = [
    {"id": "PPS_PROP_POSTER_FRAME", "size": (0.42, 0.015, 0.60), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(0.238, 1.30, 1.30, 0), (0.238, 2.30, 1.30, 0), (1.05, 3.385, 1.35, 0),
            (2.55, 3.385, 1.35, 0)],
     "kind": "poster", "interactive": True, "note": "Z2 west wall and clinical room wall"},
    {"id": "PPS_PROP_NOTICE_BOARD", "size": (0.60, 0.03, 0.45), "material": "PPS_MAT_CORK",
     "at": [(0.238, 0.55, 1.55, 0)], "kind": "board", "interactive": True,
     "note": "Z2 west wall, beside the waiting bench"},
    {"id": "PPS_PROP_QUEUE_POST", "size": (0.35, 0.35, 0.95), "material": "PPS_MAT_METAL_BRUSHED",
     "at": [(4.45, 2.95, 0.0, 0), (6.95, 2.95, 0.0, 0)], "kind": "queue",
     "interactive": False, "note": "queue approach ends, C4"},
    {"id": "PPS_PROP_MAGAZINE_RACK", "size": (0.40, 0.30, 0.60), "material": "PPS_MAT_TIMBER_FRAME",
     "at": [(0.238, 2.75, 0.0, 0)], "kind": "rack", "interactive": False,
     "note": "Z2 west wall at the end of the bench"},
    {"id": "PPS_PROP_BIN_GENERAL", "size": (0.28, 0.28, 0.45), "material": "PPS_MAT_PLASTIC_BLACK",
     "at": [(3.28, 2.95, 0.0, 0), (6.28, 6.82, 0.0, 0)], "kind": "bin",
     "interactive": False, "note": "public and staff"},
    {"id": "PPS_PROP_BIN_SHARPS", "size": (0.20, 0.20, 0.25), "material": "PPS_MAT_PLASTIC_YELLOW",
     "at": [(5.95, 6.82, 0.90, 0)], "kind": "bin_sharps", "interactive": True,
     "note": "on the prep bench, staff workspace"},
    {"id": "PPS_PROP_DISPENSING_TRAY", "size": (0.28, 0.20, 0.04), "material": "PPS_MAT_LAMINATE_STAINLESS",
     "at": [(6.05, 3.72, 1.05, 0)], "kind": "tray", "interactive": True,
     "note": "counter staff side"},
    {"id": "PPS_PROP_CASH_TRAY", "size": (0.25, 0.18, 0.05), "material": "PPS_MAT_PLASTIC_BLACK",
     "at": [(4.35, 3.70, 1.05, 0)], "kind": "tray", "interactive": False,
     "note": "counter staff side, west bay"},
    {"id": "PPS_PROP_PRESCRIPTION_PAD", "size": (0.21, 0.297, 0.006), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(4.62, 3.62, 1.05, 0)], "kind": "pad", "interactive": True,
     "note": "counter, prescription intake IP03"},
    {"id": "PPS_PROP_REFERENCE_BOOK", "size": (0.18, 0.25, 0.05), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(7.05, 6.60, 0.75, 0), (7.05, 6.60, 0.80, 0)], "kind": "book",
     "interactive": True, "note": "workstation desk"},
    {"id": "PPS_PROP_CASE_NOTES", "size": (0.22, 0.30, 0.03), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(0.95, 4.55, 0.75, 0), (6.75, 6.62, 0.75, 0)], "kind": "notes",
     "interactive": True, "note": "consult desk and workstation"},
    {"id": "PPS_PROP_LEAFLET", "size": (0.105, 0.148, 0.002), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(1.20, 4.60, 0.75, 0), (1.32, 4.60, 0.75, 0), (2.62, 1.20, 0.60, 0)],
     "kind": "leaflet", "interactive": True, "note": "consult desk and waiting"},
    {"id": "PPS_PROP_CLOCK", "size": (0.30, 0.04, 0.30), "material": "PPS_MAT_PLASTIC_WHITE",
     "at": [(4.20, 6.94, 2.45, 0)], "kind": "clock", "interactive": False,
     "note": "staff workspace rear wall"},
    {"id": "PPS_PROP_STATIONERY", "size": (0.24, 0.16, 0.14), "material": "PPS_MAT_PLASTIC_BLACK",
     "at": [(7.85, 6.62, 0.75, 0), (6.62, 3.62, 1.05, 0)], "kind": "stationery",
     "interactive": False, "note": "workstation and counter"},
    {"id": "PPS_PROP_STOCK_BOX", "size": (0.40, 0.30, 0.28), "material": "PPS_MAT_BOARD_KRAFT",
     "at": [(9.05, 5.45, 0.0, 0), (9.05, 5.45, 0.28, 0), (9.05, 5.80, 0.0, 0),
            (8.45, 5.62, 0.0, 0), (6.10, 6.75, 0.90, 0), (4.15, 6.80, 0.0, 0)],
     "kind": "carton", "interactive": True, "note": "storage and staff workspace"},
    {"id": "PPS_PROP_TEMP_LOG", "size": (0.21, 0.297, 0.006), "material": "PPS_MAT_PAPER_PRINT",
     "at": [(8.42, 6.55, 1.25, 0)], "kind": "log", "interactive": True,
     "note": "clipboard beside the refrigerator"},
]


# ---------------------------------------------------------------------------
# 6. Characters in the room
# ---------------------------------------------------------------------------
#: Who is placed, where, facing which way. The characters are Phase 8 exports;
#: they are referenced here so the environment is complete with people in it,
#: and so the Godot scene has spawn slots even before every export exists.
CHARACTER_PLACEMENT = [
    {"char": "PPS_CHAR_PHARMACIST", "behind": "counter", "at": (5.35, 4.55, 0.0),
     "yaw": 180, "role": "dispensing", "zone": "Z6"},
    {"char": "PPS_CHAR_PHARMACY_ASSISTANT", "behind": "counter", "at": (6.55, 4.55, 0.0),
     "yaw": 180, "role": "dispensing support", "zone": "Z6"},
    {"char": "PPS_CHAR_PATIENT_ADULT_F", "at": (5.30, 2.85, 0.0), "yaw": 0,
     "role": "at counter", "zone": "Z4"},
    {"char": "PPS_CHAR_PATIENT_ADULT_M", "at": (2.62, 1.90, 0.0), "yaw": 90,
     "role": "waiting", "zone": "Z2"},
    {"char": "PPS_CHAR_PATIENT_ELDERLY_M", "at": (2.05, 2.55, 0.0), "yaw": 135,
     "role": "waiting", "zone": "Z2"},
    {"char": "PPS_CHAR_PATIENT_YOUNG_F", "at": (8.30, 1.55, 0.0), "yaw": 270,
     "role": "browsing OTC", "zone": "Z3"},
    {"char": "PPS_CHAR_PATIENT_CHILD", "at": (2.60, 1.62, 0.0), "yaw": 90,
     "role": "waiting with adult", "zone": "Z2"},
    {"char": "PPS_CHAR_PATIENT_MOTHER_INFANT", "at": (1.55, 4.55, 0.0), "yaw": 90,
     "role": "consultation", "zone": "Z7"},
]

#: Player spawn candidates: open floor, ≥1.2 m clear, facing into the room.
SPAWN_POINTS = [
    {"id": "SP01", "name": "entrance", "at": (5.40, 1.35, 0.0), "yaw": 0,
     "note": "just inside the shopfront; the default start"},
    {"id": "SP02", "name": "counter queue", "at": (5.40, 2.60, 0.0), "yaw": 0,
     "note": "at the counter, for counter-only scenarios"},
    {"id": "SP03", "name": "behind counter", "at": (5.00, 4.65, 0.0), "yaw": 180,
     "note": "staff side, for dispensing scenarios"},
    {"id": "SP04", "name": "clinical room", "at": (2.20, 4.05, 0.0), "yaw": 0,
     "note": "inside the consultation room"},
]


# ---------------------------------------------------------------------------
# 7. Lighting (in-engine; values from plan_data.LIGHTING and the design bible)
# ---------------------------------------------------------------------------
#: Ceiling panel positions are derived from the zone table, not scattered: one
#: panel centred over each lit zone, at the ceiling dado height, plus two accents.
LIGHTS = [
    {"id": "L1", "type": "directional", "name": "sun", "at": (-2.0, -6.0, 5.5),
     "target": (5.0, 3.4, 0.6), "color_k": 5500, "energy": 1.6, "shadows": True,
     "note": "the ONLY real-time shadow caster"},
    {"id": "L2", "type": "omni", "name": "ceiling_public_west", "at": (2.6, 1.8, 3.05),
     "color_k": 5000, "energy": 300, "range": 6.5, "shadows": False},
    {"id": "L3", "type": "omni", "name": "ceiling_public_east", "at": (6.4, 1.8, 3.05),
     "color_k": 5000, "energy": 300, "range": 6.5, "shadows": False},
    {"id": "L4", "type": "omni", "name": "ceiling_dispensing", "at": (6.2, 4.65, 2.85),
     "color_k": 5200, "energy": 380, "range": 5.5, "shadows": False},
    {"id": "L5", "type": "omni", "name": "ceiling_dispensing_west", "at": (4.6, 4.65, 2.85),
     "color_k": 5200, "energy": 300, "range": 5.0, "shadows": False},
    {"id": "L6", "type": "spot", "name": "consult", "at": (1.95, 4.60, 2.95),
     "target": (1.95, 4.60, 0.0), "color_k": 4000, "energy": 230,
     "spot_angle": 55, "range": 4.6, "shadows": False},
    {"id": "L7", "type": "spot", "name": "clinical", "at": (2.75, 6.35, 2.95),
     "target": (2.75, 6.35, 0.0), "color_k": 4600, "energy": 210,
     "spot_angle": 50, "range": 4.2, "shadows": False},
    {"id": "L8", "type": "spot", "name": "otc_accent", "at": (8.55, 1.80, 2.95),
     "target": (8.55, 1.80, 0.0), "color_k": 5000, "energy": 200,
     "spot_angle": 60, "range": 4.4, "shadows": False},
    {"id": "L9", "type": "omni", "name": "staff_workspace", "at": (5.30, 6.10, 2.95),
     "color_k": 5000, "energy": 220, "range": 4.6, "shadows": False},
    {"id": "L10", "type": "omni", "name": "storage", "at": (9.00, 6.10, 2.95),
     "color_k": 5000, "energy": 180, "range": 4.0, "shadows": False},
]

#: Ambient/world. GL Compatibility has no SSAO or GI, so ambient is what stops
#: the ceiling shadows reading as black holes.
WORLD = {"ambient_color": (0.62, 0.66, 0.70), "ambient_energy": 0.85,
         "tonemap": "linear", "exposure": 1.25, "fog": False}


# ---------------------------------------------------------------------------
# 8. Navigation preparation
# ---------------------------------------------------------------------------
#: A navigation surface is a rectangle the agents may walk on. Obstacles are the
#: collision footprints of placed furniture, subtracted. Doorways are the only
#: places where two rectangles join.
NAV_REGIONS = [
    {"id": "NAV_PUBLIC", "x0": 0.230, "y0": 0.230, "x1": 9.770, "y1": 3.285,
     "note": "waiting, entrance and OTC display, up to partition P2"},
    {"id": "NAV_DISPENSING", "x0": 3.965, "y0": 3.400, "x1": 9.770, "y1": 5.200,
     "note": "counter staff side and the staff aisle"},
    {"id": "NAV_CLINICAL", "x0": 0.230, "y0": 3.400, "x1": 3.850, "y1": 6.885,
     "note": "consultation and measurement"},
    {"id": "NAV_REAR", "x0": 3.965, "y0": 5.200, "x1": 9.770, "y1": 6.885,
     "note": "staff workspace, workstation and storage"},
]

#: Links between nav regions: a doorway the nav mesh must not treat as a wall.
NAV_LINKS = [
    {"a": "NAV_PUBLIC", "b": "NAV_CLINICAL", "at": (3.05, 3.34), "width": 0.90,
     "kind": "swing door (D1)", "note": "0.90 m leaf; nav must open it"},
    {"a": "NAV_PUBLIC", "b": "NAV_DISPENSING", "at": (8.15, 3.40), "width": 0.90,
     "kind": "counter gate", "note": "C7 staff gate passage at X 7.70-8.60"},
    {"a": "NAV_DISPENSING", "b": "NAV_REAR", "at": (7.00, 5.20), "width": 3.00,
     "kind": "open", "note": "no partition: the aisle opens into the rear band"},
    {"a": "NAV_CLINICAL", "b": "NAV_REAR", "at": (3.91, 4.30), "width": 0.0,
     "kind": "none", "note": "P1 is solid: no link, agents must route via public"},
]

#: Agent radius assumed when baking. 0.30 m is a generous adult shoulder radius;
#: with 1.0 m minimum aisle it leaves 0.40 m of slack for a body.
NAV_AGENT_RADIUS = 0.30


# ---------------------------------------------------------------------------
# 9. Performance targets (TECHNICAL_ARCHITECTURE §7, ENVIRONMENT_PLAN §7)
# ---------------------------------------------------------------------------
BUDGET = {
    "visible_triangles": 150_000,
    "draw_calls": 40,
    "shadow_casters": 1,
    "materials": 40,
    "lights": 10,
}


# ---------------------------------------------------------------------------
# Helpers shared by the consumers
# ---------------------------------------------------------------------------
def furniture_spec_of(asset: str) -> dict:
    return FURNITURE_ASSETS[asset]


def shell_spec_of(asset: str) -> dict:
    return SHELL_ASSETS[asset]


def summary() -> dict:
    return {
        "architecture": len(ARCHITECTURE),
        "furniture": len(FURNITURE_INSTANCES),
        "props": sum(len(p["at"]) for p in PROPS),
        "stock_units": len(STOCKING),
        "characters": len(CHARACTER_PLACEMENT),
        "lights": len(LIGHTS),
        "zones": len(ZONES),
        "corridors": len(CORRIDORS),
        "interaction_points": len(INTERACTION_POINTS),
    }


if __name__ == "__main__":
    import json
    print(json.dumps(summary(), indent=2))
