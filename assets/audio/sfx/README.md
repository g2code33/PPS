# Optional 3D sound-effect overrides

Drop a custom `.ogg` or `.wav` here using one of these cue stems. The AudioManager
checks `.ogg` first, then `.wav`, and falls back to a cached procedural cue when
neither file exists:

- `bottle_pickup`
- `bottle_place`
- `footstep`
- `counter_bell`

Files are optional. Existing recordings under `assets/audio/original/` are used
for matching cues when present; otherwise the procedural synthesizer is used.
Spatial playback uses inverse-distance attenuation on the `SFX3D` bus.
