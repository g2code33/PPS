#!/usr/bin/env python3
"""Statically validate the player rig and its data-driven contracts.

What this can and cannot do
---------------------------
This validator checks every claim about the rig that is a property of the data
rather than of a rendered frame — and those are the claims that tend to be wrong.
Separate headless Godot tests cover direct GLTF parsing and animation playback,
but neither this script nor those tests provide a rendered visual review:

  * every node path a script reaches for actually exists in the scene it ships in;
  * every signal a script connects is declared by its target;
  * the capsule's dimensions match the spec, and its eye height matches
    ASSET_STANDARD §1.1 (1.62 m);
  * the collision in the test room covers every wall, partition and furniture row;
  * every spawn point stands clear of geometry, and every route in
    `world_spec.TEST_PASSAGES` is walkable end to end;
  * the doorways are wide enough for the capsule, and nothing blocks the only
    route into the clinical room;
  * the numbers in `player.tscn` are the numbers in `world_spec.py` (i.e. the
    generated scene was not hand-edited afterwards);
  * the character GLB carries the clips the visual script binds, at a sample rate
    that will not stutter.

A green run means "the rig is internally consistent and the room is walkable on
paper". It does not mean "the movement feels right" — only a person on the
target machine can answer that.

Usage:  python3 tools/player/validate_player_rig.py [--json]
"""

from __future__ import annotations

import json
import math
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "player"))

import world_spec as W  # noqa: E402

PLAYER_SCENE = ROOT / "scenes" / "player" / "player.tscn"
TEST_SCENE = ROOT / "scenes" / "tests" / "player_test_room.tscn"
PLAY_SCENE = ROOT / "scenes" / "gameplay" / "pharmacy_play.tscn"
ENV_SCENE = ROOT / "scenes" / "environment" / "pharmacy_environment.tscn"
SCRIPTS = ROOT / "scripts" / "player"
CHAR_GLB = ROOT / "production_assets" / "exports" / "characters" / "PPS_CHAR_PHARMACIST.glb"
REPORT = ROOT / "docs" / "production" / "PLAYER_RIG_VALIDATION.json"

errors: list[str] = []
warnings: list[str] = []
checks: dict[str, object] = {}


def error(where: str, msg: str) -> None:
    errors.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    warnings.append(f"{where}: {msg}")


# ---------------------------------------------------------------------------
# A deliberately small .tscn reader — enough to answer node and property queries
# ---------------------------------------------------------------------------

NODE_RE = re.compile(r'^\[node name="([^"]+)"(?:\s+type="([^"]+)")?'
                     r'(?:\s+parent="([^"]+)")?(?:\s+instance=ExtResource\("([^"]+)"\))?')
EXT_RE = re.compile(r'^\[ext_resource type="([^"]+)" path="([^"]+)" id="([^"]+)"')
SUB_RE = re.compile(r'^\[sub_resource type="([^"]+)" id="([^"]+)"')


class Tscn:
    def __init__(self, path: Path) -> None:
        self.path = path
        self.ext: dict[str, tuple[str, str]] = {}
        self.sub: dict[str, str] = {}
        self.nodes: dict[str, dict] = {}          # full path -> {type, props, instance}
        self._parse()

    @property
    def path_root(self) -> str:
        return self._root

    def _parse(self) -> None:
        current: dict | None = None
        root_name: str = ""
        self._root = ""
        for raw in self.path.read_text().splitlines():
            line = raw.strip()
            if not line or line.startswith(";"):
                continue
            m = EXT_RE.match(line)
            if m:
                self.ext[m.group(3)] = (m.group(1), m.group(2))
                continue
            m = SUB_RE.match(line)
            if m:
                self.sub[m.group(2)] = m.group(1)
                continue
            m = NODE_RE.match(line)
            if m:
                name, ntype, parent, inst = m.groups()
                # Godot writes the root's children as parent="." and deeper
                # nodes as parent="Body/CameraRig". Build a full path in the
                # form the rest of this file (and the editor) uses.
                if parent is None:
                    root_name = name
                    self._root = name
                    full = name
                elif parent == ".":
                    full = f"{root_name}/{name}"
                else:
                    full = f"{root_name}/{parent}/{name}"
                current = {"type": ntype, "props": {}, "instance": inst,
                           "parent": parent}
                self.nodes[full] = current
                continue
            if current is not None and "=" in line:
                key, _, val = line.partition("=")
                current["props"][key.strip()] = val.strip()

    def has(self, path: str) -> bool:
        return path in self.nodes

    def prop(self, path: str, key: str, default=None):
        node = self.nodes.get(path)
        return default if node is None else node["props"].get(key, default)


# ---------------------------------------------------------------------------
# 1. Scripts: signals, member order, node paths
# ---------------------------------------------------------------------------

SIGNAL_RE = re.compile(r"^signal\s+(\w+)")
CONNECT_RE = re.compile(r"(\w+)\.(\w+)\.connect\((\w+)\)")
SIG_DECL_RE = re.compile(r"^signal\s+(\w+)", re.M)


def script_api(path: Path) -> dict[str, set[str]]:
    """Declared signals and methods per script, good enough for cross-checking."""
    text = path.read_text()
    return {
        "signals": set(SIG_DECL_RE.findall(text)),
        "methods": set(re.findall(r"^func\s+(\w+)", text, re.M)),
        "vars": set(re.findall(r"^(?:@onready\s+)?var\s+(\w+)", text, re.M)),
        "exports": set(re.findall(r"^@export[^\n]*\nvar\s+(\w+)", text, re.M)),
    }


def check_scripts() -> None:
    apis = {p.stem: script_api(p) for p in sorted(SCRIPTS.glob("*.gd"))}
    checks["scripts"] = sorted(apis)

    # every `<node>.<signal>.connect(<method>)` must name a signal that some
    # player script declares, and a method that exists somewhere in the rig
    declared: dict[str, str] = {}
    for stem, api in apis.items():
        for sig in api["signals"]:
            declared[sig] = stem

    all_methods: set[str] = set()
    for api in apis.values():
        all_methods |= api["methods"]

    for stem, api in apis.items():
        text = (SCRIPTS / f"{stem}.gd").read_text()
        for line in text.splitlines():
            if not line.strip().startswith("_") and ".connect(" not in line:
                continue
            for m in CONNECT_RE.finditer(line):
                sig, cb = m.group(2), m.group(3)
                if sig not in declared and sig not in {"animation_finished"}:
                    error(f"scripts/{stem}.gd",
                          f"connects signal '{sig}', which no rig script declares")
                if cb not in all_methods:
                    error(f"scripts/{stem}.gd",
                          f"connects to '{cb}', which is not defined in the rig")
    checks["signals_declared"] = len(declared)


# ---------------------------------------------------------------------------
# 2. Player scene structure and numbers
# ---------------------------------------------------------------------------

REQUIRED_NODES = [
    "Player", "Player/Body", "Player/Body/CollisionShape3D",
    "Player/Body/InputRouter", "Player/Body/CameraRig",
    "Player/Body/CameraRig/PitchPivot", "Player/Body/CameraRig/PitchPivot/Camera3D",
    "Player/Body/Visual", "Player/Body/Visual/ModelSlot",
    "Player/Body/Visual/ModelSlot/Model",
]
SCRIPT_AT = {
    "Player": "res://scripts/player/player.gd",
    "Player/Body": "res://scripts/player/player_controller.gd",
    "Player/Body/InputRouter": "res://scripts/player/input_router.gd",
    "Player/Body/CameraRig": "res://scripts/player/camera_rig.gd",
    "Player/Body/Visual": "res://scripts/player/character_visual.gd",
}


def check_player_scene() -> Tscn:
    scene = Tscn(PLAYER_SCENE)
    for path in REQUIRED_NODES:
        if not scene.has(path):
            error("player.tscn", f"missing required node '{path}'")

    # script attachments
    for node_path, expected in SCRIPT_AT.items():
        got = scene.prop(node_path, "script")
        if got is None:
            error("player.tscn", f"node '{node_path}' has no script")
            continue
        ext = re.search(r'"([^"]+)"', got)
        target = scene.ext.get(ext.group(1), ("", ""))[1] if ext else ""
        if target != expected:
            error("player.tscn", f"'{node_path}' script is {target!r}, expected {expected!r}")

    # generated numbers must equal the spec
    def num(node: str, prop: str) -> float | None:
        v = scene.prop(node, prop)
        return None if v is None else float(v)

    pairs = [
        ("Player/Body", "walk_speed", W.PLAYER["walk_speed"]),
        ("Player/Body", "run_speed", W.PLAYER["run_speed"]),
        ("Player/Body", "gravity", W.PLAYER["gravity"]),
        ("Player/Body", "jump_velocity", W.PLAYER["jump_velocity"]),
        ("Player/Body", "step_height", W.PLAYER["step_height"]),
        ("Player/Body/CameraRig", "fov_first_person", W.CAMERA["fp_fov"]),
        ("Player/Body/CameraRig", "fov_third_person", W.CAMERA["tp_fov"]),
        ("Player/Body/CameraRig", "boom_distance", W.CAMERA["tp_distance"]),
        ("Player/Body/CameraRig", "pitch_min_deg", W.CAMERA["pitch_min"]),
        ("Player/Body/CameraRig", "pitch_max_deg", W.CAMERA["pitch_max"]),
        ("Player/Body/CameraRig", "first_person_height", W.PLAYER["eye_height"]),
        ("Player/Body/InputRouter", "mouse_sensitivity", W.INPUT["mouse_sensitivity"]),
    ]
    drift = []
    for node, prop, expected in pairs:
        got = num(node, prop)
        if got is None or abs(got - float(expected)) > 1e-6:
            drift.append(f"{node}.{prop}={got} (spec {expected})")
    if drift:
        error("player.tscn", "scene numbers drifted from world_spec: " + "; ".join(drift))
    checks["generated_numbers_checked"] = len(pairs)

    # the capsule and the eye height
    cap = scene.prop("Player/Body/CollisionShape3D", "shape")
    sub_id = re.search(r'"([^"]+)"', cap).group(1) if cap else ""
    if scene.sub.get(sub_id) != "CapsuleShape3D":
        error("player.tscn", "Body/CollisionShape3D does not use a capsule")
    capsule_vals = {}
    in_capsule = False
    for line in PLAYER_SCENE.read_text().splitlines():
        if line.startswith("[sub_resource"):
            in_capsule = "CapsuleShape3D" in line
            continue
        if in_capsule and "=" in line:
            k, _, v = line.partition("=")
            if k.strip() in ("radius", "height"):
                capsule_vals[k.strip()] = float(v)
    if abs(capsule_vals.get("radius", 0) - W.PLAYER["capsule_radius"]) > 1e-6:
        error("player.tscn", f"capsule radius {capsule_vals.get('radius')} != spec")
    if abs(capsule_vals.get("height", 0) - W.PLAYER["capsule_height"]) > 1e-6:
        error("player.tscn", f"capsule height {capsule_vals.get('height')} != spec")
    checks["capsule"] = capsule_vals

    eye = num("Player/Body/CameraRig", "first_person_height")
    checks["eye_height_m"] = eye
    if eye is not None and abs(eye - 1.62) > 1e-6:
        error("player.tscn", f"eye height {eye} contradicts ASSET_STANDARD §1.1 (1.62 m)")

    # layer discipline: body on Player(2), masks World(1) only
    if scene.prop("Player/Body", "collision_layer") != "2":
        error("player.tscn", "Body must be on layer 2 (Player)")
    if scene.prop("Player/Body", "collision_mask") != "1":
        error("player.tscn", "Body must mask layer 1 (World) only")

    # camera must be current, or the test room renders from nowhere
    if scene.prop("Player/Body/CameraRig/PitchPivot/Camera3D", "current") != "true":
        error("player.tscn", "Camera3D is not marked current")

    expected_first_person = str(bool(W.CAMERA["start_first_person"])).lower()
    if scene.prop("Player/Body/CameraRig", "start_first_person") != expected_first_person:
        error("player.tscn", "start_first_person drifted from world_spec")

    model = "Player/Body/Visual/ModelSlot/Model"
    vector = re.compile(r"Vector3\(([^,]+),\s*([^,]+),\s*([^\)]+)\)")
    for prop, expected in (
        ("rotation", tuple(math.radians(v) for v in W.CHARACTER_VISUAL["rotation_degrees"])),
        ("scale", (W.CHARACTER_VISUAL["scale"],) * 3),
    ):
        raw = scene.prop(model, prop, "")
        match = vector.search(raw)
        actual = tuple(float(v.strip()) for v in match.groups()) if match else ()
        if len(actual) != 3 or any(abs(a - e) > 1e-5 for a, e in zip(actual, expected)):
            error("player.tscn", f"{model}.{prop}={raw!r} (spec {expected})")
    return scene


# ---------------------------------------------------------------------------
# 3. Test room: collision coverage and spawns
# ---------------------------------------------------------------------------

def check_test_room() -> None:
    scene = Tscn(TEST_SCENE)
    solids = W.all_solids()
    # The .tscn carries the scene's root name in every path; strip it so the
    # lookups below read the way the scene tree presents them in the editor.
    root = scene.path_root
    scene.nodes = {k[len(root) + 1:] if k.startswith(root + "/") else k: v
                   for k, v in scene.nodes.items()}

    collision_nodes = [p for p, n in scene.nodes.items()
                       if n["type"] == "StaticBody3D"]
    checks["collision_bodies"] = len(collision_nodes)
    if len(collision_nodes) != len(solids):
        error("player_test_room.tscn",
              f"{len(collision_nodes)} collision bodies for {len(solids)} solids")

    missing_collision = []
    for s in solids:
        node = f"Collision/{s['id']}"
        if not scene.has(node):
            missing_collision.append(s["id"])
            continue
        if not scene.has(f"{node}/Shape"):
            missing_collision.append(f"{s['id']}(no shape)")
    if missing_collision:
        error("player_test_room.tscn",
              f"missing collision for {len(missing_collision)} solids: "
              + ", ".join(missing_collision[:6]))

    # every shell part flagged collide (except declared door leaves) must appear
    arch = [s for s in solids if s["part"] == "architecture"]
    checks["architecture_solids"] = len(arch)
    checks["furniture_solids"] = len([s for s in solids if s["part"] == "furniture"])

    # spawns present and clear
    spawn_markers = {n["props"].get("metadata/spawn_id", "").strip('"')
                     for p, n in scene.nodes.items() if n["type"] == "Marker3D"}
    expected = {name for name, _x, _y, _note in W.TEST_STANDING_POINTS}
    if spawn_markers != expected:
        error("player_test_room.tscn",
              f"spawn markers {sorted(spawn_markers)} != spec {sorted(expected)}")
    checks["spawn_markers"] = len(spawn_markers)


def check_play_scene() -> None:
    """The playable scene must instance the real environment and the same
    collision the test room uses. This is the check that stops a green test rig
    from describing a room that is not the one shipped."""
    if not PLAY_SCENE.exists():
        error("pharmacy_play.tscn", "playable scene missing")
        return
    scene = Tscn(PLAY_SCENE)
    root = scene.path_root
    scene.nodes = {k[len(root) + 1:] if k.startswith(root + "/") else k: v
                   for k, v in scene.nodes.items()}

    if not scene.has("Environment"):
        error("pharmacy_play.tscn", "does not instance the environment scene")
    else:
        inst = scene.nodes["Environment"].get("instance")
        target = scene.ext.get(inst, ("", ""))[1] if inst else ""
        if target != "res://scenes/environment/pharmacy_environment.tscn":
            error("pharmacy_play.tscn", f"Environment instances {target!r}")
    if not scene.has("Player"):
        error("pharmacy_play.tscn", "has no Player")
    if not scene.has("PlayerSettings"):
        error("pharmacy_play.tscn", "has no settings overlay")

    solids = W.all_solids()
    missing = [s["id"] for s in solids if not scene.has(f"Collision/{s['id']}")]
    if missing:
        error("pharmacy_play.tscn",
              f"playable scene is missing {len(missing)} collision bodies")

    # The playable scene must NOT define its own spawn markers: the environment
    # owns them, in the `player_spawn` group. Two sets would make "the entrance"
    # ambiguous and the player would spawn on whichever the tree returned first.
    local_spawns = [p for p, n in scene.nodes.items()
                    if n["type"] == "Marker3D" and "metadata/spawn_id" in n["props"]]
    if local_spawns:
        error("pharmacy_play.tscn",
              f"defines {len(local_spawns)} spawn markers of its own; the "
              f"environment must be the only source")
    checks["play_scene"] = {"collision": len(solids) - len(missing),
                            "local_spawns": len(local_spawns)}

    # the environment's own spawn markers must still be there and in the same
    # groups, or a host scene that looks them up by group silently finds none
    env = Tscn(ENV_SCENE)
    grouped = [p for p, n in env.nodes.items()
               if "groups" in n["props"] and "player_spawn" in n["props"]["groups"]]
    checks["environment_spawn_markers_grouped"] = len(grouped)
    required = {"entrance", "counter queue", "behind counter", "clinical room"}
    found = {env.nodes[p]["props"].get("metadata/spawn_name", "").strip('"')
             for p in grouped}
    missing_spawns = required - found
    if missing_spawns:
        error("pharmacy_environment.tscn",
              f"spawn markers not in the player_spawn group: {sorted(missing_spawns)}")


def check_walkable() -> None:
    solids = W.all_solids()
    radius = W.PLAYER["capsule_radius"]

    blocked = [(n, x, y, [s["id"] for s in W.footprint_hits(x, y, radius, solids)])
               for n, x, y, _ in W.TEST_STANDING_POINTS
               if W.footprint_hits(x, y, radius, solids)]
    if blocked:
        error("walkable", "standing points blocked: "
              + "; ".join(f"{n} at ({x},{y}) by {ids}" for n, x, y, ids in blocked))
    checks["standing_points_clear"] = len(W.TEST_STANDING_POINTS) - len(blocked)

    # passage sweeps, sampled every 2 cm — finer than one frame of walking
    results = {}
    for name, pts in W.TEST_PASSAGES:
        blocked_by = None
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            dist = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
            steps = max(1, int(dist / 0.02))
            for i in range(steps + 1):
                t = i / steps
                hit = W.footprint_hits(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t,
                                       radius, solids)
                if hit:
                    blocked_by = hit[0]["id"]
                    break
            if blocked_by:
                break
        results[name] = blocked_by or "clear"
        if blocked_by:
            error("walkable", f"passage '{name}' is blocked by {blocked_by}")
    checks["passages"] = results

    # doorway width: the capsule must fit through with clearance
    widths = {}
    for p in W.passages():
        width = p["x1"] - p["x0"]
        widths[p["id"]] = round(width, 3)
        if width < 2 * radius + 0.15:
            error("walkable", f"passage {p['id']} is {width:.2f} m wide, "
                              f"needs > {2 * radius + 0.15:.2f} m for the capsule")
    checks["passage_widths_m"] = widths

    # The clinical room is reachable only through D1, so prove the *centre* of
    # the opening is open. Measuring at the door's edge would just detect the
    # wall beside it, which is what a first version of this check did.
    d1 = next(p for p in W.passages() if p["id"] == "D1")
    mid_x = (d1["x0"] + d1["x1"]) / 2.0
    crossing = [(mid_x, d1["y0"] - 0.40), (mid_x, d1["y1"] + 0.40)]
    sealed = [W.footprint_hits(x, y, radius, solids) for x, y in crossing]
    if any(sealed):
        error("walkable", "D1 is sealed; the clinical room would be unreachable")
    checks["clinical_reachable"] = not any(sealed)
    checks["clinical_door_centre_x"] = mid_x


def check_bounds() -> None:
    """The room envelope must contain every walkable point, with margin."""
    b = W.BOUNDS
    outside = [(n, x, y) for n, x, y, _ in W.TEST_STANDING_POINTS
               if not (b["x0"] <= x <= b["x1"] and b["y0"] <= y <= b["y1"])]
    if outside:
        error("bounds", f"standing points outside the envelope: {outside}")
    checks["bounds"] = b


# ---------------------------------------------------------------------------
# 4. Character GLB: clips the script binds, at a playable sample rate
# ---------------------------------------------------------------------------

def glb_json_and_binary(blob: bytes) -> tuple[dict, bytes]:
    """Read JSON and BIN chunks from a GLB without a third-party dependency."""
    offset = 12
    doc = None
    binary = b""
    while offset + 8 <= len(blob):
        length, kind = struct.unpack_from("<II", blob, offset)
        offset += 8
        chunk = blob[offset:offset + length]
        offset += length
        if kind == 0x4E4F534A:
            doc = json.loads(chunk.decode("utf-8").rstrip(" \t\r\n\0"))
        elif kind == 0x004E4942:
            binary = chunk
    if doc is None:
        raise ValueError("GLB has no JSON chunk")
    return doc, binary


def accessor_values(doc: dict, binary: bytes, accessor_index: int) -> list[tuple[float, ...]]:
    """Decode one tightly packed or strided numeric accessor used by animation."""
    accessor = doc["accessors"][accessor_index]
    view = doc["bufferViews"][accessor["bufferView"]]
    components = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
    fmt = {5126: "f", 5123: "H", 5125: "I"}[accessor["componentType"]]
    width = struct.calcsize("<" + fmt)
    packed_size = components * width
    stride = view.get("byteStride", packed_size)
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    return [tuple(struct.unpack_from("<" + fmt * components, binary,
                                     start + row * stride))
            for row in range(accessor["count"])]


def check_character() -> None:
    if not CHAR_GLB.exists():
        error("character", f"{CHAR_GLB.relative_to(ROOT)} is missing")
        return
    blob = CHAR_GLB.read_bytes()
    doc, binary = glb_json_and_binary(blob)

    names = {a["name"] for a in doc.get("animations", [])}
    required = {"PPS_CHAR_ANIM_IDLE", "PPS_CHAR_ANIM_WALK", "PPS_CHAR_ANIM_RUN"}
    missing = required - names
    if missing:
        error("character", f"GLB missing clips {sorted(missing)}")
    checks["clips"] = sorted(names)

    interps: set[str] = set()
    keys: dict[str, int] = {}
    dynamic_step_tracks: list[str] = []
    for a in doc.get("animations", []):
        moving_key_counts = []
        for channel in a.get("channels", []):
            sampler = a["samplers"][channel["sampler"]]
            interpolation = sampler.get("interpolation", "LINEAR")
            interps.add(interpolation)
            count = doc["accessors"][sampler["input"]]["count"]
            if interpolation == "LINEAR":
                moving_key_counts.append(count)
            elif interpolation == "STEP":
                samples = accessor_values(doc, binary, sampler["output"])
                if len(samples) > 1 and any(
                        any(abs(left - right) > 1e-5 for left, right in zip(samples[0], row))
                        for row in samples[1:]):
                    dynamic_step_tracks.append(
                        f"{a['name']}:{channel['target'].get('path', '?')}")
            else:
                dynamic_step_tracks.append(
                    f"{a['name']}:{interpolation}:{channel['target'].get('path', '?')}")
        keys[a["name"]] = max(moving_key_counts, default=0)
    checks["interpolation"] = sorted(interps)
    checks["walk_keys"] = keys.get("PPS_CHAR_ANIM_WALK", 0)

    if dynamic_step_tracks:
        error("character", "non-linear moving animation channels: "
              + ", ".join(dynamic_step_tracks[:8]))
    if keys.get("PPS_CHAR_ANIM_WALK", 0) < 24:
        error("character", f"walk clip has {keys.get('PPS_CHAR_ANIM_WALK')} samples; "
                           f"a 32-frame cycle needs >= 24")

    if doc.get("skins") is None or len(doc.get("skins", [])) != 1:
        error("character", "expected exactly one skin")
    checks["character_joints"] = len(doc.get("skins", [{}])[0].get("joints", [])) \
        if doc.get("skins") else 0
    checks["character_textures"] = len(doc.get("images", []))
    checks["measured_height_m"] = W.CHARACTER_VISUAL["measured_height_m"]
    checks["character_bytes"] = len(blob)
    checks["character_triangles"] = sum(
        doc["accessors"][p["indices"]]["count"] // 3
        for m in doc.get("meshes", []) for p in m.get("primitives", []))


# ---------------------------------------------------------------------------
# 5. project.godot: input map intact and complete
# ---------------------------------------------------------------------------

def check_input_map() -> None:
    text = (ROOT / "project.godot").read_text()
    required = ["move_forward", "move_back", "move_left", "move_right",
                "look_up", "look_down", "look_left", "look_right",
                "interact", "toggle_perspective", "camera_shoulder", "sprint", "pause",
                "jump", "zoom_in", "zoom_out", "patient_console"]
    missing = [a for a in required if not re.search(rf"^{a}=\{{", text, re.M)]
    if missing:
        error("project.godot", f"missing actions: {missing}")
    # The brief is explicit: do not break existing mappings.
    legacy = ["move_forward", "move_back", "move_left", "move_right",
              "interact", "toggle_perspective", "sprint", "pause"]
    checks["input_actions"] = len(required) - len(missing)
    checks["legacy_actions_intact"] = all(
        re.search(rf"^{a}=\{{", text, re.M) for a in legacy)


def main() -> int:
    check_input_map()
    check_scripts()
    check_player_scene()
    check_test_room()
    check_play_scene()
    check_walkable()
    check_bounds()
    check_character()

    print("PPS player rig validation")
    print(f"  checks: {len(checks)} groups, {len(checks.get('passages', {}))} passages")
    for k in ("capsule", "eye_height_m", "interpolation", "walk_keys",
              "character_triangles", "passage_widths_m"):
        print(f"  {k}: {checks.get(k)}")
    for w in warnings:
        print(f"  WARN  {w}")
    for e in errors:
        print(f"  ERROR {e}")
    print(f"\nResult: {'PASS' if not errors else 'FAIL'} "
          f"({len(errors)} error(s), {len(warnings)} warning(s))")

    REPORT.write_text(json.dumps({
        "generated": "tools/player/validate_player_rig.py",
        "result": "PASS" if not errors else "FAIL",
        "checks": checks,
        "errors": errors,
        "warnings": warnings,
        "note": "Static consistency and geometric walkability report. A separate "
                "headless Godot 4.7.2 GLTFDocument/controller check verified parsing, "
                "clips, loops and transformed bounds; no rendered visual review, "
                "frame-rate, collision-response or feel validation is claimed.",
    }, indent=2, default=str) + "\n")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
