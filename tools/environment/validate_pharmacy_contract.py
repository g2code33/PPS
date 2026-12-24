#!/usr/bin/env python3
"""Static checks for the four pharmacy entry contracts (does not import Godot scenes)."""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PHARMACIES = [
    {
        "id": "DADMUM",
        "entry": "scenes/gameplay/pharmacy_play.tscn",
        "scene_dependencies": [
            "scenes/gameplay/pharmacy_play.tscn",
            "scenes/environment/pharmacy_environment.tscn",
        ],
        "spawn": "behind counter",
    },
    {
        "id": "ADOM",
        "entry": "scenes/pharmacy_02/pharmacy_02_entry.tscn",
        "scene_dependencies": ["scenes/pharmacy_02/pharmacy_02_entry.tscn"],
        "spawn": "entrance",
    },
    {
        "id": "KRONUM",
        "entry": "scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn",
        "scene_dependencies": ["scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn"],
        "spawn": "entrance",
    },
    {
        "id": "JJ",
        "entry": "scenes/pharmacy_04/jj_pharmacy_entry.tscn",
        "scene_dependencies": [
            "scenes/pharmacy_04/jj_pharmacy_entry.tscn",
            "scenes/pharmacy_04/jj_pharmacy_environment.tscn",
        ],
        "spawn": "entrance",
    },
]


def text(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def main() -> int:
    errors: list[str] = []
    checks = 0

    for pharmacy in PHARMACIES:
        pharmacy_id = pharmacy["id"]
        entry = text(pharmacy["entry"])
        print(f"[{pharmacy_id}] {pharmacy['entry']}")
        checks += 1
        if 'name="PharmacyDirector"' not in entry:
            errors.append(f"{pharmacy_id}: PharmacyDirector child is missing")
        if f'pharmacy_id = &"{pharmacy_id}"' not in entry:
            errors.append(f"{pharmacy_id}: stable pharmacy_id is missing")
        if "zone_ids = PackedStringArray(" not in entry:
            errors.append(f"{pharmacy_id}: zone_ids are missing")
        if f'default_spawn_id = &"{pharmacy["spawn"]}"' not in entry:
            errors.append(f"{pharmacy_id}: expected default spawn configuration is missing")

        dependencies = [text(path) for path in pharmacy["scene_dependencies"]]
        checks += 2
        if not any(
            f'metadata/spawn_id = "{pharmacy["spawn"]}"' in scene
            for scene in dependencies
        ):
            errors.append(f"{pharmacy_id}: default spawn marker is not authored in its scene set")
        if not any('groups=["patient_spawn"]' in scene for scene in dependencies):
            errors.append(f"{pharmacy_id}: patient_spawn marker group is missing")

        checks += 1
        if "pharmacy_environment_director.gd" not in entry:
            errors.append(f"{pharmacy_id}: common director script is not attached")

        for scene_path, scene_text in zip(pharmacy["scene_dependencies"], dependencies):
            for resource in re.findall(r'path="res://([^\"]+)"', scene_text):
                checks += 1
                if not (ROOT / resource).exists():
                    errors.append(f"{pharmacy_id}: {scene_path} references missing res://{resource}")

    script = text("scripts/environment/pharmacy_environment_director.gd")
    checks += 1
    if not all(
        token in script
        for token in ("get_spawn_marker", "get_patient_spawn_markers", "get_patient_spawn_marker", "get_zone_ids",
                      "get_interaction_anchors", "spawn_player", "get_entry_scene_path",
                      "transition_to_pharmacy")
    ):
        errors.append("Shared director API is incomplete")

    checks += 1
    if "res://tests/jj_pharmacy_stage2_test.gd" not in text("scenes/candidates/jj_pharmacy_stage2_greybox.tscn"):
        errors.append("J & J Stage 2 compatibility harness reference changed unexpectedly")

    print(f"STATIC PHARMACY CONTRACT: {checks} checks, {len(errors)} errors")
    for error in errors:
        print("ERROR", error)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
