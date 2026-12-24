# Third-Party Notices

Required attribution and licence notices for software and assets redistributed with
PPS — The Practice. Keep in sync with `docs/ASSET_REGISTER.md`.

## Engine and runtime

### Godot Engine 4.7.2
- **Licence:** MIT
- **Copyright:** © 2007–2026 Juan Linietsky, Ariel Manzur and the Godot community
- **URL:** https://godotengine.org
- **Obligation:** The MIT notice must accompany the engine. Godot embeds its own
  licence text in exported binaries, so no additional action is strictly required,
  but this record is kept for transparency.

## Fonts
_None selected yet._ Candidate: Inter or Source Sans 3 (both SIL Open Font License
1.1). When chosen, the OFL notice and reserved font name requirement must be recorded
here and shown on the in-game Credits screen.

## Creative assets (3D, textures, audio)
- **UI icons** (`assets/ui/icons/*.svg`, 18 files) — original vector artwork drawn for
  this project; no external source. Licence: original to this project.
- **Audio** (`assets/audio/original/*.wav`, 38 files) — synthesised in-repo by
  `tools/audio/generate_audio.py` and `tools/audio/generate_pass2_cues.py` (the latter
  uses only Python standard-library deterministic synthesis, including six short
  formant-cadence syllables for the optional warm dialogue voice). No samples,
  downloads, or third-party recordings in this directory. Licence: original to this project.
  Full provenance: `assets/audio/AUDIO_REGISTER.json`.
- **3D environment, characters and props** — every imported asset is listed in
  `docs/production/ASSET_REGISTER.md` with its source and licence. The approved V14
  customer below is the explicit third-party attribution exception.
- **Adult-male customer/NPC v14** (`production_assets/exports/characters/PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14.glb`):
  - **Mannequin:** minusdegree-cho, CGTrader item 7804935, “Royalty Free License (no AI)”.
    Source: https://www.cgtrader.com/free-3d-models/character/man/male-mannequin-47bd7b36-d645-4a0c-9813-0f9f42c8d0f6
  - **Shirt artwork:** Raven67, supplied in the owner’s Drive CORE BOYS archive. The
    project owner confirmed commercial use, modification and redistribution permission;
    the archive does not include a standalone licence text. Its readme requests credit
    and a link to the original page when sharing or reuploading the shirt.
  - **Credit:** `Shirt artwork: Raven67 — https://raven67.my.id`; mannequin source:
    `minusdegree-cho / CGTrader item 7804935`.
  - PPS performed the neutral-rig/animation conversion and V14 packaging. The
    production GLB is a 9,999-triangle LOD derived from the preserved high-detail
    V14 authoring blend. The approved patient and pharmacist source blends and
    GLBs were not modified.
- **Menu music** (`assets/audio/music/*.ogg`, 3 files) — **third-party commercial
  recordings, supplied by the project owner.** Not original to this project, and not
  covered by the licence of anything else here:

  | File | Title / artist | Copyright |
  | --- | --- | --- |
  | `GEN Z III.ogg` | "GEN Z III" — Fameye featuring ManamePee and AlorG | ℗ 2026 Fameye Worldwide, under exclusive licence to ONErpm |
  | `MANDY.ogg` | "Mandy" — Westlife | ℗ 2003 BMG UK & Ireland Ltd., distributed by Sony Music Entertainment / RCA Records |
  | `SOLIDAD.ogg` | "Soledad" — Westlife | ℗ 2000 BMG Entertainment International UK & Ireland Limited, distributed by Sony Music Entertainment / RCA Records |

  **No licence to redistribute is recorded for any of them.** The copyright lines
  state who owns the recordings; they are not a grant of permission. A private
  teaching build is one thing; publishing, selling or streaming the game needs
  clearance from the rights holders first. Per-file provenance, credits and the same
  caveat live in `assets/audio/AUDIO_REGISTER.json` → `supplied_music`.
- No music plays during a consultation, and no room tone plays anywhere: silence is a
  deliberate part of the consultation design.

## Code libraries / addons
_None._

---
**Maintenance rule:** this file is updated in the same commit that adds a dependency.
An asset with an unmet attribution obligation must not ship.
