# Menu music

The game plays **one** track: a looping menu theme that starts on the splash screen
and fades out when the pharmacy scene loads (GDD §10 forbids music during a
consultation). `scripts/audio/music_director.gd` owns it.

## What belongs here

The menu soundtrack: **every** `.ogg` / `.mp3` / `.wav` in this folder is played,
in order, as one playlist that loops. Adding a track is dropping a file in — no
code change.

Order is fixed, not shuffled: files named `menu_theme.*` play first (a single-file
delivery keeps working), then everything else alphabetically. GDD §6 makes a
repeatable run a requirement, and a soundtrack that picks differently each launch
would make a bug report irreproducible for no benefit.

| Extension | Notes |
| --- | --- |
| `.ogg` | preferred — smallest at the same quality |
| `.mp3` | accepted |
| `.wav` | accepted, but large; convert before committing |

`.m4a`, `.aac` and `.flac` are **not** supported by Godot's audio importer and must
be converted first:

```sh
for f in "GEN Z III" "MANDY" "SOLIDAD"; do
  ffmpeg -i "$f.m4a" -c:a libvorbis -q:a 5 "assets/audio/music/$f.ogg"
done
```

Keep the delivered names (spaces are fine in a Godot resource path). The loader
sorts them alphabetically, so `GEN Z III`, `MANDY`, `SOLIDAD` play in that order.

## The fallback (`fallback/`)

`fallback/menu_theme.ogg` is **generated**, not supplied: eight bars at 64 BPM
(30.0 s), Am7 – Fmaj7 – Cmaj7 – G6, 22.05 kHz mono, peak 0.72, written by
`tools/audio/generate_music.py`:

```sh
python3 tools/audio/generate_music.py   # needs ffmpeg on PATH for the OGG step
```

It exists so the first screen is never silent while a licensed soundtrack is still
on its way, and it is deliberately duller than a real track so nobody mistakes it
for one. The loader prefers **this folder**: as soon as one `.ogg` / `.mp3` / `.wav`
lands above `fallback/`, the generated theme stops being used and may be deleted.
Its `.import` sets `loop=true` (the piece is written to loop without a seam); do not
copy that flag onto a supplied song, which is expected to end and hand over.

## Provenance

Unlike `assets/audio/original/`, which is synthesised in-repo by
`tools/audio/generate_audio.py` and licensed CC0, this folder holds supplied
music. Record the track's title, author and licence in
`assets/audio/AUDIO_REGISTER.json` when a file lands here — shipping music without
its licence recorded is how a project ends up unable to prove it may use its own
soundtrack.
