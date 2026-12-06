#!/usr/bin/env python3
"""Keep ASSET_REGISTER.md in step with product_spec.py and the master inventory.

The register is the licensing record, so it is deliberately NOT fully generated —
but the PROMPT 07 groups (packaging, clinical equipment, electronics) are large
and homogeneous, so their rows are rebuilt from data here rather than typed by
hand. Everything else in the file is left untouched.

Rules applied:
  * every asset in product_spec.py gets a row, in its category's section
  * rows keep their inventory order, then spec-only assets follow alphabetically
  * `location` comes from the same bucket map the builder uses, so a row can never
    point at a directory the GLB was not written to
  * `licence` is self-authored for every asset in this collection — nothing here
    is third-party, and one downloaded model would change that line
  * `status` is `approved`: geometry exists and passes validation; it is not
    `integrated` because no Godot executable was available to import it

Run: python3 tools/products/update_register.py
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/products"))
sys.path.insert(0, str(ROOT / "tools/assets"))
from product_spec import ASSETS                       # noqa: E402
from asset_inventory_data import ASSETS as INV        # noqa: E402

REGISTER = ROOT / "docs/production/ASSET_REGISTER.md"
BUCKET = {"PROD": "assets/pack", "EQUIP": "assets/equip", "ELEC": "assets/elec"}
SECTION = {"PROD": "## 6. Medicine packages and containers",
           "EQUIP": "## 7. Clinical equipment",
           "ELEC": "## 8. Computers and electronics"}
DATE = "2026-12-06"

names = {r[0]: r[1] for r in INV}
# the inventory calls packaging PACK; the geometry spec calls it PROD. One
# mapping, declared here, so the two never silently disagree.
INV_CAT = {"PROD": "PACK", "EQUIP": "EQUIP", "ELEC": "ELEC"}
inv_order = {cat: [r[0] for r in INV if r[2] == INV_CAT[cat]]
             for cat in ("PROD", "EQUIP", "ELEC")}

text = REGISTER.read_text(encoding="utf-8")
lines = text.split("\n")
written = 0

for cat, heading in SECTION.items():
    try:
        start = lines.index(heading)
    except ValueError:
        raise SystemExit(f"section heading not found: {heading!r}")
    # the table starts after a blank line + header row + separator row
    hdr_i = next(i for i in range(start, len(lines)) if lines[i].startswith("| asset_id |"))
    end_i = hdr_i + 2
    while end_i < len(lines) and lines[end_i].startswith("|"):
        end_i += 1

    # inventory rows first (so a planned-but-unbuilt asset keeps its record),
    # then any spec-only asset alphabetically
    ids = list(inv_order[cat])
    ids += sorted(a for a in ASSETS
                  if ASSETS[a]["category"] == cat and a not in ids)
    if not ids:
        continue
    rows = []
    for aid in ids:
        name = names.get(aid) or aid.replace("_", " ").title()
        if aid in ASSETS:
            path = f"`{BUCKET[cat]}/{aid}.glb`"
            status = "approved"
        else:
            path = "n/a — not built"
            status = "pending"
        rows.append(f"| `{aid}` | {name} | {INV_CAT[cat]} | n/a — procedural Blender | PPS | "
                    f"{path} | self-authored | No | Yes | none yet | {DATE} | {status} |")
    lines[hdr_i + 2:end_i] = rows
    written += len(rows)

REGISTER.write_text("\n".join(lines), encoding="utf-8")
print(f"register: {written} row(s) written across "
      f"{len([c for c in SECTION if any(a for a in ASSETS if ASSETS[a]['category'] == c)])} "
      "section(s)")
