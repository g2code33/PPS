#!/usr/bin/env python3
"""Repo-wide static validation of every shipped scene and resource file.

`tools/ui/validate_ui.py` proves the UI screens are internally coherent and
`tools/player/check_gdscript_refs.py` proves scripts agree with the scenes that
attach them, but both are scoped to their own domain. Everything else — boot,
environment, pharmacy_02, pharmacy_03, player, test rooms, medicine, candidates
and the shared `.tres` resources — had no scene-graph check at all. This tool is
the integration-level net: it validates the files every system depends on,
regardless of which specialist owns them.

Checks
------
1. Every `[ext_resource path="res://…"]` resolves to a file on disk.
2. Every `ExtResource("id")` / `SubResource("id")` use is declared in the file,
   and the declared `type=` matches what the target file actually is
   (Script/PackedScene/Shader/Theme class resources).
3. Node parent paths resolve (a node whose parent never resolved is dropped at
   instantiation by Godot — "has vanished" — taking its subtree with it).
4. Signal connection `from=` and `to=` paths resolve against the node list.
   Paths that descend into an instanced scene are accepted but cannot be
   verified statically (reported as a note, not an error).
5. A connection into the scene root (or any node carrying a script declared in
   this file) names a method that script defines.
6. Every quoted `"res://…"` literal in the scene file and in first-party
   `.gd` scripts (excluding `addons/`) exists on disk. Literals containing
   format/concatenation markers are skipped — they are built at runtime.
7. `.gd.uid` sidecars: every first-party script has one, the content is a
   well-formed `uid://` handle, and no two scripts share a uid.

Usage:
    python3 tools/qa/validate_scenes.py
    python3 tools/qa/validate_scenes.py --root /path/to/repo

Exit codes: 0 = pass, 1 = validation failure, 2 = nothing to validate.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

# Directories this tool owns checks for. Addons are third-party code that ships
# as-is; they are validated by their own authors, not by PPS QA.
SCAN_DIRS = ("scenes", "resources", "theme", "scripts", "data")

EXT_DECL_LOOSE = re.compile(r'\[ext_resource ([^\]]*)\]')
SUB_DECL = re.compile(r'\[sub_resource type="([^"]+)"(?:[^\]]*?\s)id="([^"]+)"\]')
EXT_USE = re.compile(r'ExtResource\("([^"]+)"\)')
SUB_USE = re.compile(r'SubResource\("([^"]+)"\)')
NODE = re.compile(
    r'^\[node name="([^"]+)"(?:\s+type="([^"]+)")?(?:\s+parent="([^"]*)")?'
    r'(?:.*?instance=ExtResource\("([^"]+)"\))?'
)
CONN = re.compile(r'\[connection signal="([^"]+)" from="([^"]+)" to="([^"]+)" method="([^"]+)"\)')
RES_LITERAL = re.compile(r'"(res://[^"]+)"')
FUNC = re.compile(r"^func\s+(\w+)", re.M)
GD_HEADER = re.compile(r"^uid=\"(uid://[^\"]+)\"", re.M)
TSCN_HEADER = re.compile(r"^\[gd_(?:scene|resource)[^\]]*\]")
GD_RESOURCE_TYPE = re.compile(r"^\[gd_resource type=\"([^\"]+)\"", re.M)

# res:// references that are intentionally allowed to point at a file that does
# not exist. Every entry must carry its justification — this list is a promise,
# not a convenient place to park broken paths.
KNOWN_MISSING: dict[str, str] = {
    "res://data/medicines/bundle.json": (
        "documented unused fallback constant in scripts/medicine/medicine_database.gd "
        "(records load from res://data/medicines/records today)"
    ),
}

# Conservative file-extension → resource-type mapping. Only extensions whose
# Godot import type is unambiguous are listed; anything else is not type-checked.
EXT_TYPE = {
    ".gd": {"Script"},
    ".tscn": {"PackedScene"},
    ".gdshader": {"Shader"},
    ".svg": {"Texture2D"},
    ".png": {"Texture2D"},
    ".jpg": {"Texture2D"},
    ".jpeg": {"Texture2D"},
    ".wav": {"AudioStreamWAV"},
}

# Declared-type → actual-type pairs that are safe even though they differ: Godot
# passes the ext_resource type as a *hint* to the loader (see
# ResourceFormatLoader::recognize_path), and a subclass loads and assigns into
# base-typed properties without error. The editor writes the exact class, so a
# pair landing here usually means a generator script wrote a base class; that
# is legal, but it is recorded so an *incompatible* pair still fails loudly.
ALLOWED_TYPE_PAIRS = {
    ("Material", "StandardMaterial3D"),
    ("Material", "ShaderMaterial"),
    ("Texture2D", "ImageTexture"),
    ("Texture2D", "CompressedTexture2D"),
    ("Texture2D", "AtlasTexture"),
    ("Texture2D", "AnimatedTexture"),
    ("Script", "GDScript"),
    ("AudioStream", "AudioStreamWAV"),
    ("AudioStream", "AudioStreamOggVorbis"),
    ("AudioStream", "AudioStreamMP3"),
    ("Resource", "StandardMaterial3D"),
}


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []
        self.notes: list[str] = []

    def error(self, where: str, msg: str) -> None:
        self.errors.append(f"{where}: {msg}")

    def warn(self, where: str, msg: str) -> None:
        self.warnings.append(f"{where}: {msg}")

    def note(self, where: str, msg: str) -> None:
        self.notes.append(f"{where}: {msg}")


def resolvable(root: Path, ref: str) -> bool:
    """True when a res:// literal points at a real file or directory."""
    rel = ref[len("res://"):]
    if any(marker in rel for marker in ("%", "$", "+")):
        return True  # runtime-built path; not statically checkable
    if ref in KNOWN_MISSING:
        return True
    return (root / rel).exists()


def normalize(node_path: str) -> str:
    """Strip Godot's redundant leading './' (valid at runtime, never written by
    the editor, but produced by PPS's scene generator scripts)."""
    while node_path.startswith("./"):
        node_path = node_path[2:]
    return node_path


def target_type(root: Path, path: str) -> str | None:
    """Declared resource type of the file a res:// path points at, if known."""
    fs = root / path[len("res://"):]
    suffix = fs.suffix.lower()
    if suffix == ".tres":
        try:
            head = fs.read_text(encoding="utf-8", errors="replace")[:400]
        except OSError:
            return None
        m = GD_RESOURCE_TYPE.search(head)
        return m.group(1) if m else None
    known = EXT_TYPE.get(suffix)
    if not known:
        return None
    # Imported sidecars decide the actual type; the extension mapping above is
    # authoritative for these extensions, return the single expected type.
    return next(iter(known))


def check_scene(path: Path, root: Path, report: Report) -> None:
    rel = path.relative_to(root)
    text = path.read_text(encoding="utf-8", errors="replace")

    declared_ext: dict[str, tuple[str, str]] = {}
    for attrs in EXT_DECL_LOOSE.findall(text):
        type_m = re.search(r'(?:^|\s)type="([^"]+)"', attrs)
        path_m = re.search(r'(?:^|\s)path="([^"]+)"', attrs)
        id_m = re.search(r'(?:^|\s)id="([^"]+)"', attrs)
        if type_m and path_m and id_m:
            declared_ext[id_m.group(1)] = (type_m.group(1), path_m.group(1))

    declared_sub = {m.group(2): m.group(1) for m in SUB_DECL.finditer(text)}

    # 1 + 2: external resource references.
    for rid, (rtype, rpath) in declared_ext.items():
        if not (root / rpath[len("res://"):]).exists():
            report.error(str(rel), f"ext_resource {rid} points at missing file {rpath}")
            continue
        actual = target_type(root, rpath)
        if (
            actual is not None
            and rtype != actual
            and (rtype, actual) not in ALLOWED_TYPE_PAIRS
        ):
            report.error(
                str(rel),
                f"ext_resource {rid} declared type {rtype} but {rpath} is {actual}",
            )

    for ref in set(EXT_USE.findall(text)):
        if ref not in declared_ext:
            report.error(str(rel), f'ExtResource("{ref}") used but never declared')
    for ref in set(SUB_USE.findall(text)):
        if ref not in declared_sub:
            report.error(str(rel), f'SubResource("{ref}") used but never declared')

    # 6: quoted res:// literals inside the scene file.
    for ref in sorted(set(RES_LITERAL.findall(text))):
        if ref in KNOWN_MISSING:
            report.note(str(rel), f"known-missing path {ref} allowed: {KNOWN_MISSING[ref]}")
            continue
        if not resolvable(root, ref):
            report.error(str(rel), f"referenced path does not exist: {ref}")

    # 3 + 4: node tree and connection paths.
    nodes: set[str] = set()
    instances: set[str] = set()
    node_script: dict[str, str] = {}  # node path -> script res:// path
    for line in text.splitlines():
        m = NODE.match(line)
        if m is None:
            continue
        name, _ntype, parent_raw, instance_ext = m.groups()
        parent = normalize(parent_raw) if parent_raw is not None else None
        if instance_ext is not None:
            # `instance=ExtResource(...)` sits after parent= in the same header;
            # re-parse because the regex above may have matched it already.
            im = re.search(r'instance=ExtResource\("([^"]+)"\)', line)
            instance_ext = im.group(1) if im else instance_ext
        if parent is None or parent in ("", "."):
            nodes.add(name)
        elif parent in nodes or any(
            parent == inst or parent.startswith(inst + "/") for inst in instances
        ):
            nodes.add(f"{parent}/{name}")
        else:
            # A node whose parent never resolved is dropped at instantiation
            # ("has vanished"); do not let it vouch for its own subtree.
            report.error(
                str(rel),
                f"node {name} has parent path {parent_raw!r} that does not resolve",
            )
        if instance_ext is not None:
            instances.add(f"{parent}/{name}" if parent else name)

    # Script assignments appear on the line after [node ...]; collect them.
    current_node: str | None = None
    for line in text.splitlines():
        m = NODE.match(line)
        if m is not None:
            name, _t, parent, _i = m.groups()
            parent = normalize(parent) if parent is not None else None
            current_node = name if (parent is None or parent in ("", ".")) \
                else f"{parent}/{name}"
            continue
        if current_node is not None:
            sm = re.search(r'^script\s*=\s*ExtResource\("([^"]+)"\)', line)
            if sm is not None and sm.group(1) in declared_ext:
                node_script[current_node] = declared_ext[sm.group(1)][1]

    def resolves(p: str) -> bool:
        p = normalize(p)
        if p in ("", "."):
            return True
        if p in nodes:
            return True
        # Descending into an instanced scene cannot be verified statically.
        return any(p == inst or p.startswith(inst + "/") for inst in instances)

    for signal, from_, to, method in CONN.findall(text):
        if not resolves(from_):
            report.error(str(rel), f"connection {signal}: from path {from_!r} does not resolve")
        if not resolves(to):
            report.error(str(rel), f"connection {signal}: to path {to!r} does not resolve")
            continue
        # Method check: root script for connections to ".", otherwise the script
        # declared on the target node in this file. Skip anything we cannot
        # attribute statically (instanced or foreign scripts).
        target = normalize(to)
        if target in node_script:
            script_rel = node_script[target]
        elif target == ".":
            script_rel = None
            rid = re.search(r'^script\s*=\s*ExtResource\("([^"]+)"\)', text, re.M)
            if rid is not None and rid.group(1) in declared_ext:
                script_rel = declared_ext[rid.group(1)][1]
        else:
            script_rel = None
        if script_rel is None:
            report.note(str(rel), f"connection {method}: target script not in this file; not verified")
            continue
        script_fs = root / script_rel[len("res://"):]
        if not script_fs.exists():
            continue  # already reported by the ext_resource existence check
        body = script_fs.read_text(encoding="utf-8", errors="replace")
        if not re.search(rf"^func\s+{re.escape(method)}\b", body, re.M):
            report.error(
                str(rel),
                f"connection {signal} targets missing method {method}() in {script_rel}",
            )


def check_script_refs(path: Path, root: Path, report: Report) -> None:
    rel = path.relative_to(root)
    text = path.read_text(encoding="utf-8", errors="replace")
    for ref in sorted(set(RES_LITERAL.findall(text))):
        if ref in KNOWN_MISSING:
            report.note(str(rel), f"known-missing path {ref} allowed: {KNOWN_MISSING[ref]}")
            continue
        if not resolvable(root, ref):
            report.error(str(rel), f"referenced path does not exist: {ref}")


def collect_uids(root: Path, report: Report) -> None:
    seen: dict[str, str] = {}
    for script in sorted((root / "scripts").rglob("*.gd")) + sorted((root / "scenes").rglob("*.gd")):
        rel = script.relative_to(root)
        uid_file = script.with_suffix(script.suffix + ".uid")
        if not uid_file.exists():
            report.warn(str(rel), "missing .gd.uid sidecar (the editor will generate it on first open)")
            continue
        content = uid_file.read_text(encoding="utf-8").strip()
        m = re.fullmatch(r"uid://\S+", content)
        if m is None:
            report.error(str(uid_file.relative_to(root)), f"malformed uid content: {content!r}")
            continue
        if content in seen:
            report.error(
                str(uid_file.relative_to(root)),
                f"duplicate uid {content} (also used by {seen[content]})",
            )
        seen[content] = str(rel)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=str(ROOT), help="repository root")
    args = parser.parse_args()
    root = Path(args.root).resolve()

    report = Report()
    scenes: list[Path] = []
    scripts: list[Path] = []
    for d in SCAN_DIRS:
        base = root / d
        if not base.is_dir():
            continue
        scenes += sorted(base.rglob("*.tscn")) + sorted(base.rglob("*.tres"))
        if d == "scripts":
            scripts += sorted(base.rglob("*.gd"))
    scenes = [s for s in scenes if ".qa-tools" not in s.parts]
    if not scenes:
        print("validate_scenes: no scenes found", file=sys.stderr)
        return 2

    for scene in scenes:
        check_scene(scene, root, report)
    for script in scripts:
        check_script_refs(script, root, report)
    collect_uids(root, report)

    for note in report.notes:
        print(f"note  {note}")
    for warning in report.warnings:
        print(f"warn  {warning}")
    for error in report.errors:
        print(f"error {error}")
    print(
        f"validate_scenes: {len(scenes)} scene/resource files, {len(scripts)} scripts, "
        f"{len(report.errors)} error(s), {len(report.warnings)} warning(s), "
        f"{len(report.notes)} note(s)"
    )
    return 1 if report.errors else 0


if __name__ == "__main__":
    sys.exit(main())
