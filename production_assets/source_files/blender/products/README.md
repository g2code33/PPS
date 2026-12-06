# Blender source files — medicines and clinical equipment

**This folder is intentionally empty of `.blend` files.**

The 32 product and equipment GLBs in `assets/pack`, `assets/equip` and
`assets/elec` were produced by `tools/products/build_products_glb.py`, a
pure-Python writer that needs no Blender. The editable `.blend` sources are
produced by `tools/products/build_products_blender.py`, which **has never been
executed**: Blender is not installed in the authoring environment and `bpy`
cannot import (missing X11/GL libraries, and no package mirrors were reachable).

To create the sources:

```bash
blender --background --python tools/products/build_products_blender.py
```

That writes 32 `.blend` files into this folder, plus a GLB per asset into
`assets/`. Both scripts read the same `tools/products/product_spec.py`, so the
Blender build and the tested GLB cannot diverge in dimensions or node pivots.
Check `.gitignore` and `docs/technical/ADR-006-git-lfs.md` before committing
them — `.blend` files are binary and will grow.

## Before the first Blender run

The script has been syntax-checked and API-reviewed only. On first execution,
expect to adjust:

* `bpy.ops.uv.lightmap_pack(PREF_CONTEXT=..., PREF_MARGIN_DIV=...)` — argument
  names changed across Blender 3.x → 4.x; drop to `bpy.ops.uv.lightmap_pack()`
  with the defaults if it raises.
* `bpy.ops.object.shade_smooth()` vs `shade_smooth_by_angle()` — the script
  branches on the API but the branch has never been taken.
* `export_scene.gltf` keyword names — `export_yup`, `export_apply` and
  `export_extras` are stable in 3.6/4.x, but check against your build.

## What must not change

Every label in this collection is a **plain material band**, and the white
`PPS_MAT_DATA_PANEL` slot is left blank for runtime text from
`data/medicines/*.tres`. No medicine name, strength, dose or regulator mark is
printed into any texture or mesh. Do not "improve" the sources by baking product
text into them: a printed pack becomes a clinical claim, and the register would
no longer describe what the asset actually shows.
