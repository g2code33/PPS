# Menu music

The game plays **one** track: a looping menu theme that starts on the splash screen
and fades out when the pharmacy scene loads (GDD §10 forbids music during a
consultation). `scripts/audio/music_director.gd` owns it.

## What belongs here

Exactly one audio file, named `menu_theme` with one of these extensions:

| File | Notes |
| --- | --- |
| `menu_theme.ogg` | preferred — smallest at the same quality |
| `menu_theme.mp3` | accepted |
| `menu_theme.wav` | accepted, but large; convert before committing |

Any other `.ogg` / `.mp3` / `.wav` in this folder is picked up as a fallback, in
alphabetical order, so a differently-named delivery still plays. `.m4a`, `.aac`
and `.flac` are **not** supported by Godot's audio importer and must be converted
first:

```sh
ffmpeg -i "GEN Z III.m4a" -c:a libvorbis -q:a 5 assets/audio/music/menu_theme.ogg
```

## Provenance

Unlike `assets/audio/original/`, which is synthesised in-repo by
`tools/audio/generate_audio.py` and licensed CC0, this folder holds supplied
music. Record the track's title, author and licence in
`assets/audio/AUDIO_REGISTER.json` when a file lands here — shipping music without
its licence recorded is how a project ends up unable to prove it may use its own
soundtrack.
