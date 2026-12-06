"""Software renderer for the PPS furniture collection — no dependencies.

Produces two images from tools/furniture/furniture_spec.py and the architectural
shell spec:

    docs/design/diagrams/furniture_preview_sheet.png   labelled contact sheet,
                                                       one cell per asset
    docs/design/diagrams/render_furniture_in_shell.png the furniture placed in
                                                       the room, for placement
                                                       verification

This is a painter's-algorithm rasteriser: flat shading, one directional light,
no shadows, no ambient occlusion. It is a *geometry and silhouette* check. It
is not a render and must not be used to judge material quality.
"""

from __future__ import annotations

import math
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/furniture"))
sys.path.insert(0, str(ROOT / "tools/architecture"))
from furniture_spec import ASSETS as FURN, MATERIALS as FMAT   # noqa: E402
from shell_spec import ASSETS as SHELL, MATERIALS as SMAT      # noqa: E402

# ---------------------------------------------------------------------------
# 5x7 bitmap font, uppercase + digits + a few marks. Each glyph is seven
# 5-bit rows, most significant bit on the left.
# ---------------------------------------------------------------------------
FONT = {
    " ": (0, 0, 0, 0, 0, 0, 0),
    "A": (14, 17, 17, 31, 17, 17, 17), "B": (30, 17, 17, 30, 17, 17, 30),
    "C": (14, 17, 16, 16, 16, 17, 14), "D": (30, 17, 17, 17, 17, 17, 30),
    "E": (31, 16, 16, 30, 16, 16, 31), "F": (31, 16, 16, 30, 16, 16, 16),
    "G": (14, 17, 16, 23, 17, 17, 15), "H": (17, 17, 17, 31, 17, 17, 17),
    "I": (14, 4, 4, 4, 4, 4, 14),      "J": (7, 2, 2, 2, 2, 18, 12),
    "K": (17, 18, 20, 24, 20, 18, 17), "L": (16, 16, 16, 16, 16, 16, 31),
    "M": (17, 27, 21, 21, 17, 17, 17), "N": (17, 25, 25, 21, 19, 19, 17),
    "O": (14, 17, 17, 17, 17, 17, 14), "P": (30, 17, 17, 30, 16, 16, 16),
    "Q": (14, 17, 17, 17, 21, 18, 13), "R": (30, 17, 17, 30, 20, 18, 17),
    "S": (15, 16, 16, 14, 1, 1, 30),   "T": (31, 4, 4, 4, 4, 4, 4),
    "U": (17, 17, 17, 17, 17, 17, 14), "V": (17, 17, 17, 17, 17, 10, 4),
    "W": (17, 17, 17, 21, 21, 27, 17), "X": (17, 17, 10, 4, 10, 17, 17),
    "Y": (17, 17, 10, 4, 4, 4, 4),     "Z": (31, 1, 2, 4, 8, 16, 31),
    "0": (14, 17, 19, 21, 25, 17, 14), "1": (4, 12, 4, 4, 4, 4, 14),
    "2": (14, 17, 1, 2, 4, 8, 31),     "3": (31, 2, 4, 2, 1, 17, 14),
    "4": (2, 6, 10, 18, 31, 2, 2),     "5": (31, 16, 30, 1, 1, 17, 14),
    "6": (6, 8, 16, 30, 17, 17, 14),   "7": (31, 1, 2, 4, 8, 8, 8),
    "8": (14, 17, 17, 14, 17, 17, 14), "9": (14, 17, 17, 15, 1, 2, 12),
    "_": (0, 0, 0, 0, 0, 0, 31), "-": (0, 0, 0, 31, 0, 0, 0),
    ".": (0, 0, 0, 0, 0, 12, 12),      "+": (0, 4, 4, 31, 4, 4, 0),
    "/": (1, 2, 2, 4, 8, 8, 16),       ":": (0, 12, 12, 0, 12, 12, 0),
    "(": (2, 4, 8, 8, 8, 4, 2),        ")": (8, 4, 2, 2, 2, 4, 8),
    "=": (0, 0, 31, 0, 31, 0, 0),      "?": (14, 17, 1, 6, 4, 0, 4),
    "*": (0, 21, 14, 31, 14, 21, 0),   "'": (12, 4, 8, 0, 0, 0, 0),
}


def background(w, h, rgb=(246, 247, 249)):
    return [[rgb for _ in range(w)] for _ in range(h)]


def text(img, x, y, s, scale=2, colour=(40, 44, 48)):
    for ch in s.upper():
        rows = FONT.get(ch, FONT["?"])
        for ry, bits in enumerate(rows):
            for rx in range(5):
                if bits & (1 << (4 - rx)):
                    for dy in range(scale):
                        for dx in range(scale):
                            py, px = y + ry * scale + dy, x + rx * scale + dx
                            if 0 <= py < len(img) and 0 <= px < len(img[0]):
                                img[py][px] = colour
        x += 6 * scale
    return x


# ---------------------------------------------------------------------------
# Geometry: turn parts into world-space quads
# ---------------------------------------------------------------------------

def quads_for(part, offset=(0.0, 0.0, 0.0)):
    """Yield (verts, normal, material) for one part, box or prism."""
    if part.get("shape") == "prism":
        cx, cy, r = part["cx"], part["cy"], part["r"]
        z0, z1, sides, mat = part["z0"], part["z1"], part.get("sides", 10), part["material"]
        ring = [(cx + r * math.cos(2 * math.pi * i / sides),
                 cy + r * math.sin(2 * math.pi * i / sides)) for i in range(sides)]
        for i in range(sides):
            ax, ay = ring[i]
            bx, by = ring[(i + 1) % sides]
            nx, ny = (ax + bx) / 2 - cx, (ay + by) / 2 - cy
            n = math.hypot(nx, ny) or 1
            yield ([(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)],
                   (nx / n, ny / n, 0.0), mat)
        for z, nz in ((z0, -1.0), (z1, 1.0)):
            verts = [(px, py, z) for px, py in ring]
            for i in range(1, sides - 1):
                tri = [verts[0], verts[i], verts[i + 1]] if nz > 0 else \
                      [verts[0], verts[i + 1], verts[i]]
                yield (tri, (0.0, 0.0, nz), mat)
        return
    x0 = part["x0"] + offset[0]; y0 = part["y0"] + offset[1]; z0 = part["z0"] + offset[2]
    x1 = part["x1"] + offset[0]; y1 = part["y1"] + offset[1]; z1 = part["z1"] + offset[2]
    c = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    for quad, n in (((0, 3, 2, 1), (0, 0, -1)), ((4, 5, 6, 7), (0, 0, 1)),
                    ((0, 1, 5, 4), (0, -1, 0)), ((2, 3, 7, 6), (0, 1, 0)),
                    ((1, 2, 6, 5), (1, 0, 0)), ((3, 0, 4, 7), (-1, 0, 0))):
        yield ([c[i] for i in quad], n, part["material"])


def figure_quads(asset, translate=(0.0, 0.0, 0.0), explode=0.0):
    """All quads of one furniture asset, moved to its placed position.

    explode > 0 pulls every movable node away from the body along the vector
    from the asset centre to that node's pivot, so a drawing can show that the
    parts really are separate objects.
    """
    out = []
    size = asset["size"]
    centre = (size[0] / 2, size[1] / 2, size[2] / 2)
    for name, node in asset["nodes"].items():
        off = [translate[i] for i in range(3)]
        if explode and name != "BODY":
            p = node["pivot"]
            for i in (0, 1):
                d = p[i] - centre[i]
                off[i] += (0.06 if d >= 0 else -0.06) * explode
        for part in node["parts"]:
            for verts, n, mat in quads_for(part, off):
                out.append((verts, n, mat))
    return out


# ---------------------------------------------------------------------------
# Raster
# ---------------------------------------------------------------------------

def make_basis(cam, target):
    f = [target[i] - cam[i] for i in range(3)]
    n = math.sqrt(sum(v * v for v in f)) or 1
    f = [v / n for v in f]
    up = (0.0, 0.0, 1.0)
    r = [f[1] * up[2] - f[2] * up[1], f[2] * up[0] - f[0] * up[2],
         f[0] * up[1] - f[1] * up[0]]
    rn = math.sqrt(sum(v * v for v in r)) or 1
    r = [v / rn for v in r]
    u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2],
         r[0] * f[1] - r[1] * f[0]]
    return f, r, u


class View:
    def __init__(self, w, h, cam, target, focal, origin=(0, 0)):
        self.w, self.h = w, h
        self.cam = cam
        self.basis = make_basis(cam, target)
        self.focal = focal
        self.ox, self.oy = origin
        self.img = background(w, h)
        self.zbuf = [[1e9] * w for _ in range(h)]

    def project(self, pt):
        f, r, u = self.basis
        d = [pt[i] - self.cam[i] for i in range(3)]
        z = sum(d[i] * f[i] for i in range(3))
        if z <= 0.04:
            return None
        return (self.ox + self.w / 2 + self.focal * sum(d[i] * r[i] for i in range(3)) / z,
                self.oy + self.h / 2 - self.focal * sum(d[i] * u[i] for i in range(3)) / z,
                z)

    def draw(self, quads, double_sided=False, tint=1.0):
        faces = []
        drawn = 0
        for verts, n, mat in quads:
            proj = [self.project(v) for v in verts]
            if any(p is None for p in proj):
                continue
            mx = sum(v[0] for v in verts) / len(verts) - self.cam[0]
            my = sum(v[1] for v in verts) / len(verts) - self.cam[1]
            mz = sum(v[2] for v in verts) / len(verts) - self.cam[2]
            mm = math.sqrt(mx * mx + my * my + mz * mz) or 1
            facing = -(n[0] * mx + n[1] * my + n[2] * mz) / mm
            if not double_sided and facing <= 0.02:
                continue
            if double_sided and abs(facing) < 0.02:
                continue
            base = FMAT.get(mat) or SMAT.get(mat)
            if base is None:
                raise KeyError(f"no material definition for {mat!r}")
            col = tuple(int(v * 255) for v in base[0])
            # key light from above and slightly south-west, plus a fill
            light = 0.34 + 0.52 * max(0.0, -n[0] * 0.35 - n[1] * 0.45 + n[2] * 0.82)
            light += 0.10 * max(0.0, n[2])
            col = tuple(min(255, int(c * light * tint)) for c in col)
            if "GLASS" in mat:
                a = 0.28 if "CLEAR" in mat else 0.60
                bg = (246, 247, 249)
                col = tuple(int(col[i] * a + bg[i] * (1 - a)) for i in range(3))
            z = sum(p[2] for p in proj) / len(proj)
            faces.append((z, proj, col))
        faces.sort(key=lambda t: -t[0])
        for _, pts, col in faces:
            self._fill(pts, col)
            drawn += 1
        return drawn

    def _fill(self, pts, col):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        z = pts[0][2]
        x0 = max(0, int(min(xs)))
        x1 = min(self.w - 1, int(max(xs)) + 1)
        y0 = max(0, int(min(ys)))
        y1 = min(self.h - 1, int(max(ys)) + 1)
        n = len(pts)
        for y in range(y0, y1 + 1):
            cy = y + 0.5
            row = self.img[y]
            for x in range(x0, x1 + 1):
                cx = x + 0.5
                inside = False
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i][0], pts[i][1]
                    xj, yj = pts[j][0], pts[j][1]
                    if ((yi > cy) != (yj > cy)) and \
                            (cx < (xj - xi) * (cy - yi) / ((yj - yi) or 1e-9) + xi):
                        inside = not inside
                    j = i
                if inside:
                    row[x] = col


def write_png(path, img):
    h, w = len(img), len(img[0])
    raw = bytearray()
    for row in img:
        raw.append(0)
        for px in row:
            raw.extend(px)
    comp = zlib.compress(bytes(raw), 6)

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = (b"\x89PNG\r\n\x1a\n" +
           chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) +
           chunk(b"IDAT", comp) + chunk(b"IEND", b""))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_bytes(png)


# ---------------------------------------------------------------------------
# 1. Contact sheet: one cell per asset, labelled
# ---------------------------------------------------------------------------

def contact_sheet(out_path, cols=4, cell_w=380, cell_h=300, explode=1.0,
                  title="PPS PHARMACY FURNITURE - PREVIEW SHEET"):
    ids = sorted(FURN)
    rows = math.ceil(len(ids) / cols)
    pad_top = 54
    W = cols * cell_w
    H = pad_top + rows * cell_h + 26
    img = background(W, H)
    text(img, 18, 14, title, scale=3)
    text(img, 18, 36, f"{len(ids)} ASSETS - SHADED GEOMETRY CHECK, NOT A RENDER - "
                      "MOVABLE PARTS PULLED OUT", scale=1)

    for i, aid in enumerate(ids):
        asset = FURN[aid]
        cx = (i % cols) * cell_w
        cy = pad_top + (i // cols) * cell_h
        # fit the asset into the cell using its bounding sphere
        sx, sy, sz = asset["size"]
        radius = 0.5 * math.sqrt(sx * sx + sy * sy + sz * sz)
        cam = (sx / 2 - radius * 2.0, sy / 2 - radius * 2.6, radius * 1.5 + sz * 0.55)
        target = (sx / 2, sy / 2, sz / 2)
        v = View(cell_w, cell_h, cam, target, cell_w * 1.05)
        v.draw(figure_quads(asset, explode=explode))
        # paste
        for y in range(cell_h):
            img[cy + y][cx:cx + cell_w] = v.img[y]
        # label plate
        for y in range(cy + cell_h - 34, cy + cell_h - 4):
            for x in range(cx + 4, cx + cell_w - 4):
                img[y][x] = (238, 240, 243)
        label = aid.replace("PPS_FURN_", "").replace("PPS_", "")
        text(img, cx + 10, cy + cell_h - 30, label[:44], scale=2)
        dims = f"{sx * 1000:.0f} X {sy * 1000:.0f} X {sz * 1000:.0f} MM"
        text(img, cx + 10, cy + cell_h - 14, dims, scale=1, colour=(90, 96, 104))
        nodes = len([n for n in asset["nodes"] if n != "BODY"])
        if nodes:
            label_mov = f"{nodes} MOVING"
            text(img, cx + cell_w - 14 - 6 * len(label_mov),
                 cy + cell_h - 14, label_mov, scale=1, colour=(60, 96, 76))
        # cell frame
        for x in range(cx, cx + cell_w):
            img[cy][x] = (216, 220, 226)
            img[cy + cell_h - 1][x] = (216, 220, 226)
        for y in range(cy, cy + cell_h):
            img[y][cx] = (216, 220, 226)

    write_png(out_path, img)
    return out_path


# ---------------------------------------------------------------------------
# 2. Furniture placed in the shell
# ---------------------------------------------------------------------------

def placed_quads():
    """All furniture, in room coordinates, honouring each placement record."""
    quads = []
    for aid, asset in FURN.items():
        pl = asset.get("placement")
        if not pl:
            continue
        instances = pl.get("instances") or [pl]
        for inst in instances:
            tx = inst["x0"]
            ty = inst["y0"]
            tz = inst.get("z0", 0.0)
            rot = inst.get("rotation", 0)
            w, d = asset["size"][0], asset["size"][1]
            if rot in (0, None):
                tfm = lambda p: (p[0] + tx, p[1] + ty, p[2] + tz)
            elif rot == 180:
                tfm = lambda p: (tx + w - p[0], ty + d - p[1], p[2] + tz)
            elif rot == 90:
                tfm = lambda p: (tx + p[1], ty + w - p[0], p[2] + tz)
            else:
                raise ValueError(rot)
            for name, node in asset["nodes"].items():
                for part in node["parts"]:
                    for verts, n, mat in quads_for(part):
                        quads.append(([tfm(v) for v in verts], n, mat))
    return quads


def shell_quads(skip=()):
    quads = []
    for aid, spec in SHELL.items():
        if aid in skip:
            continue
        for part in spec["parts"]:
            for verts, n, mat in quads_for(part):
                quads.append((verts, n, mat))
    return quads


def room_view(out_path, cam, target, focal, w=1280, h=800, with_shell=True):
    v = View(w, h, cam, target, focal)
    nd = 0
    if with_shell:
        # ceiling and the two walls between the camera and the room are removed:
        # this is a doll's-house view, which is the only way a painter's
        # algorithm can show an interior without a depth buffer
        nd += v.draw(shell_quads(skip=("PPS_ENV_CEILING", "PPS_ENV_CEILING_SOFFIT",
                                 "PPS_ENV_WALL_SOUTH", "PPS_ENV_WALL_WEST",
                                 "PPS_ENV_MOD_CEILING_600",
                                 "PPS_ENV_DETAIL_SKIRTING_RUN")),
               double_sided=True, tint=0.94)
    nd += v.draw(placed_quads())
    print(f"  {Path(out_path).name}: {nd} faces drawn")
    write_png(out_path, v.img)
    return out_path


if __name__ == "__main__":
    diagrams = ROOT / "docs/design/diagrams"
    p1 = contact_sheet(diagrams / "furniture_preview_sheet.png")
    print("wrote", p1.relative_to(ROOT))
    p2 = room_view(diagrams / "render_furniture_in_shell.png",
                   cam=(-2.6, -5.2, 8.4), target=(5.2, 3.8, 0.35), focal=900)
    print("wrote", p2.relative_to(ROOT))
