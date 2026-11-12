#!/usr/bin/env python3
"""Check that every shop entry points to a real, purchasable cosmetic."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "game/shop/shop_catalog.gd"
ACCESSORIES = ROOT / "game/character/accessories"


def validate() -> list[str]:
    source = CATALOG.read_text(encoding="utf-8")
    ids = re.findall(r'^\s{4}"([a-z_]+)":\s*\{', source, re.MULTILINE)
    errors: list[str] = []
    if not ids:
        return ["No items found in shop catalog"]
    if len(set(ids)) != len(ids):
        errors.append("Duplicate IDs in shop catalog")
    for item_id in ids:
        path = ACCESSORIES / f"{item_id}.tres"
        if not path.is_file():
            errors.append(f"{item_id}: .tres file missing")
            continue
        data = path.read_text(encoding="utf-8")
        if f'id = "{item_id}"' not in data:
            errors.append(f"{item_id}: resource ID does not match")
        match = re.search(r'^price\s*=\s*(\d+)$', data, re.MULTILINE)
        if match is None or int(match.group(1)) <= 0:
            errors.append(f"{item_id}: missing or invalid price")
        cat = re.search(r'^category\s*=\s*"([^"]+)"$', data, re.MULTILINE)
        if cat is None or cat.group(1) not in ("head", "face", "extra"):
            errors.append(f"{item_id}: category must be head, face or extra")
        ref = re.search(r'^\[ext_resource type="PackedScene"[^\n]*path="res://([^"]+)"', data, re.MULTILINE)
        if not ref:
            errors.append(f"{item_id}: missing mesh resource")
            continue
        mesh = ROOT / ref.group(1)
        if not mesh.is_file():
            errors.append(f"{item_id}: model missing: {mesh.relative_to(ROOT)}")
        if mesh.suffix not in (".tscn", ".glb"):
            errors.append(f"{item_id}: unsupported model type {mesh.suffix}")
    print(f"Catalog: {len(ids)} items validated")
    return errors


if __name__ == "__main__":
    import sys
    failures = validate()
    for failure in failures:
        print(f"ERROR: {failure}", file=sys.stderr)
    sys.exit(1 if failures else 0)
