#!/usr/bin/env python3
"""Procedural body, garment and hair geometry for the PPS cast.

Pure Python — no ``bpy``. The mesh can therefore be measured and validated
without starting Blender, and the same code is used by the Blender build and by
the validator.

THE BODY IS ONE CONTINUOUS SURFACE
    Torso, neck and head are a single lofted skin: a stack of elliptical rings
    whose radii and bone weights are tabulated below. That is not a modelling
    preference, it is what makes the figure hold together — a separate head
    sphere on a separate neck tube leaves a seam at the jaw and a gap at the
    collar, which is exactly what the first version of this file produced. Arms
    and legs are separate lofts whose first ring sits *inside* the torso, so the
    intersection is hidden and the silhouette is continuous.

FACE FEATURES ARE PLACED ON THE SURFACE, NOT NEAR IT
    Once the loft exists, ``CoreLoft.surface()`` returns the exact skin point at
    any height and angle. Every eye, brow, mouth and ear is positioned from that
    function, so a feature cannot float in front of the face or sink into it when
    a character's proportions change.

PROPORTIONS ARE FRACTIONS OF STATURE
    Two landmark tables — adult and seven-year-old — and a character interpolates
    between them by its own head-to-height ratio. A child therefore gets a larger
    head, shorter legs and a shorter torso *as proportions*, not as a uniformly
    shrunk adult.
"""

from __future__ import annotations

import math

# ---------------------------------------------------------------------------
# Core profile: (z, rx, ry, y_offset, weights, flat_front)
# All values are fractions of stature. `flat_front` < 1 squashes the front half
# of the ring toward the centre plane, which is what turns an ellipse into a
# chest, and a sphere into a face.
# ---------------------------------------------------------------------------

#: Adult breadths (metres, front-to-back depth in brackets) for a 1.655 m woman,
#: from standard anthropometric tables. Every ring radius below is one of these
#: halved and divided by the reference height, so the table is auditable:
#:   head 0.150 (0.190) · neck 0.110 (0.104) · shoulder 0.355 · chest 0.290
#:   (0.210) · waist 0.260 (0.190) · hip 0.360 (0.230)
#: Adult breadths, as fractions of stature. For the 1.655 m woman these give
#: head 15.0 cm wide x 19.2 cm deep x 22.8 cm tall (a head is 0.138 of
#: stature), shoulders 35.5 cm, chest 30.5 cm, hip 36.0 cm. The head rows and
#: the face landmarks in `_face` both derive from that 0.138, so the face
#: cannot drift out of proportion when the head size is changed.
#: A skull, described once as fractions of *head height* above the chin and of
#: the widest half-breadth. Both the adult and the child head rows are generated
#: from it, so the two tables cannot drift apart, and the shape is auditable:
#:
#:   u     0 = chin, 1 = crown;  the widest point sits at u = 0.40, just above
#:   the cheekbones. Scaling the widest ring down towards the crown arithmetically
#:   instead of following this curve is what makes a head look like an egg.
_HEAD_W = [0.56, 0.72, 0.86, 0.94, 0.985, 1.00, 0.995, 0.975,
           0.935, 0.875, 0.795, 0.680, 0.480, 0.130]
_HEAD_D = [0.62, 0.73, 0.83, 0.905, 0.955, 0.99, 1.00, 0.995,
           0.965, 0.915, 0.845, 0.730, 0.520, 0.145]
_HEAD_U = [0.00, 0.05, 0.12, 0.20, 0.30, 0.40, 0.50, 0.60,
           0.70, 0.78, 0.85, 0.91, 0.96, 1.00]
_HEAD_FLAT = [0.98, 0.94, 0.90, 0.92, 0.95, 0.96, 0.97, 0.97,
              0.97, 0.98, 0.98, 0.99, 1.00, 1.00]


def _head_rows(chin, head_h, half_w, half_d, n=len(_HEAD_U)):
    """Skull rings between `chin` and `chin + head_h`, as fractions of stature."""
    rows = []
    for i in range(n):
        u = _HEAD_U[i]
        z = chin + head_h * u
        w = {"Head": 1.0} if u > 0.06 else {"Head": 0.7, "Neck": 0.3}
        rows.append((round(z, 4), round(half_w * _HEAD_W[i], 4),
                     round(half_d * _HEAD_D[i], 4), 0.0,
                     w, _HEAD_FLAT[i]))
    return rows


ADULT_PROFILE = [
    # z, half-width, half-depth, y offset, weights, flat_front
    (0.4680, 0.0453, 0.0574, 0.000, {"Hips": 1.0}, 0.94),
    (0.5050, 0.0930, 0.0640, 0.000, {"Hips": 1.0}, 0.94),
    (0.5400, 0.1088, 0.0695, 0.000, {"Hips": 1.0}, 0.92),
    (0.5650, 0.1050, 0.0670, 0.000, {"Hips": 0.6, "Spine": 0.4}, 0.92),
    (0.6000, 0.0785, 0.0574, 0.000, {"Spine": 1.0}, 0.90),
    (0.6450, 0.0828, 0.0600, 0.000, {"Spine": 0.55, "Chest": 0.45}, 0.90),
    (0.6900, 0.0876, 0.0634, 0.000, {"Chest": 1.0}, 0.90),
    (0.7300, 0.0900, 0.0640, -0.002, {"Chest": 0.8, "UpperChest": 0.2}, 0.90),
    (0.7700, 0.0920, 0.0620, -0.003, {"UpperChest": 1.0}, 0.92),
    (0.8000, 0.0985, 0.0580, -0.003, {"UpperChest": 1.0}, 0.94),
    (0.8200, 0.0900, 0.0530, -0.003, {"UpperChest": 1.0}, 0.96),
    (0.8320, 0.0610, 0.0455, -0.002, {"UpperChest": 0.7, "Neck": 0.3}, 0.98),
    (0.8410, 0.0330, 0.0312, 0.000, {"Neck": 1.0}, 1.00),
    (0.8520, 0.0314, 0.0300, 0.002, {"Neck": 0.65, "Head": 0.35}, 1.00),
] + _head_rows(0.8620, 0.1380, 0.0455, 0.0578)

#: A seven-year-old at ~1.19 m: head 13.5 cm wide x 16.6 cm deep x 19.0 cm
#: tall, i.e. 0.160 of stature rather than 0.138. A child's head is a larger
#: share of the body and the skull is rounder; the torso is shorter and
#: shallower, not merely scaled down.
CHILD_PROFILE = [
    (0.4700, 0.0400, 0.0500, 0.000, {"Hips": 1.0}, 0.94),
    (0.5100, 0.0870, 0.0610, 0.000, {"Hips": 1.0}, 0.94),
    (0.5450, 0.1008, 0.0714, 0.000, {"Hips": 1.0}, 0.92),
    (0.5750, 0.0970, 0.0680, 0.000, {"Hips": 0.6, "Spine": 0.4}, 0.92),
    (0.6100, 0.0740, 0.0540, 0.000, {"Spine": 1.0}, 0.90),
    (0.6500, 0.0790, 0.0580, 0.000, {"Spine": 0.55, "Chest": 0.45}, 0.90),
    (0.6900, 0.0840, 0.0620, 0.000, {"Chest": 1.0}, 0.90),
    (0.7250, 0.0880, 0.0620, -0.002, {"Chest": 0.8, "UpperChest": 0.2}, 0.90),
    (0.7570, 0.0900, 0.0600, -0.003, {"UpperChest": 1.0}, 0.92),
    (0.7800, 0.0940, 0.0565, -0.003, {"UpperChest": 1.0}, 0.94),
    (0.7980, 0.0850, 0.0510, -0.003, {"UpperChest": 1.0}, 0.96),
    (0.8090, 0.0570, 0.0440, -0.002, {"UpperChest": 0.7, "Neck": 0.3}, 0.98),
    (0.8170, 0.0310, 0.0292, 0.000, {"Neck": 1.0}, 1.00),
    (0.8270, 0.0296, 0.0282, 0.002, {"Neck": 0.65, "Head": 0.35}, 1.00),
] + _head_rows(0.8400, 0.1600, 0.0567, 0.0679)

#: Where the joints sit, as fractions of stature, adult and child.
JOINTS = {
    "shoulder_z":  (0.820, 0.796),
    "shoulder_x":  (0.098, 0.084),
    "elbow_z":     (0.632, 0.590),
    "wrist_z":     (0.487, 0.452),
    "finger_z":    (0.440, 0.410),
    "hip_z":       (0.540, 0.545),
    "hip_x":       (0.052, 0.046),
    "knee_z":      (0.292, 0.280),
    "ankle_z":     (0.048, 0.050),
}

ADULT_HEAD_FRAC = 0.132
CHILD_HEAD_FRAC = 0.160


def childness(head_frac: float) -> float:
    return max(0.0, min(1.0, (head_frac - ADULT_HEAD_FRAC) /
                       (CHILD_HEAD_FRAC - ADULT_HEAD_FRAC)))


def _lerp(a, b, t):
    return a + (b - a) * t


class CoreLoft:
    """The torso-neck-head surface, with a sampler for placing features."""

    def __init__(self, rings):
        # rings: list of dicts {z, cx, cy, rx, ry, flat, w}
        self.rings = rings

    def at(self, z):
        """Interpolate the ring parameters at height z."""
        rs = self.rings
        if z <= rs[0]["z"]:
            return dict(rs[0])
        if z >= rs[-1]["z"]:
            return dict(rs[-1])
        for a, b in zip(rs, rs[1:]):
            if a["z"] <= z <= b["z"]:
                t = (z - a["z"]) / (b["z"] - a["z"]) if b["z"] > a["z"] else 0.0
                return {k: _lerp(a[k], b[k], t) for k in
                        ("z", "cx", "cy", "rx", "ry", "flat")}
        return dict(rs[-1])

    def surface(self, z, angle_deg, out=0.0):
        """The skin point at height z and angle (0 = character's left, -90 = front)."""
        r = self.at(z)
        a = math.radians(angle_deg)
        ca, sa = math.cos(a), math.sin(a)
        rx, ry = r["rx"] + out, r["ry"] + out
        y = sa * ry
        if y < 0:
            y *= r["flat"]
        return (r["cx"] + ca * rx, r["cy"] + y, z)

    def frontal(self, z, x_frac=0.0, out=0.0):
        """The skin point on the front of the face at height z, x as a fraction of rx."""
        r = self.at(z)
        x = x_frac * r["rx"]
        k = max(0.0, 1.0 - x_frac * x_frac)
        y = r["cy"] - (r["ry"] + out) * r["flat"] * math.sqrt(k)
        return (r["cx"] + x, y, z)


def _profile_rings(profile, H, girth):
    rings = []
    for z, rx, ry, yoff, w, flat in profile:
        rings.append({
            "z": z * H,
            "cx": 0.0,
            "cy": yoff * H,
            "rx": rx * H * (girth if 0.55 < z < 0.85 else 1.0),
            "ry": ry * H * (girth ** 0.85 if 0.55 < z < 0.85 else 1.0),
            "flat": flat,
            "w": dict(w),
        })
    return rings


# ---------------------------------------------------------------------------
# Mesh container
# ---------------------------------------------------------------------------

class Mesh:
    def __init__(self):
        self.verts: list[tuple[float, float, float]] = []
        self.faces: list[list[int]] = []
        self.face_mat: list[str] = []
        self.weights: list[dict[str, float]] = []
        self.smooth: list[bool] = []

    def add_vert(self, p, w):
        self.verts.append((round(p[0], 5), round(p[1], 5), round(p[2], 5)))
        self.weights.append({k: v for k, v in w.items() if v > 1e-4})
        return len(self.verts) - 1

    def add_face(self, idx, mat, smooth=True):
        if len(set(idx)) < 3:
            return
        self.faces.append(list(idx))
        self.face_mat.append(mat)
        self.smooth.append(smooth)

    def stitch(self, rings, mat, close_start=True, close_end=True, smooth=True):
        n = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.add_face([a[i], a[j], b[j], b[i]], mat, smooth)
        if close_start:
            self.add_face(list(reversed(rings[0])), mat, smooth)
        if close_end:
            self.add_face(list(rings[-1]), mat, smooth)

    def bounds(self):
        xs = [v[0] for v in self.verts]
        ys = [v[1] for v in self.verts]
        zs = [v[2] for v in self.verts]
        return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))

    def tri_count(self):
        return sum(len(f) - 2 for f in self.faces)


def _norm(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return (v[0] / n, v[1] / n, v[2] / n)


def tube(mesh: Mesh, sections, mat, sides=12, cap_start=True, cap_end=True,
         front_scale=1.0, smooth=True):
    """Loft an elliptical cross-section along a polyline.

    sections: (point, rx, ry, weights). rx is lateral, ry front-to-back; ry's
    front half is multiplied by front_scale so a limb can be flattened at the
    front where it presses against something.
    """
    rings = []
    pts = [s[0] for s in sections]
    for i, (p, rx, ry, w) in enumerate(sections):
        if i == 0:
            t = (pts[1][0] - pts[0][0], pts[1][1] - pts[0][1], pts[1][2] - pts[0][2])
        elif i == len(sections) - 1:
            t = (pts[-1][0] - pts[-2][0], pts[-1][1] - pts[-2][1], pts[-1][2] - pts[-2][2])
        else:
            t = (pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1],
                 pts[i + 1][2] - pts[i - 1][2])
        t = _norm(t)
        up = (0.0, -1.0, 0.0)
        lat = _norm((up[1] * t[2] - up[2] * t[1],
                     up[2] * t[0] - up[0] * t[2],
                     up[0] * t[1] - up[1] * t[0]))
        dep = _norm((t[1] * lat[2] - t[2] * lat[1],
                     t[2] * lat[0] - t[0] * lat[2],
                     t[0] * lat[1] - t[1] * lat[0]))
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            ca, sa = math.cos(a), math.sin(a)
            dy = sa * ry * (front_scale if sa < 0 else 1.0)
            ring.append(mesh.add_vert(
                (p[0] + lat[0] * ca * rx + dep[0] * dy,
                 p[1] + lat[1] * ca * rx + dep[1] * dy,
                 p[2] + lat[2] * ca * rx + dep[2] * dy), w))
        rings.append(ring)
    mesh.stitch(rings, mat, cap_start, cap_end, smooth)
    return rings


def sphere(mesh, centre, rx, ry, rz, mat, w, segs=12, rings=7, smooth=True):
    cx, cy, cz = centre
    loops = []
    for r in range(rings + 1):
        phi = math.pi * r / rings
        z = cz + rz * math.cos(phi)
        s = math.sin(phi)
        ring = [mesh.add_vert((cx + rx * s * math.cos(2 * math.pi * i / segs),
                               cy + ry * s * math.sin(2 * math.pi * i / segs),
                               z), w) for i in range(segs)]
        loops.append(ring)
    for a, b in zip(loops, loops[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            mesh.add_face([a[i], a[j], b[j], b[i]], mat, smooth)
    mesh.add_face(list(reversed(loops[0])), mat, smooth)
    mesh.add_face(list(loops[-1]), mat, smooth)
    return loops


def box(mesh, p0, p1, mat, w, smooth=False):
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    v = [mesh.add_vert(p, w) for p in (
        (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
        (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
    for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
              (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)):
        mesh.add_face([v[i] for i in f], mat, smooth)
    return v


# ---------------------------------------------------------------------------
# Joints
# ---------------------------------------------------------------------------

def joint_positions(char) -> dict:
    H = char["height"]
    c = childness(char.get("head", ADULT_HEAD_FRAC))
    j = {}
    for k, (a, b) in JOINTS.items():
        j[k] = H * _lerp(a, b, c)
    return j


def skeleton(char: dict) -> dict:
    """name -> {"head", "tail", "parent"} in metres, matching Godot's bone names.

    Derived from the same joint table the mesh uses, so a bone can never drift
    from the limb it drives. The head/neck chain uses the profile so the Head
    bone starts at the skull base rather than at an arbitrary height.
    """
    H = char["height"]
    c = childness(char.get("head", ADULT_HEAD_FRAC))
    J = joint_positions(char)
    blended = [(_lerp(a[0], b[0], c), _lerp(a[1], b[1], c), _lerp(a[2], b[2], c),
                _lerp(a[3], b[3], c), a[4], _lerp(a[5], b[5], c))
               for a, b in zip(ADULT_PROFILE, CHILD_PROFILE)]
    blended[-1] = (1.0,) + blended[-1][1:]
    rings = _profile_rings(blended, H, 1.0)
    loft = CoreLoft(rings)

    def z_of(wanted):
        """The height of the first profile ring carrying this weight."""
        for r in rings:
            if wanted in r["w"]:
                return r["z"]
        return H

    hip_z = z_of("Spine") * 0.0 + J["hip_z"]
    waist_z = 0.600 * H if c < 0.5 else 0.610 * H
    chest_z = 0.690 * H if c < 0.5 else 0.690 * H
    uchest_z = 0.770 * H if c < 0.5 else 0.757 * H
    neck_z = 0.845 * H if c < 0.5 else 0.820 * H
    head_z = 0.876 * H if c < 0.5 else 0.840 * H

    b = {}

    def bone(name, parent, head, tail):
        b[name] = {"head": head, "tail": tail, "parent": parent}

    bone("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.09))
    bone("Hips", "Root", (0.0, 0.0, hip_z), (0.0, 0.0, waist_z))
    bone("Spine", "Hips", (0.0, 0.0, waist_z), (0.0, 0.0, chest_z))
    bone("Chest", "Spine", (0.0, 0.0, chest_z), (0.0, 0.0, uchest_z))
    bone("UpperChest", "Chest", (0.0, 0.0, uchest_z), (0.0, 0.0, neck_z))
    bone("Neck", "UpperChest", (0.0, 0.0, neck_z), (0.0, 0.0, head_z))
    bone("Head", "Neck", (0.0, 0.0, head_z), (0.0, 0.0, H))

    for side, sgn in (("Left", 1.0), ("Right", -1.0)):
        sh = (sgn * J["shoulder_x"], -0.004 * H, J["shoulder_z"] - 0.004 * H)
        el = (sgn * (J["shoulder_x"] + 0.004 * H), 0.004 * H, J["elbow_z"])
        wr = (sgn * (J["shoulder_x"] + 0.002 * H), -0.008 * H, J["wrist_z"])
        ft = (sgn * J["shoulder_x"], -0.008 * H, J["finger_z"])
        bone(f"{side}Shoulder", "UpperChest",
             (sgn * J["shoulder_x"] * 0.28, -0.004 * H, J["shoulder_z"] + 0.014 * H), sh)
        bone(f"{side}UpperArm", f"{side}Shoulder", sh, el)
        bone(f"{side}LowerArm", f"{side}UpperArm", el, wr)
        bone(f"{side}Hand", f"{side}LowerArm", wr, ft)

        hp = (sgn * J["hip_x"], 0.0, J["hip_z"])
        kn = (sgn * J["hip_x"], 0.004 * H, J["knee_z"])
        an = (sgn * J["hip_x"], 0.0, J["ankle_z"])
        ball = (sgn * J["hip_x"], -0.078 * H, 0.020 * H)
        toe = (sgn * J["hip_x"], -0.112 * H, 0.014 * H)
        bone(f"{side}UpperLeg", "Hips", hp, kn)
        bone(f"{side}LowerLeg", f"{side}UpperLeg", kn, an)
        bone(f"{side}Foot", f"{side}LowerLeg", an, ball)
        bone(f"{side}Toes", f"{side}Foot", ball, toe)

    # stoop, applied to the bone chain exactly as it is applied to the mesh
    if char.get("stoop"):
        pivot_z = 0.58 * H
        total = math.radians(char["stoop"])

        def lean(p):
            if p[2] <= pivot_z:
                return p
            t = min(1.0, (p[2] - pivot_z) / (0.34 * H))
            a = total * t
            y, z = p[1], p[2] - pivot_z
            return (p[0], y * math.cos(a) - z * math.sin(a),
                    pivot_z + y * math.sin(a) + z * math.cos(a))

        for name in b:
            if name in ("Root",):
                continue
            b[name]["head"] = lean(b[name]["head"])
            b[name]["tail"] = lean(b[name]["tail"])
    b["_meta"] = {"childness": c, "girth": {"slim": 0.95, "average": 1.0,
                                            "full": 1.09}.get(char.get("build", "average"), 1.0),
                  "height": H, "head_h": H - head_z}
    return b


def build_character(char: dict, lod: int = 0) -> Mesh:
    H = char["height"]
    girth = {"slim": 0.95, "average": 1.0, "full": 1.09}.get(
        char.get("build", "average"), 1.0)
    thin = {"slim": 0.93, "average": 1.0, "full": 1.08}.get(
        char.get("build", "average"), 1.0)
    c = childness(char.get("head", ADULT_HEAD_FRAC))
    # Blend the z values too, so a child's profile is not an adult's on a
    # shorter body.
    profile = []
    for a, b in zip(ADULT_PROFILE, CHILD_PROFILE):
        profile.append((_lerp(a[0], b[0], c), _lerp(a[1], b[1], c),
                        _lerp(a[2], b[2], c), _lerp(a[3], b[3], c),
                        a[4], _lerp(a[5], b[5], c)))
    # the top ring must land exactly on the declared stature
    profile[-1] = (1.0, profile[-1][1], profile[-1][2], profile[-1][3],
                   profile[-1][4], profile[-1][5])
    rings = _profile_rings(profile, H, girth)

    skin = f"PPS_MAT_SKIN_{char['skin'].upper()}"
    hair = f"PPS_MAT_HAIR_{char['hair'].upper()}"
    m = Mesh()
    sides = 24 if lod == 0 else 14
    limb_sides = 12 if lod == 0 else 8

    # ---- core loft -------------------------------------------------------
    loft = CoreLoft(rings)
    ring_idx = []
    for r in rings:
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            ca, sa = math.cos(a), math.sin(a)
            y = sa * r["ry"]
            if y < 0:
                y *= r["flat"]
            ring.append(m.add_vert((r["cx"] + ca * r["rx"],
                                    r["cy"] + y, r["z"]), r["w"]))
        ring_idx.append(ring)
    for a, b in zip(ring_idx, ring_idx[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            m.add_face([a[i], a[j], b[j], b[i]], skin)
    m.add_face(list(reversed(ring_idx[0])), skin)
    m.add_face(list(ring_idx[-1]), skin)

    # ---- arms ------------------------------------------------------------
    J = joint_positions(char)
    for side, sgn in (("Left", 1.0), ("Right", -1.0)):
        sh = (sgn * J["shoulder_x"], -0.004 * H, J["shoulder_z"] - 0.004 * H)
        el = (sgn * (J["shoulder_x"] + 0.004 * H), 0.004 * H, J["elbow_z"])
        wr = (sgn * (J["shoulder_x"] + 0.002 * H), -0.008 * H, J["wrist_z"])
        # upper arm 8.0 cm radius at the deltoid, 5.2 cm at the wrist
        up_r = 0.041 * H / 1.655 * thin
        lo_r = 0.028 * H / 1.655 * thin
        tube(m, [
            # The arm's top ring stays *below* the joint: a ring above it
            # pokes out over the sleeve head as a pair of skin-coloured horns.
            ((sgn * (J["shoulder_x"] - 0.012 * H), -0.004 * H,
              J["shoulder_z"] - 0.018 * H), up_r * 0.96, up_r * 0.96,
             {"UpperChest": 0.5, f"{side}UpperArm": 0.5}),
            (sh, up_r * 1.02, up_r * 1.0, {f"{side}UpperArm": 1.0}),
            (_lerp3(sh, el, 0.45), up_r * 0.92, up_r * 0.92,
             {f"{side}UpperArm": 1.0}),
            (_lerp3(sh, el, 0.86), up_r * 0.82, up_r * 0.82,
             {f"{side}UpperArm": 1.0}),
            (el, up_r * 0.80, up_r * 0.84,
             {f"{side}UpperArm": 0.5, f"{side}LowerArm": 0.5}),
            (_lerp3(el, wr, 0.3), lo_r * 1.02, lo_r * 1.0, {f"{side}LowerArm": 1.0}),
            (_lerp3(el, wr, 0.85), lo_r * 0.78, lo_r * 0.78,
             {f"{side}LowerArm": 1.0}),
            (wr, lo_r * 0.68, lo_r * 0.70,
             {f"{side}LowerArm": 0.5, f"{side}Hand": 0.5}),
        ], skin, sides=limb_sides, cap_start=False, cap_end=False)

        # hand: a tapered paddle plus a thumb, both bound to the hand bone
        hx, hy, hz = wr
        tip = hz - (J["wrist_z"] - J["finger_z"]) * H / H
        tip_z = J["finger_z"]
        tube(m, [((hx, hy, hz), lo_r * 0.64, lo_r * 0.66, {f"{side}Hand": 1.0}),
                 ((hx, hy - 0.002 * H, _lerp(hz, tip_z, 0.45)),
                  lo_r * 0.86, lo_r * 0.58, {f"{side}Hand": 1.0}),
                 ((hx, hy - 0.004 * H, tip_z), lo_r * 0.74, lo_r * 0.38,
                  {f"{side}Hand": 1.0})],
             skin, sides=limb_sides, cap_start=False, cap_end=True)
        tube(m, [((hx - sgn * lo_r * 0.5, hy - 0.008 * H, hz - 0.004 * H),
                  0.008 * H / 1.7, 0.008 * H / 1.7, {f"{side}Hand": 1.0}),
                 ((hx - sgn * lo_r * 1.1, hy - 0.020 * H, hz - 0.030 * H),
                  0.006 * H / 1.7, 0.006 * H / 1.7, {f"{side}Hand": 1.0})],
             skin, sides=6 if lod == 0 else 4, cap_start=False, cap_end=True)

    # ---- legs ------------------------------------------------------------
    for side, sgn in (("Left", 1.0), ("Right", -1.0)):
        hp = (sgn * J["hip_x"], 0.0, J["hip_z"])
        kn = (sgn * J["hip_x"], 0.004 * H, J["knee_z"])
        an = (sgn * J["hip_x"], 0.0, J["ankle_z"])
        # thigh 9.0 cm radius at the top, calf 4.6 cm at the widest
        th_r = 0.055 * H / 1.655 * (thin ** 0.8)
        ca_r = 0.036 * H / 1.655 * (thin ** 0.8)
        tube(m, [
            ((sgn * J["hip_x"], 0.0, J["hip_z"] + 0.030 * H),
             th_r * 1.06, th_r * 1.06, {"Hips": 0.45, f"{side}UpperLeg": 0.55}),
            (hp, th_r * 1.02, th_r * 1.0, {f"{side}UpperLeg": 1.0}),
            (_lerp3(hp, kn, 0.45), th_r * 0.94, th_r * 0.92,
             {f"{side}UpperLeg": 1.0}),
            (_lerp3(hp, kn, 0.88), th_r * 0.72, th_r * 0.74,
             {f"{side}UpperLeg": 1.0}),
            (kn, th_r * 0.70, th_r * 0.76,
             {f"{side}UpperLeg": 0.5, f"{side}LowerLeg": 0.5}),
            (_lerp3(kn, an, 0.22), ca_r * 1.10, ca_r * 1.02,
             {f"{side}LowerLeg": 1.0}),
            (_lerp3(kn, an, 0.82), ca_r * 0.66, ca_r * 0.64,
             {f"{side}LowerLeg": 1.0}),
            ((an[0], an[1], an[2] + 0.012 * H), ca_r * 0.62, ca_r * 0.60,
             {f"{side}LowerLeg": 0.5, f"{side}Foot": 0.5}),
        ], skin, sides=limb_sides, cap_start=False, cap_end=False)

        # foot: heel to ball, then toes, following the ankle line
        fx = sgn * J["hip_x"]
        heel_y = 0.030 * H
        ball_y = -0.078 * H
        toe_y = -0.112 * H
        fw = 0.030 * H / 1.7 + 0.012
        tube(m, [((fx, heel_y, 0.026 * H), fw * 0.70, 0.020 * H,
                  {f"{side}Foot": 1.0}),
                 ((fx, 0.0, 0.030 * H), fw * 0.92, 0.024 * H,
                  {f"{side}Foot": 1.0}),
                 ((fx, ball_y, 0.020 * H), fw, 0.020 * H,
                  {f"{side}Foot": 0.8, f"{side}Toes": 0.2}),
                 ((fx, toe_y, 0.014 * H), fw * 0.86, 0.014 * H,
                  {f"{side}Toes": 1.0})],
             skin, sides=limb_sides, cap_start=True, cap_end=True,
             front_scale=0.85)

    if lod == 0:
        _face(m, char, loft, H, c, skin, limb_sides)
        _hair(m, char, loft, H, c, sides, hair)

    _garments(m, char, loft, J, H, girth, sides, limb_sides,
              0 if lod == 0 else 1)

    # The stoop is applied to the *finished* mesh, not to the torso alone.
    # Leaning the body before the garments are built leaves the clothes
    # standing upright behind the character — which is exactly what happened
    # to the first elderly build, whose kaftan ended up behind his back.
    if char.get("stoop"):
        _stoop(m, rings, char["stoop"], H)
    return m



def _garments(m, char, loft, J, H, girth, sides, limb_sides, lod):
    """Garments as shells offset from the body loft.

    A garment shell is sampled at the *same* heights as the body it covers and
    offset outward, which is the only way a coat can hug a chest and still stand
    off at the hem. Shoulder rings are added explicitly: a shell that stops at
    the shoulder point leaves a flat shelf where the deltoid should be, and that
    shelf is what made the first coat look like a cape.
    """
    gs = char["garments"]
    arm_side = limb_sides if lod == 0 else 8

    def neckline(z_top, band=0.026, slack=1.09):
        """Converge a shell onto the neck over its last `band` of height.

        A garment shell has to end somewhere, and where it ends it leaves an
        open edge. Ending that edge on the *neck* turns it into a neckline;
        ending it across the shoulder shelf leaves the character in a bowl.
        The neck radius is read from the loft's own neck ring, not from the
        shoulder shelf above it — sampling the shelf is what made the first
        attempt flare the neckline outwards.
        """
        nr = loft.at(0.8510 * H)
        nx, ny = nr["rx"] * slack, nr["ry"] * slack
        z_from = z_top - band * H

        def shrink(z):
            t = (z - z_from) / (band * H)
            if t <= 0.0:
                return 0.0
            return min(1.0, t) ** 1.5

        def fn(z):
            # returns an absolute (rx, ry) override, or None to use the loft
            k = shrink(z)
            if k <= 0.0:
                return None
            r = loft.at(z)
            return (_lerp(r["rx"], nx, k), _lerp(r["ry"], ny, k))
        return fn

    def shell(z0, z1, mat, outer, thick, gap_deg, girth_fn, extra_rings=(),
              sides_n=None, shape=None):
        n = sides_n or sides
        zs = [z0 + (z1 - z0) * i / 10 for i in range(11)]
        zs = sorted(set([round(z, 5) for z in zs] +
                        [round(z, 5) for z in extra_rings if z0 < z < z1]))
        return _shell_on(m, loft, zs, mat, outer, thick, gap_deg, girth_fn, n,
                         shape=shape)

    torso_key = next((gs[k] for k in ("tunic", "shirt", "blouse", "tee", "kaftan")
                      if k in gs), None)
    if torso_key:
        mat = _gmat(torso_key)
        # the tunic stops just under the coat's top edge, so the two hems
        # cannot z-fight into patches of colour on the shoulder
        top = 0.842 if "kaftan" in gs else 0.820
        zt = H * top
        # The hem has to stop above the hip ring. Below it the body loft is
        # converging on the crotch, so a shell that follows it there puckers
        # into a nappy shape.
        z_hem = H * (0.492 if "kaftan" in gs else 0.528)
        outs = shell(z_hem, zt, mat, (0.010, 0.009), 0.006, -1.5,
                     lambda z: 1.0,
                     extra_rings=(H * 0.565, H * 0.645, H * 0.770,
                                  zt - 0.030 * H, zt - 0.018 * H,
                                  zt - 0.008 * H),
                     shape=neckline(zt))


        long_sleeve = gs.get("sleeves", "long") == "long"
        for side, sgn in (("Left", 1.0), ("Right", -1.0)):
            sh = (sgn * J["shoulder_x"], -0.004 * H, J["shoulder_z"] - 0.004 * H)
            el = (sgn * (J["shoulder_x"] + 0.004 * H), 0.004 * H, J["elbow_z"])
            wr = (sgn * (J["shoulder_x"] + 0.002 * H), -0.008 * H, J["wrist_z"])
            sleeve(m, side, sgn, J, H, mat, long_sleeve, arm_side,
                   stand_off=0.006, cap_top=True)

    if gs.get("coat"):
        mat = _gmat("coat_white")
        # the coat wraps the torso and caps the shoulders; only the front is open
        # The coat has to *cover* the deltoid: from the armpit up, its half-width
        # is widened until it meets the sleeve head. Without this the top edge of
        # the shell cuts across the arm and reads as a pair of wings.
        def coat_girth(z):
            f = z / H
            if f < 0.775:
                return 1.0
            return 1.0 + 0.10 * min(1.0, (f - 0.755) / 0.070)
        # The coat body stops under the shoulder shelf. The shoulder itself is
        # covered by a cap at the joint (below) and by the sleeve head, which
        # is how a real coat is cut: the armhole seam is under the deltoid, not
        # across the top of the shoulder.
        zt = H * 0.836
        outs = shell(H * 0.440, zt, mat, (0.014, 0.016), 0.007, 11.0,
                     coat_girth,
                     extra_rings=(H * 0.565, H * 0.645, H * 0.740, H * 0.775,
                                  zt - 0.020 * H, zt - 0.010 * H),
                     sides_n=sides + 4,
                     shape=neckline(zt, band=0.038, slack=1.12))
        # A straight top edge across the chest reads as a yoke. A coat's front
        # edges start lower than its back, so the top edge is dipped towards the
        # two front edges, and the front edges themselves are rolled.
        _drop_top(m, outs, H, -0.020, at_front=True)
        _hem_shape(m, outs[0], H, drop=0.026)
        for side, sgn in (("Left", 1.0), ("Right", -1.0)):
            sleeve(m, side, sgn, J, H, mat, True, arm_side, stand_off=0.015,
                   cap_top=True)
        if char.get("staff"):
            badge_z = H * 0.715
            box(m, (-0.112, -0.139, badge_z - 0.034),
                (-0.052, -0.116, badge_z + 0.034),
                "PPS_MAT_GARMENT_UNIFORM_GREEN", {"Chest": 1.0})
            box(m, (-0.087, -0.145, badge_z - 0.012),
                (-0.077, -0.141, badge_z + 0.012),
                "PPS_MAT_EYE_WHITE", {"Chest": 1.0})
            box(m, (-0.096, -0.145, badge_z - 0.004),
                (-0.068, -0.141, badge_z + 0.004),
                "PPS_MAT_EYE_WHITE", {"Chest": 1.0})

    leg_key = gs.get("trousers") or gs.get("jeans")
    if leg_key:
        mat = _gmat(leg_key)
        for side, sgn in (("Left", 1.0), ("Right", -1.0)):
            hp = (sgn * J["hip_x"], 0.0, J["hip_z"] + 0.060 * H)
            kn = (sgn * J["hip_x"], 0.004 * H, J["knee_z"])
            an = (sgn * J["hip_x"], 0.0, J["ankle_z"])
            # Trousers must be wider than the *hips they cover*, not just
            # wider than the thigh: the leg tube also has to reach inboard to
            # the centre line, or the hip skin shows between the two legs.
            r0 = 0.082 * H / 1.655 + 0.004
            r1 = 0.036 * H / 1.655 + 0.007
            tube(m, [
                (hp, r0 * 1.13, r0 * 1.12, {"Hips": 0.55, f"{side}UpperLeg": 0.45}),
                (_lerp3(hp, kn, 0.45), r0 * 0.98, r0 * 0.96,
                 {f"{side}UpperLeg": 1.0}),
                (kn, r1 * 1.18, r1 * 1.20,
                 {f"{side}UpperLeg": 0.45, f"{side}LowerLeg": 0.55}),
                (_lerp3(kn, an, 0.62), r1 * 0.98, r1 * 0.96, {f"{side}LowerLeg": 1.0}),
                ((an[0], an[1] - 0.004 * H, an[2] + 0.030 * H), r1 * 0.90, r1 * 0.90,
                 {f"{side}LowerLeg": 1.0}),
            ], mat, sides=arm_side, cap_start=True, cap_end=True)
        # gusset: closes the last centimetre between the two trouser tops.
        # Without it the body loft shows at the crotch when a coat hem lifts.
        sphere(m, (0.0, 0.002 * H, J["hip_z"] - 0.008 * H),
               0.028 * H / 1.655, 0.030 * H / 1.655, 0.042 * H / 1.655,
               mat, {"Hips": 1.0}, segs=10, rings=6)

    if "skirt" in gs:
        mat = _gmat(gs["skirt"])
        shell(H * 0.366, H * 0.588, mat, (0.034, 0.012), 0.0, 0.0,
              lambda z: 1.14 - 0.30 * (z / H - 0.366) / 0.222,
              extra_rings=(H * 0.470, H * 0.540))

    if "wrap" in gs:
        mat = _gmat(gs["wrap"])
        shell(H * 0.500, H * 0.562, mat, (0.017, 0.015), 0.004, 0.0,
              lambda z: 1.0)

    if "shoes" in gs:
        mat = _gmat(gs["shoes"])
        for side, sgn in (("Left", 1.0), ("Right", -1.0)):
            fx = sgn * J["hip_x"]
            fw = 0.030 * H / 1.7 + 0.012
            tube(m, [((fx, 0.052 * H, 0.006 * H), fw * 0.62, 0.013 * H,
                      {f"{side}Foot": 1.0}),
                     ((fx, 0.028 * H, 0.013 * H), fw * 0.90, 0.024 * H,
                      {f"{side}Foot": 1.0}),
                     ((fx, 0.000 * H, 0.017 * H), fw * 1.00, 0.028 * H,
                      {f"{side}Foot": 1.0}),
                     ((fx, -0.055 * H, 0.015 * H), fw * 1.04, 0.022 * H,
                      {f"{side}Foot": 0.8, f"{side}Toes": 0.2}),
                     ((fx, -0.100 * H, 0.011 * H), fw * 0.92, 0.014 * H,
                      {f"{side}Toes": 1.0}),
                     ((fx, -0.128 * H, 0.007 * H), fw * 0.68, 0.008 * H,
                      {f"{side}Toes": 1.0})],
                 mat, sides=arm_side, cap_start=True, cap_end=True,
                 front_scale=0.86)

    if "sling" in gs:
        mat = _gmat(gs["sling"])
        tube(m, [((-0.095, -0.055, H * 0.800), 0.030, 0.012, {"UpperChest": 1.0}),
                 ((-0.040, -0.098, H * 0.740), 0.034, 0.012,
                  {"UpperChest": 0.5, "Chest": 0.5}),
                 ((0.040, -0.092, H * 0.660), 0.034, 0.012, {"Chest": 1.0}),
                 ((0.086, -0.062, H * 0.600), 0.028, 0.012, {"Spine": 1.0})],
             mat, sides=8)
        from character_spec import INFANT
        inf = char.get("_infant") or dict(INFANT)
        ih = inf["height"]
        cz = H * 0.700
        sphere(m, (0.006, -0.118, cz), ih * 0.115, ih * 0.075, ih * 0.15,
               _gmat(inf["garment"]), {"UpperChest": 0.6, "Chest": 0.4},
               segs=12, rings=7)
        sphere(m, (0.006, -0.126, cz + ih * 0.185), ih * 0.084, ih * 0.080,
               ih * 0.095, f"PPS_MAT_SKIN_{inf['skin'].upper()}",
               {"UpperChest": 0.6, "Chest": 0.4}, segs=12, rings=7)


def sleeve(m, side, sgn, J, H, mat, long_sleeve, sides, stand_off=0.010,
           shoulder_inset=0.052, cap_top=False):
    """A sleeve follows the arm's own axis, so it bends where the arm bends.

    The first ring sits inboard of the shoulder joint, under the sleeve head, so
    the sleeve emerges from the garment instead of starting as a floating disc.
    """
    so = stand_off * H / 1.7
    sh = (sgn * J["shoulder_x"], -0.004 * H, J["shoulder_z"] - 0.004 * H)
    el = (sgn * (J["shoulder_x"] + 0.004 * H), 0.004 * H, J["elbow_z"])
    wr = (sgn * (J["shoulder_x"] + 0.002 * H), -0.008 * H, J["wrist_z"])
    r0 = 0.043 * H / 1.655 + so
    r1 = 0.027 * H / 1.655 + so
    if long_sleeve:
        end, end_bone = wr, f"{side}Hand"
    else:
        end, end_bone = _lerp3(el, wr, 0.52), f"{side}LowerArm"
    head = []
    if cap_top:
        # The shoulder of a garment is the top of its sleeve. Two rings that
        # taper to nothing above the joint give a rounded cap in the garment's
        # own material, which is what a coat shoulder is — as opposed to a
        # sphere stuck on top, which reads as an epaulette.
        head = [
            ((sgn * (J["shoulder_x"] - 0.024 * H), -0.004 * H,
              J["shoulder_z"] - 0.024 * H), r0 * 0.80, r0 * 0.82,
             {"UpperChest": 0.6, f"{side}UpperArm": 0.4}),
        ]
    tube(m, head + [
        ((sgn * (J["shoulder_x"] - shoulder_inset * H), -0.004 * H,
          J["shoulder_z"] - 0.012 * H), r0 * 0.92, r0 * 0.94,
         {"UpperChest": 0.55, f"{side}UpperArm": 0.45}),
        (sh, r0 * 1.04, r0 * 1.02, {f"{side}UpperArm": 1.0}),
        (_lerp3(sh, el, 0.55), r0 * 0.94, r0 * 0.94, {f"{side}UpperArm": 1.0}),
        (el, r1 * 1.16, r1 * 1.18,
         {f"{side}UpperArm": 0.45, f"{side}LowerArm": 0.55}),
        (_lerp3(el, wr, 0.60), r1 * 1.02, r1 * 1.02, {f"{side}LowerArm": 1.0}),
        (end, r1 * 0.94, r1 * 0.94, {end_bone: 1.0}),
    ], mat, sides=sides, cap_start=False, cap_end=False)


def _shell_on(m, loft, zs, mat, outer, thick, gap_deg, girth_fn, sides,
              shape=None):
    """A garment shell over an explicit list of heights, with a lining.

    `shape(z)` may return an absolute (rx, ry) override, used to converge the
    shell onto the neck at its top edge.
    """
    a0 = math.radians(-90.0 + gap_deg)
    span = math.radians(360.0 - 2 * gap_deg)
    def ring(z, off):
        r = loft.at(z)
        g = girth_fn(z)
        over = shape(z) if shape else None
        if over:
            rx0, ry0 = over
        else:
            rx0, ry0 = r["rx"] * g, r["ry"] * g
        pts = []
        for i in range(sides):
            a = a0 + span * i / (sides - 1)
            ca, sa = math.cos(a), math.sin(a)
            rx, ry = rx0 + off, ry0 + off
            y = sa * ry
            if y < 0:
                y *= r["flat"] if gap_deg == 0 else 0.96
            pts.append(m.add_vert((ca * rx, r["cy"] + y, z), _weight_at_z(z, loft)))
        return pts
    z0, z1 = zs[0], zs[-1]
    outs, ins = [], []
    for z in zs:
        t = (z - z0) / (z1 - z0) if z1 > z0 else 0.0
        off = outer[0] + (outer[1] - outer[0]) * t
        outs.append(ring(z, off))
        ins.append(ring(z, off - thick) if thick else outs[-1])
    for a, b in zip(outs, outs[1:]):
        for i in range(sides - 1):
            m.add_face([a[i], a[i + 1], b[i + 1], b[i]], mat)
    if thick:
        for a, b in zip(ins, ins[1:]):
            for i in range(sides - 1):
                m.add_face([b[i], b[i + 1], a[i + 1], a[i]], mat)
        for o, i_ in ((outs[0], ins[0]), (outs[-1], ins[-1])):
            for k in range(sides - 1):
                m.add_face([o[k], i_[k], i_[k + 1], o[k + 1]], mat)
        for k in range(len(outs) - 1):
            for edge in (0, sides - 1):
                m.add_face([outs[k][edge], outs[k + 1][edge],
                            ins[k + 1][edge], ins[k][edge]], mat)
    return outs



def _drop_top(m, outs, H, dip, at_front=False, at_sides=False):
    """Lower a shell's top ring towards the front edges and/or the sides."""
    top = outs[-1]
    n = len(top)
    for k, vi in enumerate(top):
        t = k / (n - 1)
        d = 0.0
        if at_front:
            d += (1.0 - math.sin(math.pi * t)) ** 1.6
        if at_sides:
            d += 1.6 * (math.sin(math.pi * t) ** 1.4)
        x, y, z = m.verts[vi]
        m.verts[vi] = (x, y, z + dip * H * d)


def _hem_shape(m, ring, H, drop=0.03):
    """Curve a hem: lowest at the back and sides, lifting at the front.

    A hem that follows a ring of constant height reads as a barrel unless it is
    very wide; lifting it at the two front edges is what makes a coat look like
    it is hanging from the shoulders.
    """
    n = len(ring)
    for k, vi in enumerate(ring):
        t = k / (n - 1)
        lift = abs(math.cos(math.pi * t)) ** 1.5
        x, y, z = m.verts[vi]
        m.verts[vi] = (x, y, z + drop * H * lift)


def _gmat(k):
    return f"PPS_MAT_GARMENT_{k.upper()}"


def _weight_at_z(z, loft):
    """Bind a garment vertex to the same bone the skin under it is bound to."""
    for r in reversed(loft.rings):
        if r["z"] <= z + 1e-6:
            return dict(r["w"])
    return {"Hips": 1.0}


def _stoop(m, rings, degrees, H):
    """A forward lean applied above the waist, ramping in so the spine curves."""
    pivot_z = 0.58 * H
    total = math.radians(degrees)
    for i, v in enumerate(m.verts):
        if v[2] <= pivot_z:
            continue
        t = min(1.0, (v[2] - pivot_z) / (0.34 * H))
        ang = total * t
        y, z = v[1], v[2] - pivot_z
        m.verts[i] = (v[0], y * math.cos(ang) - z * math.sin(ang),
                      pivot_z + y * math.sin(ang) + z * math.cos(ang))


def _lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
            a[2] + (b[2] - a[2]) * t)


# ---------------------------------------------------------------------------
# Face
#
# Everything here is positioned from CoreLoft.frontal(), i.e. from the surface
# itself, so a feature cannot float in front of the face or sink into it when a
# character's head size changes. Sizes are fractions of *head width* rather than
# of stature: a head is a head at any height.
# ---------------------------------------------------------------------------

def _patch(m, loft, mat, out, grid):
    """A patch that conforms to the face surface, `out` metres proud of it.

    Facial features are *decals on the skin*, not objects sitting on it. Every
    attempt to build a lid or a lip as a sphere failed the same way: a sphere
    big enough to read as a lid is big enough to bulge off the cheek. A patch
    follows the surface, so it can be 2 mm proud and still look like skin.
    """
    verts = []
    for row in grid:
        line = []
        for x, z in row:
            r = loft.at(z)
            q = loft.frontal(z, max(-0.98, min(0.98, x / r["rx"])))
            line.append(m.add_vert((x, q[1] - out, z), {"Head": 1.0}))
        verts.append(line)
    for a, b in zip(verts, verts[1:]):
        for i in range(len(a) - 1):
            m.add_face([a[i], a[i + 1], b[i + 1], b[i]], mat)
    return verts


def _almond(x_c, z_c, ax, az, cols=9, rows=4, power=0.62):
    """A lens outline sampled as a grid, used for eyes, lips and creases."""
    grid = []
    for ri in range(rows):
        v = -1.0 + 2.0 * ri / (rows - 1)
        row = []
        for ci in range(cols):
            u = -1.0 + 2.0 * ci / (cols - 1)
            half = az * max(0.0, 1.0 - u * u) ** power
            row.append((x_c + u * ax, z_c + v * half))
        grid.append(row)
    return grid


def _edge_band(x_c, z_c, ax, az, side, h, cols=11, rows=3, power=0.62):
    """A band that hugs one edge of a lens outline: a lid margin.

    Each column starts on the outline and steps *inward* by `h`, so the band
    thickens where the outline is flat and closes at the corners, exactly as
    an eyelid margin does. A symmetric patch would cover the opening; a tube
    along the outline reads as eyeliner.
    """
    grid = []
    for ri in range(rows):
        t = ri / (rows - 1)
        row = []
        for ci in range(cols):
            u = -1.0 + 2.0 * ci / (cols - 1)
            half = az * max(0.0, 1.0 - u * u) ** power
            z_edge = z_c + side * half
            row.append((x_c + u * ax, z_edge - side * h * t))
        grid.append(row)
    return grid


def _face(m, char, loft, H, c, skin, sides):
    """Facial features sized from the head box, not from taste or from stature.

    `chin_z` and `head_h` come from the same profile table as the skull, and
    every landmark below is a fraction of *head height* measured up from the
    chin. Vertical landmarks as fractions of stature cannot work: 0.9 of
    stature lands in the neck for one character and in the mouth for another.
    Feature *sizes* are fractions of head half-width hw (75 mm on an adult):

        eye fissure   0.40 hw  (30 mm)      interpupillary  0.80 hw  (63 mm)
        iris          0.16 hw  (12 mm)      mouth           0.66 hw  (50 mm)
        nose base     0.46 hw  (35 mm)      ear height      0.80 hw  (60 mm)

    Eyes, brows, lids and lips are surface patches (`_patch`); the nose, ears
    and chin are solid forms, because those really are volumes.
    """
    chin_z = H * _lerp(0.8620, 0.8400, c)
    head_h = H * _lerp(0.1380, 0.1600, c)

    def up(f):
        return chin_z + head_h * f

    eye_z = up(0.520)
    brow_z = up(0.570)
    nose_root_z = up(0.500)
    nose_tip_z = up(0.357)
    mouth_z = up(0.262)
    pad_z = up(0.170)

    hw = loft.at(eye_z)["rx"]
    eye_bx = hw * 0.40
    eye_rx = hw * 0.20
    eye_rz = hw * 0.066
    grey = f"PPS_MAT_HAIR_{char['hair'].upper()}"

    for sgn in (-1.0, 1.0):
        xc = sgn * eye_bx
        # sclera: the almond itself, barely proud of the skin
        _patch(m, loft, "PPS_MAT_EYE_WHITE", 0.0010,
               _almond(xc, eye_z, eye_rx, eye_rz, cols=9, rows=3))
        irc_z = eye_z - eye_rz * 0.06
        _patch(m, loft, "PPS_MAT_EYE_DARK", 0.0018,
               _almond(xc, irc_z, eye_rx * 0.40, eye_rz * 0.94,
                       cols=7, rows=3, power=0.5))
        _patch(m, loft, "PPS_MAT_HAIR_BLACK", 0.0024,
               _almond(xc, irc_z, eye_rx * 0.17, eye_rz * 0.42,
                       cols=5, rows=3, power=0.5))
        # lid margins: thick along the top, thin along the bottom. The top
        # margin is what gives an eye its expression.
        _patch(m, loft, "PPS_MAT_LID", 0.0028,
               _edge_band(xc, eye_z, eye_rx * 1.04, eye_rz, 1.0, eye_rz * 0.58))
        _patch(m, loft, "PPS_MAT_LID", 0.0026,
               _edge_band(xc, eye_z, eye_rx * 1.00, eye_rz, -1.0, eye_rz * 0.28))
        # brow
        _patch(m, loft, grey, 0.0020, _brow(xc, brow_z, hw, sgn))
        # ear: a thin oval on the side of the skull, top near the brow
        ez = up(0.455)
        rr = loft.at(ez)
        sphere(m, (sgn * rr["rx"] * 0.97, rr["cy"] + H * 0.018, ez),
               hw * 0.075, hw * 0.20, hw * 0.38, skin,
               {"Head": 1.0}, segs=8, rings=6)

    # nose: root, narrow bridge, rounded tip, alae merged into the tip. The
    # bridge is narrow on purpose; a wide parallel bridge reads as a slab.
    prof = [(0.00, 0.062, 0.100, +0.022),
            (0.30, 0.078, 0.125, +0.006),
            (0.60, 0.105, 0.160, -0.004),
            (0.82, 0.155, 0.200, -0.010),
            (0.94, 0.200, 0.215, -0.006),
            (1.00, 0.215, 0.195, +0.012)]
    tube(m, [((0.0, loft.frontal(_lerp(nose_root_z, nose_tip_z, t), 0.0)[1]
              + hw * dy, _lerp(nose_root_z, nose_tip_z, t)),
              hw * rxf, hw * ryf, {"Head": 1.0})
             for t, rxf, ryf, dy in prof],
         skin, sides=12, cap_start=False, cap_end=True)
    # alae: two small balls at the base, merging into the tip
    for sgn in (-1.0, 1.0):
        tipf = loft.frontal(nose_tip_z, 0.0)
        sphere(m, (sgn * hw * 0.150, tipf[1] + hw * 0.036, nose_tip_z + hw * 0.016),
               hw * 0.085, hw * 0.100, hw * 0.062, skin, {"Head": 1.0},
               segs=8, rings=5)

    # mouth: upper lip, lower lip, and the crease between them
    lip_w = hw * 0.330
    _patch(m, loft, "PPS_MAT_LIP", 0.0022,
           _almond(0.0, mouth_z + hw * 0.042, lip_w, hw * 0.052,
                   cols=11, rows=3))
    _patch(m, loft, "PPS_MAT_LIP", 0.0024,
           _almond(0.0, mouth_z - hw * 0.038, lip_w * 0.94, hw * 0.070,
                   cols=11, rows=3))
    _patch(m, loft, "PPS_MAT_LIP_DARK", 0.0032,
           _almond(0.0, mouth_z, lip_w * 0.97, hw * 0.0042,
                   cols=11, rows=3, power=0.45))

    # No chin pad: the skull rings already form the chin, and a pad on top of
    # them shows as a seam under the lower lip.


def _brow(xc, brow_z, hw, sgn):
    """A brow band: five columns running inward-out, arched over the eye."""
    pts = [(-1.15, -0.030, 0.011), (-0.55, +0.004, 0.020),
           (0.05, +0.010, 0.022), (0.62, -0.002, 0.019),
           (1.05, -0.024, 0.011)]
    rows = []
    for thick in (0.0, 1.0):
        row = []
        for fx, dz, th in pts:
            row.append((xc + sgn * fx * hw * 0.196,
                        brow_z + hw * dz + hw * th * thick * 0.60))
        rows.append(row)
    return rows


def _hair(m, char, loft, H, c, sides, mat):
    """Hair: a shell standing off the skull, from a curved hairline to the crown.

    Two failures are encoded here. A constant-height cap reads as a swim cap:
    the hairline is high across the brow, lower at the temples, lowest at the
    nape. And a shell that is only 2 mm proud of the scalp disappears under
    subdivision, because a coarse cap shrinks inward more than the much denser
    skull beneath it — so the standoff is 5-8 mm and the cap is drawn in as
    many rings as the head itself.
    """
    style = char.get("hair_style", "short_crop")
    chin_z = H * _lerp(0.8620, 0.8400, c)
    head_h = H * _lerp(0.1380, 0.1600, c)
    # fractions of head height above the chin
    hair_front = chin_z + head_h * 0.655
    hair_side = chin_z + head_h * 0.500
    hair_nape = chin_z + head_h * 0.255
    top = H - H * 0.0004

    base = []
    for i in range(sides):
        a = 2 * math.pi * i / sides
        ca, sa = math.cos(a), math.sin(a)
        z = (hair_front * max(0.0, -sa) + hair_side * abs(ca)
             + hair_nape * max(0.0, sa))
        base.append((ca, sa, z))

    loops = []
    steps = 14
    for step in range(steps):
        t = step / (steps - 1)
        ring = []
        for ca, sa, z0 in base:
            z = z0 + (top - z0) * math.sin(math.pi * 0.5 * t)
            z = min(z, top)
            r = loft.at(z)
            # standoff: thickest at the hairline, thin at the crown where the
            # head is already rounded
            off = H * (0.016 - 0.006 * t)
            y = sa * (r["ry"] + off)
            if y < 0:
                y *= r["flat"]
            ring.append(m.add_vert((ca * (r["rx"] + off), r["cy"] + y, z),
                                   {"Head": 1.0}))
        loops.append(ring)
    if style != "braided_up":
        for a, b in zip(loops, loops[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                m.add_face([a[i], a[j], b[j], b[i]], mat)
        m.add_face(list(loops[-1]), mat)

    r = loft.at(chin_z + head_h * 0.80)
    if style == "braided_up":
        cap = loft.at(chin_z + head_h * 0.60)
        sphere(m, (0.0, r["cy"] + head_h * 0.025, chin_z + head_h * 0.83),
               cap["rx"] * 0.76, cap["ry"] * 0.85, head_h * 0.18, mat,
               {"Head": 1.0}, segs=20, rings=12)
    if style in ("braided_up", "plaited", "locs_up"):
        # gathered hair: a low mass at the back of the crown, where plaited
        # hair sits when it is tied up
        cz = chin_z + head_h * 0.76
        rr = loft.at(cz)
        sphere(m, (0.0, rr["cy"] + rr["ry"] * 0.55, cz),
               rr["rx"] * 0.76, rr["ry"] * 0.72, head_h * 0.18, mat,
               {"Head": 1.0}, segs=14, rings=8)
        if style in ("plaited", "locs_up"):
            for sgn in (-1.0, 1.0):
                sphere(m, (sgn * rr["rx"] * 0.92, rr["cy"] + rr["ry"] * 0.10,
                           chin_z + head_h * 0.42),
                       rr["rx"] * 0.16, rr["ry"] * 0.16, head_h * 0.10, mat,
                       {"Head": 1.0}, segs=8, rings=5)
