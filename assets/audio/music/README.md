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

## What is in the folder now

The three tracks supplied by the project owner, converted from `.m4a` (AAC) to
Ogg Vorbis at the same sample rate and stereo, video/cover streams dropped:

| File | Length | Size | Order |
| --- | --- | --- | --- |
| `GEN Z III.ogg` | 3:37 | 3.3 MB | 1st |
| `MANDY.ogg` | 3:21 | 2.9 MB | 2nd |
| `SOLIDAD.ogg` | 3:59 | 3.6 MB | 3rd |

They play in that order, then loop.

### Provenance

| File | Title / artist | Copyright | Credits |
| --- | --- | --- | --- |
| `GEN Z III.ogg` | "GEN Z III" — Fameye featuring ManamePee and AlorG | ℗ 2026 Fameye Worldwide, under exclusive licence to ONErpm · single, 2026-12-10 | Produced by Kux; mixed and mastered by LiquidBeatz |
| `MANDY.ogg` | "Mandy" — Westlife | ℗ 2003 BMG UK & Ireland Ltd., distributed by Sony Music Entertainment / RCA Records · single, 2003-11-17 (album *Turnaround*) | Scott English / Richard Kerr; Chappell-Morris Music / EMI Music Publishing; produced by Steve Mac |
| `SOLIDAD.ogg` | "Soledad" — Westlife | ℗ 2000 BMG Entertainment International UK & Ireland Limited, distributed by Sony Music Entertainment / RCA Records · album *Coast to Coast*, 2000-11-06 | Rami Yacoub, Andreas Carlsson, K.C. Porter; produced by David Kreuger and Per Magnusson |

The file is named `SOLIDAD` after the delivery; the song is "Soledad".

**These are commercial recordings, and the copyright lines say who owns them — they
are not a grant of permission.** No redistribution licence is recorded. A private
teaching build is one thing; publishing, selling or streaming the game needs
clearance from the rights holders first. The same details are machine-readable in
`../AUDIO_REGISTER.json` → `supplied_music`, and every track can be swapped without
touching code.

`SOLIDAD.m4a` carried an embedded cover image; the conversion used `-vn` so the
file is Vorbis audio only. A "video" stream in an audio file makes Godot's Ogg
importer refuse it, or worse, import a theora video that no AudioStreamPlayer can
play.

## The fallback (`fallback/`)

`fallback/menu_theme.ogg` is **generated**, not supplied: eight bars at 64 BPM
(30.0 s), Am7 – Fmaj7 – Cmaj7 – G6, 22.05 kHz mono, peak 0.72, written by
`tools/audio/generate_music.py`:

```sh
python3 tools/audio/generate_music.py   # needs ffmpeg on PATH for the OGG step
```

It is now **dormant**: the folder above holds three tracks, so the fallback is never
reached. It exists so the first screen is never silent if that folder is ever
emptied, and it is deliberately duller than a real track so nobody mistakes it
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
