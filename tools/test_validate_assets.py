#!/usr/bin/env python3
"""Regression tests for customer naming, provenance and triangle rules."""

from __future__ import annotations

import json
import struct
import tempfile
from pathlib import Path

from validate_assets import (
    ASSET_ID_RE,
    TRI_CEILING,
    UNACCEPTED_PROVISIONAL_CHARACTERS,
    Report,
    register_ids,
    validate_file,
)

ROOT = Path(__file__).resolve().parent.parent
V14 = "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14"


def write_glb(path: Path, triangle_count: int, extras: dict | None = None) -> None:
    if extras is None:
        extras = {
            "asset_id": V14,
            "licence": "test licence",
            "source_url": "https://example.invalid/source",
            "creator": "test creator",
        }
    document = {
        "asset": {},
        "nodes": [{"name": "SM_" + V14, "extras": extras}],
        "meshes": [{
            "name": "SM_" + V14,
            "primitives": [{
                "attributes": {"POSITION": 0},
                "indices": 1,
                "mode": 4,
            }],
        }],
        "accessors": [
            {"type": "VEC3", "componentType": 5126, "count": 3},
            {"type": "SCALAR", "componentType": 5125, "count": triangle_count * 3},
        ],
        "materials": [],
    }
    payload = json.dumps(document, separators=(",", ":")).encode()
    payload += b" " * ((-len(payload)) % 4)
    length = 12 + 8 + len(payload)
    path.write_bytes(
        struct.pack("<4sII", b"glTF", 2, length)
        + struct.pack("<II", len(payload), 0x4E4F534A)
        + payload
    )


def main() -> int:
    checks = 0

    def check(condition: bool, label: str) -> None:
        nonlocal checks
        checks += 1
        if not condition:
            raise AssertionError(label)

    check(ASSET_ID_RE.match(V14) is not None, "CUSTOMER filename is recognized")
    check(TRI_CEILING["CUSTOMER"] == 10000, "customer ceiling is 10k triangles")
    check({"PPS_CUSTOMER_IVAN_1304", "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D"}
          <= UNACCEPTED_PROVISIONAL_CHARACTERS,
          "both provisional exports are explicitly excluded")

    registered = register_ids()
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        valid = root / "valid" / (V14 + ".glb")
        valid.parent.mkdir()
        write_glb(valid, 9999)
        report = Report()
        category = validate_file(valid, registered, report)
        check(category == "CUSTOMER", "valid V14 is categorized as CUSTOMER")
        check(not report.errors, "valid V14 fixture has no errors")

        over = root / "over" / (V14 + ".glb")
        over.parent.mkdir()
        write_glb(over, 10001)
        report = Report()
        validate_file(over, registered, report)
        check(any("ceiling 10000" in error for error in report.errors),
              "over-ceiling customer fixture is rejected")

        missing = root / "missing" / (V14 + ".glb")
        missing.parent.mkdir()
        write_glb(missing, 9999, {"asset_id": V14, "licence": "unknown"})
        report = Report()
        validate_file(missing, registered, report)
        check(any("missing provenance" in error for error in report.errors),
              "missing customer provenance is an error")

        mismatch = root / "mismatch" / (V14 + ".glb")
        mismatch.parent.mkdir()
        write_glb(mismatch, 9999, {
            "asset_id": "PPS_CUSTOMER_WRONG",
            "licence": "test licence",
            "source_url": "https://example.invalid/source",
            "creator": "test creator",
        })
        report = Report()
        validate_file(mismatch, registered, report)
        check(any("instead of" in error for error in report.errors),
              "mismatched customer asset_id is rejected")

    production = ROOT / "production_assets/exports/characters" / (V14 + ".glb")
    report = Report()
    category = validate_file(production, registered, report)
    check(category == "CUSTOMER" and not report.errors,
          "shipped V14 passes customer validation")
    print(f"Asset validator customer tests: PASS ({checks} checks)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
