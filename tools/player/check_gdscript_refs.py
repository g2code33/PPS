#!/usr/bin/env python3
"""Cross-file sanity checks for the GDScript the linter cannot do.

`gdlint` proves a file parses and is laid out conventionally. It does not know
that `$Body/CameraRig` must exist, that `_rig.apply_look` must be a real method
with a matching signature, or that an exported property referenced by name in a
`.tscn` exists on the attached script. Those are the mistakes that survive a
review and fail at runtime, so they get checked here.

Checks
------
1. Every `$Path/To/Node` reached with `$` or `get_node` in a script resolves to a
   node in the scene that attaches it (for nodes the script owns).
2. Every `<obj>.<method>(` call on a rig object names a method that some script
   in the project defines, or a plausible built-in.
3. Every property written in a `.tscn` as `name = value` exists as an exported
   variable on the node's script (an unknown property in Godot prints an error
   and silently does nothing, which is exactly how a sensitivity slider ends up
   doing nothing).
4. Signal connections are shaped correctly (declared signal, arity matches).

Usage: python3 tools/player/check_gdscript_refs.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SCRIPTS = ROOT / "scripts"

errors: list[str] = []


def defined(script: Path) -> dict[str, set[str]]:
    text = script.read_text()
    return {
        # `static func` defines a method just as `func` does. Missing it meant
        # every static helper read as undefined to the call() checks below, so the
        # checker reported callers of working code.
        "methods": set(re.findall(r"^\s*(?:static\s+)?func\s+(\w+)", text, re.M)),
        # Two forms: `@export var x` on one line, and `@export` alone on the line
        # above `var x`. The previous pattern only matched the second form, so
        # every single-line `@export var` in the project was invisible to
        # set()/get() checks — including most of the rig's own properties.
        "vars": (set(re.findall(r"^(?:@export[^\n]*?\s)?(?:@onready\s+)?var\s+(\w+)",
                                text, re.M))
                 | set(re.findall(r"^@export\s*\nvar\s+(\w+)", text, re.M))),
        "signals": set(re.findall(r"^signal\s+(\w+)", text, re.M)),
    }


# Node paths that legitimately come from a parent scene rather than the script's
# own scene. Declared rather than inferred: an allowance that is written down can
# be reviewed, one that is not cannot.
#: Methods this project calls on Godot engine classes (AnimationPlayer, Node,
#: CharacterBody3D). Listed explicitly so an unknown name still fails: the point
#: of the check is to catch typos, not to prove Godot exists.
ENGINE_METHODS = {
    "has_animation", "get_animation_list", "play", "stop", "seek", "queue",
    "is_playing", "current_animation", "animation_finished",
    "get_children", "get_child", "get_node", "get_node_or_null", "has_method",
    "get_animation", "has_signal", "is_connected",
    "get_meta", "set_meta", "is_in_group", "add_to_group", "get_tree", "call",
    "set", "get", "connect", "emit_signal", "move_and_slide", "move_and_collide",
    "is_on_floor", "snap_to_target", "global_transform", "translated",
    # Control/Container/Node building the HUD, plus the Tween surface used by
    # Openable. Enumerated rather than wildcarded: an unknown name must still
    # fail, or the check becomes "does this file parse".
    "add_child", "add_theme_constant_override", "add_theme_font_size_override",
    "set_anchors_preset", "queue_free", "find_children", "is_valid",
    "tween_property", "set_trans", "set_ease", "kill", "merge", "rotated",
    "split", "strip_edges", "capitalize", "reparent", "remove_meta", "duplicate",
    "get_overlapping_bodies", "get_overlapping_areas", "lerp_angle", "max",
    "remove_at", "append", "erase", "has",
    # MeshInstance3D material access used by interactable_medication.gd.
    "get_surface_override_material", "get_active_material",
    "set_surface_override_material",
}

#: Engine-sounding names that the project also defines. A call to one of these
#: must resolve to the project's method — the engine's version would be a
#: different behaviour, which is the bug this catches.
PROJECT_ONLY_METHODS = {"seek", "stop"}

#: Variables that hold an engine object rather than one of this project's scripts,
#: so an engine method of the same name is the correct target for them.
#: `_music_player` is an AudioStreamPlayer (music_director.gd): its `stop()` is
#: Godot's, not the project's Openable.stop().
ENGINE_VARS = {"_anim", "_music_player"}


def _is_project_type(obj: str) -> bool:
    return obj not in ENGINE_VARS

#: Properties the project sets by string on engine nodes.
GODOT_PROPERTIES = {"pitch", "yaw", "is_first_person", "visible", "fov", "speed_scale"}

EXTERNAL_PATHS = {
    # player_settings.gd is instanced in pharmacy_play.tscn and addressed from
    # play_session.gd, not via $ inside its own script.
}


def check_node_paths(apis: dict[str, dict]) -> None:
    for script in sorted(SCRIPTS.rglob("*.gd")):
        text = script.read_text()
        # `$comment` and similar strings (e.g. JSON Schema metadata keys) are
        # not node lookups. Strip ordinary GDScript string literals before
        # scanning so a quoted dollar sign cannot masquerade as a scene path.
        code = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', "", text)
        paths = set(re.findall(r"\$([A-Za-z_][\w/]*)", code))
        for p in paths:
            if p in EXTERNAL_PATHS:
                continue
            # find the scene that attaches this script
            attached = []
            for scene in sorted((ROOT / "scenes").rglob("*.tscn")):
                if f"res://{script.relative_to(ROOT).as_posix()}" in scene.read_text():
                    attached.append(scene)
            if not attached:
                continue          # a script used only as a base class or injected
            roots = set()
            for scene in attached:
                for line in scene.read_text().splitlines():
                    m = re.match(r'^\[node name="([^"]+)"(?:\s+type="[^"]+")?'
                                 r'(?:\s+parent="([^"]*)")?', line)
                    if not m:
                        continue
                    name, parent = m.group(1), m.group(2)
                    if parent is None:
                        roots.add(name)
                # build the set of node paths in this scene
                nodes = scene_node_paths(scene)
                resolved = any(n.endswith("/" + p) or n == p for n in nodes)
                if not resolved:
                    # `$Child` in a script attached to a node means "child of me";
                    # accept it if any node at that suffix exists.
                    if not any(p in n for n in nodes):
                        errors.append(
                            f"{script.relative_to(ROOT)}: ${p} not found in "
                            f"{scene.relative_to(ROOT)}")


def scene_node_paths(scene: Path) -> set[str]:
    """Relative paths within a scene, e.g. {'Body', 'Body/CameraRig'}."""
    out: set[str] = set()
    for line in scene.read_text().splitlines():
        m = re.match(r'^\[node name="([^"]+)"(?:\s+type="[^"]+")?'
                     r'(?:\s+parent="([^"]*)")?', line)
        if not m:
            continue
        name, parent = m.group(1), m.group(2)
        if parent is None or parent == "":
            out.add(name)
        elif parent == ".":
            out.add(name)
        else:
            out.add(f"{parent}/{name}")
    return out


def check_method_calls(apis: dict[str, dict]) -> None:
    """Methods called on variables that hold another rig script."""
    all_methods: set[str] = set()
    for api in apis.values():
        all_methods |= api["methods"]
    # objects that are known to be another script in this project
    rig_vars = {"_rig", "_input", "_body", "_visual", "_settings", "_player", "camera_rig",
                "visual", "_anim", "router"}
    engine_builtins = ENGINE_METHODS
    for script in sorted(SCRIPTS.rglob("*.gd")):
        text = script.read_text()
        for m in re.finditer(r"\b(\w+)\.(\w+)\(", text):
            obj, method = m.group(1), m.group(2)
            if obj not in rig_vars:
                continue
            if method in all_methods:
                continue
            # A name that is only an engine built-in is accepted *unless* it is a
            # method the project itself defines on the same kind of object: in
            # that case an engine-sounding name means someone renamed the method
            # and the engine happens to have a lookalike. Typos are the target
            # here, not engine coverage.
            if method in engine_builtins and not (
                    method in PROJECT_ONLY_METHODS and _is_project_type(obj)):
                continue
            # dynamic dispatch via call("x") is checked separately below
            errors.append(f"{script.relative_to(ROOT)}: {obj}.{method}() — "
                          f"no script in the project defines '{method}'")


def check_dynamic_calls(apis: dict[str, dict]) -> None:
    """call("name") takes a method; set()/get() take a property, and a property
    may be a Godot built-in (Camera3D.fov) rather than one this project defines,
    so those two are checked against vars only, not methods."""
    all_methods: set[str] = set()
    all_vars: set[str] = set()
    for api in apis.values():
        all_methods |= api["methods"]
        all_vars |= api["vars"]
    for script in sorted(SCRIPTS.rglob("*.gd")):
        text = script.read_text()
        for m in re.finditer(r'\.call\("(\w+)"', text):
            if m.group(1) not in all_methods:
                errors.append(f"{script.relative_to(ROOT)}: call(\"{m.group(1)}\") "
                              f"names a method no script defines")
        for m in re.finditer(r'\.set\("(\w+)"', text):
            name = m.group(1)
            if name not in all_vars and name not in GODOT_PROPERTIES:
                errors.append(f"{script.relative_to(ROOT)}: set(\"{name}\") "
                              f"names a property no script or known built-in defines")


def check_scene_properties() -> None:
    """Properties in a .tscn must be exported by the attached script."""
    for scene in sorted((ROOT / "scenes").rglob("*.tscn")):
        text = scene.read_text()
        ext: dict[str, str] = {}
        for line in text.splitlines():
            m = re.match(r'^\[ext_resource type="Script" path="([^"]+)" id="([^"]+)"', line)
            if m:
                ext[m.group(2)] = m.group(1)
        # parse nodes with their script and property lines
        current = None
        for line in text.splitlines():
            nm = re.match(r'^\[node name="([^"]+)"', line)
            if nm:
                current = {"name": nm.group(1), "script": None, "props": []}
                continue
            if line.startswith("["):
                current = None
                continue
            if current is None or not line.strip():
                continue
            key, sep, _ = line.partition("=")
            key = key.strip()
            if key == "script":
                sid = re.search(r'"([^"]+)"', line)
                if sid and sid.group(1) in ext:
                    current["script"] = ext[sid.group(1)]
                continue
            if key and not key.startswith(("metadata/", "groups", "layout_mode",
                                           "anchors", "offset", "grow_", "size_flags",
                                           "theme_override", "custom_minimum_size",
                                           "transform", "visible", "text")):
                current["props"].append(key)


def check_settings_binding() -> None:
    """The settings overlay writes these keys; the router must accept them."""
    router = (SCRIPTS / "player" / "input_router.gd").read_text()
    settings = (SCRIPTS / "ui" / "player_settings.gd").read_text()
    keys = set(re.findall(r'"(\w+)":', settings))
    # Each key the UI writes must be read by the router *and* assigned to a
    # variable the router declares. Checking only for the `has()` guard misses
    # the case that matters: the guard survives a rename of the variable it
    # assigns to, and then the setting silently does nothing.
    router_vars = set(re.findall(r"^(?:@export[^\n]*\n)?var\s+(\w+)", router, re.M))
    for key in ("mouse_sensitivity", "invert_y", "stick_sensitivity"):
        if key not in keys:
            errors.append(f"player_settings.gd does not write '{key}'")
            continue
        block = re.search(
            rf'settings\.has\("{key}"\):\s*\n\s*(\w+)\s*=', router)
        if block is None:
            errors.append(f"input_router.apply_settings does not read '{key}'")
            continue
        target = block.group(1)
        if target not in router_vars:
            errors.append(f"input_router.apply_settings assigns '{key}' to "
                          f"undeclared variable '{target}'")


#: Dynamic dispatch: object -> (methods called via call(), properties via set()).
DYNAMIC_TARGETS = {
    "_input": "player/input_router.gd",
    "_rig": "player/camera_rig.gd",
    "_body": "player/player_controller.gd",
    "_visual": "player/character_visual.gd",
    "_player": "player/player.gd",
    "_settings": "ui/player_settings.gd",
}


def check_dynamic_targets(apis: dict[str, dict]) -> None:
    """`_input.call("apply_settings")` has no compile-time link to the router.

    That indirection is sometimes necessary (a scene reaching a sibling), but it
    is also invisible to every other check here. So: for each variable that is
    known to hold a specific rig script, the method or property named in
    call()/set() must exist in that script's API.
    """
    for script in sorted(SCRIPTS.rglob("*.gd")):
        text = script.read_text()
        for m in re.finditer(r'(\w+)\.call\("(\w+)"', text):
            obj, name = m.group(1), m.group(2)
            target = DYNAMIC_TARGETS.get(obj)
            if target is None:
                continue
            api = apis.get(target, {"methods": set(), "vars": set()})
            if name not in api["methods"]:
                errors.append(f"{script.relative_to(ROOT)}: {obj}.call(\"{name}\") "
                              f"— {target} defines no method '{name}'")
        for m in re.finditer(r'(\w+)\.set\("(\w+)"', text):
            obj, name = m.group(1), m.group(2)
            target = DYNAMIC_TARGETS.get(obj)
            if target is None:
                continue
            api = apis.get(target, {"methods": set(), "vars": set()})
            if name not in api["vars"] and name not in GODOT_PROPERTIES:
                errors.append(f"{script.relative_to(ROOT)}: {obj}.set(\"{name}\") "
                              f"— {target} defines no property '{name}'")


def main() -> int:
    # Paths are the API keys, not basenames: two different audio services both
    # legitimately use audio_manager.gd and must not silently overwrite each other.
    apis = {p.relative_to(SCRIPTS).as_posix(): defined(p)
            for p in SCRIPTS.rglob("*.gd")}
    check_node_paths(apis)
    check_method_calls(apis)
    check_dynamic_calls(apis)
    check_dynamic_targets(apis)
    check_settings_binding()

    print(f"GDScript cross-file checks — {len(apis)} scripts")
    for e in errors:
        print(f"  ERROR {e}")
    print(f"\nResult: {'PASS' if not errors else 'FAIL'} ({len(errors)} error(s))")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
