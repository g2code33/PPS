#!/usr/bin/env python3
"""Validate the interaction system without the engine.

What this proves, and what it cannot
------------------------------------
No Godot binary is reachable here, so this cannot prove a door swings. What it
*can* prove is the entire class of failure this system is most likely to have:
wiring that looks right and resolves to nothing. Specifically:

  1. every layout row's script exists and `extends` the Interactable base;
  2. every property a row sets is actually declared by that script's `@export`
     (an unknown property in Godot is a silent no-op — the fridge door would
     simply never open, with no error anywhere);
  3. every `instance` names a node the shipped GLBs actually contain, and every
     `part` does too (a part that does not exist is a door that reports itself
     open while standing still);
  4. the play scene carries one anchor per row, and the anchors carry the values
     the table says, so a hand-edit of the generated scene is caught;
  5. the player scene has the sensor/system/carry-anchor chain the scripts reach
     for, and the sensor's detection layer matches the probe layer the director
     creates (a mismatch means no object is ever detected, and everything else
     still passes);
  6. no `interact` input reaches more than one consumer — the double-activation
     bug;
  7. every category the brief requires is covered by a real, resolvable object.

Item 5 is the one worth naming: a detection layer of 3/bit-4 on one side and 8 on
the other is invisible until someone walks up to a fridge and nothing happens.
That is exactly the failure a static check should catch.

Usage: python3 tools/interaction/validate_interaction.py [--json]
"""

from __future__ import annotations

import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "environment"))
sys.path.insert(0, str(ROOT / "tools" / "player"))

import interaction_layout as IL  # noqa: E402

SCRIPTS = ROOT / "scripts" / "interaction"
PLAY_SCENE = ROOT / "scenes" / "gameplay" / "pharmacy_play.tscn"
PLAYER_SCENE = ROOT / "scenes" / "player" / "player.tscn"
GLBS = {
    "furniture": ROOT / "assets" / "environment" / "PPS_ENV_PHARMACY_FURNITURE.glb",
    "static": ROOT / "assets" / "environment" / "PPS_ENV_PHARMACY_STATIC.glb",
    "props": ROOT / "assets" / "environment" / "PPS_ENV_PHARMACY_PROPS.glb",
    "stock": ROOT / "assets" / "environment" / "PPS_ENV_PHARMACY_STOCK.glb",
}
REPORT = ROOT / "docs" / "production" / "INTERACTION_VALIDATION.json"

errors: list[str] = []
warnings: list[str] = []
checks: dict[str, object] = {}


def error(where: str, msg: str) -> None:
    errors.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    warnings.append(f"{where}: {msg}")


# ---------------------------------------------------------------------------
# GDScript reading — enough to answer "what does this class declare"
# ---------------------------------------------------------------------------

EXPORT_RES = [
    re.compile(r'^@export[^\n]*\nvar\s+(\w+)\s*:\s*([\w\[\]\.]+)', re.M),
    re.compile(r'^@export[^\n]*\n@[^\n]*\nvar\s+(\w+)\s*:\s*([\w\[\]\.]+)', re.M),
    re.compile(r'^@export[^\n]*var\s+(\w+)\s*:\s*([\w\[\]\.]+)', re.M),
]


def exported_vars(path: Path) -> dict[str, str]:
    """{name: type} for every @export var a script exposes, inherited included.

    Walking the `extends "res://..."` chain matters: `display_name`,
    `interact_range` and `description` are declared once on Interactable and used
    by every subclass. Reading only the leaf file would report 78 false errors —
    which is exactly what the first version of this checker did.
    """
    out: dict[str, str] = {}
    seen: set[Path] = set()
    cursor: Path | None = path
    while cursor is not None and cursor not in seen:
        seen.add(cursor)
        text = cursor.read_text()
        for rx in EXPORT_RES:
            for m in rx.finditer(text):
                out.setdefault(m.group(1), m.group(2))
        ext = script_extends(cursor)
        if ext.startswith('"res://'):
            cursor = ROOT / ext.strip('"').replace("res://", "")
        else:
            cursor = None
    return out


def script_extends(path: Path) -> str:
    m = re.search(r"^extends\s+(\"[^\"]+\"|\w+)", path.read_text(), re.M)
    return m.group(1) if m else ""


# ---------------------------------------------------------------------------
# 1-2. scripts, inheritance, declared properties
# ---------------------------------------------------------------------------

def check_scripts() -> None:
    base = SCRIPTS / "interactable.gd"
    if not base.exists():
        error("scripts", "interactable.gd is missing")
        return
    subclasses = []
    for script in sorted(SCRIPTS.glob("*.gd")):
        if script.name == "interactable.gd":
            continue
        ext = script_extends(script)
        if ext.startswith('"') and "interactable.gd" in ext:
            subclasses.append(script)
    checks["interactable_subclasses"] = len(subclasses)
    if len(subclasses) < 4:
        error("scripts", f"only {len(subclasses)} Interactable subclasses found; the "
                         "framework needs at least the five object shapes the brief names")

    # The base must not know about any specific object. This is the architectural
    # claim the whole design rests on, so assert it rather than trusting review.
    # Comments are stripped first: the base class may *illustrate* with a fridge
    # in its documentation without depending on one. The check is about code.
    base_code = "\n".join(line.split("#")[0] for line in base.read_text().splitlines()
                          if not line.strip().startswith("#"))
    for forbidden in ("F07", "F23", "fridge", "gondola", "dispenser"):
        if forbidden.lower() in base_code.lower():
            error("interactable.gd", f"base class code references '{forbidden}'; object "
                                     "knowledge belongs in subclasses and the layout table")


def check_properties() -> None:
    reserved = {"id", "script", "instance", "part"}
    checked = 0
    for row in IL.ROWS:
        script_path = ROOT / str(row["script"]).replace("res://", "")
        if not script_path.exists():
            error(str(row["id"]), f"script {row['script']} does not exist")
            continue
        declared = exported_vars(script_path)
        for key in row:
            if key in reserved:
                continue
            if key not in declared:
                error(str(row["id"]),
                      f"sets '{key}' which {script_path.name} does not export "
                      f"(Godot would silently ignore it). Declares: {sorted(declared)}")
            checked += 1
    checks["row_properties_checked"] = checked


# ---------------------------------------------------------------------------
# 3. instances and parts exist in the shipped GLBs
# ---------------------------------------------------------------------------

def glb_node_names(path: Path) -> set[str]:
    data = path.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + json_len])
    return {nd.get("name", "") for nd in doc.get("nodes", [])}


def check_instances() -> None:
    names: set[str] = set()
    for path in GLBS.values():
        if path.exists():
            names |= glb_node_names(path)
    checks["glb_nodes"] = len(names)
    missing = [n for n in IL.instance_names() if n not in names]
    if missing:
        error("layout", f"instances not present in any shipped GLB: {missing}")
    checks["instances_resolved"] = len(IL.instance_names()) - len(missing)

    missing_parts = [(i, p) for i, p in IL.part_names() if p not in names]
    if missing_parts:
        error("layout", f"parts not present in any shipped GLB: {missing_parts}")
    checks["parts_resolved"] = len(IL.part_names()) - len(missing_parts)


# ---------------------------------------------------------------------------
# 4. the play scene carries the anchors
# ---------------------------------------------------------------------------

def scene_text(path: Path) -> str:
    return path.read_text() if path.exists() else ""


def check_play_scene() -> None:
    text = scene_text(PLAY_SCENE)
    if not text:
        error("pharmacy_play.tscn", "missing")
        return
    if "interaction_director.gd" not in text:
        error("pharmacy_play.tscn", "does not instance the InteractionDirector")
    if "interaction_prompt.gd" not in text:
        error("pharmacy_play.tscn", "does not instance the InteractionPrompt")
    missing = [row["id"] for row in IL.ROWS if f'"{row["id"]}"' not in text]
    if missing:
        error("pharmacy_play.tscn", f"{len(missing)} anchor rows are missing from the "
                                    f"generated scene: {missing[:5]}")
    checks["anchors_in_scene"] = len(IL.ROWS) - len(missing)

    # Values must match the table, not merely exist: the scene is generated, and a
    # hand edit that changed a range would otherwise pass unnoticed.
    drift = []
    for row in IL.ROWS:
        block = _anchor_block(text, str(row["id"]))
        if block is None:
            continue
        for key, value in row.items():
            if key in ("id", "script", "instance", "part"):
                continue
            rendered = _gd_literal(value)
            if f'"{key}": {rendered}' not in block:
                drift.append(f"{row['id']}.{key}")
    if drift:
        error("pharmacy_play.tscn", f"anchor values differ from the table: {drift[:6]}")
    checks["anchor_values_verified"] = len(IL.ROWS)


def _anchor_block(text: str, anchor_id: str) -> str | None:
    i = text.find(f'"id": "{anchor_id}"')
    if i < 0:
        return None
    start = text.rfind("\n{\n", 0, i)
    end = text.find("\n}", i)
    if start < 0 or end < 0:
        return None
    return text[start:end]


def _gd_literal(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float):
        return f"{value:g}"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return f'"{value}"'
    if isinstance(value, (list, tuple)):
        return "[" + ", ".join(_gd_literal(v) for v in value) + "]"
    return f'"{value}"'


# ---------------------------------------------------------------------------
# 5. player scene chain and the detection layer
# ---------------------------------------------------------------------------

def node_blocks(text: str) -> dict[str, dict[str, str]]:
    """{path: {prop: value}} for a .tscn, keyed the way the editor shows paths."""
    out: dict[str, dict[str, str]] = {}
    root = ""
    current: dict[str, str] | None = None
    for raw in text.splitlines():
        line = raw.strip()
        m = re.match(r'^\[node name="([^"]+)"(?:\s+type="([^"]+)")?'
                     r'(?:\s+parent="([^"]*)")?', line)
        if m:
            name, _type, parent = m.groups()
            if parent is None:
                root = name
                path = name
            elif parent == ".":
                path = f"{root}/{name}"
            else:
                path = f"{root}/{parent}/{name}"
            current = {}
            out[path] = current
            continue
        if current is not None and "=" in line and not line.startswith("["):
            key, _, val = line.partition("=")
            current[key.strip()] = val.strip()
    return out


def check_player_scene() -> None:
    text = scene_text(PLAYER_SCENE)
    blocks = node_blocks(text)
    for path, why in (
        ("Player/Body/InteractionSystem", "the system node player.gd reaches for"),
        ("Player/Body/InteractionSystem/InteractionSensor", "the sensor node"),
        ("Player/Body/InteractionSystem/CarryAnchor",
         "the node a carried object is parented to"),
        ("Player/Body/InteractionSystem/InteractionSensor/Area3D",
         "the sensor's detection volume"),
    ):
        if path not in blocks:
            error("player.tscn", f"missing {why} ({path})")
    if not blocks:
        return

    director = (SCRIPTS / "interaction_director.gd").read_text()
    probe_m = re.search(r"body\.collision_layer = (\d+)", director)
    area = blocks.get("Player/Body/InteractionSystem/InteractionSensor/Area3D", {})
    sensor_node = blocks.get("Player/Body/InteractionSystem/InteractionSensor", {})
    if probe_m is None:
        error("interaction_director.gd", "no probe collision_layer could be read")
        return
    probe = int(probe_m.group(1))
    area_mask = int(area.get("collision_mask", "0"))
    area_layer = int(area.get("collision_layer", "0"))
    detect_mask = int(sensor_node.get("detection_mask", "0"))
    checks["detection_layers"] = {"area_mask": area_mask, "probe_layer": probe,
                                  "sensor_export": detect_mask,
                                  "area_layer": area_layer}
    if area_mask != probe:
        error("detection", f"the sensor Area3D mask is {area_mask} but probes are built "
                           f"on layer {probe}; nothing would ever be detected")
    if detect_mask != probe:
        error("detection", f"detection_mask default is {detect_mask}, probes are on {probe}")
    if area_layer != 0:
        error("detection", f"the sensor Area3D has collision_layer {area_layer}; a "
                           "detection volume that is itself on a layer detects itself")

    reach = re.search(r"@export var detect_radius: float = ([\d.]+)",
                      (SCRIPTS / "interaction_sensor.gd").read_text())
    longest = max(float(r["interact_range"]) for r in IL.ROWS)
    if reach is not None:
        radius = float(reach.group(1))
        checks["detect_radius_vs_longest_range"] = [radius, longest]
        if radius < longest:
            error("detection", f"detect_radius {radius} is shorter than the longest "
                               f"interact_range {longest}; those objects would be unreachable")

    # The probe must be a *detection* body, not a collision surface: if it were on
    # the World layer the player would physically bump into every fridge.
    if probe == 1:
        error("detection", "probes are being built on layer 1 (World); the player would "
                           "collide with every interactable")


# ---------------------------------------------------------------------------
# 6. exactly one consumer of the interact intent
# ---------------------------------------------------------------------------

def check_single_consumer() -> None:
    consumers = []
    for script in (ROOT / "scripts").rglob("*.gd"):
        text = script.read_text()
        if 'Input.is_action_pressed("interact")' in text or \
                'Input.is_action_just_pressed("interact")' in text:
            consumers.append(script.name)
        if 'get_action_strength("interact")' in text:
            consumers.append(script.name)
    checks["interact_input_consumers"] = consumers
    if consumers:
        error("input", f"interact is polled directly in {consumers}; it must reach the "
                       "world only through InputRouter.interact_pressed, or an object "
                       "will activate twice")


# ---------------------------------------------------------------------------
# 6b. the director must measure geometry, not the empty anchor
# ---------------------------------------------------------------------------

def check_probe_source() -> None:
    text = (SCRIPTS / "interaction_director.gd").read_text()
    # `_add_probe(anchor)` with the anchor alone was the original bug: an anchor is
    # an empty Node3D, its mesh bounds are empty, and the probe is silently never
    # created — so every object is placed correctly and none can be detected. It
    # is invisible to every other check in this file, which is why it gets one.
    if re.search(r"_add_probe\(\s*anchor\s*\)", text):
        error("interaction_director.gd",
              "probe is measured from the empty anchor; it would never be created")
    if not re.search(r"_add_probe\(\s*anchor\s*,\s*\w+\s*\)", text):
        error("interaction_director.gd",
              "probe is not given a geometry source")
    # Every anchor must have collision on layer 3 and nothing else, or the sensor
    # will not see it (or the player will walk into it).
    m = re.search(r"body\.collision_layer = (\d+)", text)
    if m is None:
        error("interaction_director.gd", "probe layer is not set")
    else:
        checks["probe_layer"] = int(m.group(1))
        if int(m.group(1)) != 4:
            error("interaction_director.gd",
                  f"probe layer is {m.group(1)}, expected 4 (Interactable)")
    if not re.search(r"body\.collision_mask = 0", text):
        error("interaction_director.gd",
              "probe has a non-zero mask; a detection volume must not collide")


# ---------------------------------------------------------------------------
# 7. brief coverage
# ---------------------------------------------------------------------------

def check_coverage() -> None:
    ids = {row["id"] for row in IL.ROWS}
    missing = {}
    for category, required in IL.REQUIRED_CATEGORIES.items():
        absent = [i for i in required if i not in ids]
        if absent:
            missing[category] = absent
    checks["required_categories"] = len(IL.REQUIRED_CATEGORIES)
    if missing:
        error("coverage", f"categories without a resolvable object: {missing}")

    # Every action id used in the table must be produced by some script, or the
    # prompt would offer a verb that perform() cannot answer.
    produced: set[str] = set()
    for script in SCRIPTS.glob("*.gd"):
        produced |= set(re.findall(r'make_action\(\s*"(\w+)"', script.read_text()))
        produced |= set(re.findall(r'toggle_action\(\s*"\w+",\s*"(\w+)"', script.read_text()))
    checks["action_ids_defined"] = sorted(produced)
    for required_action in ("open", "close", "inspect", "pick_up", "put_down", "use", "read"):
        if required_action not in produced:
            error("actions", f"no script offers '{required_action}'")


def main() -> int:
    check_scripts()
    check_properties()
    check_instances()
    check_play_scene()
    check_player_scene()
    check_single_consumer()
    check_probe_source()
    check_coverage()

    print("Interaction framework validation")
    for k, v in checks.items():
        print(f"  {k}: {v}")
    for w in warnings:
        print(f"  WARNING {w}")
    for e in errors:
        print(f"  ERROR {e}")
    print(f"\nResult: {'PASS' if not errors else 'FAIL'} ({len(errors)} error(s))")

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps({
        "generated": "tools/interaction/validate_interaction.py",
        "result": "PASS" if not errors else "FAIL",
        "checks": checks,
        "warnings": warnings,
        "errors": errors,
    }, indent=2) + "\n")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
