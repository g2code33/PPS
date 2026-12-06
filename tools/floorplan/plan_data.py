"""PPS pharmacy floor plan — single source of truth.

Every coordinate in the architectural documentation is derived from this module.
The generator (generate_floorplan.py) validates the geometry and emits the SVG
floor plan and the coordinate tables, so the drawing, the tables and the prose
cannot drift apart.

DESIGN COORDINATE SYSTEM (DCS)
    X : 0.000 -> 10.000 m   pharmacy LENGTH, west to east
    Y : 0.000 ->  7.000 m   pharmacy WIDTH (depth), street frontage to rear
    Z : 0.000 ->  3.200 m   height, floor to ceiling

Origin (0,0,0) = south-west interior corner of the shell, at finished floor level.
South (Y = 0) is the glazed street frontage. All interior coordinates are positive,
which makes hand-authoring in Blender at 1:1 straightforward.

Engine conversion (see docs/technical/TECHNICAL_ARCHITECTURE.md):
    Godot X = DCS X - 5.000      (centred, -5.0 .. +5.0)
    Godot Y = DCS Z              (up)
    Godot Z = 3.500 - DCS Y      (south = +Z, north = -Z)
"""

# --- Shell -------------------------------------------------------------------

INTERIOR = {"x0": 0.000, "y0": 0.000, "x1": 10.000, "y1": 7.000}
CEILING_Z = 3.200
WALL_EXT = 0.230        # exterior wall thickness
WALL_PART = 0.115       # interior partition thickness
CEILING_SOFFIT_Z = 2.600  # bulkhead over counter + east shelving

# --- Key Y plan lines (metres from street frontage) --------------------------

Y_PUBLIC_DEPTH = 3.400      # counter front face / public zone limit
Y_COUNTER_BACK = 4.100      # staff side of counter
Y_STAFF_AISLE_BACK = 5.200  # rear fixtures begin
# Y 5.200 -> 7.000 = rear fixture band (1.800 m)

# --- Zones -------------------------------------------------------------------
# id, name, x0, y0, x1, y1, access
ZONES = [
    ("Z1", "Entrance threshold", 3.900, 0.000, 6.900, 0.230, "public"),
    ("Z2", "Customer waiting", 0.230, 0.230, 3.400, 3.280, "public"),
    ("Z3", "Medicine display (OTC)", 7.200, 0.230, 9.770, 3.280, "public"),
    ("Z4", "Entrance & public circulation", 3.400, 0.230, 7.200, 3.400, "public"),
    ("Z5", "Dispensing counter", 4.000, 3.400, 9.770, 4.100, "semi-public"),
    ("Z6", "Dispensing back area & staff aisle", 3.965, 4.100, 9.770, 5.200, "staff"),
    ("Z7", "Consultation & clinical room", 0.230, 3.400, 3.850, 7.000, "patient (private)"),
    ("Z8", "Pharmacist workstation", 6.600, 5.200, 8.300, 7.000, "staff"),
    ("Z9", "Storage & cold chain", 8.300, 5.200, 9.770, 7.000, "staff"),
    ("Z10", "Staff workspace (rear)", 3.965, 5.200, 6.600, 7.000, "staff"),
]

# --- Partitions --------------------------------------------------------------
# axis-aligned slabs: id, x0, y0, x1, y1, kind, openings
PARTITIONS = [
    # Clinical room: east wall separating it from the dispensing line
    ("P1", 3.850, 3.400, 3.965, 7.000, "solid", []),
    # Clinical room: south wall onto the public floor, with the room door
    ("P2", 0.230, 3.285, 3.965, 3.400, "solid", [(2.600, 3.500)]),  # door opening X range
]

# --- Wall openings (exterior) ------------------------------------------------
OPENINGS = [
    # Street frontage: glazed shopfront, south wall (Y = 0)
    {"id": "O1", "wall": "south", "x0": 3.900, "x1": 6.900, "z0": 0.000, "z1": 2.400,
     "kind": "glazed_frontage", "note": "3.0 m opening; 1.8 m door leaf + fixed glazing"},
    # Glazing panels either side of the entrance, public visibility
    {"id": "O2", "wall": "south", "x0": 0.600, "x1": 3.300, "z0": 0.900, "z1": 2.400,
     "kind": "window", "note": "shopfront window over waiting area"},
    # Rear service door, west end of the rear wall (staff workspace)
    {"id": "O3", "wall": "north", "x0": 3.980, "x1": 4.880, "z0": 0.000, "z1": 2.100,
     "kind": "service_door", "note": "rear goods/service door, 0.90 x 2.10 m"},
]

# --- Furniture, equipment and props -----------------------------------------
# Fields: id, asset_id, x0, y0, x1, y1, height, zone, collides, interactive, kind
FURNITURE = [
    # --- Z2 Customer waiting
    ("F01", "PPS_FURN_WAITING_BENCH", 0.300, 0.600, 0.830, 2.500, 0.85, "Z2", True, True, "bench"),
    ("F02", "PPS_FURN_WAITING_CHAIR", 1.600, 0.400, 2.120, 0.900, 0.85, "Z2", True, True, "chair"),
    ("F03", "PPS_FURN_WAITING_CHAIR", 1.600, 1.300, 2.120, 1.800, 0.85, "Z2", True, True, "chair"),
    ("F04", "PPS_FURN_WAITING_CHAIR", 1.600, 2.200, 2.120, 2.700, 0.85, "Z2", True, True, "chair"),
    # --- Z3 Medicine display
    ("F05", "PPS_FURN_MEDICINE_SHELF", 7.400, 0.700, 8.300, 2.300, 1.50, "Z3", True, True, "gondola"),
    ("F06", "PPS_FURN_SHELF_WALL", 9.420, 0.700, 9.770, 2.900, 1.80, "Z3", True, True, "wall_shelf"),
    # --- Z5 Dispensing counter (public face at Y = 3.400)
    ("F07", "PPS_FURN_DISPENSING_COUNTER", 4.000, 3.400, 7.700, 4.100, 1.05, "Z5", True, True, "counter"),
    ("F08", "PPS_FURN_COUNTER_END_RETURN", 8.600, 3.400, 9.770, 4.100, 1.05, "Z5", True, True, "counter"),
    # --- Z7 Clinical room: consultation half (Y 3.400-5.200)
    ("F09", "PPS_FURN_CONSULT_DESK", 0.400, 4.300, 1.400, 5.000, 0.75, "Z7", True, True, "desk"),
    ("F10", "PPS_FURN_CONSULT_CHAIR", 0.500, 5.080, 1.000, 5.620, 0.90, "Z7", True, True, "chair"),
    ("F11", "PPS_FURN_CONSULT_CHAIR", 0.500, 3.560, 1.000, 4.100, 0.90, "Z7", True, True, "chair"),
    # --- Z7 Clinical room: measurement half (Y 5.200-7.000)
    ("F12", "PPS_EQUIP_WEIGHING_SCALE", 3.100, 5.500, 3.600, 6.100, 0.12, "Z7", True, True, "equipment"),
    ("F13", "PPS_EQUIP_STADIOMETER", 3.300, 6.900, 3.400, 7.000, 2.05, "Z7", True, True, "equipment"),
    ("F14", "PPS_FURN_MEASURE_TABLE", 2.200, 6.300, 3.050, 6.850, 0.75, "Z7", True, True, "table"),
    ("F15", "PPS_EQUIP_BP_MONITOR", 2.500, 6.350, 2.800, 6.750, 0.30, "Z7", True, True, "equipment"),
    ("F24", "PPS_FURN_MEASURE_CHAIR", 2.300, 5.600, 2.800, 6.100, 0.90, "Z7", True, True, "chair"),
    # --- Z10 Staff workspace (X 3.965-6.600): rear door at X 3.98-4.88 kept clear
    ("F16", "PPS_FURN_PREP_BENCH", 5.100, 6.400, 6.550, 7.000, 0.90, "Z10", True, True, "bench"),
    ("F17", "PPS_PROP_SINK", 5.150, 6.450, 5.750, 7.000, 0.90, "Z10", True, True, "sink"),
    ("F18", "PPS_FURN_STAFF_LOCKER", 6.000, 5.250, 6.550, 5.900, 1.80, "Z10", True, True, "cabinet"),
    # --- Z8 Pharmacist workstation (X 6.600-8.300): desk on the rear wall
    ("F19", "PPS_FURN_WORKSTATION_DESK", 6.700, 6.350, 8.200, 7.000, 0.75, "Z8", True, True, "desk"),
    ("F20", "PPS_EQUIP_MONITOR", 7.100, 6.550, 7.700, 6.750, 0.45, "Z8", True, True, "equipment"),
    ("F21", "PPS_FURN_OFFICE_CHAIR", 7.050, 5.700, 7.650, 6.300, 1.00, "Z8", True, True, "chair"),
    # --- Z9 Storage & cold chain (X 8.300-9.770)
    ("F22", "PPS_FURN_STORAGE_SHELF", 9.270, 5.350, 9.770, 6.550, 1.95, "Z9", True, True, "wall_shelf"),
    ("F23", "PPS_EQUIP_REFRIGERATOR", 8.450, 6.300, 9.100, 7.000, 1.70, "Z9", True, True, "fridge"),
]

# --- Circulation corridors that must stay clear ------------------------------
# id, name, x0, y0, x1, y1, minimum width (m)
CORRIDORS = [
    # id, name, x0, y0, x1, y1, min width (perpendicular to travel), travel axis
    ("C1", "Entrance spine (public)", 3.900, 0.000, 6.900, 3.400, 3.000, "y"),
    ("C2", "Waiting area approach", 2.120, 0.400, 3.600, 3.400, 1.480, "y"),
    ("C3", "OTC browse aisle", 8.300, 0.700, 9.420, 2.900, 1.120, "y"),
    ("C4", "Counter approach queue", 4.000, 2.400, 7.700, 3.400, 1.000, "x"),
    ("C5", "Clinical room door approach", 2.600, 2.300, 3.500, 3.400, 0.900, "y"),
    ("C6", "Staff circulation aisle", 3.965, 4.100, 9.770, 5.200, 1.100, "x"),
    ("C7", "Staff gate passage", 7.700, 3.400, 8.600, 4.100, 0.900, "y"),
    ("C8", "Clinical room clear floor", 1.450, 3.450, 3.790, 5.150, 1.500, "both"),
    ("C9", "Rear service door approach", 3.980, 5.200, 4.880, 7.000, 0.900, "y"),
]

# --- Interaction points ------------------------------------------------------
# id, asset_id, x, y, z, interaction, approach_dir, radius, gameplay_dependency
INTERACTION_POINTS = [
    ("IP01", "PPS_ENV_DOOR_ENTRANCE", 5.400, 0.100, 1.050, "open_door", "south", 1.20,
     "WF-01 patient arrival / player egress"),
    ("IP02", "PPS_FURN_DISPENSING_COUNTER", 5.200, 3.400, 1.050, "serve_counter", "south", 1.40,
     "WF-02 greeting, WF-03 complaint, WF-10 dispensing handover"),
    ("IP03", "PPS_FURN_DISPENSING_COUNTER", 4.100, 3.400, 1.050, "receive_prescription", "south", 1.20,
     "WF-04 prescription intake"),
    ("IP04", "PPS_EQUIP_LABEL_PRINTER", 7.300, 4.100, 1.050, "print_label", "north", 1.20,
     "WF-10 dispensing / labelling"),
    ("IP05", "PPS_EQUIP_PHONE", 8.000, 6.350, 0.750, "call_prescriber", "south", 1.00,
     "WF-07 escalation to prescriber"),
    ("IP06", "PPS_EQUIP_MONITOR", 7.400, 6.550, 0.750, "use_computer", "south", 1.20,
     "WF-12 documentation, medicine lookup"),
    ("IP07", "PPS_FURN_MEDICINE_SHELF", 7.850, 1.500, 1.200, "select_medicine", "west", 1.20,
     "WF-08 medicine selection from OTC shelf"),
    ("IP08", "PPS_FURN_SHELF_WALL", 9.420, 1.800, 1.200, "select_medicine", "west", 1.20,
     "WF-08 medicine selection from wall shelf"),
    ("IP09", "PPS_FURN_STORAGE_SHELF", 9.270, 5.950, 1.200, "select_medicine", "west", 1.00,
     "WF-08 backstock retrieval (staff only)"),
    ("IP10", "PPS_EQUIP_REFRIGERATOR", 8.775, 6.300, 1.100, "open_fridge", "south", 1.20,
     "WF-08 cold-chain products (staff only)"),
    ("IP11", "PPS_FURN_CONSULT_DESK", 1.400, 4.650, 0.750, "consult_patient", "east", 1.40,
     "WF-04 history, WF-11 counselling"),
    ("IP12", "PPS_EQUIP_BP_MONITOR", 2.650, 6.350, 0.750, "measure_bp", "south", 1.20,
     "WF-05 clinical assessment"),
    ("IP13", "PPS_EQUIP_WEIGHING_SCALE", 3.350, 5.800, 0.120, "measure_weight", "west", 1.20,
     "WF-05 clinical assessment / paediatric dosing"),
    ("IP14", "PPS_EQUIP_STADIOMETER", 3.350, 6.900, 1.500, "measure_height", "north", 1.00,
     "WF-05 clinical assessment"),
    ("IP15", "PPS_FURN_WAITING_BENCH", 0.830, 1.550, 0.500, "talk_to_waiting_patient", "east", 1.20,
     "WF-01 patient arrival while queued"),
    ("IP16", "PPS_PROP_POSTER_FRAME", 0.230, 1.900, 1.600, "read_poster", "east", 1.00,
     "guided learning / health promotion"),
    ("IP17", "PPS_ENV_DOOR_STAFF", 4.430, 7.000, 1.050, "open_staff_door", "south", 1.20,
     "staff access / stock delivery"),
    ("IP18", "PPS_PROP_SINK", 5.450, 6.450, 0.900, "wash_hands", "south", 1.00,
     "dispensing hygiene procedure"),
]

# --- Material and lighting schedule (summary; full detail in the blueprint) ---
LIGHTING = [
    ("L1", "DirectionalLight3D", "sun through south glazing", "warm 5500 K", True),
    ("L2", "OmniLight3D", "public ceiling panel 1", "neutral 5000 K", False),
    ("L3", "OmniLight3D", "public ceiling panel 2", "neutral 5000 K", False),
    ("L4", "OmniLight3D", "dispensing ceiling panel", "bright 5200 K, higher energy", False),
    ("L5", "SpotLight3D", "clinical room", "warm 4000 K", False),
    ("L6", "SpotLight3D", "OTC display accent", "neutral 5000 K", False),
    ("L7", "Emissive", "refrigerator interior", "cool white", False),
    ("L8", "Emissive", "monitor screens", "dim 0.6", False),
]
