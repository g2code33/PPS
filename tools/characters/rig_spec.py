#!/usr/bin/env python3
"""Character skeleton, skins and shared animation set for PPS — the practice.

One skeleton, named to Godot's ``SkeletonProfileHumanoid`` (the built-in preset
used by Godot 4's retargeting), so every PPS character can be driven by the same
animation clips and re-targeted in the editor without a custom bone map.

Bone names and hierarchy follow the Godot preset exactly. Where the preset has
more bones than we skin (every finger phalanx, toes, jaw, eyes) the character
simply leaves those bones unmapped; retargeting only needs the bones that both
skeletons share.

COORDINATES
    Characters are authored like every other asset in this project: metres, Z up,
    **facing -Y**, feet on Z = 0, origin at the point between the feet. The glTF
    exporter converts to Y-up, so in Godot the character faces -Z, which is
    ``front = "-z"`` in ASSET_STANDARD.md §2. The armature object is left at the
    origin with no transform, so the root motion of every clip is authored
    directly in bone space.

WHY A HAND-BUILT SKELETON AND NOT A PURCHASED BASE MESH
    A base mesh bought or downloaded with a skeleton attached would arrive with a
    licence, a topology, a rest pose and a bone-naming convention that all have to
    be verified before the first triangle can be used. Building the skeleton here
    means its provenance is the repository, its naming is the engine's own naming,
    and its proportions are measured from Ghanaian anthropometry rather than
    inherited from whoever modelled the source.
"""

from __future__ import annotations

# ---------------------------------------------------------------------------
# Skeleton: (name, parent, head, tail, side)
#
# Positions are for a 1.70 m reference figure in metres. Every character scales
# this table (see character_spec.py), so a taller patient is a taller skeleton
# with the same topology — not a scaled mesh on an unchanged rig.
# ---------------------------------------------------------------------------

_H = 1.70

SKELETON = [
    # Root sits at the floor, facing -Y, and is the point Godot uses for
    # AnimationTree root motion.
    ("Root",        None,          (0.0, 0.0, 0.0),      (0.0, 0.0, 0.08)),
    ("Hips",        "Root",        (0.0, 0.0, 0.940),    (0.0, 0.0, 1.060)),
    ("Spine",       "Hips",        (0.0, 0.0, 1.060),    (0.0, 0.0, 1.200)),
    ("Chest",       "Spine",       (0.0, 0.0, 1.200),    (0.0, 0.0, 1.330)),
    ("UpperChest",  "Chest",       (0.0, 0.0, 1.330),    (0.0, 0.0, 1.430)),
    ("Neck",        "UpperChest",  (0.0, 0.0, 1.430),    (0.0, 0.0, 1.505)),
    ("Head",        "Neck",        (0.0, 0.0, 1.505),    (0.0, 0.0, 1.700)),

    ("LeftShoulder",  "UpperChest", (0.030, -0.006, 1.408), (0.175, -0.006, 1.425)),
    ("LeftUpperArm",  "LeftShoulder", (0.175, -0.006, 1.425), (0.175, -0.006, 1.140)),
    ("LeftLowerArm",  "LeftUpperArm", (0.175, -0.006, 1.140), (0.175, -0.012, 0.880)),
    ("LeftHand",      "LeftLowerArm", (0.175, -0.012, 0.880), (0.175, -0.014, 0.790)),

    ("RightShoulder", "UpperChest", (-0.030, -0.006, 1.408), (-0.175, -0.006, 1.425)),
    ("RightUpperArm", "RightShoulder", (-0.175, -0.006, 1.425), (-0.175, -0.006, 1.140)),
    ("RightLowerArm", "RightUpperArm", (-0.175, -0.006, 1.140), (-0.175, -0.012, 0.880)),
    ("RightHand",     "RightLowerArm", (-0.175, -0.012, 0.880), (-0.175, -0.014, 0.790)),

    ("LeftUpperLeg", "Hips", (0.095, 0.0, 0.940),   (0.095, 0.004, 0.500)),
    ("LeftLowerLeg", "LeftUpperLeg", (0.095, 0.004, 0.500), (0.095, 0.0, 0.085)),
    ("LeftFoot",     "LeftLowerLeg", (0.095, 0.0, 0.085),   (0.095, -0.115, 0.020)),
    ("LeftToes",     "LeftFoot", (0.095, -0.115, 0.020), (0.095, -0.175, 0.018)),

    ("RightUpperLeg", "Hips", (-0.095, 0.0, 0.940),  (-0.095, 0.004, 0.500)),
    ("RightLowerLeg", "RightUpperLeg", (-0.095, 0.004, 0.500), (-0.095, 0.0, 0.085)),
    ("RightFoot",     "RightLowerLeg", (-0.095, 0.0, 0.085),   (-0.095, -0.115, 0.020)),
    ("RightToes",     "RightFoot", (-0.095, -0.115, 0.020), (-0.095, -0.175, 0.018)),
]

# Bones that carry skin weights. The toes do; fingers do not, because the hands
# are modelled as a single closed form and nothing in the interaction set needs
# an articulated grip.
DEFORM_BONES = [b[0] for b in SKELETON if b[0] not in ("Root", "LeftToes", "RightToes")]

BONE_PARENT = {b[0]: b[1] for b in SKELETON}
BONE_HEAD = {b[0]: b[2] for b in SKELETON}
BONE_TAIL = {b[0]: b[3] for b in SKELETON}


# ---------------------------------------------------------------------------
# Animation set
#
# Each clip is a list of (frame, pose) where pose maps BONE -> (rx, ry, rz) in
# degrees. Rotations are in each bone's own rest space (Blender pose-bone Euler),
# so they are independent of character size: a 1.52 m elderly patient and a
# 1.74 m pharmacist play the same clip and the motion scales with the skeleton.
#
# Two conventions matter and are used consistently below:
#   * +X rotation on an arm bone swings the limb BACKWARD; -X swings it forward.
#     (Bones point down, so their local X is world -X.)
#   * +Y rotation on a leg bone swings the leg out to the character's right.
# Everything is verified visually in docs/design/diagrams/character_*.png rather
# than trusted from arithmetic — see the pose sheet.
# ---------------------------------------------------------------------------

FPS = 24

#: Frames are 1-based, and every clip's last frame duplicates its first if the
#: clip loops, so a Godot AnimationPlayer can loop it without a seam.
CLIPS = {
    # ---- standing -------------------------------------------------------
    "Idle": {
        "loop": True, "length": 96,
        "keys": {
            1:  {"Spine": (0, 0, 0.6), "Chest": (1.0, 0, 0), "Head": (-1.0, 1.5, 0),
                 "LeftUpperArm": (0, -3.0, 0), "RightUpperArm": (0, 3.0, 0),
                 "LeftLowerArm": (-6.0, 0, 0), "RightLowerArm": (-6.0, 0, 0)},
            24: {"Spine": (0, 0, 1.6), "Chest": (2.2, 0, 0.8), "Head": (-1.6, 3.0, 0),
                 "LeftUpperArm": (1.5, -3.6, 0), "RightUpperArm": (-1.0, 3.2, 0),
                 "LeftLowerArm": (-8.0, 0, 0), "RightLowerArm": (-5.0, 0, 0)},
            48: {"Spine": (0, 0, -0.6), "Chest": (0.8, 0, -0.6), "Head": (-0.4, -1.5, 0),
                 "LeftUpperArm": (-1.0, -2.6, 0), "RightUpperArm": (1.5, 3.4, 0),
                 "LeftLowerArm": (-5.0, 0, 0), "RightLowerArm": (-7.5, 0, 0)},
            72: {"Spine": (0, 0, -1.4), "Chest": (1.6, 0, 0.4), "Head": (-1.2, 0.5, 0),
                 "LeftUpperArm": (0.8, -3.2, 0), "RightUpperArm": (-0.6, 3.6, 0),
                 "LeftLowerArm": (-7.0, 0, 0), "RightLowerArm": (-5.5, 0, 0)},
            96: {"Spine": (0, 0, 0.6), "Chest": (1.0, 0, 0), "Head": (-1.0, 1.5, 0),
                 "LeftUpperArm": (0, -3.0, 0), "RightUpperArm": (0, 3.0, 0),
                 "LeftLowerArm": (-6.0, 0, 0), "RightLowerArm": (-6.0, 0, 0)},
        },
    },
    # Not a loop: the patient is handed something and the hand comes back down.
    "Idle_Weight": {
        "loop": True, "length": 120,
        "keys": {
            1:  {"Spine": (0, 0, 1.0), "Hips": (0, 1.2, 0),
                 "LeftUpperLeg": (0, 0.6, 0), "RightUpperLeg": (0, -0.4, 0)},
            40: {"Spine": (0, 0, 2.6), "Hips": (0, 2.4, 0), "Chest": (1.4, 0, 1.0),
                 "LeftUpperLeg": (0, 1.4, 0), "RightUpperLeg": (0, -1.0, 0)},
            80: {"Spine": (0, 0, -1.2), "Hips": (0, -2.0, 0), "Chest": (0.6, 0, -0.8),
                 "LeftUpperLeg": (0, -0.8, 0), "RightUpperLeg": (0, 1.2, 0)},
            120: {"Spine": (0, 0, 1.0), "Hips": (0, 1.2, 0),
                  "LeftUpperLeg": (0, 0.6, 0), "RightUpperLeg": (0, -0.4, 0)},
        },
    },
    # ---- locomotion -----------------------------------------------------
    "Walk": {
        "loop": True, "length": 32,
        "keys": {
            1:  {"Hips": (0, 0, 3.0), "Spine": (2.0, 0, -3.0), "Head": (0, 0, 2.0),
                 "LeftUpperLeg": (-24.0, 0, 0), "LeftLowerLeg": (6.0, 0, 0),
                 "RightUpperLeg": (22.0, 0, 0), "RightLowerLeg": (26.0, 0, 0),
                 "LeftUpperArm": (24.0, -3, 0), "RightUpperArm": (-24.0, 3, 0),
                 "LeftLowerArm": (-16.0, 0, 0), "RightLowerArm": (-30.0, 0, 0)},
            8:  {"Hips": (0, 0, 0.0), "Spine": (2.4, 0, 0), "Head": (0, 0, 0),
                 "LeftUpperLeg": (-6.0, 0, 0), "LeftLowerLeg": (2.0, 0, 0),
                 "RightUpperLeg": (6.0, 0, 0), "RightLowerLeg": (46.0, 0, 0),
                 "LeftUpperArm": (10.0, -3, 0), "RightUpperArm": (-10.0, 3, 0),
                 "LeftLowerArm": (-12.0, 0, 0), "RightLowerArm": (-22.0, 0, 0)},
            16: {"Hips": (0, 0, -3.0), "Spine": (2.0, 0, 3.0), "Head": (0, 0, -2.0),
                 "LeftUpperLeg": (22.0, 0, 0), "LeftLowerLeg": (26.0, 0, 0),
                 "RightUpperLeg": (-24.0, 0, 0), "RightLowerLeg": (6.0, 0, 0),
                 "LeftUpperArm": (-24.0, -3, 0), "RightUpperArm": (24.0, 3, 0),
                 "LeftLowerArm": (-30.0, 0, 0), "RightLowerArm": (-16.0, 0, 0)},
            24: {"Hips": (0, 0, 0.0), "Spine": (2.4, 0, 0), "Head": (0, 0, 0),
                 "LeftUpperLeg": (6.0, 0, 0), "LeftLowerLeg": (46.0, 0, 0),
                 "RightUpperLeg": (-6.0, 0, 0), "RightLowerLeg": (2.0, 0, 0),
                 "LeftUpperArm": (-10.0, -3, 0), "RightUpperArm": (10.0, 3, 0),
                 "LeftLowerArm": (-22.0, 0, 0), "RightLowerArm": (-12.0, 0, 0)},
            32: {"Hips": (0, 0, 3.0), "Spine": (2.0, 0, -3.0), "Head": (0, 0, 2.0),
                 "LeftUpperLeg": (-24.0, 0, 0), "LeftLowerLeg": (6.0, 0, 0),
                 "RightUpperLeg": (22.0, 0, 0), "RightLowerLeg": (26.0, 0, 0),
                 "LeftUpperArm": (24.0, -3, 0), "RightUpperArm": (-24.0, 3, 0),
                 "LeftLowerArm": (-16.0, 0, 0), "RightLowerArm": (-30.0, 0, 0)},
        },
    },
    "Run": {
        "loop": True, "length": 16,
        "keys": {
            1:  {"Hips": (0, 0, 3.0), "Spine": (7.0, 0, -3.0), "Head": (-2.0, 0, 1.0),
                 "LeftUpperLeg": (-36.0, 0, 0), "LeftLowerLeg": (18.0, 0, 0),
                 "RightUpperLeg": (34.0, 0, 0), "RightLowerLeg": (48.0, 0, 0),
                 "LeftUpperArm": (34.0, -4, 0), "RightUpperArm": (-34.0, 4, 0),
                 "LeftLowerArm": (-28.0, 0, 0), "RightLowerArm": (-40.0, 0, 0)},
            5:  {"Hips": (0, 0, 0.0), "Spine": (7.5, 0, 0), "Head": (-2.0, 0, 0),
                 "LeftUpperLeg": (-8.0, 0, 0), "LeftLowerLeg": (6.0, 0, 0),
                 "RightUpperLeg": (10.0, 0, 0), "RightLowerLeg": (54.0, 0, 0),
                 "LeftUpperArm": (14.0, -4, 0), "RightUpperArm": (-14.0, 4, 0),
                 "LeftLowerArm": (-24.0, 0, 0), "RightLowerArm": (-34.0, 0, 0)},
            9:  {"Hips": (0, 0, -3.0), "Spine": (7.0, 0, 3.0), "Head": (-2.0, 0, -1.0),
                 "LeftUpperLeg": (34.0, 0, 0), "LeftLowerLeg": (48.0, 0, 0),
                 "RightUpperLeg": (-36.0, 0, 0), "RightLowerLeg": (18.0, 0, 0),
                 "LeftUpperArm": (-34.0, -4, 0), "RightUpperArm": (34.0, 4, 0),
                 "LeftLowerArm": (-40.0, 0, 0), "RightLowerArm": (-28.0, 0, 0)},
            13: {"Hips": (0, 0, 0.0), "Spine": (7.5, 0, 0), "Head": (-2.0, 0, 0),
                 "LeftUpperLeg": (10.0, 0, 0), "LeftLowerLeg": (54.0, 0, 0),
                 "RightUpperLeg": (-8.0, 0, 0), "RightLowerLeg": (6.0, 0, 0),
                 "LeftUpperArm": (-14.0, -4, 0), "RightUpperArm": (14.0, 4, 0),
                 "LeftLowerArm": (-34.0, 0, 0), "RightLowerArm": (-24.0, 0, 0)},
            16: {"Hips": (0, 0, 3.0), "Spine": (7.0, 0, -3.0), "Head": (-2.0, 0, 1.0),
                 "LeftUpperLeg": (-36.0, 0, 0), "LeftLowerLeg": (18.0, 0, 0),
                 "RightUpperLeg": (34.0, 0, 0), "RightLowerLeg": (48.0, 0, 0),
                 "LeftUpperArm": (34.0, -4, 0), "RightUpperArm": (-34.0, 4, 0),
                 "LeftLowerArm": (-28.0, 0, 0), "RightLowerArm": (-40.0, 0, 0)},
        },
    },
    "Turn": {
        "loop": False, "length": 24,
        "keys": {
            1:  {"Hips": (0, 0, 0), "Spine": (0, 0, 0), "Head": (0, 0, 0),
                 "LeftUpperLeg": (0, 0, 0), "RightUpperLeg": (0, 0, 0)},
            8:  {"Hips": (0, 0, 14.0), "Spine": (0, 0, 22.0), "Head": (0, 0, 40.0),
                 "LeftUpperLeg": (0, 6.0, 0), "RightUpperLeg": (0, -6.0, 0),
                 "LeftUpperArm": (4.0, -6.0, 0), "RightUpperArm": (-4.0, 6.0, 0)},
            16: {"Hips": (0, 0, 70.0), "Spine": (0, 0, 82.0), "Head": (0, 0, 96.0),
                 "LeftUpperLeg": (0, 10.0, 0), "RightUpperLeg": (0, -4.0, 0),
                 "LeftUpperArm": (2.0, -10.0, 0), "RightUpperArm": (-2.0, 4.0, 0)},
            24: {"Hips": (0, 0, 88.0), "Spine": (0, 0, 90.0), "Head": (0, 0, 90.0),
                 "LeftUpperLeg": (0, 3.0, 0), "RightUpperLeg": (0, -3.0, 0)},
        },
    },
    # ---- posture --------------------------------------------------------
    "Sitting": {
        "loop": True, "length": 96,
        "keys": {
            1:  {"Hips": (-4.0, 0, 0), "Spine": (5.0, 0, 0), "Chest": (2.0, 0, 0),
                 "LeftUpperLeg": (-88.0, 2.0, 0), "LeftLowerLeg": (84.0, 0, 0),
                 "RightUpperLeg": (-88.0, -2.0, 0), "RightLowerLeg": (84.0, 0, 0),
                 "LeftFoot": (4.0, 0, 0), "RightFoot": (4.0, 0, 0),
                 "LeftUpperArm": (-6.0, -8.0, 0), "RightUpperArm": (-6.0, 8.0, 0),
                 "LeftLowerArm": (-42.0, 0, 0), "RightLowerArm": (-42.0, 0, 0)},
            32: {"Hips": (-4.0, 0, 0), "Spine": (6.4, 0, 1.4), "Chest": (2.6, 0, 1.0),
                 "LeftUpperLeg": (-88.0, 2.2, 0), "LeftLowerLeg": (84.0, 0, 0),
                 "RightUpperLeg": (-88.0, -2.2, 0), "RightLowerLeg": (84.0, 0, 0),
                 "LeftFoot": (4.0, 0, 0), "RightFoot": (4.0, 0, 0),
                 "LeftUpperArm": (-5.0, -8.4, 0), "RightUpperArm": (-7.0, 8.0, 0),
                 "LeftLowerArm": (-44.0, 0, 0), "RightLowerArm": (-40.0, 0, 0)},
            64: {"Hips": (-4.0, 0, 0), "Spine": (5.6, 0, -1.2), "Chest": (2.2, 0, -0.8),
                 "LeftUpperLeg": (-88.0, 1.8, 0), "LeftLowerLeg": (84.0, 0, 0),
                 "RightUpperLeg": (-88.0, -1.8, 0), "RightLowerLeg": (84.0, 0, 0),
                 "LeftFoot": (4.0, 0, 0), "RightFoot": (4.0, 0, 0),
                 "LeftUpperArm": (-7.0, -8.0, 0), "RightUpperArm": (-5.0, 8.4, 0),
                 "LeftLowerArm": (-40.0, 0, 0), "RightLowerArm": (-44.0, 0, 0)},
            96: {"Hips": (-4.0, 0, 0), "Spine": (5.0, 0, 0), "Chest": (2.0, 0, 0),
                 "LeftUpperLeg": (-88.0, 2.0, 0), "LeftLowerLeg": (84.0, 0, 0),
                 "RightUpperLeg": (-88.0, -2.0, 0), "RightLowerLeg": (84.0, 0, 0),
                 "LeftFoot": (4.0, 0, 0), "RightFoot": (4.0, 0, 0),
                 "LeftUpperArm": (-6.0, -8.0, 0), "RightUpperArm": (-6.0, 8.0, 0),
                 "LeftLowerArm": (-42.0, 0, 0), "RightLowerArm": (-42.0, 0, 0)},
        },
    },
    # Seated → standing. Not a loop; the mesh returns to the Idle stance.
    "Stand_Up": {
        "loop": False, "length": 36,
        "keys": {
            1:  {"Hips": (-4.0, 0, 0), "Spine": (9.0, 0, 0),
                 "LeftUpperLeg": (-88.0, 2.0, 0), "LeftLowerLeg": (84.0, 0, 0),
                 "RightUpperLeg": (-88.0, -2.0, 0), "RightLowerLeg": (84.0, 0, 0),
                 "LeftUpperArm": (-8.0, -6.0, 0), "RightUpperArm": (-8.0, 6.0, 0),
                 "LeftLowerArm": (-40.0, 0, 0), "RightLowerArm": (-40.0, 0, 0)},
            14: {"Hips": (0, 0, 0), "Spine": (16.0, 0, 0), "Chest": (5.0, 0, 0),
                 "LeftUpperLeg": (-58.0, 3.0, 0), "LeftLowerLeg": (48.0, 0, 0),
                 "RightUpperLeg": (-58.0, -3.0, 0), "RightLowerLeg": (48.0, 0, 0),
                 "LeftUpperArm": (-14.0, -8.0, 0), "RightUpperArm": (-14.0, 8.0, 0),
                 "LeftLowerArm": (-24.0, 0, 0), "RightLowerArm": (-24.0, 0, 0)},
            26: {"Hips": (0, 0, 0), "Spine": (4.0, 0, 0),
                 "LeftUpperLeg": (-12.0, 2.0, 0), "LeftLowerLeg": (10.0, 0, 0),
                 "RightUpperLeg": (-12.0, -2.0, 0), "RightLowerLeg": (10.0, 0, 0),
                 "LeftUpperArm": (-4.0, -4.0, 0), "RightUpperArm": (-4.0, 4.0, 0),
                 "LeftLowerArm": (-10.0, 0, 0), "RightLowerArm": (-10.0, 0, 0)},
            36: {"Spine": (0.6, 0, 0), "LeftUpperArm": (0, -3.0, 0),
                 "RightUpperArm": (0, 3.0, 0), "LeftLowerArm": (-6.0, 0, 0),
                 "RightLowerArm": (-6.0, 0, 0)},
        },
    },
    "Bend_Down": {
        "loop": False, "length": 60,
        "keys": {
            1:  {},
            22: {"Spine": (44.0, 0, 0), "Chest": (16.0, 0, 0), "Head": (-22.0, 0, 0),
                 "LeftUpperLeg": (-16.0, 0, 0), "LeftLowerLeg": (22.0, 0, 0),
                 "RightUpperLeg": (-16.0, 0, 0), "RightLowerLeg": (22.0, 0, 0),
                 "LeftUpperArm": (-16.0, -4.0, 0), "RightUpperArm": (-16.0, 4.0, 0),
                 "LeftLowerArm": (-10.0, 0, 0), "RightLowerArm": (-10.0, 0, 0)},
            42: {"Spine": (44.0, 0, 0), "Chest": (16.0, 0, 0), "Head": (-22.0, 0, 0),
                 "LeftUpperLeg": (-16.0, 0, 0), "LeftLowerLeg": (22.0, 0, 0),
                 "RightUpperLeg": (-16.0, 0, 0), "RightLowerLeg": (22.0, 0, 0),
                 "LeftUpperArm": (-18.0, -4.0, 0), "RightUpperArm": (-18.0, 4.0, 0),
                 "LeftLowerArm": (-12.0, 0, 0), "RightLowerArm": (-12.0, 0, 0)},
            60: {},
        },
    },
    # ---- social ---------------------------------------------------------
    "Greeting": {
        "loop": False, "length": 48,
        "keys": {
            1:  {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
            10: {"RightUpperArm": (-52.0, 22.0, 0), "RightLowerArm": (-68.0, 0, 0),
                 "RightHand": (0, 0, -14.0), "Spine": (0, 0, -3.0),
                 "Head": (0, -6.0, 0), "Chest": (1.0, 0, -2.0)},
            18: {"RightUpperArm": (-56.0, 28.0, 0), "RightLowerArm": (-74.0, 0, 0),
                 "RightHand": (0, 0, 16.0), "Head": (0, -8.0, 0)},
            26: {"RightUpperArm": (-54.0, 24.0, 0), "RightLowerArm": (-70.0, 0, 0),
                 "RightHand": (0, 0, -16.0), "Head": (0, -6.0, 0)},
            34: {"RightUpperArm": (-40.0, 18.0, 0), "RightLowerArm": (-50.0, 0, 0),
                 "RightHand": (0, 0, 0), "Head": (0, -2.0, 0)},
            48: {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
        },
    },
    "Talking": {
        "loop": True, "length": 72,
        "keys": {
            1:  {"Chest": (1.0, 0, 0), "Head": (-1.0, 1.0, 0),
                 "LeftUpperArm": (-4.0, -6.0, 0), "RightUpperArm": (-4.0, 6.0, 0),
                 "LeftLowerArm": (-26.0, 0, 0), "RightLowerArm": (-26.0, 0, 0)},
            18: {"Chest": (2.0, 0, 2.0), "Head": (-2.0, 4.0, -3.0),
                 "LeftUpperArm": (-10.0, -8.0, 0), "RightUpperArm": (-2.0, 6.0, 0),
                 "LeftLowerArm": (-34.0, 0, 0), "RightLowerArm": (-24.0, 0, 0),
                 "LeftHand": (0, 0, 12.0)},
            36: {"Chest": (0.6, 0, -1.0), "Head": (0.5, -3.0, 2.0),
                 "LeftUpperArm": (-2.0, -6.0, 0), "RightUpperArm": (-12.0, 9.0, 0),
                 "LeftLowerArm": (-22.0, 0, 0), "RightLowerArm": (-38.0, 0, 0),
                 "RightHand": (0, 0, -14.0)},
            54: {"Chest": (1.8, 0, 1.4), "Head": (-1.5, 2.0, -1.0),
                 "LeftUpperArm": (-7.0, -7.0, 0), "RightUpperArm": (-7.0, 7.0, 0),
                 "LeftLowerArm": (-30.0, 0, 0), "RightLowerArm": (-30.0, 0, 0)},
            72: {"Chest": (1.0, 0, 0), "Head": (-1.0, 1.0, 0),
                 "LeftUpperArm": (-4.0, -6.0, 0), "RightUpperArm": (-4.0, 6.0, 0),
                 "LeftLowerArm": (-26.0, 0, 0), "RightLowerArm": (-26.0, 0, 0)},
        },
    },
    "Listening": {
        "loop": True, "length": 96,
        "keys": {
            1:  {"Spine": (0, 0, 0), "Chest": (2.0, 0, 0), "Head": (4.0, 0, 0),
                 "Neck": (2.0, 0, 0),
                 "LeftUpperArm": (-2.0, -9.0, 0), "RightUpperArm": (-2.0, 9.0, 0),
                 "LeftLowerArm": (-30.0, 0, 0), "RightLowerArm": (-30.0, 0, 0)},
            30: {"Spine": (0, 0, 0), "Chest": (2.6, 0, 0), "Head": (5.5, 3.0, -2.0),
                 "Neck": (2.4, 0, 0),
                 "LeftUpperArm": (-3.0, -9.4, 0), "RightUpperArm": (-1.0, 9.0, 0),
                 "LeftLowerArm": (-32.0, 0, 0), "RightLowerArm": (-29.0, 0, 0)},
            62: {"Spine": (0, 0, 0), "Chest": (1.6, 0, 0), "Head": (3.0, -2.0, 1.0),
                 "Neck": (1.6, 0, 0),
                 "LeftUpperArm": (-1.0, -9.0, 0), "RightUpperArm": (-3.0, 9.4, 0),
                 "LeftLowerArm": (-29.0, 0, 0), "RightLowerArm": (-32.0, 0, 0)},
            96: {"Spine": (0, 0, 0), "Chest": (2.0, 0, 0), "Head": (4.0, 0, 0),
                 "Neck": (2.0, 0, 0),
                 "LeftUpperArm": (-2.0, -9.0, 0), "RightUpperArm": (-2.0, 9.0, 0),
                 "LeftLowerArm": (-30.0, 0, 0), "RightLowerArm": (-30.0, 0, 0)},
        },
    },
    # ---- manual work ----------------------------------------------------
    "Point": {
        "loop": False, "length": 40,
        "keys": {
            1:  {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
            10: {"RightUpperArm": (-64.0, 10.0, 0), "RightLowerArm": (-6.0, 0, 0),
                 "RightHand": (0, 0, 0), "Chest": (0, 0, -4.0), "Head": (0, -8.0, 0)},
            22: {"RightUpperArm": (-66.0, 12.0, 0), "RightLowerArm": (-4.0, 0, 0),
                 "Chest": (0, 0, -5.0), "Head": (0, -9.0, 0)},
            30: {"RightUpperArm": (-50.0, 8.0, 0), "RightLowerArm": (-8.0, 0, 0),
                 "Chest": (0, 0, -3.0), "Head": (0, -5.0, 0)},
            40: {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
        },
    },
    "Hand_Over": {
        "loop": False, "length": 44,
        "keys": {
            1:  {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
            12: {"RightUpperArm": (-30.0, 6.0, 0), "RightLowerArm": (-64.0, 0, 0),
                 "RightHand": (18.0, 0, 0), "Spine": (2.0, 0, -3.0),
                 "Chest": (0.5, 0, -2.0), "Head": (-3.0, -4.0, 0)},
            24: {"RightUpperArm": (-48.0, 8.0, 0), "RightLowerArm": (-44.0, 0, 0),
                 "RightHand": (10.0, 0, 0), "Spine": (4.0, 0, -5.0),
                 "Chest": (1.0, 0, -3.0), "Head": (-5.0, -6.0, 0)},
            34: {"RightUpperArm": (-24.0, 5.0, 0), "RightLowerArm": (-30.0, 0, 0),
                 "RightHand": (0, 0, 0), "Spine": (2.0, 0, -2.0), "Head": (-2.0, -3.0, 0)},
            44: {"RightUpperArm": (0, 3.0, 0), "RightLowerArm": (-6.0, 0, 0)},
        },
    },
    "Receive": {
        "loop": False, "length": 44,
        "keys": {
            1:  {"LeftUpperArm": (0, -3.0, 0), "LeftLowerArm": (-6.0, 0, 0)},
            12: {"LeftUpperArm": (-34.0, -8.0, 0), "LeftLowerArm": (-58.0, 0, 0),
                 "LeftHand": (16.0, 0, 0), "Spine": (4.0, 0, 2.0),
                 "Chest": (1.0, 0, 2.0), "Head": (-6.0, 4.0, 0)},
            22: {"LeftUpperArm": (-36.0, -9.0, 0), "LeftLowerArm": (-62.0, 0, 0),
                 "LeftHand": (18.0, 0, 0), "Spine": (4.5, 0, 2.0),
                 "Chest": (1.0, 0, 2.0), "Head": (-7.0, 4.0, 0)},
            34: {"LeftUpperArm": (-14.0, -6.0, 0), "LeftLowerArm": (-24.0, 0, 0),
                 "LeftHand": (6.0, 0, 0), "Spine": (1.0, 0, 0), "Head": (-2.0, 2.0, 0)},
            44: {"LeftUpperArm": (0, -3.0, 0), "LeftLowerArm": (-6.0, 0, 0)},
        },
    },
    "Examine": {
        "loop": True, "length": 84,
        "keys": {
            1:  {"LeftUpperArm": (-40.0, -10.0, 0), "LeftLowerArm": (-70.0, 0, 0),
                 "LeftHand": (-14.0, 0, 0), "Spine": (6.0, 0, 2.0),
                 "Chest": (3.0, 0, 1.0), "Neck": (6.0, 0, 0), "Head": (10.0, 0, 0)},
            28: {"LeftUpperArm": (-44.0, -11.0, 0), "LeftLowerArm": (-74.0, 0, 0),
                 "LeftHand": (-4.0, 0, 8.0), "Spine": (6.6, 0, 2.4),
                 "Chest": (3.4, 0, 1.4), "Neck": (7.0, 2.0, 0), "Head": (12.0, 3.0, -2.0)},
            56: {"LeftUpperArm": (-38.0, -9.0, 0), "LeftLowerArm": (-66.0, 0, 0),
                 "LeftHand": (-10.0, 0, -6.0), "Spine": (5.4, 0, 1.6),
                 "Chest": (2.6, 0, 0.6), "Neck": (6.0, -1.5, 0), "Head": (9.0, -2.0, 1.5)},
            84: {"LeftUpperArm": (-40.0, -10.0, 0), "LeftLowerArm": (-70.0, 0, 0),
                 "LeftHand": (-14.0, 0, 0), "Spine": (6.0, 0, 2.0),
                 "Chest": (3.0, 0, 1.0), "Neck": (6.0, 0, 0), "Head": (10.0, 0, 0)},
        },
    },
}

#: Clips that keep the feet on the floor at rest height; used by the validator to
#: assert that no clip lifts the character off the ground by more than a foot.
GROUNDED_CLIPS = ("Idle", "Idle_Weight", "Talking", "Listening", "Examine",
                  "Greeting", "Point", "Hand_Over", "Receive")


def sample(clip: str, frame: int) -> dict:
    """Linearly interpolate the pose at an arbitrary frame (for previews/tests)."""
    keys = CLIPS[clip]["keys"]
    frames = sorted(keys)
    if frame <= frames[0]:
        return dict(keys[frames[0]])
    if frame >= frames[-1]:
        return dict(keys[frames[-1]])
    for a, b in zip(frames, frames[1:]):
        if a <= frame <= b:
            t = (frame - a) / (b - a)
            out = {}
            for bone in set(keys[a]) | set(keys[b]):
                va = keys[a].get(bone, (0.0, 0.0, 0.0))
                vb = keys[b].get(bone, (0.0, 0.0, 0.0))
                out[bone] = tuple(va[i] + (vb[i] - va[i]) * t for i in range(3))
            return out
    return {}
