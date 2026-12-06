"""Normalise every asset's declared `size` / `origin` to its measured geometry.

Authoring rule (docs/production/ASSET_STANDARD.md): the local origin is the
base-centre of the object's own bounding box, so an asset drops onto a shelf at
z = 0 with no rotation. `size` must therefore be the true measured extent —
otherwise collision, shelf pitch and placement maths all inherit a guess.

This script asserts the authorship rules it cannot fix (geometry reaching below
z = 0), then writes back the measured size and the measured footprint centre.
Run it after any geometry edit, then rebuild and re-verify.
"""
import math
import pathlib
import re
import sys

sys.path.insert(0, "tools/products")
from product_spec import ASSETS
from _bbox import node_bbox

SPEC = pathlib.Path("tools/products/product_spec.py")
text = SPEC.read_text()
changed = []
for aid, s in ASSETS.items():
    lo, hi = [math.inf] * 3, [-math.inf] * 3
    for nd in s["nodes"].values():
        nlo, nhi = node_bbox(nd)
        for k in range(3):
            lo[k], hi[k] = min(lo[k], nlo[k]), max(hi[k], nhi[k])
    if lo[2] < -1e-6:
        raise SystemExit(f"{aid}: geometry reaches z={lo[2]:.4f}, below the floor plane")
    size = tuple(round(hi[k] - lo[k], 4) for k in range(3))
    # origin = the base centre of the MEASURED footprint. Not size/2: a rolled
    # cuff or a handset makes the silhouette asymmetric, and placement needs the
    # real centre, not the centre of a bounding box that assumes symmetry.
    origin = (round((lo[0] + hi[0]) / 2, 4), round((lo[1] + hi[1]) / 2, 4), 0.0)
    if (size == tuple(round(v, 4) for v in s["size"])
            and origin == tuple(round(v, 4) for v in s["origin"])):
        continue
    old = f'ASSETS["{aid}"] = {{'
    i = text.index(old)
    head = text[i:i + 400]
    new_head = re.sub(r'"size": \([^)]*\)', f'"size": {size}', head, count=1)
    new_head = re.sub(r'"origin": \([^)]*\)', f'"origin": {origin}', new_head, count=1)
    if new_head == head:
        raise SystemExit(f"{aid}: could not find size/origin to rewrite")
    text = text[:i] + new_head + text[i + 400:]
    changed.append(f"{aid}: {s['size']} -> {size}, origin {s['origin']} -> {origin}")
SPEC.write_text(text)
print("\n".join(changed) or "nothing to change")
print(f"{len(changed)} asset declaration(s) normalised")
