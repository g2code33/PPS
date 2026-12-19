"""Blender render of the shipped GLBs (not the Blender master), to eyeball textures.
blender -b -P tools/textures/render_check.py -- OUT.png [cam_x cam_y cam_z tgt_x tgt_y tgt_z] [samples]
"""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
out = a[0]
cam = Vector([float(v) for v in a[1:4]]) if len(a) >= 7 else Vector((1.2, 0.7, 1.6))
tgt = Vector([float(v) for v in a[4:7]]) if len(a) >= 7 else Vector((5.2, 3.2, 1.1))
samples = int(a[7]) if len(a) >= 8 else 32
bpy.ops.wm.read_factory_settings(use_empty=True)
for n in ("PPS_ENV_PHARMACY_STATIC", "PPS_ENV_PHARMACY_FURNITURE", "PPS_ENV_PHARMACY_PROPS", "PPS_ENV_PHARMACY_STOCK"):
    bpy.ops.import_scene.gltf(filepath=f"assets/environment/{n}.glb")
sc = bpy.context.scene
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.65, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.25
for x, y in ((2.6, 1.8), (6.4, 1.8), (5.4, 4.65), (2.6, 5.2), (7.5, 3.0), (2.0, 3.0)):
    L = bpy.data.lights.new("l", "AREA"); L.shape = "RECTANGLE"; L.size = 1.2; L.size_y = 0.6
    L.energy = 38; L.color = (1, 0.97, 0.92)
    o = bpy.data.objects.new("l", L); o.location = (x, y, 3.1); sc.collection.objects.link(o)
c = bpy.data.cameras.new("c"); c.lens = 20
co = bpy.data.objects.new("c", c); co.location = cam; sc.collection.objects.link(co); sc.camera = co
co.rotation_euler = (tgt - cam).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.device = "CPU"
sc.cycles.use_denoising = False
sc.render.resolution_x, sc.render.resolution_y = 960, 540
sc.cycles.max_bounces = 3; sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = 0.05
sc.view_settings.view_transform = "Filmic" if "Filmic" in [t.identifier for t in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else "Standard"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
