#!/usr/bin/env python3
"""Generate the Godot pharmacy environment scene and its navigation prep.

    python3 tools/environment/build_environment_godot.py

Writes
    scenes/environment/pharmacy_environment.tscn     the room
    scenes/environment/components/light_panel.tscn    a reusable ceiling light
    resources/environment/nav_regions.tres            nav rectangles as data
    resources/environment/spawn_points.tres           player start candidates
    resources/environment/interaction_points.tres     18 interaction anchors

Design decisions worth stating, because they are the ones a reader will question:

1.  **Four GLB instances, not seventy.** The architecture GLB, the furniture GLB,
    the props GLB and the stock GLB are each loaded once. Godot imports each as
    a PackedScene of nodes; the individual objects inside are addressable by
    node name (`F07`, `F07_DRAWER_01`, `P03_QUEUE_POST`). That keeps resource
    loads at four and still leaves every movable part as its own node.

    Shelf stock is the exception: placements are merged into stock-batch meshes,
    with the per-instance table in GLB extras (also dumped to
    `resources/environment/stock_placements.tres`). The 196-node figure sometimes
    quoted in early phase notes was a superseded pre-rebuild snapshot; the current
    layout has 326 placements. Do not treat either placement count as a draw-call
    count: use the current static validator/profile reports for their separate
    estimates, and Godot telemetry for runtime draw calls. Stock is decoration,
    while doors, drawers and equipment stay addressable. See
    `docs/production/ENVIRONMENT_PERFORMANCE_PROFILE.json`.

2.  **Node names come from the placement plan**, so `$Furniture/F07` is the
    dispensing counter and `$Props/P03_QUEUE_POST` is the third queue post —
    findable without a lookup table.

3.  **Collision is a small set of hand-placed boxes, not trimesh.** A GL
    Compatibility build on integrated graphics cannot afford a trimesh collider
    per prop, and the furniture collection already declares its own collision
    boxes in `furniture_spec`. StaticBody3D boxes on layer 1 cost nothing and
    are cheaper to keep correct than generated meshes.

4.  **Navigation is prepared, not finished.** The four regions are declared as
    NavigationRegion3D polygons with 1.0 m+ aisles; the doorway links and the
    counter gate are recorded as data. Baking the mesh is a one-click step in
    the editor and is deliberately left to the navigation task, which is not
    this prompt's deliverable. What this scene proves is that the *geometry*
    leaves room for it.

5.  **No gameplay.** No player controller, no interaction scripts, no scene
    manager. The lights, the room, the spawn markers and the nav data only.
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "environment"))
import environment_spec as E                                    # noqa: E402

SCENES = ROOT / "scenes" / "environment"
COMPONENTS = SCENES / "components"
RESOURCES = ROOT / "resources" / "environment"


def godot_x(x: float) -> float:
    return round(x - 5.0, 4)


def godot_z(y: float) -> float:
    return round(3.5 - y, 4)


def vec3(x, y, z):
    """DCS point -> Godot Vector3 (X-5, Z, 3.5-Y)."""
    return f"Vector3({godot_x(x):g}, {z:g}, {godot_z(y):g})"


def _rgb(hex_or_tuple):
    return hex_or_tuple


def light_color(k):
    t = k / 100.0
    r = 255.0 if t <= 66 else 329.7 * ((t - 60) ** -0.1332)
    g = (99.47 * __import__("math").log(t) - 161.12) if t <= 66 else \
        (288.12 * ((t - 60) ** -0.0755))
    b = (255.0 if t >= 66 else (138.52 * __import__("math").log(t - 10) - 305.04)) \
        if t > 19 else 0.0
    return [round(max(0.0, min(1.0, v / 255.0)), 3) for v in (r, g, b)]


# ---------------------------------------------------------------------------
# Reusable components
# ---------------------------------------------------------------------------

def light_panel_scene() -> str:
    """A ceiling luminaire as a reusable scene: housing + OmniLight3D.

    Instanced 5 times. Reusable instances are what the brief asks for, and this
    is the piece of the room that genuinely repeats.
    """
    return '''[gd_scene load_steps=3 format=3]

[ext_resource type="Material" path="res://resources/environment/mat_lightpanel.tres" id="1_mat"]

[sub_resource type="BoxMesh" id="1_body"]
size = Vector3(1.2, 0.06, 0.3)

[sub_resource type="BoxMesh" id="2_diff"]
material = ExtResource("1_mat")
size = Vector3(1.1, 0.02, 0.24)

[node name="LightPanel" type="Node3D"]

[node name="Housing" type="MeshInstance3D" parent="."]
mesh = SubResource("1_body")

[node name="Diffuser" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.03, 0)
mesh = SubResource("2_diff")

[node name="OmniLight3D" type="OmniLight3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.1, 0)
light_color = Color(1, 0.98, 0.95, 1)
light_energy = 1.0
omni_range = 6.0
shadow_enabled = false
'''


def light_panel_material() -> str:
    return '''[gd_resource type="StandardMaterial3D" format=3]

[resource]
albedo_color = Color(0.97, 0.97, 0.95, 1)
emission_enabled = true
emission = Color(1, 0.98, 0.94, 1)
emission_energy_multiplier = 1.6
roughness = 0.6
'''


# ---------------------------------------------------------------------------
# The environment scene
# ---------------------------------------------------------------------------

def environment_scene() -> str:
    L = []
    ext = []          # (type, path, id)
    sub = []

    def add_ext(kind, path, rid):
        ext.append(f'[ext_resource type="{kind}" path="{path}" id="{rid}"]')
        return rid

    env_static = add_ext("PackedScene", "res://assets/environment/PPS_ENV_PHARMACY_STATIC.glb", "1_static")
    env_furn = add_ext("PackedScene", "res://assets/environment/PPS_ENV_PHARMACY_FURNITURE.glb", "2_furn")
    env_props = add_ext("PackedScene", "res://assets/environment/PPS_ENV_PHARMACY_PROPS.glb", "3_props")
    env_stock = add_ext("PackedScene", "res://assets/environment/PPS_ENV_PHARMACY_STOCK.glb", "4_stock")
    panel = add_ext("PackedScene", "res://scenes/environment/components/light_panel.tscn", "5_panel")
    tile_shader = add_ext("Shader", "res://resources/environment/tile_floor.gdshader", "9_tile_shader")
    nav_regions = add_ext("Resource", "res://resources/environment/nav_regions.tres", "6_nav")
    spawns = add_ext("Resource", "res://resources/environment/spawn_points.tres", "7_spawn")
    ips = add_ext("Resource", "res://resources/environment/interaction_points.tres", "8_ip")

    # NOTE: comments are NOT legal inside a sub_resource block in .tscn
    # (Godot's scene comment syntax is ';' at top level only). This block is
    # emitted verbatim, so it must stay pure key=value.
    sub.append('''[sub_resource type="ProceduralSkyMaterial" id="SkyMaterial_1"]
sky_top_color = Color(0.27, 0.49, 0.68, 1)
sky_horizon_color = Color(0.76, 0.84, 0.87, 1)
ground_bottom_color = Color(0.23, 0.27, 0.24, 1)
ground_horizon_color = Color(0.67, 0.73, 0.69, 1)
sun_angle_max = 18.0
sun_curve = 0.12

[sub_resource type="Sky" id="Sky_1"]
sky_material = SubResource("SkyMaterial_1")

[sub_resource type="Environment" id="Env_1"]
background_mode = 2
sky = SubResource("Sky_1")
ambient_light_source = 3
ambient_light_color = Color(0.78, 0.83, 0.85, 1)
ambient_light_energy = 0.7
tonemap_mode = 2
tonemap_exposure = 0.9
glow_enabled = false
fog_enabled = false
ssao_enabled = false''')
    sub.append('''[sub_resource type="ShaderMaterial" id="Mat_FloorTiles"]
shader = ExtResource("9_tile_shader")

[sub_resource type="PlaneMesh" id="Mesh_FloorTiles"]
size = Vector2(10, 7)
subdivide_width = 1
subdivide_depth = 1

[sub_resource type="StandardMaterial3D" id="Mat_InteriorSign"]
albedo_color = Color(0.055, 0.24, 0.18, 1)
roughness = 0.55

[sub_resource type="BoxMesh" id="Mesh_InteriorSign"]
size = Vector3(3.2, 0.5, 0.1)''')
    sub.append('''[sub_resource type="StandardMaterial3D" id="Mat_Sidewalk"]
albedo_color = Color(0.68, 0.65, 0.59, 1)
roughness = 0.92

[sub_resource type="StandardMaterial3D" id="Mat_Road"]
albedo_color = Color(0.14, 0.17, 0.18, 1)
roughness = 0.96

[sub_resource type="StandardMaterial3D" id="Mat_Curb"]
albedo_color = Color(0.78, 0.75, 0.68, 1)
roughness = 0.85

[sub_resource type="StandardMaterial3D" id="Mat_Lane"]
albedo_color = Color(0.92, 0.78, 0.38, 1)
roughness = 0.75

[sub_resource type="StandardMaterial3D" id="Mat_Facade"]
albedo_color = Color(0.72, 0.48, 0.34, 1)
roughness = 0.86

[sub_resource type="StandardMaterial3D" id="Mat_FacadeTrim"]
albedo_color = Color(0.91, 0.83, 0.69, 1)
roughness = 0.82

[sub_resource type="StandardMaterial3D" id="Mat_StreetGlass"]
albedo_color = Color(0.17, 0.34, 0.40, 1)
roughness = 0.28
metallic = 0.12

[sub_resource type="StandardMaterial3D" id="Mat_Planter"]
albedo_color = Color(0.16, 0.34, 0.24, 1)
roughness = 0.9

[sub_resource type="StandardMaterial3D" id="Mat_Trunk"]
albedo_color = Color(0.31, 0.21, 0.13, 1)
roughness = 0.95

[sub_resource type="StandardMaterial3D" id="Mat_Sign"]
albedo_color = Color(0.055, 0.24, 0.18, 1)
roughness = 0.52

[sub_resource type="BoxMesh" id="Mesh_Sidewalk"]
size = Vector3(16, 0.12, 3.8)

[sub_resource type="BoxMesh" id="Mesh_Road"]
size = Vector3(20, 0.1, 9.0)

[sub_resource type="BoxMesh" id="Mesh_Curb"]
size = Vector3(16, 0.2, 0.18)

[sub_resource type="BoxMesh" id="Mesh_Lane"]
size = Vector3(0.14, 0.015, 1.4)

[sub_resource type="BoxMesh" id="Mesh_Facade"]
size = Vector3(6, 4.2, 0.55)

[sub_resource type="BoxMesh" id="Mesh_Window"]
size = Vector3(1.7, 1.15, 0.08)

[sub_resource type="BoxMesh" id="Mesh_Planter"]
size = Vector3(1.2, 0.48, 0.8)

[sub_resource type="CylinderMesh" id="Mesh_TreeTrunk"]
top_radius = 0.12
bottom_radius = 0.19
height = 2.3
radial_segments = 8

[sub_resource type="SphereMesh" id="Mesh_TreeCanopy"]
radius = 0.92
height = 1.65
radial_segments = 10
rings = 6

[sub_resource type="BoxMesh" id="Mesh_Sign"]
size = Vector3(3.2, 0.48, 0.12)''')

    # collision boxes: one per plan row that collides
    shape_ids = []
    for i, f in enumerate(E.FURNITURE_INSTANCES):
        if not f["collides"]:
            continue
        x0, y0, x1, y1 = f["footprint"]
        cx, cz = (x0 + x1) / 2, (y0 + y1) / 2
        h = 0.95
        sub.append(f'''[sub_resource type="BoxShape3D" id="Box_{f["id"]}"]
size = Vector3({x1 - x0:.3f}, {h:.3f}, {y1 - y0:.3f})''')
        shape_ids.append((f["id"], cx, cz, h))

    body = []
    body.append('[node name="PharmacyEnvironment" type="Node3D" groups=["pharmacy_environment"]]')
    body.append('')
    body.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]')
    body.append('environment = SubResource("Env_1")')
    body.append('')
    body.append('[node name="Room" type="Node3D" parent="."]')
    body.append('')
    body.append('[node name="Exterior" type="Node3D" parent="."]')
    body.append('')
    body.append('[node name="FloorTileDetail" type="MeshInstance3D" parent="Room"]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.006, 0)')
    body.append('mesh = SubResource("Mesh_FloorTiles")')
    body.append('surface_material_override/0 = SubResource("Mat_FloorTiles")')
    body.append('')
    body.append('[node name="InteriorSignPanel" type="MeshInstance3D" parent="Room"]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.87, -3.28)')
    body.append('mesh = SubResource("Mesh_InteriorSign")')
    body.append('surface_material_override/0 = SubResource("Mat_InteriorSign")')
    body.append('')
    body.append('[node name="InteriorSignText" type="Label3D" parent="Room"]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.87, -3.21)')
    body.append('text = "THE PRACTICE"')
    body.append('font_size = 38')
    body.append('pixel_size = 0.008')
    body.append('modulate = Color(0.96, 0.92, 0.78, 1)')
    body.append('')
    exterior_meshes = [
        ("Sidewalk", "Mesh_Sidewalk", "Mat_Sidewalk", (0.0, -0.02, 5.35)),
        ("Road", "Mesh_Road", "Mat_Road", (0.0, -0.09, 11.85)),
        ("Curb", "Mesh_Curb", "Mat_Curb", (0.0, 0.02, 7.30)),
        ("NeighbourWest", "Mesh_Facade", "Mat_Facade", (-7.0, 2.1, 19.2)),
        ("NeighbourEast", "Mesh_Facade", "Mat_FacadeTrim", (7.0, 2.1, 19.2)),
        ("NeighbourWestWindow", "Mesh_Window", "Mat_StreetGlass", (-7.0, 2.4, 18.88)),
        ("NeighbourEastWindow", "Mesh_Window", "Mat_StreetGlass", (7.0, 2.4, 18.88)),
        ("PlanterWest", "Mesh_Planter", "Mat_Planter", (-6.5, 0.24, 5.15)),
        ("PlanterEast", "Mesh_Planter", "Mat_Planter", (6.5, 0.24, 5.15)),
        ("TreeWestTrunk", "Mesh_TreeTrunk", "Mat_Trunk", (-6.5, 1.55, 5.15)),
        ("TreeEastTrunk", "Mesh_TreeTrunk", "Mat_Trunk", (6.5, 1.55, 5.15)),
        ("TreeWestCanopy", "Mesh_TreeCanopy", "Mat_Planter", (-6.5, 2.75, 5.15)),
        ("TreeEastCanopy", "Mesh_TreeCanopy", "Mat_Planter", (6.5, 2.75, 5.15)),
    ]
    for name, mesh_id, material_id, at in exterior_meshes:
        body.append(f'[node name="{name}" type="MeshInstance3D" parent="Exterior"]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                    f'{at[0]:g}, {at[1]:g}, {at[2]:g})')
        body.append(f'mesh = SubResource("{mesh_id}")')
        body.append(f'surface_material_override/0 = SubResource("{material_id}")')
        body.append('')
    for index, x in enumerate((-7.0, -4.2, -1.4, 1.4, 4.2, 7.0), start=1):
        body.append(f'[node name="LaneMarking_{index:02d}" type="MeshInstance3D" parent="Exterior"]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, -0.03, 10.1)')
        body.append('mesh = SubResource("Mesh_Lane")')
        body.append('surface_material_override/0 = SubResource("Mat_Lane")')
        body.append('')
    body.append('[node name="PharmacySign" type="MeshInstance3D" parent="Exterior"]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5.4, 2.72, 3.68)')
    body.append('mesh = SubResource("Mesh_Sign")')
    body.append('surface_material_override/0 = SubResource("Mat_Sign")')
    body.append('')
    body.append('[node name="SignText" type="Label3D" parent="Exterior"]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5.4, 2.72, 3.75)')
    body.append('text = "PPS  |  COMMUNITY PHARMACY"')
    body.append('font_size = 34')
    body.append('pixel_size = 0.008')
    body.append('modulate = Color(0.96, 0.92, 0.78, 1)')
    body.append('')
    body.append(f'[node name="StaticShell" parent="Room" instance=ExtResource("{env_static}")]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 0, 3.5)')
    body.append('')
    body.append(f'[node name="Fixtures" parent="." instance=ExtResource("{env_furn}")]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 0, 3.5)')
    body.append('')
    body.append(f'[node name="Props" parent="." instance=ExtResource("{env_props}")]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 0, 3.5)')
    body.append('')
    body.append(f'[node name="Stock" parent="." instance=ExtResource("{env_stock}")]')
    body.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 0, 3.5)')
    body.append('')

    # --- collision ---------------------------------------------------------
    body.append('[node name="Collision" type="Node3D" parent="."]')
    body.append('')
    for fid, cx, cz, h in shape_ids:
        body.append(f'[node name="Col_{fid}" type="StaticBody3D" parent="Collision"]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                    f'{godot_x(cx):g}, {h / 2:g}, {godot_z(cz):g})')
        body.append('collision_layer = 1')
        body.append('collision_mask = 0')
        body.append('')
        body.append(f'[node name="Shape" type="CollisionShape3D" parent="Collision/Col_{fid}"]')
        body.append(f'shape = SubResource("Box_{fid}")')
        body.append('')

    # --- lights ------------------------------------------------------------
    body.append('[node name="Lighting" type="Node3D" parent="."]')
    body.append('')
    sun = next(l for l in E.LIGHTS if l["type"] == "directional")
    sc = light_color(sun["color_k"])
    body.append('[node name="Light_Sun" type="DirectionalLight3D" parent="Lighting"]')
    # a DirectionalLight3D shines along its local -Z; the identity basis made the sun
    # shine horizontally. This basis tips it ~52 deg below horizontal, yawed 28 deg.
    body.append('transform = Transform3D(0.88295, -0.36995, 0.28904, 0, 0.61566, 0.78801, -0.46947, -0.69577, 0.5436, 0, 6, 0)')
    body.append(f'light_color = Color({sc[0]}, {sc[1]}, {sc[2]}, 1)')
    body.append('light_energy = 1.4')
    body.append('shadow_enabled = true')
    body.append('directional_shadow_mode = 0')
    body.append('')
    for L2 in E.LIGHTS:
        if L2["type"] == "directional":
            continue
        c = light_color(L2["color_k"])
        x, y, z = L2["at"]
        if L2["type"] == "omni":
            body.append(f'[node name="Light_{L2["id"]}_{L2["name"]}" type="OmniLight3D" '
                        f'parent="Lighting"]')
            body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                        f'{godot_x(x):g}, {z:g}, {godot_z(y):g})')
            body.append(f'light_color = Color({c[0]}, {c[1]}, {c[2]}, 1)')
            body.append(f'light_energy = {L2["energy"] / 300 * 1.6:.3f}')
            body.append(f'omni_range = {L2.get("range", 5.0):g}')
        else:
            body.append(f'[node name="Light_{L2["id"]}_{L2["name"]}" type="SpotLight3D" '
                        f'parent="Lighting"]')
            tx, ty, tz = L2["target"]
            body.append(f'transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, '
                        f'{godot_x(x):g}, {z:g}, {godot_z(y):g})')
            body.append(f'light_color = Color({c[0]}, {c[1]}, {c[2]}, 1)')
            body.append(f'light_energy = {L2["energy"] / 230 * 2.2:.3f}')
            body.append(f'spot_range = {L2.get("range", 4.5):g}')
            body.append(f'spot_angle = {L2["spot_angle"]:g}')
        body.append('shadow_enabled = false')
        body.append('')
    # reusable luminaires under the ceiling
    for i, (x, y, z) in enumerate(((2.6, 1.8, 3.16), (6.4, 1.8, 3.16),
                                   (5.4, 4.65, 3.16), (2.6, 6.0, 3.16),
                                   (8.6, 6.0, 3.16))):
        body.append(f'[node name="Luminaire_{i + 1:02d}" parent="Lighting" '
                    f'instance=ExtResource("{panel}")]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                    f'{godot_x(x):g}, {z:g}, {godot_z(y):g})')
        body.append('')

    # --- navigation --------------------------------------------------------
    body.append('[node name="Navigation" type="Node3D" parent="."]')
    body.append('')
    for i, r in enumerate(E.NAV_REGIONS):
        pts = [vec3(r["x0"], r["y0"], 0.01), vec3(r["x1"], r["y0"], 0.01),
               vec3(r["x1"], r["y1"], 0.01), vec3(r["x0"], r["y1"], 0.01)]
        body.append(f'[node name="Nav_{r["id"].replace("NAV_", "")}" '
                    f'type="NavigationRegion3D" parent="Navigation"]')
        body.append(f'metadata/nav_region = "{r["id"]}"')
        # The polygon is stored as an exported NavigationMesh once baked in the
        # editor; the four corners are recorded here as metadata so the bake has
        # an authoritative source even before it is performed.
        body.append(f'metadata/corners = [{", ".join(pts)}]')
        body.append('')

    # --- markers -----------------------------------------------------------
    body.append('[node name="Markers" type="Node3D" parent="."]')
    body.append('')
    for sp in E.SPAWN_POINTS:
        x, y, z = sp["at"]
        body.append(f'[node name="PlayerSpawn_{sp["id"]}" type="Marker3D" parent="Markers"]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                    f'{godot_x(x):g}, {z:g}, {godot_z(y):g})')
        body.append(f'metadata/spawn_name = "{sp["name"]}"')
        body.append(f'metadata/is_default = {"true" if sp["id"] == "SP01" else "false"}')
        body.append(f'metadata/spawn_id = "{sp["name"]}"')
        # The group is how a host scene discovers spawns without knowing this
        # scene's node paths. A marker outside the group is a marker the
        # player cannot find, however correct its position.
        body.append('groups=["player_spawn"]')
        body.append('')
    for c in E.CHARACTER_PLACEMENT:
        x, y, z = c["at"]
        body.append(f'[node name="CharSlot_{c["char"].replace("PPS_CHAR_", "")}" '
                    f'type="Marker3D" parent="Markers"]')
        body.append(f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, '
                    f'{godot_x(x):g}, {z:g}, {godot_z(y):g})')
        body.append(f'metadata/character = "{c["char"]}"')
        body.append(f'metadata/role = "{c["role"]}"')
        body.append('')

    body.append('[node name="Data" type="Node" parent="."]')
    for rid, name in ((nav_regions, "NavRegions"), (spawns, "SpawnPoints"), (ips, "InteractionPoints")):
        body.append(f'[node name="{name}" type="Node" parent="Data"]')
        body.append(f'metadata/resource = ExtResource("{rid}")')
        body.append('')

    header = '[gd_scene load_steps=%d format=3]\n\n' % (len(ext) + len(sub) + 1)
    return header + "\n".join(ext) + "\n\n" + "\n\n".join(sub) + "\n\n" + "\n".join(body)


# ---------------------------------------------------------------------------
# Data resources
# ---------------------------------------------------------------------------

def nav_regions_res() -> str:
    entries = []
    for r in E.NAV_REGIONS:
        entries.append(
            '{\n"id": "%s",\n"rect": Rect2(%s, %s, %s, %s),\n"note": "%s"\n}'
            % (r["id"], godot_x(r["x0"]), godot_z(r["y0"]),
               r["x1"] - r["x0"], r["y1"] - r["y0"], r["note"]))
    links = []
    for l in E.NAV_LINKS:
        x, y = l["at"]
        links.append('{\n"a": "%s",\n"b": "%s",\n"at": Vector2(%s, %s),\n'
                     '"width": %s,\n"kind": "%s"\n}'
                     % (l["a"], l["b"], godot_x(x), godot_z(y), l["width"], l["kind"]))
    return f'''[gd_resource type="Resource" script_class="NavRegionSet" format=3]

[resource]
regions = [{",".join(entries)}]
links = [{",".join(links)}]
agent_radius = {E.NAV_AGENT_RADIUS}
'''


def spawn_points_res() -> str:
    items = []
    for sp in E.SPAWN_POINTS:
        x, y, z = sp["at"]
        items.append('{\n"id": "%s",\n"name": "%s",\n"position": %s,\n'
                     '"yaw_deg": %s,\n"default": %s,\n"note": "%s"\n}'
                     % (sp["id"], sp["name"], vec3(x, y, z), sp["yaw"],
                        "true" if sp["id"] == "SP01" else "false", sp["note"]))
    return f'''[gd_resource type="Resource" script_class="SpawnPointSet" format=3]

[resource]
points = [{",".join(items)}]
'''


def interaction_points_res() -> str:
    from plan_data import INTERACTION_POINTS
    items = []
    for (ipid, asset, x, y, z, action, approach, radius, dep) in INTERACTION_POINTS:
        items.append('{\n"id": "%s",\n"asset_id": "%s",\n"position": %s,\n'
                     '"action": "%s",\n"approach": "%s",\n"radius": %s,\n'
                     '"dependency": "%s"\n}'
                     % (ipid, asset, vec3(x, y, z), action, approach, radius, dep))
    return f'''[gd_resource type="Resource" script_class="InteractionPointSet" format=3]

[resource]
points = [{",".join(items)}]
'''


def stock_placements_res() -> str:
    """The per-instance table the merged stock meshes were built from.

    Merging the nodes must not lose the information the interaction system needs:
    which product is at which position. It is emitted here so a designer can read
    and edit it without opening Blender or parsing GLB extras.
    """
    from build_environment_glb import _stock_layout, stock_node_name
    rows = []
    for s in _stock_layout():
        x, y, z = s["at"]
        rows.append('{\n"id": "%s",\n"asset_id": "%s",\n"position": %s,\n'
                    '"yaw_deg": %s,\n"unit": "%s",\n"tier": %s,\n"row": %s\n}'
                    % (stock_node_name(s), s["asset"], vec3(x, y, z), s["yaw"],
                       s["unit"], s["tier"], s["row"]))
    return f'''[gd_resource type="Resource" script_class="StockPlacementSet" format=3]

[resource]
placements = [{','.join(rows)}]
'''


def main() -> int:
    SCENES.mkdir(parents=True, exist_ok=True)
    COMPONENTS.mkdir(parents=True, exist_ok=True)
    RESOURCES.mkdir(parents=True, exist_ok=True)

    (COMPONENTS / "light_panel.tscn").write_text(light_panel_scene())
    (RESOURCES / "mat_lightpanel.tres").write_text(light_panel_material())
    (SCENES / "pharmacy_environment.tscn").write_text(environment_scene())
    (RESOURCES / "nav_regions.tres").write_text(nav_regions_res())
    (RESOURCES / "spawn_points.tres").write_text(spawn_points_res())
    (RESOURCES / "interaction_points.tres").write_text(interaction_points_res())
    (RESOURCES / "stock_placements.tres").write_text(stock_placements_res())

    for p in (COMPONENTS / "light_panel.tscn", SCENES / "pharmacy_environment.tscn",
              RESOURCES / "nav_regions.tres", RESOURCES / "spawn_points.tres",
              RESOURCES / "interaction_points.tres", RESOURCES / "mat_lightpanel.tres",
              RESOURCES / "stock_placements.tres"):
        print(f"  wrote {p.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
