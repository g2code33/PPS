# Asset Quality Checklist

**Status:** v1.0 · normative
**Purpose:** the gate every asset passes before it is committed. If a box cannot be ticked,
the asset is not ready — it is not "good enough for now".

Three stages: **Blender** (before export), **automated** (on commit), **in-engine** (after
import). `tools/validate_assets.py` automates stage 2; stages 1 and 3 are human.

---

## Stage 1 — Blender, before export

### Scale and orientation
- [ ] Measured against a 1.7 m reference human in the viewport, not judged by eye
- [ ] Dimensions match the brief to ±1% (hero assets ±0.5%)
- [ ] Metric units, unit scale 1.0
- [ ] Object transforms **applied** (rotation 0, scale 1)
- [ ] Origin at base-centre — or at the hinge/pivot for animated objects
- [ ] Front faces −Z-equivalent (front away from viewer in Blender)

### Topology
- [ ] Triangle count within class ceiling (`ASSET_STANDARD.md` §4.1)
- [ ] No interior faces, no duplicate shells, no hidden geometry
- [ ] Normals recalculated outside; **no flipped faces**
- [ ] Hard edges bevelled 0.002–0.005 m — the highest-value triangles on the whole asset
- [ ] No n-gons on surfaces that deform or catch light tangentially

### UVs and materials
- [ ] UV1 valid, no stretching, seams on hidden edges
- [ ] **UV2 generated** for anything that receives baked light
- [ ] One material (or a documented exception)
- [ ] Material named `PPS_MAT_*`, never `Material.001`
- [ ] Texture colour space correct: **ALB/EMI sRGB, NRM/ORM/MSK linear**
- [ ] Texture ≤ 1024 px on the longest side; format WebP or PNG
- [ ] ORM packed into one RGB texture

### Naming and provenance
- [ ] Mesh named `SM_<asset_id>`; collision proxy `UCX_`/`UBX_`/`USP_`
- [ ] Collection named `<asset_id>`
- [ ] Custom properties present: `asset_id`, `licence`, `source_url`, `creator`
- [ ] No Blender default names anywhere (`Cube`, `Object.001`, `Plane`)

### Collision
- [ ] Proxy designed: box/convex, **never a trimesh of the visual mesh**
- [ ] Proxy is a separate object, correctly named
- [ ] Character uses a capsule, not a mesh hull

### Visual
- [ ] Rendered at 1280×720 under the scene's actual lighting, not a studio HDRI
- [ ] Reads correctly at the distance the player will see it from
- [ ] No obvious stretching, no texture seams in visible areas
- [ ] Proportion is believable next to a human reference

---

## Stage 2 — Automated, on commit

Run: `python3 tools/validate_assets.py --strict`

- [ ] File is a valid `.glb` (parses, correct magic and version)
- [ ] Filename matches `PPS_<CATEGORY>_<NAME>`
- [ ] A row exists in `docs/production/ASSET_REGISTER.md` for this asset ID
- [ ] Triangle count within the category ceiling
- [ ] Texture dimensions within 1024 px
- [ ] No Blender default node names
- [ ] Material names match `PPS_MAT_*` (warning)
- [ ] Provenance custom properties present (warning)
- [ ] One primitive per mesh (warning)

**Current status of the tool:** it passes compliant synthetic GLBs and correctly rejects
non-compliant ones (verified 2026-12-06 against fixtures: 9000-tri product, 3-primitive
mesh, `Cube` node name, unregistered ID, bad filename). It does **not** yet check UV2,
normal correctness or origin placement — those remain human checks.

---

## Stage 3 — In-engine, after import

### Import
- [ ] Imports with **zero errors and zero warnings**
- [ ] Materials render correctly — no magenta, no plastic sheen on matte surfaces
- [ ] Scale verified against the player capsule in the actual scene
- [ ] Orientation correct (front faces the expected direction)

### Performance
- [ ] Contributes ≤ 2 draw calls
- [ ] Frame time unchanged beyond budget, measured **on the EliteBook**
- [ ] Instanced where multiple copies exist (MultiMesh for products and ceiling tiles)
- [ ] LOD present if above 5k triangles

### Behaviour
- [ ] Collision blocks the player correctly; no clipping through
- [ ] Interaction point (if any) is reachable at its documented radius
- [ ] Does not obstruct a circulation corridor
- [ ] Shadow behaviour correct under the single shadow-casting light

---

## Category-specific additions

### Characters
- [ ] No T-pose in any shippable state
- [ ] Rig retargets cleanly; bone names match the humanoid convention
- [ ] Skin shading reads correctly at 1–3 m, not just in portrait
- [ ] At least three skin tones represented across the cast
- [ ] Clothing reads as plausible everyday Ghanaian dress, not costume

### Clinical equipment
- [ ] Display is an emissive plane with a **placeholder**, never baked-in numbers
- [ ] Every readout legible at 1 m at 720p
- [ ] Device is recognisably the correct type of instrument

### Packaging
- [ ] Text rendered from clinical data, never generated
- [ ] No real brand marks
- [ ] Sits on a shelf tier without clipping the tier above
- [ ] Artwork within a single tier shows no obvious repetition

### Signs
- [ ] **Spelling checked by a second person**
- [ ] Legible at its working distance
- [ ] Clinical claims on posters trace to reviewed content

### Architecture
- [ ] Abuts neighbouring modules with zero gap and zero overlap
- [ ] No z-fighting at corners or wall/floor junctions
- [ ] UV2 non-overlapping with ≥4 px margin

---

## Rejection criteria (no exceptions)

An asset is **rejected outright** if:

1. Its licence is unknown, or forbids commercial use, or forbids modification.
2. It carries real brand trade dress without written permission.
3. Clinical text or dosages were invented by a generator.
4. It is a single mesh containing multiple logical objects that cannot be separated.
5. It cannot be traced to a register row.

---

## Sign-off

| Stage | Who | Recorded where |
| --- | --- | --- |
| Blender | Asset author | Register row `status: approved` |
| Automated | `validate_assets.py` | CI / commit message |
| In-engine | Project owner | `DEVELOPMENT_LOG.md` entry |

**The owner is the final visual judge.** No amount of automation substitutes for someone
looking at the asset in the room and saying whether it belongs there.
