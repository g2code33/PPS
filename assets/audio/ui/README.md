# Optional UI audio overrides

Drop a custom `.ogg` or `.wav` here using one of these cue stems. The AudioManager
checks `.ogg` first, then `.wav`, and falls back to a cached procedural cue when
neither file exists:

- `ui_hover`
- `ui_click`
- `ui_tab`
- `ui_open`
- `ui_close`
- `ui_back`
- `rx_stamp`
- `clinical_success`
- `clinical_error`
- `level_up`
- `dialogue_blip`

Files are optional. Existing recordings under `assets/audio/original/` are used
for matching cues when present; otherwise the procedural synthesizer is used.
