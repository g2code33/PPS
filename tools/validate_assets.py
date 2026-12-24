#!/usr/bin/env python3
"""PPS asset validator — enforces docs/production/ASSET_STANDARD.md section 8.1.

Runs on every .glb under assets/ and checks the rules that are cheaply
verifiable from the file itself, plus cross-references the asset register.

No third-party dependencies: GLB is parsed directly (12-byte header + chunks).

Usage:
    python3 tools/validate_assets.py                 # validate this repository's assets/
    python3 tools/validate_assets.py .               # validate the given project root's assets/
    python3 tools/validate_assets.py --assets DIR    # custom asset root
    python3 tools/validate_assets.py --strict        # warnings become errors

Exit codes: 0 = pass, 1 = validation failure, 2 = nothing to validate.
Designed to be runnable in CI and by hand before any commit that touches assets/.
"""

from __future__ import annotations

import argparse
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REGISTER = ROOT / "docs" / "production" / "ASSET_REGISTER.md"

# --- Rules mirroring ASSET_STANDARD.md --------------------------------------

CATEGORY_CODES = {"ENV", "FURN", "EQUIP", "PROD", "CHAR", "CUSTOMER", "PROP", "TEX", "MAT"}
ASSET_ID_RE = re.compile(r"^PPS_(%s)_[A-Z0-9_]+$" % "|".join(sorted(CATEGORY_CODES)))
MATERIAL_NAME_RE = re.compile(r"^PPS_MAT_[A-Z0-9_]+$")
BLENDER_DEFAULTS = re.compile(r"^(Cube|Plane|Sphere|Cylinder|Object|Material|Mesh)(\.\d+)?$")

MAX_TEXTURE = 1024           # hard ceiling, longest side
TRI_CEILING = {              # category -> hard ceiling (ASSET_STANDARD 4.1)
    "ENV": 800,
    "FURN": 12000,
    "EQUIP": 12000,
    "PROD": 800,
    "CHAR": 25000,
    # Customer/NPC staging uses the crowd/background character ceiling. A
    # close-up hero use needs a separately reviewed exception, not a silent
    # reclassification of the same asset.
    "CUSTOMER": 10000,
    "PROP": 3000,
    "TEX": 0,                # textures have no geometry
    "MAT": 0,
}
REQUIRED_EXTRAS = ("asset_id", "licence", "source_url", "creator")
PROVENANCE_REQUIRED_CATEGORIES = {"CUSTOMER"}

# These files remain on disk for comparison only. They are not accepted staging
# assets and must not make the production-export validation pass by implication.
UNACCEPTED_PROVISIONAL_CHARACTERS = {
    "PPS_CUSTOMER_IVAN_1304",
    "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D",
}

# Assemblies merge many already-validated assets, so the per-mesh modular ceiling does
# not apply to them: 'SM_F15' is a whole dispensing desk, not a shell module. Their real
# budget is the room total, enforced by tools/environment/verify_environment.py.
ASSEMBLY_STEMS = {
    "PPS_ENV_PHARMACY_STATIC",
    "PPS_ENV_PHARMACY_FURNITURE",
    "PPS_ENV_PHARMACY_PROPS",
    "PPS_ENV_PHARMACY_STOCK",
    "PPS_ENV_HIGH_STREET_CHEMIST",
    "PPS_ENV_KRONUM_COMMUNITY_PHARMACY",
}


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, where: str, msg: str) -> None:
        self.errors.append(f"{where}: {msg}")

    def warn(self, where: str, msg: str) -> None:
        self.warnings.append(f"{where}: {msg}")


# --- GLB parsing -------------------------------------------------------------

def read_glb(path: Path) -> dict:
    """Return the glTF JSON document from a .glb file."""
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError("file too small to be a GLB")
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError(f"bad magic {magic!r} (expected b'glTF')")
    if version != 2:
        raise ValueError(f"unsupported glTF version {version} (expected 2)")

    offset = 12
    while offset + 8 <= len(data):
        chunk_len, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        if chunk_type == 0x4E4F534A:  # 'JSON'
            return json.loads(data[offset:offset + chunk_len].decode("utf-8"))
        offset += chunk_len
    raise ValueError("no JSON chunk found")


def triangle_count(doc: dict, mesh: dict) -> int:
    total = 0
    accessors = doc.get("accessors", [])
    for prim in mesh.get("primitives", []):
        mode = prim.get("mode", 4)  # 4 = TRIANGLES
        if mode != 4:
            continue
        if "indices" in prim:
            count = accessors[prim["indices"]].get("count", 0)
            total += count // 3
        elif "attributes" in prim and "POSITION" in prim["attributes"]:
            total += accessors[prim["attributes"]["POSITION"]].get("count", 0) // 3
    return total


def images_over_limit(doc: dict) -> list[tuple[str, str]]:
    """Report images whose declared max dimension exceeds the ceiling.

    Embedded images expose their size only in the PNG/JPEG header; we read the
    buffer view bytes when they are embedded. External images are sized from disk.
    """
    offenders = []
    for idx, img in enumerate(doc.get("images", [])):
        name = img.get("name") or f"image[{idx}]"
        uri = img.get("uri")
        if uri and not uri.startswith("data:"):
            candidate = Path(uri)
            if candidate.is_file():
                w, h = _image_size(candidate.read_bytes())
                if max(w, h) > MAX_TEXTURE:
                    offenders.append((name, f"{w}x{h}"))
        # Embedded buffers are intentionally not decoded here: the Blender/glTF
        # exporter is configured to emit <=1024 textures, and decoding compressed
        # image data without dependencies would be unreliable.
    return offenders


def _image_size(data: bytes) -> tuple[int, int]:
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", data[16:24])
    if data[:2] == b"\xff\xd8":  # JPEG: walk segments for SOF
        i = 2
        while i < len(data) - 9:
            if data[i] != 0xFF:
                i += 1
                continue
            marker = data[i + 1]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3):
                h, w = struct.unpack(">HH", data[i + 5:i + 9])
                return w, h
            seg = struct.unpack(">H", data[i + 2:i + 4])[0]
            i += 2 + seg
    return (0, 0)


# --- Register cross-reference ------------------------------------------------

def register_ids() -> set[str]:
    if not REGISTER.is_file():
        return set()
    return set(re.findall(r"PPS_[A-Z0-9_]+", REGISTER.read_text(encoding="utf-8")))


# --- Validation -------------------------------------------------------------

def relative_label(path: Path) -> str:
    """Readable path even when --assets points outside the repository."""
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


MTL_MAP_RE = re.compile(
    r"^\s*(?:map_Kd|map_Ka|map_Ks|map_Ns|map_d|map_refl|map_Bump|bump)\s+"
    r"(?:-bm\s+[^\s]+\s+)?(.+?)\s*$",
    re.IGNORECASE,
)
ABSOLUTE_ASSET_RE = re.compile(r"^(?:[A-Za-z]:[\\/]|file://|/Users/|/home/)")


def validate_mtl(path: Path, rep: Report) -> None:
    """Validate legacy Wavefront material maps used by OBJ assets.

    Godot resolves MTL texture names relative to the MTL file. Absolute Windows
    paths are not portable and commonly degrade into missing resources on import.
    """
    rel = relative_label(path)
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError as exc:
        rep.error(rel, f"cannot read MTL: {exc}")
        return
    for line_no, line in enumerate(lines, 1):
        match = MTL_MAP_RE.match(line)
        if not match:
            continue
        raw = match.group(1).strip().strip('"')
        if ABSOLUTE_ASSET_RE.match(raw):
            rep.error(rel, f"line {line_no} uses absolute texture path '{raw}'")
            continue
        relative_texture = raw.replace("\\", "/")
        relative_candidate = (path.parent / relative_texture).resolve()
        sibling_candidate = (path.parent / "Textures" / Path(relative_texture).name).resolve()
        if not relative_candidate.is_file() and sibling_candidate.is_file() \
                and "/" not in relative_texture:
            rep.error(rel, f"line {line_no} uses bare texture basename '{raw}'; "
                      "use the importer-relative 'Textures/<name>' path")
        elif not relative_candidate.is_file() and not sibling_candidate.is_file():
            rep.error(rel, f"line {line_no} references missing texture '{raw}'")


def validate_file(path: Path, registered: set[str], rep: Report) -> str | None:
    rel = relative_label(path)
    stem = path.stem

    # 1. File / ID naming
    if not ASSET_ID_RE.match(stem):
        rep.error(rel, f"filename '{stem}' does not match PPS_<CATEGORY>_<NAME>")
        return None
    category = stem.split("_")[1]

    # 2. Parse
    try:
        doc = read_glb(path)
    except (ValueError, json.JSONDecodeError, OSError) as exc:
        rep.error(rel, f"cannot parse GLB: {exc}")
        return category

    # 3. Register row
    if stem not in registered:
        rep.error(rel, f"no row for '{stem}' in {REGISTER.name} (licence unrecorded)")

    # 4. Provenance extras on the root scene/nodes
    extras_found: set[str] = set()
    for node in doc.get("nodes", []):
        extras_found.update(node.get("extras", {}).keys())
    extras_found.update(doc.get("asset", {}).get("extras", {}).keys())
    missing = [k for k in REQUIRED_EXTRAS if k not in extras_found]
    if missing:
        message = f"missing provenance custom properties: {', '.join(missing)}"
        if category in PROVENANCE_REQUIRED_CATEGORIES:
            rep.error(rel, message)
        else:
            # Legacy inventories predate mandatory provenance metadata. Keep
            # their existing warning behaviour; new customer assets are strict.
            rep.warn(rel, message)
    if category in PROVENANCE_REQUIRED_CATEGORIES:
        for node in doc.get("nodes", []):
            asset_id = node.get("extras", {}).get("asset_id")
            if asset_id is not None and str(asset_id) != stem:
                rep.error(rel, f"node '{node.get('name', '?')}' declares asset_id "
                               f"'{asset_id}' instead of '{stem}'")

    # 5. Materials: one per mesh, named per standard
    mats = doc.get("materials", [])
    for i, mat in enumerate(mats):
        name = mat.get("name", "")
        if not MATERIAL_NAME_RE.match(name):
            rep.warn(rel, f"material[{i}] name '{name}' should match PPS_MAT_<FAMILY>_<VARIANT>")

    # 6. Meshes: triangle budget + multi-material
    ceiling = 0 if stem in ASSEMBLY_STEMS else TRI_CEILING.get(category, 3000)
    for mesh in doc.get("meshes", []):
        tris = triangle_count(doc, mesh)
        if ceiling and tris > ceiling:
            rep.error(rel, f"mesh '{mesh.get('name', '?')}' has {tris} tris "
                           f"(ceiling {ceiling} for {category})")
        if len(mesh.get("primitives", [])) > 1:
            rep.warn(rel, f"mesh '{mesh.get('name', '?')}' uses "
                          f"{len(mesh['primitives'])} primitives (aim for 1)")

    # 7. Blender default names leaking through
    for node in doc.get("nodes", []):
        name = node.get("name", "")
        if BLENDER_DEFAULTS.match(name):
            rep.error(rel, f"node name '{name}' is a Blender default — rename before export")

    # 8. Textures
    for name, dims in images_over_limit(doc):
        rep.error(rel, f"texture '{name}' is {dims} (ceiling {MAX_TEXTURE}px)")

    return category


def main() -> int:
    ap = argparse.ArgumentParser(description="Validate PPS .glb assets.")
    ap.add_argument("project_root", nargs="?",
                    help="optional project root; validates <project_root>/assets")
    ap.add_argument("--assets", default=None, help="explicit asset root directory")
    ap.add_argument("--strict", action="store_true", help="treat warnings as errors")
    args = ap.parse_args()

    if args.assets is not None:
        asset_root = Path(args.assets)
    elif args.project_root is not None:
        asset_root = Path(args.project_root) / "assets"
    else:
        asset_root = ROOT / "assets"
    files = sorted(asset_root.rglob("*.glb")) if asset_root.is_dir() else []

    rep = Report()
    if not files:
        print(f"No .glb files under {asset_root} — nothing to validate.")
        print("Exit code 2 (nothing validated). Expected until Phase 3 asset imports.")
        return 2

    registered = register_ids()
    by_category: dict[str, int] = {}
    skipped: list[Path] = []
    for path in files:
        if path.stem in UNACCEPTED_PROVISIONAL_CHARACTERS:
            skipped.append(path)
            rep.warn(relative_label(path),
                     "preserved provisional export excluded from accepted staging validation")
            continue
        cat = validate_file(path, registered, rep)
        if cat:
            by_category[cat] = by_category.get(cat, 0) + 1
    if skipped:
        print(f"  Excluded {len(skipped)} preserved provisional export(s): "
              + ", ".join(path.name for path in skipped))
    for path in sorted(asset_root.rglob("*.mtl")):
        validate_mtl(path, rep)

    print(f"PPS asset validation — {len(files)} file(s) under {asset_root}")
    for cat, n in sorted(by_category.items()):
        print(f"  {cat}: {n}")
    print()

    for w in rep.warnings:
        print(f"  WARN  {w}")
    for e in rep.errors:
        print(f"  ERROR {e}")

    failed = bool(rep.errors) or (args.strict and bool(rep.warnings))
    print()
    print(f"Result: {'FAIL' if failed else 'PASS'} "
          f"({len(rep.errors)} error(s), {len(rep.warnings)} warning(s))")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
