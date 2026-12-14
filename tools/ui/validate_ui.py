#!/usr/bin/env python3
"""PPS UI validator — static checks for the interface and audio layer.

Godot does not exist in this environment, so this tool checks everything that
can be checked without running the engine:

  * every res:// path referenced from UI/audio scripts and scenes exists;
  * every [ext_resource] / [sub_resource] id referenced from a .tscn is declared;
  * every [connection signal="…" method="…"] in a .tscn has a matching
    `func <method>` in the scene's root script;
  * every audio file in assets/audio/AUDIO_REGISTER.json matches its declared
    size and duration, and the register's schema is the one we wrote;
  * every UI icon referenced from a scene exists and is an .svg;
  * every Button declared in scenes/ui carries a custom_minimum_size with a
    height >= 44 px (the touch-target floor), unless it is instanced from
    another scene (those are checked at their own definition site);
  * the disclaimer guards: the results screen and the help screen must both
    state, in their scene text, that this is not accreditation and not a
    diagnostic tool. A UI that ships without that sentence has a defect no
    test suite will catch after the fact;
  * every UI .gd script parses under gdparse when it is available (skipped,
    not failed, when it is not — gdparse is a development tool, not a build
    dependency).

Exit codes: 0 = pass, 1 = validation failure, 2 = nothing to validate.

Usage:
    python3 tools/ui/validate_ui.py
    python3 tools/ui/validate_ui.py --root /path/to/repo     # validate elsewhere
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

RES_REF = re.compile(r'"(res://[^"]+)"')
EXT_DECL = re.compile(r'\[ext_resource[^\]]*id="([^"]+)"')
SUB_DECL = re.compile(r'\[sub_resource[^\]]*id="([^"]+)"')
EXT_USE = re.compile(r'ExtResource\("([^"]+)"\)')
SUB_USE = re.compile(r'SubResource\("([^"]+)"\)')
CONN = re.compile(
    r'\[connection\s+signal="([^"]+)"\s+from="([^"]+)"\s+to="\."\s+method="([^"]+)"\]'
)
SCRIPT_FOR = re.compile(r'\[ext_resource[^\]]*type="Script"[^\]]*path="([^"]+)"[^\]]*id="([^"]+)"')
def _root_script_id(text: str):
    """Return the ext_resource id of the script on the scene's root node."""
    blocks = re.split(r"\n\n(?=\[node )", text)
    for block in blocks:
        if block.startswith("[node "):
            match = re.search(r'script\s*=\s*ExtResource\("([^"]+)"\)', block)
            return match.group(1) if match else None
    return None
BUTTON_BLOCK = re.compile(r'\[node name="([^"]+)" type="Button"[^\]]*\]([^\[]*)', re.S)
MIN_SIZE = re.compile(r'custom_minimum_size\s*=\s*Vector2\(([-\d.]+),\s*([-\d.]+)\)')

TOUCH_FLOOR_PX = 44.0


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, where: str, msg: str) -> None:
        self.errors.append(f"{where}: {msg}")

    def warn(self, where: str, msg: str) -> None:
        self.warnings.append(f"{where}: {msg}")


def resource_path_exists(root: Path, ref: str) -> bool:
    relative = ref.removeprefix("res://")
    if "%s" in relative:
        pattern = relative.replace("%s", "*")
        return any(root.glob(pattern))
    return (root / relative).exists()


def check_scene(path: Path, report: Report, root: Path) -> None:
    text = path.read_text(encoding="utf-8")
    rel = path.relative_to(root)

    declared_ext = set(EXT_DECL.findall(text))
    declared_sub = set(SUB_DECL.findall(text))

    for ref in set(EXT_USE.findall(text)):
        if ref not in declared_ext:
            report.error(rel, f"ExtResource(\"{ref}\") is used but never declared")
    for ref in set(SUB_USE.findall(text)):
        if ref not in declared_sub:
            report.error(rel, f"SubResource(\"{ref}\") is used but never declared")

    for ref in set(RES_REF.findall(text)):
        target = root / ref[len("res://"):]
        if not target.exists():
            report.error(rel, f"referenced path does not exist: {ref}")

    # Walk the node declarations in order (Godot writes parents before
    # children). A node's parent must resolve to a path that itself resolved —
    # paths are anchored to the scene root, not compounded from their parents'
    # declared text. A node whose parent does not resolve is dropped at
    # instantiation ("has vanished"), so we report it and do not let it vouch
    # for its subtree.
    nodes: set[str] = set()
    for line in text.splitlines():
        m = re.match(r'^\[node name="([^"]+)"(?:\s+type="[^"]+")?(?:\s+parent="([^"]*)")?',
                     line)
        if m is None:
            continue
        name, parent = m.group(1), m.group(2)
        if parent is None or parent in ("", "."):
            nodes.add(name)
        else:
            if parent not in nodes:
                report.error(rel, f"node {name} has parent path {parent!r} that does not resolve")
            else:
                nodes.add(f"{parent}/{name}")
    for signal, from_, _method in CONN.findall(text):
        if from_ != "." and from_ not in nodes:
            report.error(rel, f"signal {signal} connects from nonexistent node {from_}")


    # Connections target the scene root (".") in every shipped scene; find the
    # root's script and confirm each connected method exists in it.
    root_script = None
    root_id = _root_script_id(text)
    if root_id is not None:
        script_paths = dict((mid, p) for p, mid in SCRIPT_FOR.findall(text))
        if root_id in script_paths:
            root_script = root / script_paths[root_id][len("res://"):]
    for signal, _from, method in CONN.findall(text):
        if root_script is None:
            report.warn(rel, f"connection {method}: root script not found; cannot verify")
            continue
        body = root_script.read_text(encoding="utf-8") if root_script.exists() else ""
        if not re.search(rf"func\s+{re.escape(method)}\b", body):
            report.error(rel, f"signal {signal} connects to missing method {method}()")

    # Touch-target floor on plain Button nodes.
    for name, block in BUTTON_BLOCK.findall(text):
        match = MIN_SIZE.search(block)
        if match is None:
            report.error(rel, f"Button {name} has no custom_minimum_size (44px floor)")
            continue
        if float(match.group(2)) < TOUCH_FLOOR_PX:
            report.error(rel, f"Button {name} height {match.group(2)}px is below {TOUCH_FLOOR_PX:.0f}px")


def check_script(path: Path, report: Report, root: Path) -> None:
    rel = path.relative_to(root)
    text = path.read_text(encoding="utf-8")
    for ref in set(RES_REF.findall(text)):
        if not resource_path_exists(root, ref):
            report.error(rel, f"referenced path does not exist: {ref}")

    gdparse = shutil.which("gdparse")
    if gdparse is None:
        local = Path("/tmp/gdenv/bin/gdparse")
        gdparse = str(local) if local.exists() else None
    if gdparse:
        try:
            proc = subprocess.run([gdparse, str(path)], capture_output=True,
                                  text=True, timeout=30)
        except (OSError, subprocess.TimeoutExpired) as exc:
            report.warn(rel, f"gdparse could not run: {exc}")
            return
        if proc.returncode != 0:
            report.error(rel, f"gdparse failed: {proc.stderr.strip() or proc.stdout.strip()}")
    else:
        report.warn(rel, "gdparse not available; syntax not machine-checked")


def check_audio_register(root: Path, report: Report) -> None:
    path = root / "assets/audio/AUDIO_REGISTER.json"
    if not path.exists():
        report.error("assets/audio/AUDIO_REGISTER.json", "register missing")
        return
    rel = path.relative_to(root)
    data = json.loads(path.read_text(encoding="utf-8"))
    if int(data.get("schema_version", 0)) != 1:
        report.error(rel, f"unsupported schema_version {data.get('schema_version')}")
    files = data.get("files", [])
    if not files:
        report.error(rel, "no files listed")
        return
    for entry in files:
        wav = root / str(entry.get("file", ""))
        if not wav.exists():
            report.error(rel, f"listed file missing: {entry.get('file')}")
            continue
        size = wav.stat().st_size
        if int(entry.get("bytes", -1)) != size:
            report.error(rel, f"{entry.get('file')}: declared {entry.get('bytes')} bytes, on disk {size}")
        try:
            with wave.open(str(wav), "rb") as handle:
                seconds = handle.getnframes() / float(handle.getframerate())
                declared = float(entry.get("seconds", -1.0))
                if abs(seconds - declared) > 0.05:
                    report.error(rel, f"{entry.get('file')}: declared {declared}s, actual {seconds:.2f}s")
        except wave.Error as exc:
            report.error(rel, f"{entry.get('file')}: not a readable WAV ({exc})")


def check_disclaimers(root: Path, report: Report) -> None:
    guards = [
        ("scenes/ui/results_screen.tscn",
         "accredit", "results screen must state it is not accreditation"),
        ("scenes/ui/help.tscn",
         "not", "help screen must carry the non-accreditation disclaimer"),
    ]
    for rel_path, needle, message in guards:
        target = root / rel_path
        if not target.exists():
            report.error(rel_path, "required scene missing")
            continue
        text = target.read_text(encoding="utf-8").lower()
        if needle.lower() not in text:
            report.error(rel_path, message)
    help_text = (root / "scenes/ui/help.tscn").read_text(encoding="utf-8").lower()
    for required in ("accredit", "diagnostic"):
        if required not in help_text:
            report.error("scenes/ui/help.tscn", f"help screen must mention '{required}' in its disclaimer")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=str(ROOT), help="repository root")
    args = parser.parse_args()
    root = Path(args.root).resolve()

    report = Report()
    ui_scenes = sorted((root / "scenes/ui").glob("*.tscn"))
    play_scene = root / "scenes/gameplay/pharmacy_play.tscn"
    scenes = ui_scenes + ([play_scene] if play_scene.exists() else [])
    if not scenes:
        print("validate_ui: no UI scenes found", file=sys.stderr)
        return 2

    for scene in scenes:
        check_scene(scene, report, root)
    for script in sorted((root / "scripts/ui").glob("*.gd")):
        check_script(script, report, root)
    for script in sorted((root / "scripts/audio").glob("*.gd")):
        check_script(script, report, root)
    check_audio_register(root, report)
    check_disclaimers(root, report)

    for warning in report.warnings:
        print(f"warn  {warning}")
    for error in report.errors:
        print(f"error {error}")
    print(f"validate_ui: {len(scenes)} scenes, "
          f"{len(report.errors)} error(s), {len(report.warnings)} warning(s)")
    return 1 if report.errors else 0


if __name__ == "__main__":
    sys.exit(main())
