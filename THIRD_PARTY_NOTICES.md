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
- **Audio** (`assets/audio/original/*.wav`, 26 files) — synthesised in-repo by
  `tools/audio/generate_audio.py` (mathematical synthesis: oscillators, envelopes,
  filtered noise). No samples, no downloads, no third-party recordings.
  Licence: original to this project. Full provenance: `assets/audio/AUDIO_REGISTER.json`.
- **3D environment, characters and props** — every imported asset is listed in
  `docs/ASSET_REGISTER.md` with its source and licence; no attribution obligations are
  outstanding at the time of writing.
- No music is shipped. Silence is a deliberate part of the consultation design.

## Code libraries / addons
_None._

---
**Maintenance rule:** this file is updated in the same commit that adds a dependency.
An asset with an unmet attribution obligation must not ship.
