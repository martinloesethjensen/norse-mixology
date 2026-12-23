#!/usr/bin/env python3
"""Adds newly shipped catalog ids to the id snapshot the core tests guard.

    python3 scripts/update-catalog-ids.py

Reads the bundled catalog in ios/NorseMixology/Resources/ and adds every recipe,
ingredient-style, family and category id missing from the core test resource catalog-ids.json, keeping it
sorted. It never removes or retires an id: user data points at them, so a dropped id
must fail CatalogIdSnapshotTests until someone adds it to `retired` by hand, with a
reason. scripts/sync-catalog.sh runs this. Standard library only.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "ios/NorseMixology/Resources"
SNAPSHOT = ROOT / "ios/Packages/NorseMixologyCore/Tests/NorseMixologyCoreTests/Resources/catalog-ids.json"


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> int:
    # A missing snapshot is an error: starting a new one would forget every dropped id.
    if not SNAPSHOT.is_file():
        print(f"{SNAPSHOT.relative_to(ROOT)} is missing; restore it from git.", file=sys.stderr)
        return 1

    categories = load(CATALOG / "taxonomy.json")
    families = [family for category in categories for family in category["families"]]
    shipped = {
        "recipes": [r["id"] for r in load(CATALOG / "recipes.json")],
        "styles": [s["id"] for family in families for s in family["styles"]],
        "families": [family["id"] for family in families],
        "categories": [category["id"] for category in categories],
    }
    snapshot = load(SNAPSHOT)
    added = {}
    for kind, ids in shipped.items():
        new = {i.lower() for i in ids} - {i.lower() for i in snapshot[kind]}
        snapshot[kind] = sorted(snapshot[kind] + list(new), key=str.lower)
        added[kind] = len(new)
    snapshot["retired"].sort(key=lambda entry: entry["id"].lower())

    text = json.dumps(snapshot, indent=2, ensure_ascii=False) + "\n"
    if text != SNAPSHOT.read_text(encoding="utf-8"):
        SNAPSHOT.write_text(text, encoding="utf-8")
    print("Catalog id snapshot, ids added: " + ", ".join(f"{name} {count}" for name, count in added.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
