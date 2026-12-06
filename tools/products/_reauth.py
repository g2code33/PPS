"""Replace whole ASSETS[...] blocks in product_spec.py by brace-matching.

Used by the re-authoring pass; kept because hand-editing a nested dict with
str.replace silently no-ops, which is a known failure mode in this repo.
"""
import pathlib
import sys

SPEC = pathlib.Path(__file__).resolve().parent / "product_spec.py"


def replace_asset(text: str, asset_id: str, block: str) -> str:
    marker = f'ASSETS["{asset_id}"] = {{'
    i = text.index(marker)
    j = text.index("{", i)
    depth = 0
    k = j
    while True:
        ch = text[k]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                break
        k += 1
    return text[:i] + block.strip("\n") + text[k + 1:]


def apply(blocks: dict) -> None:
    text = SPEC.read_text()
    for aid, block in blocks.items():
        text = replace_asset(text, aid, block)
    SPEC.write_text(text)
    print(f"rewrote {len(blocks)} asset block(s)")
