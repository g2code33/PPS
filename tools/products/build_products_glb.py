#!/usr/bin/env python3
"""Build the PPS products + clinical equipment collection as validated GLB assets.

Reads tools/products/product_spec.py and writes one .glb per asset into
assets/pack/, assets/equip/ and assets/elec/ — the buckets the asset register
reserved before these assets existed.

Why this exists alongside build_products_blender.py:
  The Blender script is the authoritative source pipeline and produces the
  editable .blend files. This producer guarantees the GLB geometry, the node
  split for movable parts and the material set are correct, testable and
  reproducible even where a Blender executable is unavailable. Both read the
  same spec, so they cannot diverge.

Output location follows the asset register, which reserved
    assets/pack/    PACK category (medicines and pharmaceutical packaging)
    assets/equip/   EQUIP category (clinical equipment)
    assets/elec/    ELEC category (computers and electronics)

Run:
    python3 tools/products/build_products_glb.py [--out assets]
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "furniture"))
from product_spec import ASSETS, MATERIALS          # noqa: E402
from glb_kit import build_asset                    # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CATEGORY_DIR = {"PROD": "pack", "EQUIP": "equip", "ELEC": "elec"}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "assets"))
    ap.add_argument("--report",
                    default=str(ROOT / "docs/production/PRODUCT_BUILD_REPORT.json"))
    args = ap.parse_args()

    out_root = Path(args.out)
    stats_all = []
    for asset_id, spec in ASSETS.items():
        glb, stats = build_asset(asset_id, spec, MATERIALS)
        target = out_root / CATEGORY_DIR[spec["category"]]
        target.mkdir(parents=True, exist_ok=True)
        path = target / f"{asset_id}.glb"
        path.write_bytes(glb)
        stats["path"] = str(path.relative_to(ROOT))
        stats["category"] = spec["category"]
        stats["size_m"] = list(spec["size"])
        stats["nodes_detail"] = [
            {"name": n, "kind": d.get("kind", "static"),
             "parts": len(d["parts"]), "pivot": [round(v, 4) for v in d["pivot"]]}
            for n, d in spec["nodes"].items()
        ]
        stats_all.append(stats)
        print(f"  {asset_id:34} {stats['triangles']:5} tris  {stats['nodes']:2} nodes  "
              f"{stats['materials']:2} mat  {stats['bytes'] / 1024:6.1f} KB")

    report = {
        "generated": "tools/products/build_products_glb.py",
        "spec": "tools/products/product_spec.py",
        "asset_count": len(stats_all),
        "total_triangles": sum(s["triangles"] for s in stats_all),
        "total_bytes": sum(s["bytes"] for s in stats_all),
        "total_nodes": sum(s["nodes"] for s in stats_all),
        "movable_nodes": sum(s["movable_parts"] for s in stats_all),
        "assets": stats_all,
    }
    Path(args.report).parent.mkdir(parents=True, exist_ok=True)
    Path(args.report).write_text(json.dumps(report, indent=2))

    print(f"\n{len(stats_all)} assets, {report['total_triangles']} triangles, "
          f"{report['total_nodes']} nodes ({report['movable_nodes']} movable), "
          f"{report['total_bytes'] / 1024:.1f} KB")
    print(f"report: {Path(args.report).relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
