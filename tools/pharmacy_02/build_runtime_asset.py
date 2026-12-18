"""Batch the static Pharmacy 02 starter scene for Godot's Compatibility renderer."""

import sys
from pathlib import Path

import bpy
from mathutils import Matrix


def _arguments() -> tuple[Path, Path]:
	args = sys.argv
	if "--" not in args or len(args) < args.index("--") + 3:
		raise SystemExit(
			"Usage: blender --background --python "
			"tools/pharmacy_02/build_runtime_asset.py -- SOURCE.glb OUTPUT.glb"
		)
	source = Path(args[args.index("--") + 1]).resolve()
	output = Path(args[args.index("--") + 2]).resolve()
	if not source.is_file():
		raise SystemExit(f"Source GLB not found: {source}")
	return source, output


def _department(family_name: str) -> str:
	name = family_name.lower()
	if any(token in name for token in (
		"consultation", "blood-pressure",
	)):
		return "Consultation"
	if any(token in name for token in (
		"dispensary", "stock-room", "cold-chain", "controlled-drugs",
		"drug-cabinet", "robot-dispensing", "pill-counting",
		"prescription-basket", "delivery-tote", "stock-trolley",
		"wire-basket", "step-stool", "sharps-bin", "waste-bin",
		"bagging-station", "blister-pack", "tablet-counting",
		"labelling-printer", "measuring-cylinder", "mortar-and-pestle",
		"dispensing-balance", "weighing-scale",
	)):
		return "Dispensing"
	if any(token in name for token in (
		"floor-tile", "wall-module", "ceiling-grid", "shopfront",
		"door-bay", "roller-shutter", "fascia", "sign-frame",
		"window-display-plinth", "projecting-sign",
	)):
		return "Architecture"
	return "Retail"


def _root_family(obj: bpy.types.Object, root: bpy.types.Object) -> str:
	family = obj
	while family.parent is not None and family.parent != root:
		family = family.parent
	return family.name if family.parent == root else ""


def _merge_group(objects: list[bpy.types.Object], name: str,
	root: bpy.types.Object) -> None:
	if not objects:
		return
	bpy.ops.object.select_all(action="DESELECT")
	for obj in objects:
		obj.select_set(True)
	active = objects[0]
	bpy.context.view_layer.objects.active = active
	bpy.ops.object.join()

	merged = bpy.context.view_layer.objects.active
	world_transform = merged.matrix_world.copy()
	merged.parent = None
	merged.data.transform(world_transform)
	merged.matrix_world = Matrix.Identity(4)

	merged.name = name
	merged.data.name = name + "Mesh"
	merged.parent = root


def main() -> None:
	source, output = _arguments()
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete(use_global=False)
	bpy.ops.import_scene.gltf(filepath=str(source))

	source_root = bpy.data.objects.get("high-street-chemist-shop")
	if source_root is None:
		raise SystemExit("Starter GLB root 'high-street-chemist-shop' is missing")

	families: dict[str, list[bpy.types.Object]] = {
		"Architecture": [],
		"Retail": [],
		"Dispensing": [],
		"Consultation": [],
	}
	opening_panel_found = False
	for obj in list(bpy.context.scene.objects):
		if obj.type != "MESH":
			continue
		family_name = _root_family(obj, source_root)
		if family_name == "122-shop-wall-module":
			opening_panel_found = True
			continue
		if family_name:
			families[_department(family_name)].append(obj)
	if not opening_panel_found:
		raise SystemExit("Staff-gate wall module '122-shop-wall-module' is missing")

	asset_root = bpy.data.objects.new("Pharmacy02StaticArt", None)
	bpy.context.scene.collection.objects.link(asset_root)
	for department, objects in families.items():
		_merge_group(objects, department, asset_root)

	bpy.ops.object.select_all(action="DESELECT")
	asset_root.select_set(True)
	for child in asset_root.children:
		child.select_set(True)
	bpy.context.view_layer.objects.active = asset_root
	output.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(
		filepath=str(output),
		export_format="GLB",
		use_selection=True,
		export_apply=True,
		export_yup=True,
	)
	print(f"Pharmacy 02 runtime asset written: {output}")


main()
