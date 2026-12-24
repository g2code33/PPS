#!/usr/bin/env python3
"""Build the isolated J & J Stage 2 Godot greybox from the Stage 1B source.

Only writes the candidate environment and candidate host scenes. Production
builders/scenes and the authoritative Stage 1B plan are read-only inputs.
"""
from __future__ import annotations
from pathlib import Path
import math
import re
import json
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import jj_pharmacy_plan as P  # noqa: E402
ROOT = HERE.parents[1]
OUT = ROOT / "scenes/candidates"
OUT.mkdir(parents=True, exist_ok=True)
ENV_OUT = OUT / "jj_pharmacy_stage2_environment.tscn"
HOST_OUT = OUT / "jj_pharmacy_stage2_greybox.tscn"

# Stage 1B DCS (X west-east, Y street-rear, Z up) -> Godot (X,Y-up,Z).
def world(x: float, dcs_y: float, z: float = 0.0) -> tuple[float,float,float]:
    return (x - 9.0, z, 7.0 - dcs_y)

def f(v: float) -> str:
    return f"{v:.4f}".rstrip("0").rstrip(".") or "0"

def safe(s: str) -> str:
    return re.sub(r"[^A-Za-z0-9_]", "_", s)

def vec(v) -> str:
    return "Vector3(%s, %s, %s)" % tuple(f(float(x)) for x in v)

materials = {
    "Wall": ("#e9e8e0", 0.92),
    "Partition": ("#d9ded8", 0.92),
    "Floor": ("#c8c9c2", 0.9),
    "Ceiling": ("#f2f1e9", 0.95),
    "Glass": ("#9bbdc0a8", 0.24),
    "Frame": ("#47545a", 0.78),
    "Green": ("#2b7158", 0.72),
    "GreenLight": ("#8bb99a", 0.78),
    "Yellow": ("#d5ae43", 0.8),
    "Counter": ("#b8a077", 0.82),
    "Wood": ("#c1ab7e", 0.82),
    "Shelf": ("#b8c5bf", 0.82),
    "Metal": ("#9da8a7", 0.65),
    "Clinical": ("#b3cbc2", 0.7),
    "Private": ("#d3c8dd", 0.78),
    "Staff": ("#b9c7ce", 0.8),
    "Cold": ("#91c6d3", 0.42),
    "Dark": ("#30423d", 0.92),
    "Apron": ("#aeafa8", 0.95),
    "ZoneRetail": ("#b9d1bf", 0.93),
    "ZoneService": ("#d2c49d", 0.93),
    "ZonePrivate": ("#d5c8dc", 0.93),
    "ZoneStaff": ("#bdcbd1", 0.93),
}

resources: list[str] = []
node_chunks: list[str] = []
resource_index = 0

def add_box(name: str, center, size, mat="Wall", collision=True, parent=".",
            groups=None, meta=None):
    """Emit one shared-material box visual, and optional matching world collider."""
    global resource_index
    n = safe(name)
    mesh_id, shape_id = f"Mesh_{resource_index}", f"Shape_{resource_index}"
    resource_index += 1
    resources.append(f'[sub_resource type="BoxMesh" id="{mesh_id}"]\nsize = {vec(size)}\nmaterial = SubResource("Mat_{mat}")')
    if collision:
        resources.append(f'[sub_resource type="BoxShape3D" id="{shape_id}"]\nsize = {vec(size)}')
    pos = vec(center)
    g = f' groups={groups}' if groups else ""
    chunk = [f'[node name="{n}" type="StaticBody3D" parent="{parent}"{g}]',
             f'position = {pos}', 'collision_layer = 1', 'collision_mask = 0']
    if meta:
        for key, value in meta.items():
            chunk.append(f'metadata/{key} = {value}')
    chunk += [f'[node name="Visual" type="MeshInstance3D" parent="{parent}/{n}"]',
              f'mesh = SubResource("{mesh_id}")']
    if collision:
        chunk += [f'[node name="CollisionShape3D" type="CollisionShape3D" parent="{parent}/{n}"]',
                  f'shape = SubResource("{shape_id}")']
    node_chunks.append("\n".join(chunk))
    return n

def box_at_dcs(name, rect, height, mat, collision=True, y_bottom=0.0, parent=".", groups=None, meta=None):
    x0,y0,x1,y1 = rect
    return add_box(name, world((x0+x1)/2, (y0+y1)/2, y_bottom+height/2),
                   (x1-x0, height, y1-y0), mat, collision, parent, groups=groups, meta=meta)

def wall_x(name, xa, xb, y_dcs, thickness, height, mat="Partition", collision=True):
    return box_at_dcs(name, (xa,y_dcs-thickness/2,xb,y_dcs+thickness/2), height, mat, collision)

def wall_y(name, x_dcs, ya, yb, thickness, height, mat="Partition", collision=True):
    return box_at_dcs(name, (x_dcs-thickness/2,ya,x_dcs+thickness/2,yb), height, mat, collision)

def add_label(name: str, text: str, position, size=0.18, color=0):
    n = safe(name)
    node_chunks.append("\n".join([
        f'[node name="{n}" type="Label3D" parent="."]', f'position = {vec(position)}',
        f'text = {json.dumps(text)}', f'font_size = {int(size*180)}', 'outline_size = 6',
        'pixel_size = 0.004', 'modulate = Color(0.16, 0.25, 0.21, 1)', ''])
    )

# Material resources are shared by every generated mesh.
for name, (color, roughness) in materials.items():
    raw = color.lstrip("#")
    channels = [int(raw[i:i+2], 16) / 255.0 for i in (0,2,4)]
    alpha = int(raw[6:8], 16) / 255.0 if len(raw) == 8 else 1.0
    gd_color = "Color(%s, %s, %s, %s)" % tuple(f"{v:.4f}" for v in (*channels, alpha))
    transparent = "\ntransparency = 1" if alpha < 0.999 else ""
    resources.append(f'[sub_resource type="StandardMaterial3D" id="Mat_{name}"]\nalbedo_color = {gd_color}\nroughness = {roughness}{transparent}')

# Shell and slab: DCS interior limits remain 0..18 by 0..14; wall thickness is external.
add_box("FloorSlab_18x14", (0,-0.10,0), (18.0,0.20,14.0), "Floor", True,
        groups='["jj_architecture", "jj_walkable"]', meta={"plan_id": '"FLOOR_18X14"'})
add_box("CeilingSlab", (0,4.10,0), (18.46,0.20,14.46), "Ceiling", False,
        groups='["jj_architecture", "jj_ceiling"]')
add_box("ExteriorApron", (0,-0.12,8.60), (18.46,0.16,3.30), "Apron", True,
        groups='["jj_exterior", "jj_walkable"]')
# West and east perimeter walls.
wall_y("WestExteriorWall", -P.WALL_EXT_M/2, -P.WALL_EXT_M/2, 14.0+P.WALL_EXT_M/2, P.WALL_EXT_M, 4.0, "Wall")
wall_y("EastExteriorWall", 18.0+P.WALL_EXT_M/2, -P.WALL_EXT_M/2, 14.0+P.WALL_EXT_M/2, P.WALL_EXT_M, 4.0, "Wall")
# Street frontage, split around the documented shopfront glazing and D01 opening.
for i,(a,b) in enumerate([(-P.WALL_EXT_M/2,.8),(6.8,7.5),(10.5,11.2),(17.2,18.0+P.WALL_EXT_M/2)]):
    wall_x(f"SouthFacadeSolid_{i}", a,b,-P.WALL_EXT_M/2,P.WALL_EXT_M,4.0,"Wall")
# Shopfront glazing O01/O02, including collision so glass is not a fake walk-through exit.
for oid,a,b in [("O01",.8,6.8),("O02",11.2,17.2)]:
    add_box(f"{oid}_Glazing", world((a+b)/2,-P.WALL_EXT_M/2,1.48), (b-a,2.72,.08), "Glass", True,
            groups='["jj_opening", "jj_glazing"]', meta={"opening_id": f'"{oid}"'})
    for x in [a,b]:
        add_box(f"{oid}_Mullion_{f(x)}", world(x,-P.WALL_EXT_M/2,1.48), (.055,2.72,.14), "Frame", False)
    add_box(f"{oid}_Sill", world((a+b)/2,-P.WALL_EXT_M/2,.08), (b-a,.16,.22), "Frame", False)
    add_box(f"{oid}_Head", world((a+b)/2,-P.WALL_EXT_M/2,2.77), (b-a,.14,.22), "Frame", False)
# D01: 3.0 m nominal opening, 1.8 m central active opening. Leave open for the walkthrough.
for x in [7.5,10.5,8.1,9.9]:
    add_box(f"D01_Jamb_{f(x)}", world(x,-P.WALL_EXT_M/2,1.35), (.08,2.70,.20), "Frame", False)
add_box("D01_Head", world(9.0,-P.WALL_EXT_M/2,2.74), (3.0,.12,.20), "Frame", False)
add_box("D01_OpenLeaf_LeftPocket", world(7.83,-P.WALL_EXT_M/2,1.35), (.50,2.55,.045), "Glass", False,
        groups='["jj_door_leaf", "jj_opening"]')
add_box("D01_OpenLeaf_RightPocket", world(10.17,-P.WALL_EXT_M/2,1.35), (.50,2.55,.045), "Glass", False,
        groups='["jj_door_leaf", "jj_opening"]')
# Rear wall and D02 opening.
for i,(a,b) in enumerate([(-P.WALL_EXT_M/2,15.7),(16.9,18.0+P.WALL_EXT_M/2)]):
    wall_x(f"NorthRearWall_{i}", a,b,14.0+P.WALL_EXT_M/2,P.WALL_EXT_M,4.0,"Wall")
for x in [15.7,16.9]:
    add_box(f"D02_Jamb_{f(x)}", world(x,14.0+P.WALL_EXT_M/2,1.05), (.12,2.1,.20), "Frame", False)
add_box("D02_Lintel", world(16.3,14.0+P.WALL_EXT_M/2,2.16), (1.2,.12,.20), "Frame", False)
add_box("D02_LeafParkedOpen", world(15.74,14.0+P.WALL_EXT_M/2,1.05), (.055,2.02,.08), "Metal", False,
        groups='["jj_door_leaf", "jj_opening"]')

# Counselling partition conflict C-01: close the missing retail-side edge, keep D03 in east wall.
wall_y("CounsellingEast_D03_Lower", 4.8,8.25,9.0,P.PARTITION_M,3.0)
wall_y("CounsellingEast_D03_Upper", 4.8,10.2,13.75,P.PARTITION_M,3.0)
wall_x("CounsellingSouth_ProvisionalClosure", .25,4.8,8.25,P.PARTITION_M,3.0,"Private")
# D03 opening: real wall gap, labelled provisional sliding opening.
for y in [9.0,10.2]:
    add_box(f"D03_Jamb_{f(y)}", world(4.8,y,1.05), (.16,2.1,.12), "Frame", False,
            groups='["jj_opening", "jj_opening_D03"]')
add_box("D03_Lintel", world(4.8,9.6,2.14), (.16,.12,1.36), "Frame", False)
add_box("D03_SlidingLeafParkedOpen", world(4.8,10.82,1.05), (.055,2.02,.82), "Private", False,
        groups='["jj_door_leaf", "jj_opening"]')
# Stockroom west boundary and D04 gap.
wall_y("StockroomWest_D04_Lower",15.2,8.25,9.15,P.PARTITION_M,3.0)
wall_y("StockroomWest_D04_Upper",15.2,10.35,13.75,P.PARTITION_M,3.0)
for y in [9.15,10.35]:
    add_box(f"D04_Jamb_{f(y)}", world(15.2,y,1.05), (.16,2.1,.12), "Frame", False,
            groups='["jj_opening", "jj_opening_D04"]')
add_box("D04_Lintel", world(15.2,9.75,2.14), (.16,.12,1.36), "Frame", False)
add_box("D04_SlidingLeafParkedOpen", world(15.2,8.00,1.05), (.055,2.02,.82), "Staff", False,
        groups='["jj_door_leaf", "jj_opening"]')
# Z06/washroom divisions from the source SVG's partition runs.
for i,(a,b) in enumerate([(4.8,5.55),(6.55,15.2)]):
    wall_x(f"StaffAmenitySouth_{i}",a,b,11.2,P.PARTITION_M,3.0,"Staff")
wall_y("StaffAmenityWest",4.8,11.2,13.75,P.PARTITION_M,3.0,"Staff")
wall_y("WashroomEast_Lower",6.55,11.2,12.0,P.PARTITION_M,3.0,"Staff")
wall_y("WashroomEast_Upper",6.55,12.5,13.75,P.PARTITION_M,3.0,"Staff")
wall_y("WashroomInteriorDivider",5.0,11.2,13.75,P.PARTITION_M,3.0,"Staff")
wall_y("StaffOfficeDivider",7.0,11.2,13.75,P.PARTITION_M,3.0,"Staff")
# D05 provisional washroom door opening in the south partition.
for x in [5.55,6.55]:
    add_box(f"D05_Jamb_{f(x)}", world(x,11.2,1.05), (.13,2.1,.14), "Frame", False)
add_box("D05_Lintel", world(6.05,11.2,2.14), (1.0,.12,.14), "Frame", False)
add_box("D05_LeafParkedOpen", world(5.54,11.2,1.05), (.06,2.02,.70), "Staff", False,
        groups='["jj_door_leaf", "jj_opening"]')

# Source-derived floor zoning: subdued, flush, visually distinguishable finishes.
zone_mat = {"public":"ZoneRetail","staff":"ZoneStaff","private_patient":"ZonePrivate"}
for z in P.ZONES:
    x0,y0,x1,y1 = z["box"]
    add_box(f"Floor_{z['id']}_{safe(z['name'])}", world((x0+x1)/2,(y0+y1)/2,.006),
            (x1-x0,.012,y1-y0), zone_mat.get(z["access"],"ZoneService"), False,
            groups='["jj_zone_floor", "jj_zone_'+z["id"]+'"]', meta={"zone_id": f'"{z["id"]}"'})

# Four plan-authoritative central gondolas; open two-sided shelf slats and a solid navigation hull.
for fixture in P.FURNITURE:
    fid, name = fixture["id"], fixture["name"]
    x0,y0,x1,y1 = fixture["box"]
    h = float(fixture["h"])
    mat = "Shelf"
    if fid in ("F07",): mat = "Yellow"
    elif fid in ("F08","F09","F10"): mat = "Yellow"
    elif fid == "F11": mat = "Counter"
    elif fixture["access"] in ("staff","restricted_staff"): mat = "Staff"
    elif fid in ("F17","F18","F19","F20"): mat = "Private"
    elif fid == "F23": mat = "Cold"
    elif fixture["cat"] == "sink": mat = "Clinical"
    meta={"fixture_id": f'"{fid}"', "access_class": f'"{fixture["access"]}"'}
    # DCS exception C-01: shorten F11 west end from x=5.15 to x=5.75, recorded in audit.
    if fid == "F11":
        x0 = 5.75
        # Four counter bays in two runs; the 1.2 m D06 gap is kept physically clear.
        runs = [(x0,9.25),(10.45,x1)]
        for ri,(a,b) in enumerate(runs):
            box_at_dcs(f"F11_ServiceCounter_Run{ri+1}",(a,y0,b,y1),h,"Counter",True,
                       groups='["jj_fixture", "jj_fixture_F11", "jj_service_boundary"]', meta=meta)
        for bay_x in [6.6,8.4,11.55,13.75]:
            # Low yellow-green dividers mark nominal handover bays, not a final casework design.
            add_box(f"F11_BayMarker_{f(bay_x)}", world(bay_x,8.825,h-.06), (.025,.05,.58), "Yellow", False,
                    groups='["jj_fixture_detail", "jj_fixture_F11"]')
        continue
    # Collidable footprint hull represents the planned accessible envelope.
    box_at_dcs(f"COL_{fid}_{safe(name)}", fixture["box"], h, mat, fid != "F16",
               groups='["jj_fixture", "jj_fixture_'+fid+'"]', meta=meta)
    # More open shelf presentation for the four major browsing gondolas.
    if fid in ("F03","F04","F05","F06"):
        cx=(x0+x1)/2; length=y1-y0; width=x1-x0
        # Compact toe plinth and three shelf levels on both long faces.
        box_at_dcs(f"{fid}_ToePlinth",(x0,y0,x1,y1),.14,"GreenLight",False,y_bottom=0.03,
                   groups='["jj_fixture_detail", "jj_fixture_'+fid+'"]')
        for level,zheight in enumerate((.42,.78,1.14),1):
            for side in ("WestFace","EastFace"):
                add_box(f"{fid}_Shelf_{level}_{side}",world(cx,(y0+y1)/2,zheight),
                        (width,.045,length),"Shelf",False,
                        groups='["jj_fixture_detail", "jj_fixture_'+fid+'"]')
        for px in [x0+.08,x1-.08]:
            for py in [y0+.08,y1-.08]:
                add_box(f"{fid}_EndSupport_{f(px)}_{f(py)}",world(px,py,h/2),(.045,h,.045),"Green",False)
    # Perimeter shelf face ledges: simple bays preserve visibility through the display.
    if fid in ("F01","F02"):
        for level in range(1,8):
            add_box(f"{fid}_Ledge_{level}",world((x0+x1)/2,(y0+y1)/2,level*.25),
                    (x1-x0,.035,y1-y0),"Shelf",False,
                    groups='["jj_fixture_detail", "jj_fixture_'+fid+'"]')
    # The preparation sink is integrated on top of F15 per the plan; its collision is
    # intentionally omitted because F15 already supplies the planned footprint hull.
    if fid == "F16":
        box_at_dcs("F16_IntegratedPreparationSink",fixture["box"],.07,"Cold",False,
                   y_bottom=.90,groups='["jj_fixture_detail", "jj_fixture_F16"]')

# D06 is the source-defined 1.20 m staff portal through the split counter.
d06 = next(o for o in P.OPENINGS if o["id"] == "D06")
a,b = d06["span"]
for x in (a,b):
    add_box(f"D06_PortalPost_{f(x)}",world(x,9.15,1.05),(.07,2.1,.12),"Frame",False,
            groups='["jj_opening", "jj_opening_D06"]')
# Sliding gate: an actual moving, collidable leaf. It moves north into staff space when authorized.
resources.append('[sub_resource type="BoxMesh" id="D06Mesh"]\nsize = Vector3(1.16, 2.02, 0.065)\nmaterial = SubResource("Mat_Green")')
resources.append('[sub_resource type="BoxShape3D" id="D06Shape"]\nsize = Vector3(1.16, 2.02, 0.065)')
resources.append('[sub_resource type="BoxShape3D" id="D06SensorShape"]\nsize = Vector3(1.5, 2.2, 1.4)')
node_chunks.append("\n".join([
    '[node name="D06_StaffAccessGate" type="Node3D" parent="." groups=["jj_opening", "jj_opening_D06"]]',
    f'position = {vec(world((a+b)/2,9.15,1.05))}',
    'script = ExtResource("AccessGate")',
    'interaction_id = "D06"', 'display_name = "staff access gate"',
    'description = "Provisional controlled access to staff dispensing."',
    'interact_range = 2.0', 'aim_cone_deg = 50.0', 'motion = "slide"',
    'slide_offset = Vector3(0, 0, -1.25)', 'leaf_path = NodePath("GateLeaf")',
    'swing_seconds = 0.45', 'start_open = false', 'locked = false',
    '[node name="GateLeaf" type="Node3D" parent="D06_StaffAccessGate"]',
    '[node name="Visual" type="MeshInstance3D" parent="D06_StaffAccessGate/GateLeaf"]',
    'mesh = SubResource("D06Mesh")',
    '[node name="GateCollision" type="StaticBody3D" parent="D06_StaffAccessGate/GateLeaf"]',
    'collision_layer = 1', 'collision_mask = 0',
    '[node name="Shape" type="CollisionShape3D" parent="D06_StaffAccessGate/GateLeaf/GateCollision"]',
    'shape = SubResource("D06Shape")',
    '[node name="InteractArea" type="Area3D" parent="D06_StaffAccessGate"]',
    'collision_layer = 4', 'collision_mask = 0',
    '[node name="Shape" type="CollisionShape3D" parent="D06_StaffAccessGate/InteractArea"]',
    'shape = SubResource("D06SensorShape")',
]))

# Prescription department redesign: a staff-side one-way sequence behind the public
# counter. The stations are deliberately separate from the plan fixtures so the
# Stage 1B geometry remains authoritative while the operational flow becomes playable.
station_specs = [
    ("RX_INTAKE", "Prescription intake", 6.55, 10.92, 0, "Receive and read the prescription before touching stock."),
    ("RX_ASSESS", "Clinical and legal checks", 8.35, 10.92, 1, "Record patient information, validity and safety findings."),
    ("RX_PICK", "Pick and prepare", 10.55, 10.92, 2, "Select stock, confirm quantity and prepare the label."),
    ("RX_VERIFY", "Pharmacist final check", 12.25, 10.92, 3, "Check product, label and directions before handover."),
    ("RX_HANDOVER", "Prescription handover", 13.95, 8.02, 4, "Counsel the patient and hand over only after final check."),
]
resources += [
    '[sub_resource type="BoxMesh" id="RxStationMesh"]\nsize = Vector3(1.25, 0.12, 0.55)\nmaterial = SubResource("Mat_GreenLight")',
    '[sub_resource type="BoxShape3D" id="RxStationShape"]\nsize = Vector3(1.35, 1.35, 0.75)',
]
for station_id, display, x, y, seq, hint in station_specs:
    pos = world(x, y, 0.96)
    node_chunks.append("\n".join([
        f'[node name="{station_id}" type="Node3D" parent="." groups=["jj_prescription_station"]]',
        f'position = {vec(pos)}',
        'script = ExtResource("PrescriptionStation")',
        f'interaction_id = "{station_id}"',
        f'display_name = "{display}"',
        f'station_id = "{station_id}"',
        f'sequence_index = {seq}',
        f'station_hint = {json.dumps(hint)}',
        '[node name="WorkSurface" type="MeshInstance3D" parent="%s"]' % station_id,
        'mesh = SubResource("RxStationMesh")',
        'position = Vector3(0, 0.12, 0)',
        '[node name="InteractArea" type="Area3D" parent="%s"]' % station_id,
        'collision_layer = 4',
        'collision_mask = 0',
        '[node name="Shape" type="CollisionShape3D" parent="%s/InteractArea"]' % station_id,
        'shape = SubResource("RxStationShape")',
    ]))
    add_label("Label_" + station_id, "%d  %s" % (seq + 1, display.upper()), (pos[0], 1.32, pos[2]), .075)

# Explicit opening identity nodes let validators reference plan IDs independently
# of the physical frame/gap implementation.
for opening in P.OPENINGS:
    oid = opening["id"]
    node_chunks.append(
        f'[node name="OPENING_{oid}" type="Marker3D" parent="." groups=["jj_opening", "jj_opening_{oid}"]]\n'
        f'metadata/opening_id = "{oid}"'
    )

# Zone identifiers and pharmacy identity (candidate greybox only).
label_specs = [
    ("SignBrand","J & J  /  PHARMACY",(0,3.15,7.22),.22),
    ("SignRetail","RETAIL  ·  OTC",(0,3.0,1.0),.14),
    ("SignQueue","PRESCRIPTION SERVICE",(0,2.4,-1.6),.12),
    ("SignDispensary","STAFF DISPENSING",(0,3.0,-2.7),.12),
    ("SignCounselling","PRIVATE COUNSELLING",(-6.2,2.8,-2.6),.11),
    ("SignStock","STOCKROOM",(7.5,2.7,-5.4),.11),
    ("SignCold","COLD CHAIN",(7.4,2.4,-2.4),.10),
    ("SignRestricted","PROVISIONAL STAFF-ONLY BOUNDARY",(.35,2.25,-2.65),.075),
]
for name,text,pos,size in label_specs:
    add_label(name,text,pos,size)

# Light and background: one non-shadow directional light plus broad ambient fill.
resources += [
    '[sub_resource type="Environment" id="IndoorEnvironment"]\nbackground_mode = 1\nbackground_color = Color(0.72, 0.79, 0.78, 1)\nambient_light_source = 2\nambient_light_color = Color(0.78, 0.83, 0.80, 1)\nambient_light_energy = 0.85\nreflected_light_source = 1',
]
header = [
    '[gd_scene load_steps=1 format=3]',
    '[ext_resource type="Script" path="res://scripts/candidates/jj_pharmacy_access_gate.gd" id="AccessGate"]',
    '[ext_resource type="Script" path="res://scripts/candidates/jj_prescription_station.gd" id="PrescriptionStation"]',
]
base_nodes = [
    '[node name="JJPharmacyStage2Environment" type="Node3D" groups=["jj_stage2_candidate"]]',
    'metadata/source_plan = "res://tools/architecture/jj_pharmacy_plan.py"',
    'metadata/plan_conversion = "Godot=(DCS X-9, DCS Z, 7-DCS Y)"',
    'metadata/interior_width_m = 18.0',
    'metadata/interior_depth_m = 14.0',
    'metadata/clear_height_m = 4.0',
    '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]',
    'environment = SubResource("IndoorEnvironment")',
    '[node name="SunFill" type="DirectionalLight3D" parent="."]',
    'rotation = Vector3(-0.8727, -0.5236, 0)',
    'light_color = Color(1, 0.96, 0.87, 1)', 'light_energy = 0.72', 'shadow_enabled = false',
    '[node name="InteriorAreaLights" type="Node3D" parent="."]',
]
# Use simple emissive-free rectangular light fixtures, as mesh-only ceiling markers.
for i,(x,dcs_y) in enumerate([(3,3),(9,3),(15,3),(3,7.7),(9,7.7),(15,7.7),(3,10.8),(9,10.8),(15,10.8),(9,13)]):
    add_box(f"CeilingLightMarker_{i:02d}",world(x,dcs_y,3.97),(1.15,.025,.32),"Ceiling",False,parent="InteriorAreaLights")
# Put the ceiling under a named parent so F8 can reveal it without hiding the whole scene.
# The actual ceiling is grouped by the scene root; Director finds it directly.

# Path/fixture audit: all fixture IDs are represented as named scene nodes/groups.
# Spawn markers follow existing PPS conventions; tests and player tools can locate them.
for sid,(x,y) in {
    "entrance":(9.0,1.4), "welcome_approach":(3.0,1.55),
    "retail_west":(4.85,4.4), "retail_centre":(9.0,4.4), "retail_east":(13.2,4.4),
    "counter_public":(9.0,7.9), "counselling_door":(5.3,9.6),
    "counselling_inside":(4.2,9.6), "staff_gate_front":(9.85,8.0),
    "staff_gate_back":(9.85,9.6), "stockroom_door":(14.8,9.9),
    "cold_chain_approach":(15.5,9.9), "staff_aisle":(9.0,11.7),
}.items():
    p = world(x,y,0)
    node_chunks.append(f'[node name="SPAWN_{safe(sid)}" type="Marker3D" parent="."]\nposition = {vec(p)}\nmetadata/spawn_id = "{sid}"\ngroups=["player_spawn", "jj_spawn"]')

# Correct load step count: root plus every ext/sub-resource declared.
all_resources = [r for r in resources]
load_steps = 1 + 2 + len(all_resources)  # two script ext_resources + sub_resources
header[0] = f'[gd_scene load_steps={load_steps} format=3]'
scene = "\n\n".join(header + all_resources + base_nodes + node_chunks) + "\n"
ENV_OUT.write_text(scene, encoding="utf-8")

host = '''[gd_scene load_steps=5 format=3]

[ext_resource type="PackedScene" path="res://scenes/candidates/jj_pharmacy_stage2_environment.tscn" id="Environment"]
[ext_resource type="PackedScene" path="res://scenes/player/player.tscn" id="Player"]
[ext_resource type="Script" path="res://scripts/candidates/jj_pharmacy_greybox_director.gd" id="Director"]
[ext_resource type="Script" path="res://tests/jj_pharmacy_stage2_test.gd" id="TestHarness"]

[node name="JJPharmacyStage2Greybox" type="Node3D"]

[node name="Environment" parent="." instance=ExtResource("Environment")]

[node name="Player" parent="." instance=ExtResource("Player")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 5.60)
start_spawn_id = "entrance"

[node name="Body" parent="Player" index="0"]
bounds_x = Vector2(-8.55, 8.55)
bounds_z = Vector2(-6.55, 6.55)

[node name="Director" type="Node3D" parent="."]
script = ExtResource("Director")

[node name="TestHarness" type="Node" parent="."]
script = ExtResource("TestHarness")
'''
HOST_OUT.write_text(host, encoding="utf-8")
print(f"Wrote isolated candidate scene: {ENV_OUT.relative_to(ROOT)}")
print(f"Wrote isolated walkthrough host: {HOST_OUT.relative_to(ROOT)}")
print(f"Source plan: {P.INTERIOR['x1']-P.INTERIOR['x0']:.2f} x {P.INTERIOR['y1']-P.INTERIOR['y0']:.2f} m; fixtures={len(P.FURNITURE)}")
print("Candidate-only clarifications: counselling south partition; D06 split portal; F11 west end x=5.75")
