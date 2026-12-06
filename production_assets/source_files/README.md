# Editable production sources. OUTSIDE res:// so Godot never imports or exports them.

  blender/       .blend source files, one per asset or asset family
  ai_generated/  raw generator output + prompts (gitignored until validated)
  references/    reference photography and sketches (non-shipping)

Nothing here is read by the game. Deprecated once an asset ships:
see docs/production/3D_ASSET_PIPELINE.md.
