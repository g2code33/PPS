#!/usr/bin/env python3
"""Generate the menu theme (stdlib only, no dependencies, deterministic).

Why this exists
---------------
The soundtrack supplied for the game could not be transferred into the build
environment, and Godot cannot import the delivered format (`.m4a`) anyway. The
game must not boot silent waiting for it, and it must not ship a scream of a
placeholder either, so this tool synthesises a real piece: a slow, warm, eight-bar
loop for a pharmacy waiting room. It is original to this project, like everything
else in `assets/audio/`, and is used only as a **fallback** — a supplied track in
`assets/audio/music/` always takes precedence (see `music_director.gd`).

How it loops
------------
Everything is written in *circular* time: a note that starts three seconds before
the end is added with wrap-around indexing, so its release continues into the start
of the file instead of being cut off. The loop point is therefore continuous by
construction, with no crossfade and no lost tail.

Output
------
`build/audio/menu_theme.wav` (44.1 kHz would be larger for no audible gain at this
material; 22.05 kHz mono keeps the source under 1.4 MB and is what the rest of the
project's audio uses).

The committed native asset is `assets/audio/music/fallback/menu_theme.ogg`, produced
from that WAV with:

    ffmpeg -y -i build/audio/menu_theme.wav -c:a libvorbis -q:a 5 \
        assets/audio/music/fallback/menu_theme.ogg

The Web build uses `assets/audio/music/fallback/menu_theme.wav` because its imported
OGG loader is unavailable. That PCM fallback is committed too; `build/` remains
ignored. Re-running this script reproduces the same WAV bytes.

Run from the repo root: python3 tools/audio/generate_music.py
"""

from __future__ import annotations

import math
import struct
import subprocess
import shutil
import wave
from pathlib import Path

RATE = 22050
ROOT = Path(__file__).resolve().parent.parent.parent
OUT_WAV = ROOT / "build" / "audio" / "menu_theme.wav"
OUT_WEB_WAV = ROOT / "assets" / "audio" / "music" / "fallback" / "menu_theme.wav"
OUT_OGG = ROOT / "assets" / "audio" / "music" / "fallback" / "menu_theme.ogg"

BPM = 64.0
BEAT = 60.0 / BPM
BAR = BEAT * 4.0
BARS = 8
DURATION = BAR * BARS            # 30 s at 64 BPM
FRAMES = int(RATE * DURATION)


# ---------------------------------------------------------------------------
# toolkit
# ---------------------------------------------------------------------------

def midi(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def add(buf: list[float], start: float, clip: list[float]) -> None:
    """Add a clip into the buffer in circular time, so tails wrap to the start."""
    offset = int(start * RATE) % FRAMES
    for i, value in enumerate(clip):
        buf[(offset + i) % FRAMES] += value


def pad(freq: float, dur: float, *, amp: float) -> list[float]:
    """Warm sustained tone: octave-spaced partials, slow swell, long release."""
    n = int(RATE * dur)
    attack = 0.9 * RATE
    release = 1.1 * RATE
    out = []
    for i in range(n):
        t = i / RATE
        env = 1.0
        if i < attack:
            env = i / attack
        elif i > n - release:
            env = max(0.0, (n - i) / release)
        # A gentle vibrato keeps a held chord from sounding like a test tone.
        vib = 1.0 + 0.0016 * math.sin(2 * math.pi * 5.2 * t)
        phase = 2 * math.pi * freq * vib * t
        v = (math.sin(phase)
             + 0.22 * math.sin(2 * phase)
             + 0.07 * math.sin(3 * phase))
        out.append(v * env * amp * 0.5)
    return out


def bell(freq: float, *, amp: float = 0.09, decay: float = 1.7) -> list[float]:
    """Struck tone with a soft attack: the melody voice, felt rather than bright."""
    dur = decay * 2.6
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.008) * math.exp(-t / decay)
        phase = 2 * math.pi * freq * t
        v = math.sin(phase) + 0.26 * math.sin(2.01 * phase) + 0.05 * math.sin(3.02 * phase)
        out.append(v * env * amp)
    return out


def bass(freq: float, dur: float, *, amp: float = 0.12) -> list[float]:
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.02) * math.exp(-t / (dur * 0.55))
        out.append(math.sin(2 * math.pi * freq * t) * env * amp)
    return out


def normalise(buf: list[float], peak: float = 0.72) -> list[float]:
    top = max(abs(v) for v in buf) or 1.0
    return [v / top * peak for v in buf]


def soft_clip(buf: list[float]) -> list[float]:
    # tanh-shaped, so nothing ever reaches the hard limit and the loop has no
    # digital crackle at its loudest chord.
    return [math.tanh(v * 1.15) / math.tanh(1.15) for v in buf]


# ---------------------------------------------------------------------------
# the piece
# ---------------------------------------------------------------------------

#: Four two-bar chords: Am7, Fmaj7, Cmaj7, G6. Nothing exotic — this is a waiting
#: room, and a student has to be able to think while it plays.
CHORDS = [
    {"root": 45, "voices": (57, 60, 64, 67), "colour": (72, 76)},
    {"root": 41, "voices": (53, 57, 60, 64), "colour": (69, 72)},
    {"root": 36, "voices": (48, 52, 55, 59), "colour": (67, 71)},
    {"root": 43, "voices": (55, 59, 62, 64), "colour": (67, 71)},
]


def build() -> list[float]:
    buf = [0.0] * FRAMES
    chord_len = BAR * 2.0

    for index, chord in enumerate(CHORDS):
        start = index * chord_len
        # Pad: the chord, held for its two bars plus the release the envelope owns.
        for note in chord["voices"]:
            add(buf, start, pad(midi(note), chord_len + 1.2, amp=0.085))
        # Bass: root on the downbeat, again halfway through the second bar.
        add(buf, start, bass(midi(chord["root"]), BAR, amp=0.13))
        add(buf, start + BAR + BEAT * 2.0, bass(midi(chord["root"]), BAR * 0.8, amp=0.09))
        # Melody: two colour tones per chord, placed off the beat so it breathes.
        colours = chord["colour"]
        add(buf, start + BEAT * 1.5, bell(midi(colours[0])))
        add(buf, start + BAR + BEAT * 2.5, bell(midi(colours[1]), amp=0.075))

    return normalise(soft_clip(normalise(buf, 0.95)), 0.72)


def write_wav(path: Path, clip: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in clip)
    with wave.open(str(path), "wb") as fh:
        fh.setnchannels(1)
        fh.setsampwidth(2)
        fh.setframerate(RATE)
        fh.writeframes(frames)


def to_ogg(wav_path: Path, ogg_path: Path) -> bool:
    """Convert with ffmpeg when it is on PATH; the repository keeps the OGG only."""
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        print("ffmpeg not found: WAV written, OGG not regenerated.")
        print(f"  ffmpeg -y -i {wav_path.relative_to(ROOT)} -c:a libvorbis -q:a 5 "
              f"{ogg_path.relative_to(ROOT)}")
        return False
    ogg_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(wav_path),
                    "-c:a", "libvorbis", "-q:a", "5", str(ogg_path)], check=True)
    return True


def main() -> int:
    clip = build()
    write_wav(OUT_WAV, clip)
    write_wav(OUT_WEB_WAV, clip)
    print(f"wrote {OUT_WAV.relative_to(ROOT)} and {OUT_WEB_WAV.relative_to(ROOT)} "
          f"({OUT_WAV.stat().st_size / 1024:.0f} KiB, {DURATION:.1f} s)")
    if to_ogg(OUT_WAV, OUT_OGG):
        print(f"wrote {OUT_OGG.relative_to(ROOT)} "
              f"({OUT_OGG.stat().st_size / 1024:.0f} KiB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
