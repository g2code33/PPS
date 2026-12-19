#!/usr/bin/env python3
"""Procedural, seamlessly tiling surface textures for the PPS pharmacy.

    python3 tools/textures/generate_textures.py

Writes assets/textures/<kind>_albedo.jpg and <kind>_normal.png. Everything is
generated from FFT noise and simple patterns (no third-party imagery, no
licence exposure, zero cost). Albedo maps are *detail multipliers*: they are
normalised so that their mean is 1.0 and are multiplied by each material's
existing baseColorFactor in glTF, so the palette in the specs is unchanged
while the surface gains real variation (grout, grain, fibre, brushing).

Noise is periodic by construction (inverse FFT), so every map tiles with no
seams. Normal maps follow the glTF/OpenGL convention (+Y up).
"""
from pathlib import Path
import numpy as np
from PIL import Image

LINEAR_MEAN = 0.85   # mean linear value stored; texturizer divides baseColorFactor by this
OUT = Path(__file__).resolve().parents[2] / "assets" / "textures"


def pnoise(n, beta, seed, aniso=(1.0, 1.0)):
    """Periodic 1/f^beta noise, zero mean, unit std. aniso=(ay, ax) stretches."""
    rng = np.random.default_rng(seed)
    F = np.fft.fft2(rng.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * aniso[0]
    fx = np.fft.fftfreq(n)[None, :] * aniso[1]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1.0
    F *= f ** (-beta)
    F[0, 0] = 0
    o = np.fft.ifft2(F).real
    return (o - o.mean()) / (o.std() + 1e-9)


def grid(n):
    y, x = np.mgrid[0:n, 0:n] / n
    return y, x


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    nx, ny, nz = -gx * strength, gy * strength, np.ones_like(h)
    L = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    n = np.stack([nx / L, ny / L, nz / L], -1)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


# --- surface recipes: each returns (albedo multiplier HxWx3 float, height HxW) --

def tile(n):
    y, x = grid(n)
    tiles = 2                                  # texture spans 1.2 m = 2 x 600 mm
    ty, tx = (y * tiles) % 1.0, (x * tiles) % 1.0
    d = np.minimum.reduce([tx, 1 - tx, ty, 1 - ty])          # distance to nearest edge
    grout_w = 0.0035 * tiles                                  # ~3 mm
    grout = 1 - smooth(d, grout_w * 0.6, grout_w * 1.4)
    tid = (np.floor(y * tiles) * tiles + np.floor(x * tiles)).astype(int)
    rng = np.random.default_rng(7)
    per_tile = rng.uniform(-0.035, 0.035, tiles * tiles)[tid]
    mott = pnoise(n, 1.6, 11) * 0.028 + pnoise(n, 0.4, 12) * 0.012
    veins = np.abs(np.sin((x * 3 + y * 5) * np.pi * 2 + pnoise(n, 2.2, 13) * 2.2))
    veins = (1 - smooth(veins, 0.0, 0.12)) * 0.03
    a = 1 + per_tile + mott - veins
    a = a * (1 - grout * 0.45) + grout * 0.0
    h = -grout * 1.0 + pnoise(n, 0.8, 14) * 0.02
    return np.repeat(a[..., None], 3, -1), h


def plaster(n):
    a = 1 + pnoise(n, 1.9, 21) * 0.022 + pnoise(n, 0.5, 22) * 0.012
    h = pnoise(n, 1.3, 23) * 0.5 + pnoise(n, 0.3, 24) * 0.2
    return np.repeat(a[..., None], 3, -1), h


def ceiling(n):
    y, x = grid(n)
    tiles = 2
    ty, tx = (y * tiles) % 1.0, (x * tiles) % 1.0
    d = np.minimum.reduce([tx, 1 - tx, ty, 1 - ty])
    seam = 1 - smooth(d, 0.004, 0.012)
    fis = pnoise(n, 1.4, 31)
    fissure = smooth(fis, 0.9, 1.7)                          # irregular dark fissures
    pin = pnoise(n, 0.2, 32)
    pins = smooth(pin, 1.9, 2.4)                              # sparse pinholes
    a = 1 + pnoise(n, 1.2, 33) * 0.03 - fissure * 0.10 - pins * 0.18 - seam * 0.25
    h = -fissure * 0.5 - pins * 0.8 - seam * 1.0
    return np.repeat(a[..., None], 3, -1), h


def laminate(n):
    speck = pnoise(n, 0.15, 41)
    sp = smooth(speck, 1.8, 2.6) * 0.07 - smooth(-speck, 1.8, 2.6) * 0.05
    a = 1 + pnoise(n, 1.7, 42) * 0.018 + sp
    h = pnoise(n, 0.9, 43) * 0.1
    return np.repeat(a[..., None], 3, -1), h


def wood(n, ring, dark):
    y, x = grid(n)
    warp = pnoise(n, 1.8, 51) * 0.9
    g = (y * ring + warp * 0.35) * 2 * np.pi
    rings = 0.5 + 0.5 * np.sin(g * 6 + pnoise(n, 1.0, 52) * 1.5)
    fibre = pnoise(n, 0.9, 53, aniso=(0.07, 1.0))            # streaks along x
    grain = rings * 0.5 + smooth(fibre, -1, 2) * 0.5
    a = 1 - dark * (0.35 + 0.65 * grain) + pnoise(n, 1.5, 54) * 0.02
    h = -(grain * 0.4 + fibre * 0.15)
    return np.repeat(a[..., None], 3, -1), h


def brushed(n):
    streak = pnoise(n, 0.6, 61, aniso=(1.0, 0.04)) * 0.045
    fine = pnoise(n, 0.3, 62, aniso=(1.0, 0.1)) * 0.03
    a = 1 + streak + fine + pnoise(n, 1.8, 63) * 0.02
    h = streak * 4 + fine * 4
    return np.repeat(a[..., None], 3, -1), h


def powder(n):
    a = 1 + pnoise(n, 0.5, 71) * 0.012 + pnoise(n, 1.8, 72) * 0.008
    h = pnoise(n, 0.4, 73) * 0.35
    return np.repeat(a[..., None], 3, -1), h


def fabric(n):
    y, x = grid(n)
    t = 64
    wx = 0.5 + 0.5 * np.sin(x * t * 2 * np.pi)
    wy = 0.5 + 0.5 * np.sin(y * t * 2 * np.pi)
    over = ((np.floor(x * t) + np.floor(y * t)) % 2 == 0)
    weave = np.where(over, wx, wy)
    a = 1 + (weave - 0.5) * 0.16 + pnoise(n, 0.8, 81) * 0.018
    h = weave * 0.6 + pnoise(n, 0.5, 82) * 0.08
    return np.repeat(a[..., None], 3, -1), h


def cork(n):
    c = pnoise(n, 0.35, 91)
    dark = smooth(c, 0.6, 1.6)
    light = smooth(-c, 0.8, 1.8)
    a = 1 - dark * 0.30 + light * 0.10 + pnoise(n, 1.4, 92) * 0.03
    h = -dark * 0.6 + pnoise(n, 0.5, 93) * 0.25
    return np.repeat(a[..., None], 3, -1), h


def rubber(n):
    a = 1 + pnoise(n, 0.2, 101) * 0.02
    h = pnoise(n, 0.15, 102) * 0.5
    return np.repeat(a[..., None], 3, -1), h


def kraft(n):
    y, x = grid(n)
    fibre = pnoise(n, 0.7, 111, aniso=(0.15, 1.0)) * 0.035
    flute = 0.5 + 0.5 * np.sin(x * 24 * 2 * np.pi)
    a = 1 + fibre + pnoise(n, 1.6, 112) * 0.025 + (flute - 0.5) * 0.025
    h = flute * 0.3 + fibre * 3
    return np.repeat(a[..., None], 3, -1), h


# kind -> (builder, albedo px, normal px, normal strength)
KINDS = {
    "tile":      (tile, 2048, 1024, 7.0),
    "plaster":   (plaster, 2048, 1024, 3.0),
    "ceiling":   (ceiling, 2048, 1024, 3.5),
    "laminate":  (laminate, 2048, 1024, 1.5),
    "wood_light": (lambda n: wood(n, 3.0, 0.30), 2048, 1024, 2.5),
    "wood_dark": (lambda n: wood(n, 3.5, 0.45), 1024, 512, 2.5),
    "brushed":   (brushed, 1024, 512, 1.4),
    "powder":    (powder, 1024, 512, 1.0),
    "fabric":    (fabric, 1024, 512, 3.0),
    "cork":      (cork, 1024, 512, 3.0),
    "rubber":    (rubber, 1024, 512, 1.2),
    "kraft":     (kraft, 1024, 512, 2.0),
}


def build(kind):
    fn, na, nn, strength = KINDS[kind]
    a, _ = fn(na)
    a = a / a.mean()                            # linear multiplier, mean exactly 1.0
    lin = np.clip(a * LINEAR_MEAN, 0, 1)        # headroom so highlights survive
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    a8 = np.clip(srgb * 255 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a8).save(OUT / f"{kind}_albedo.jpg", quality=90, subsampling=0)
    _, h = fn(nn)
    Image.fromarray(normal_from_height(h, strength)).save(OUT / f"{kind}_normal.png", optimize=True)
    return LINEAR_MEAN


if __name__ == "__main__":
    import json
    OUT.mkdir(parents=True, exist_ok=True)
    means = {}
    for k in KINDS:
        means[k] = build(k)
        print(f"{k:11s} mean(stored)={means[k]:.3f}")
    (OUT / "texture_means.json").write_text(json.dumps(means, indent=1))
