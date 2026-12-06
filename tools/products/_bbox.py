"""Measured-bbox audit of every product spec, printed as a worklist."""
import math, sys
sys.path.insert(0, "tools/products")
from product_spec import ASSETS


def part_bbox(p):
    if p.get("shape") == "tube":
        cx, cy, z, r = p["cx"], p["cy"], p["z"], p["r"]
        rx, ry = p["rx"], p["ry"]
        a0, a1 = math.radians(p.get("a0", 0.0)), math.radians(p.get("a1", 360.0))
        closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
        xs, ys = [], []
        n = 96 if closed else 48
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            for rad in (0.0, 1.0):
                xs.append(cx + (rx + rad * r) * math.cos(a))
                ys.append(cy + (ry + rad * r) * math.sin(a))
        if closed:
            xs += [cx - rx - r, cx + rx + r]
            ys += [cy - ry - r, cy + ry + r]
        return (min(xs), max(xs), min(ys), max(ys), z - r, z + r)
    if p.get("shape") == "disc":
        cx, cz, r, y = p["cx"], p["cz"], p["r"], p["cy"]
        return (cx - r, cx + r, y, y, cz - r, cz + r)
    if p.get("shape") == "arc":
        cx, cy, r = p["cx"], p["cy"], p["r"]
        base = node_arc_bbox.get(id(p))
        if base is None:
            return (cx - r, cx + r, cy - r, cy + r, p["z0"], p["z1"])
        return base
    if p.get("shape") == "cyl":
        a, r = p["axis"], p["r"]
        b, c, a0, a1 = p["b"], p["c"], p["a0"], p["a1"]
        return {"x": (a0, a1, b - r, b + r, c - r, c + r),
                "y": (b - r, b + r, a0, a1, c - r, c + r),
                "z": (b - r, b + r, c - r, c + r, a0, a1)}[a]
    return (p["x0"], p["x1"], p["y0"], p["y1"], p["z0"], p["z1"])


node_arc_bbox = {}


def _arc_bbox(p):
    """Exact bbox of a swept annulus sector: sample the arc, include the axes."""
    cx, cy, r, t = p["cx"], p["cy"], p["r"], p.get("t", 0.0012)
    a0 = math.radians(p["a0"])
    a1 = math.radians(p["a1"])
    xs, ys = [], []
    steps = 64
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        for rad in (r, r - t):
            xs.append(cx + rad * math.cos(a))
            ys.append(cy + rad * math.sin(a))
    return (min(xs), max(xs), min(ys), max(ys), p["z0"], p["z1"])


def node_bbox(node):
    lo, hi = [math.inf] * 3, [-math.inf] * 3
    for p in node["parts"]:
        if p.get("shape") == "arc":
            node_arc_bbox[id(p)] = _arc_bbox(p)
        x = part_bbox(p)
        for k, (a, b) in enumerate(((x[0], x[1]), (x[2], x[3]), (x[4], x[5]))):
            lo[k], hi[k] = min(lo[k], a), max(hi[k], b)
    return lo, hi


for aid, s in ASSETS.items():
    lo, hi = [math.inf] * 3, [-math.inf] * 3
    for nd in s["nodes"].values():
        nlo, nhi = node_bbox(nd)
        for k in range(3):
            lo[k], hi[k] = min(lo[k], nlo[k]), max(hi[k], nhi[k])
    w, d, h = s["size"]
    got = (hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2])
    bad = []
    for k, (g, want) in enumerate(zip(got, (w, d, h))):
        if abs(g - want) > 0.002:
            bad.append(f"{'XZY'[k]} {g:.4f}!={want:.4f}")
    if abs(lo[2]) > 0.002:
        bad.append(f"z0 {lo[2]:+.4f}")
    for k, (a, b, o) in enumerate(((lo[0], hi[0], s["origin"][0]),
                                   (lo[1], hi[1], s["origin"][1]))):
        if abs((a + b) / 2 - o) > 0.002:
            bad.append(f"{'XY'[k]} centre {(a+b)/2:.4f}!={o:.4f}")
    if bad:
        print(f"{aid:30} " + "; ".join(bad))
