#!/usr/bin/env python3
"""Regression tests for UI resource-reference path matching."""

from __future__ import annotations

import tempfile
from pathlib import Path

from validate_ui import resource_path_exists


def main() -> int:
    checks = 0

    def check(condition: bool, label: str) -> None:
        nonlocal checks
        checks += 1
        if not condition:
            raise AssertionError(label)

    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        nested = root / "textures" / "patient_male" / "low_res"
        nested.mkdir(parents=True)
        (nested / "portrait.png").write_bytes(b"fixture")
        (root / "icon_ok.png").write_bytes(b"fixture")

        check(resource_path_exists(root, "textures/%s/%s/portrait.png"),
              "wildcards match nested path components")
        check(resource_path_exists(root, "icon_%s.png"),
              "wildcard matches in the basename")
        check(not resource_path_exists(root, "textures/%s/%s/missing.png"),
              "missing nested wildcard target is rejected")

    print(f"UI validator path tests: PASS ({checks} checks)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
