#!/usr/bin/env python3
"""Generate PPS's original audio assets (stdlib only, no dependencies).

Every file under assets/audio/original/ is produced by this script. There is no
third-party audio anywhere in the project: nothing is sampled, nothing is
downloaded, nothing carries an external licence. The sounds are synthesised
approximations — a service bell is an inharmonic struck tone, a footstep is a
filtered noise burst with a low thump, room tone is shaped noise with a quiet
HVAC hum. They are functional game audio, not field recordings.

Honest limits (also recorded in AUDIO_REGISTER.json):
  * ambience_distant_street.wav is a synthesised "distant traffic" approximation.
    It is NOT a recording of a Ghanaian market street and must not be described
    as one anywhere in the docs or the UI.
  * The ambience beds loop seamlessly (crossfaded noise, loop-safe tremolo) and
    carry no mains hum: a 50 Hz drone reads as a fault, not as a room.
  * No voice is generated here: spoken dialogue uses the operating system's own
    speech voices at runtime (scripts/audio/speech.gd). Menu music is generated
    by tools/audio/generate_music.py, a separate tool. The GDD (§10) still
    forbids music during consultations.
  * UI sounds are quiet, short and non-musical, per GDD §10.

Run from the repo root: python3 tools/audio/generate_audio.py
Deterministic: no randomness without a seed; re-running reproduces the same bytes.
"""

import json
import math
import struct
import wave
from pathlib import Path

RATE = 22050
ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "assets" / "audio" / "original"

# --------------------------------------------------------------------------
# tiny synth toolkit
# --------------------------------------------------------------------------


def _env(t, attack, decay):
    if t < attack:
        return t / attack if attack > 0 else 1.0
    return math.exp(-(t - attack) / decay)


def sine(freq, t, phase=0.0):
    return math.sin(2 * math.pi * freq * t + phase)


def tone(freq, dur, *, attack=0.005, decay=None, amp=0.5, harmonics=()):
    decay = decay if decay is not None else dur / 3
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        v = sine(freq, t)
        for h, a in harmonics:
            v += a * sine(freq * h, t)
        v *= _env(t, attack, decay) * amp
        out.append(v)
    return out


def noise_burst(dur, *, cutoff=1200.0, amp=0.4, attack=0.001, decay=None, seed=1234):
    decay = decay if decay is not None else dur / 4
    n = int(RATE * dur)
    rng = _LinearCongruential(seed)
    prev = 0.0
    one = math.exp(-2 * math.pi * cutoff / RATE)
    out = []
    for i in range(n):
        t = i / RATE
        white = rng.next() * 2 - 1
        prev = one * prev + (1 - one) * white  # one-pole lowpass
        out.append(prev * _env(t, attack, decay) * amp)
    return out


def sweep(f0, f1, dur, *, amp=0.3, attack=0.02, decay=None, lowpass=2500.0, seed=77):
    decay = decay if decay is not None else dur / 2
    n = int(RATE * dur)
    one = math.exp(-2 * math.pi * lowpass / RATE)
    prev = 0.0
    rng = _LinearCongruential(seed)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        frac = i / max(n - 1, 1)
        f = f0 + (f1 - f0) * frac
        phase += 2 * math.pi * f / RATE
        white = rng.next() * 2 - 1
        prev = one * prev + (1 - one) * white
        v = (math.sin(phase) * 0.6 + prev * 0.4) * _env(t, attack, decay) * amp
        out.append(v)
    return out


def concat(*clips):
    out = []
    for c in clips:
        out.extend(c)
    return out


def silence(dur):
    return [0.0] * int(RATE * dur)


def mix(*clips):
    n = max(len(c) for c in clips)
    out = [0.0] * n
    for c in clips:
        for i, v in enumerate(c):
            out[i] += v
    peak = max(1.0, max(abs(v) for v in out))
    return [v / peak for v in out]


def normalize(clip, peak=0.89):
    m = max(abs(v) for v in clip) or 1.0
    return [v / m * peak for v in clip]


def seamless_noise(dur, *, cutoff, amp, xfade=1.5, seed=1234):
    """A noise bed that loops without a seam.

    Filtered noise has no period, so its end cannot simply meet its start: render
    an extra ``xfade`` seconds and fold that tail over the beginning with a linear
    crossfade. The result is exactly ``dur`` long and continuous across the loop
    point, which is the difference between room tone and a hole every twelve
    seconds. The previous beds were faded in and out at both edges and re-armed on
    `finished`, so they dipped to silence once per loop — audible as pumping.
    """
    total = dur + xfade
    raw = noise_burst(total, cutoff=cutoff, amp=amp, attack=1e-6, decay=1e9, seed=seed)
    n = int(RATE * dur)
    x = int(RATE * xfade)
    out = raw[:n]
    for i in range(x):
        g = i / x
        out[i] = raw[i] * g + raw[n + i] * (1.0 - g)
    return out


def lfo(dur, cycles, low, high):
    """Loop-safe tremolo: exactly ``cycles`` over the file, so the loop point is
    at the same phase as the start."""
    n = int(RATE * dur)
    return [low + (high - low) * 0.5 * (1.0 + math.sin(2 * math.pi * cycles * i / n))
            for i in range(n)]


def modulate(clip, env):
    return [a * b for a, b in zip(clip, env)]


def fade_edges(clip, seconds=0.06):
    n = int(RATE * seconds)
    n = min(n, len(clip) // 2)
    out = list(clip)
    for i in range(n):
        g = i / n
        out[i] *= g
        out[-1 - i] *= g
    return out


class _LinearCongruential:
    def __init__(self, seed):
        self.state = seed % (2**31)

    def next(self):
        self.state = (1103515245 * self.state + 12345) % (2**31)
        return self.state / 2**31


def write_wav(name, clip):
    path = OUT / name
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in clip)
    with wave.open(str(path), "wb") as fh:
        fh.setnchannels(1)
        fh.setsampwidth(2)
        fh.setframerate(RATE)
        fh.writeframes(frames)
    return path


# --------------------------------------------------------------------------
# the assets
# --------------------------------------------------------------------------
#: Provenance for the supplied tracks. Keyed by file name; the register is generated
#: from this table, so a track cannot be described in one place and shipped from
#: another. Details as given by the project owner on 2026-12-19.
#:
#: Both Westlife recordings and the Fameye single are commercial releases: the
#: copyright line below states who owns them, which is not the same thing as
#: permission to redistribute them.
CLEARANCE_NOTE = ("Commercial recording. The rights holder is stated above; no licence "
                  "to redistribute has been recorded. Fine for a private teaching build; "
                  "public distribution, sale or streaming needs clearance from the rights "
                  "holder first. The file can be swapped without touching code.")

SUPPLIED_MUSIC = {
    "GEN Z III.ogg": {
        "title": "GEN Z III",
        "artists": "Fameye featuring ManamePee and AlorG",
        "release": "single, released 2026-12-10",
        "copyright": "\u2117 2026 Fameye Worldwide, under exclusive licence to ONErpm",
        "credits": "Produced by Kux; mixed and mastered by LiquidBeatz",
        "clearance": CLEARANCE_NOTE,
    },
    "MANDY.ogg": {
        "title": "Mandy",
        "artists": "Westlife",
        "release": "single, released 2003-11-17; also on the album Turnaround",
        "copyright": "\u2117 2003 BMG UK & Ireland Ltd., distributed by Sony Music "
                     "Entertainment / RCA Records",
        "credits": "Written by Scott English and Richard Kerr; published by Chappell-Morris "
                   "Music / EMI Music Publishing; produced by Steve Mac",
        "clearance": CLEARANCE_NOTE,
    },
    "SOLIDAD.ogg": {
        "title": "Soledad",
        "artists": "Westlife",
        "release": "album Coast to Coast, released 2000-11-06",
        "copyright": "\u2117 2000 BMG Entertainment International UK & Ireland Limited, "
                     "distributed by Sony Music Entertainment / RCA Records",
        "credits": "Written by Rami Yacoub, Andreas Carlsson and K.C. Porter; produced by "
                   "David Kreuger and Per Magnusson",
        "clearance": CLEARANCE_NOTE,
        "note": ("The file is named SOLIDAD after the delivery; the song is \"Soledad\". "
                 "Renaming it is playlist-neutral - it still sorts third."),
    },
}


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    sounds = {}

    # --- UI: quiet, short, non-musical (GDD §10)
    sounds["ui_click.wav"] = normalize(concat(tone(1750, 0.035, attack=0.001, decay=0.012, amp=0.32),
                                               silence(0.025)), 0.5)
    sounds["ui_hover.wav"] = normalize(tone(2300, 0.018, attack=0.001, decay=0.008, amp=0.07), 0.12)
    sounds["ui_confirm.wav"] = normalize(concat(tone(880, 0.05, attack=0.002, decay=0.02, amp=0.4),
                                                 silence(0.03),
                                                 tone(1318, 0.07, attack=0.002, decay=0.03, amp=0.4)), 0.6)
    sounds["ui_back.wav"] = normalize(tone(620, 0.06, attack=0.002, decay=0.025, amp=0.4), 0.5)
    sounds["ui_panel_open.wav"] = normalize(sweep(500, 900, 0.10, amp=0.16, attack=0.015, decay=0.05), 0.35)
    sounds["ui_panel_close.wav"] = normalize(sweep(900, 500, 0.10, amp=0.16, attack=0.015, decay=0.05), 0.35)
    sounds["ui_toggle_on.wav"] = normalize(tone(1000, 0.03, attack=0.001, decay=0.012, amp=0.35), 0.5)
    sounds["ui_toggle_off.wav"] = normalize(tone(760, 0.03, attack=0.001, decay=0.012, amp=0.35), 0.5)
    sounds["ui_error.wav"] = normalize(concat(tone(220, 0.09, attack=0.002, decay=0.04, amp=0.45),
                                               silence(0.05),
                                               tone(220, 0.09, attack=0.002, decay=0.04, amp=0.45)), 0.6)
    sounds["ui_notice.wav"] = normalize(tone(1046, 0.18, attack=0.002, decay=0.10, amp=0.4,
                                             harmonics=((2.01, 0.3),)), 0.55)
    sounds["ui_safety.wav"] = normalize(concat(tone(330, 0.14, attack=0.002, decay=0.07, amp=0.5, harmonics=((2.0, 0.25),)),
                                               silence(0.04),
                                               tone(247, 0.20, attack=0.002, decay=0.10, amp=0.5, harmonics=((2.0, 0.25),))), 0.65)

    # --- ambience: seamless loops, quiet, no electrical hum
    # A 50/60 Hz drone reads as a fault rather than as a room, and the previous
    # beds faded to silence at both edges so every loop had a hole in it. These
    # are one continuous bed each, modulated by a loop-safe tremolo so the ear
    # hears air moving instead of a held noise floor.
    room = modulate(seamless_noise(12.0, cutoff=430.0, amp=0.13, seed=9),
                    lfo(12.0, 2, 0.62, 1.0))
    sounds["ambience_pharmacy_room.wav"] = normalize(room, 0.20)
    street = modulate(seamless_noise(12.0, cutoff=240.0, amp=0.15, seed=31),
                      lfo(12.0, 3, 0.45, 1.0))
    sounds["ambience_distant_street.wav"] = normalize(street, 0.16)

    # --- objects
    sounds["counter_bell.wav"] = normalize(
        mix(tone(2093, 0.6, attack=0.001, decay=0.22, amp=0.5),
            tone(2750, 0.6, attack=0.001, decay=0.16, amp=0.35),
            tone(3710, 0.6, attack=0.001, decay=0.10, amp=0.22)), 0.75)
    sounds["door_open.wav"] = normalize(concat(
        noise_burst(0.05, cutoff=900.0, amp=0.25, seed=101),
        sweep(700, 950, 0.35, amp=0.10, attack=0.05, decay=0.25, lowpass=1400.0, seed=102),
        noise_burst(0.08, cutoff=500.0, amp=0.3, decay=0.05, seed=103)), 0.6)
    sounds["door_close.wav"] = normalize(concat(
        noise_burst(0.06, cutoff=700.0, amp=0.28, seed=111),
        tone(95, 0.16, attack=0.002, decay=0.09, amp=0.5),
        noise_burst(0.04, cutoff=1600.0, amp=0.22, decay=0.02, seed=112)), 0.6)

    # --- footsteps (hard floor: tile/polished concrete)
    for idx, freq in enumerate((82, 74, 88, 70), start=1):
        sounds[f"footstep_hard_0{idx}.wav"] = normalize(mix(
            noise_burst(0.09, cutoff=750.0, amp=0.5, decay=0.035, seed=200 + idx),
            tone(freq, 0.11, attack=0.001, decay=0.055, amp=0.55)), 0.7)

    # --- equipment
    sounds["equipment_confirm.wav"] = normalize(tone(1568, 0.09, attack=0.002, decay=0.05, amp=0.4), 0.5)
    sounds["label_printer.wav"] = normalize(concat(
        *[noise_burst(0.035, cutoff=2400.0, amp=0.35, decay=0.012, seed=300 + i) + silence(0.045)
          for i in range(8)],
        noise_burst(0.05, cutoff=3200.0, amp=0.4, decay=0.02, seed=399)), 0.6)
    sounds["bp_inflate.wav"] = normalize(concat(
        sweep(200, 750, 1.1, amp=0.22, attack=0.25, decay=2.0, lowpass=900.0, seed=401),
        sweep(750, 180, 0.35, amp=0.18, attack=0.01, decay=0.16, lowpass=700.0, seed=402)), 0.55)
    sounds["scale_beep.wav"] = normalize(concat(tone(2093, 0.07, attack=0.002, decay=0.035, amp=0.4),
                                                 silence(0.09),
                                                 tone(2093, 0.07, attack=0.002, decay=0.035, amp=0.4)), 0.55)
    sounds["thermometer_beep.wav"] = normalize(concat(tone(1975, 0.055, attack=0.002, decay=0.025, amp=0.4),
                                                      silence(0.055),
                                                      tone(1975, 0.055, attack=0.002, decay=0.025, amp=0.4)), 0.55)
    sounds["page_turn.wav"] = normalize(noise_burst(0.16, cutoff=1900.0, amp=0.3, attack=0.03, decay=0.07, seed=501), 0.45)

    written = []
    for name, clip in sorted(sounds.items()):
        path = write_wav(name, clip)
        written.append({"file": f"assets/audio/original/{name}",
                        "seconds": round(len(clip) / RATE, 3),
                        "bytes": path.stat().st_size})

    # Supplied music is not generated, but it is still an asset in the project, and
    # the one thing that must never drift is where it came from. The folder is
    # scanned rather than the list being typed, so a new delivery is registered by
    # existing — and a delivery nobody described shows up as "NOT RECORDED" instead
    # of being quietly trusted.
    supplied = []
    music_dir = ROOT / "assets" / "audio" / "music"
    for path in sorted(music_dir.glob("*")):
        if path.suffix.lower() not in (".ogg", ".mp3", ".wav"):
            continue
        credit = dict(SUPPLIED_MUSIC.get(path.name, {}))
        entry = {
            "file": path.relative_to(ROOT).as_posix(),
            "bytes": path.stat().st_size,
            "played_in": "menus only (res://scenes/ui/); ADR-014, ADR-016",
        }
        entry.update(credit if credit else {
            "licence": ("NOT RECORDED — title, author and licence must be written here "
                        "before release; shipping music without that is how a project "
                        "loses the right to its own soundtrack."),
        })
        supplied.append(entry)

    register = {
        "schema_version": 1,
        "generated_by": "tools/audio/generate_audio.py",
        "note": ("Every file in this directory is synthesised in-repo by the generator above. "
                 "No third-party audio, no samples, no downloads. Licence: original to this project "
                 "(effectively CC0 for the audio files themselves). Menu music is not generated by "
                 "this script: supplied tracks live in assets/audio/music/ and the generated fallback "
                 "in assets/audio/music/ and generated fallback in assets/audio/music/fallback/, "
                 "made by tools/audio/generate_music.py (ADR-014, ADR-015). Supplied music is "
                 "listed under supplied_music, with its licence outstanding."),
        "limitations": [
            "ambience_distant_street.wav is a synthesised distant-traffic approximation, "
            "not a recording of any real place and not verifiably Ghanaian.",
            "No voice file is included, by design: spoken dialogue is produced at runtime by "
            "the operating system's own speech voices (scripts/audio/speech.gd, ADR-015). The "
            "patient's words are always on screen as well, so a machine with no synthesiser "
            "loses the voice and not the case.",
            "The two ambience beds are 12 s seamless loops with no mains hum and no edge fade; "
            "they must be imported with edit/loop_mode=1 and must not be re-armed on finish. No "
            "scene plays them: room tone was removed after it was reported as a bad background "
            "sound, so the game has no continuous sound anywhere (ADR-016). They remain for a "
            "scene that opts in with ambience_key.",
            "The GDD still forbids music during consultations; the pharmacy keeps room tone only.",
            "UI sounds are quiet, short and non-musical (GDD section 10)."
        ],
        "files": written,
        "supplied_music": supplied,
    }
    (ROOT / "assets" / "audio" / "AUDIO_REGISTER.json").write_text(
        json.dumps(register, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    total = sum(f["bytes"] for f in written)
    print(f"wrote {len(written)} files, {total/1024:.0f} KiB total")
    return 0


if __name__ == "__main__":
    raise SystemExit(build())
