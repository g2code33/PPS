# Visual Design Bible

**Status:** Phase 1 baseline · v0.1
**Rule:** If a visual question is not answered here, ask before inventing. Consistency
beats individual brilliance.

---

## 1. Visual thesis

> **A well-run Ghanaian community pharmacy on a bright Accra afternoon — modern,
> clean and professional, with the warmth and clutter of a place that is genuinely
> used by its community.**

The player should recognise this as *their* pharmacy, not a showroom and not a
foreign clinic. Realism here means **believable**, not photoreal: correct proportions,
correct signage, correct stock, correct lighting behaviour. On Intel HD 520 hardware,
believability comes from composition and craft, not triangle count.

## 2. Reference hierarchy

| What | Approach | Why |
| --- | --- | --- |
| **Ghanaian context** | Reference photographs of real community pharmacies (see `production_assets/source_files/references/`) | Local authenticity is the product's differentiator |
| **Modern pharmacy practice** | Professional standards for layout, clean zones, dispensing separation | Educational credibility |
| **Materials** | Real-world PBR values, measured where possible | Cheap realism; wrong roughness reads as "toy" instantly |
| **Lighting** | Daylight-driven interior with practicals | Matches a real shopfront and is cheap to bake |

`production_assets/source_files/references/` holds **reference-only, non-shipping** material. Nothing in `production_assets/source_files/references/`
enters `assets/` without being registered.

## 3. Realism rules (non-negotiable)

- **Human scale is law.** Eye height 1.62 m, counter 1.05 m, shelf 1.5 m/0.9 m/0.4 m
  tiers. A mis-scaled counter destroys the illusion faster than any texture.
- **No cartoon shading**, no toon outlines, no exaggerated proportions, no "chunky"
  furniture.
- **No glow.** Emissive materials are restricted to monitor screens and the
  refrigerator's interior light, and stay near 1.0 intensity.
- **Wear is subtle and intentional.** Scuffed floor near the entrance, a slightly
  faded poster, fingerprints on glass — applied per-object, never as a global dirt
  overlay.
- **Stock is plausible.** Shelves carry recognisable, correctly-shaped pharmaceutical
  packaging; not randomised boxes.

## 4. Colour system

### 4.1 Interior palette

| Role | Colour | Notes |
| --- | --- | --- |
| Wall base | Warm off-white `#F2F0EB` | Slight warmth keeps it from feeling like a clinic |
| Feature wall (dispensing) | Professional green `#0F6B4F` | The brand anchor, used sparingly |
| Floor | Mid warm grey tile `#9A958C` | Tiles with visible grout; wear near entrance |
| Counter top | Pale laminate `#E8E4DA` | Matte, not glossy |
| Shelving | Neutral grey `#C6C8C4` with white shelf edges | Lets packaging supply the colour |
| Accent metal | Brushed aluminium `#B8BCBE` | Dispensing tools, shelving uprights |
| Warm accent | Subtle yellow `#F2C94C` | Signage, wayfinding, safety notices only |

### 4.2 Interface palette (matches `theme/tokens.tres`)

| Token | Hex | Use |
| --- | --- | --- |
| `primary` | `#0F6B4F` | Primary actions, headings |
| `primary_hover` | `#13825F` | Hover/active |
| `accent` | `#F2C94C` | Emphasis, active step indicator |
| `surface` | `#FFFFFF` | Panels |
| `surface_alt` | `#F8F9FA` | Panel sections, transcript background |
| `border` | `#E6E9EB` | Hairlines |
| `text_primary` | `#1F262A` | Body copy |
| `text_secondary` | `#4F5B62` | Captions, metadata |
| `warning` | `#C9780E` | Red-flag / caution |
| `danger` | `#B53333` | Critical safety error |
| `success` | `#0F6B4F` | Correct action |

**The playable HUD and clinical tools must not compete with the environment.**
Keep those surfaces light, readable and restrained. The title, setup and options
screens are a separate game-space shell: full-bleed pharmacy imagery, a dark
cinematic grade, warm gold focus, and short action-led copy. Never apply the
cinematic treatment to clinical readings or assessment feedback.

### 4.3 Launch and setup shell

- The first launch screen is a visible start point, not an unexplained click-anywhere
  prompt. Keyboard, mouse and touch can all enter the main menu.
- Menu and setup screens share the authored pharmacy image and a restrained
  fade-through-black transition. Reduced motion skips those transitions.
- Choices are presented as focusable game controls over the scene; guided and
  independent practice, and all competency levels, retain equal visual weight.
- Keep detailed explanations in help. On the launch path, use concise labels and
  let the selected action be the visual focus: the gold keyline and gold label mark
  whichever control holds the selection and travel with it. Never fill a button
  with solid gold to signal importance — that pins a highlight to one row while
  the selection moves somewhere else.

## 5. Typography

- **Family:** one humanist sans-serif across the entire game, chosen at Phase 5 from
  free (OFL) options — Inter or Source Sans 3 are the leading candidates. Nothing
  paid, nothing bespoke.
- **Scale:** H1 28 / H2 22 / Body 16 / Caption 13 px at 1280×720. Never below 13 px.
- **Labels on screen:** in-world text (signage, labels) uses the same family for
  legibility on low-end displays; signage may use a bolder weight.
- **Line length** ≤ 80 characters in dialogue panels.

## 6. Lighting

Objective: **bright, even, daylight-led** — a shopfront open to the street.

- One dominant **directional light** through the entrance/windows (warm, ~5500 K).
- Interior fill from 2–3 **omni/spot practicals** (ceiling panels), modest energy.
- The **clinical measurement area** gets slightly stronger, cooler light so equipment
  readouts look correct.
- The **refrigerator** has its own small interior light — the only true emissive in
  the room.
- **Shadows:** one real-time shadow-casting light maximum (the directional). Everything
  else is baked or has shadows disabled. Ambient occlusion is baked into lightmaps or
  vertex colour where cheap.
- Never let the scene go dark. A student reading a medicine label needs light, and
  the room should feel like daytime, not a mood piece.

## 7. Materials & texturing

- **PBR metallic-roughness**, authored to real values (see table below).
- **Texture budget per object:** 1 material, 1 texture set, ≤ 1024² for hero objects,
  ≤ 512² for props, ≤ 256² for background clutter. WebP or PNG; no 4K anything.
- **Atlas** packaging artwork into shared 1024² or 2048² sheets per shelf family.
- **Tiling > unique.** Wall paint, tile, laminate and metal are tiling textures reused
  everywhere; only hero objects get unique maps.
- **Normal maps** are used where they earn it (tile grout, laminate texture, fabric),
  not on flat panels.

| Material | Roughness | Metallic | Notes |
| --- | --- | --- | --- |
| Gloss-painted wall | 0.85 | 0.0 | Very low specular variation |
| Glazed floor tile | 0.35 | 0.0 | Slight sheen; grout lines via normal map |
| Laminate counter | 0.55 | 0.0 | Matte, faint grain |
| Brushed aluminium | 0.40 | 1.0 | Anisotropy approximated in texture |
| Glass (cabinet doors) | 0.06 | 0.0 | Transmission only where budget allows; else alpha |
| Medicine carton (coated board) | 0.70 | 0.0 | Slight gloss from print coating |
| HDPE bottle | 0.45 | 0.0 | Translucent where it reads; else opaque |
| Fabric (uniform, seating) | 0.90 | 0.0 | |
| Fridge door (steel) | 0.30 | 1.0 | |

## 8. Characters

- **Realistic proportions** — 7.0–7.5 heads tall, actual Ghanaian adult anthropometry
  as the baseline, not a generic global average.
- **Skin:** at least three base tones represented across the cast, with subsurface
  approximated via a simple wrap/ramp setup (full SSS is not affordable on HD 520).
- **Clothing:** staff wear a clean white coat over professional green; patients wear
  plausible everyday Ghanaian clothing — smocks, kaftans, jeans, school uniform.
  No costume-drama, no "tribal" caricature.
- **Faces:** neutral-to-warm default expressions; expression changes limited to what
  reads (brow, mouth, gaze). Avoid the uncanny by staying slightly stylised in face
  shading while keeping proportion realistic.
- **Animation:** natural idling, weight shifts, gesture on speech. No T-pose in any
  shippable state, ever.

## 9. Objects & signage

- **Ghanaian pharmacy signage** follows local convention: green cross, bold sans
  lettering, "PHARMACY" / "CHEMIST" prominently, opening hours, GHS pricing where
  shown.
- **Medicine packaging** uses plausible Ghanaian/FDA-registered brand *shapes* and
  generic names; **no real brand artwork may be reproduced without licence**. Where a
  real product is required for clinical realism, use a clearly neutral stand-in and
  register it.
- **Posters/notices** on walls should be clinically meaningful (malaria awareness,
  antibiotic stewardship, hypertension), correctly spelled, and consistent with the
  scenario calendar.

## 10. Interface layout rules

- Safe area: 24 px margin; HUD elements anchored to corners, never centre.
- The **transcript** is bottom-left, collapsible, max 40% screen height.
- The **objective/step indicator** is top-centre, narrow, single line.
- Interaction prompt appears at the reticle, never as a permanent label.
- One panel visible at a time; a new panel closes the previous.
- All motion: 120–180 ms ease-out. No bouncing, no pulsing, no looping animation.

## 11. Performance-driven visual rules

Because the machine is an HP EliteBook (Intel HD 520), the following are *visual*
decisions as much as technical ones:

- Max **~150k visible triangles** per room view; props ≤ 3k, furniture ≤ 8k, hero
  medical devices ≤ 12k.
- Max **40 draw calls** in a typical room view — achieved through atlases and merging.
- **No real-time area lights.** Baked where possible.
- **No post-processing stack.** A single subtle colour grade via environment tonemap
  is the ceiling.
- **LOD** for anything above 5k triangles.
- Fullscreen output follows the display resolution. Graphics presets scale only
  the 3D render target: 720p for Performance, 1080p for Balanced, 1440p for High,
  up to 4K for Ultra, and native resolution for Ultra+. Keep 2D UI at display
  resolution so low-end hardware can retain a crisp interface without rendering
  every 3D pixel at 4K. Resolution caps reduce GPU pixel workload but do not
  guarantee a frame rate; profile CPU- and GPU-bound scenes on target hardware.

## 12. Accessibility

- Contrast ≥ 4.5:1 for all body text.
- Colour is never the only cue — errors also carry an icon and text.
- All dialogue has subtitles; all audio cues have visual equivalents.
- Text scale option (100% / 125% / 150%) planned for Phase 7.
- No rapid flashing anywhere (hard rule; also a photosensitivity safeguard).
