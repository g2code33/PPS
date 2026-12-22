#!/usr/bin/env python3
"""Deterministically synthesize short PPS cues with Python's stdlib only.

Outputs are original project-generated PCM WAVs (CC0 dedication by project).
Existing UI cues are reused; this adds five gameplay cues and a quiet room bed.
"""
from __future__ import annotations
import math
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/audio/original"
RATE = 22050

def synth(name: str, seconds: float, tones: tuple[tuple[float, float], ...], noise: float = 0.0,
          loop: bool = False, gain: float = 0.20) -> None:
    count = round(seconds * RATE)
    samples = bytearray()
    for i in range(count):
        t = i / RATE
        edge = min(1.0, t / 0.012, (seconds - t) / 0.025) if not loop else 1.0
        value = sum(amp * math.sin(2 * math.pi * hz * t) for hz, amp in tones)
        # Deterministic pseudo-noise from a hash-like integer sequence.
        n = (((i * 1103515245 + 12345) >> 16) & 32767) / 16383.5 - 1.0
        value = max(-1.0, min(1.0, value + noise * n)) * max(0.0, edge) * gain
        samples.extend(int(value * 32767).to_bytes(2, "little", signed=True))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE); f.writeframes(samples)

def synth_voice(name: str, fundamental: float, formants: tuple[float, float], duration: float = 0.075) -> None:
    """Soft, short, low-pass formant-like synthetic vowel. No samples or dependencies."""
    count = round(duration * RATE)
    samples = bytearray()
    lowpass = 0.0
    for i in range(count):
        t = i / RATE
        edge = min(1.0, t / 0.014, (duration - t) / 0.020)
        raw = 0.0
        for harmonic in range(1, 11):
            frequency = fundamental * harmonic
            formant_gain = (0.62 * math.exp(-((frequency - formants[0]) / 450.0) ** 2)
                            + 0.38 * math.exp(-((frequency - formants[1]) / 620.0) ** 2))
            raw += math.sin(2 * math.pi * frequency * t) * formant_gain / harmonic
        lowpass += 0.30 * (raw - lowpass)
        value = max(-1.0, min(1.0, lowpass * edge * 0.12))
        samples.extend(int(value * 32767).to_bytes(2, "little", signed=True))
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE); f.writeframes(samples)

if __name__ == "__main__":
    for index, (hz, formants) in enumerate([
        (175.0, (700.0, 1200.0)), (182.0, (500.0, 1500.0)),
        (190.0, (800.0, 1100.0)), (198.0, (450.0, 1800.0)),
        (205.0, (650.0, 1400.0)), (214.0, (900.0, 1300.0)),
    ], 1):
        synth_voice("voice_cadence_%02d.wav" % index, hz, formants)
    synth("prescription_stamp.wav", .24, ((115, .7), (230, .2)), noise=.22, gain=.28)
    synth("barcode_scan.wav", .16, ((1450, .42), (2100, .2)), gain=.14)
    synth("pill_bottle_clink.wav", .28, ((780, .5), (1190, .27), (1690, .12)), noise=.04, gain=.18)
    synth("dispense_bag.wav", .42, ((420, .1), (960, .12)), noise=.18, gain=.14)
    synth("door_chime.wav", .75, ((880, .24), (1174.66, .16), (1568, .08)), gain=.16)
    synth("ambience_hvac.wav", 8.0, ((60, .012), (120, .006)), noise=.012, loop=True, gain=.07)
    print("Generated six gameplay cues and six cadence syllables in", OUT)
