# Blender source files — furniture

**This folder is intentionally empty of `.blend` files.**

The furniture GLBs in `assets/furn`, `assets/shelf` and `assets/prop` were produced
by `tools/furniture/build_furniture_glb.py`, a pure-Python writer that needs no
Blender. The editable `.blend` sources are produced by
`tools/furniture/build_furniture_blender.py`, which **has never been executed**:
Blender is not installed in the authoring environment and `bpy` cannot import
(missing `libXrender.so.1`, and no package mirrors were reachable).

To create the sources:

```bash
blender --background --python tools/furniture/build_furniture_blender.py
```

That writes 27 `.blend` files into this folder. Check `.gitignore` and
`docs/technical/ADR-006-git-lfs.md` before committing them — `.blend` files are
binary and will grow.
