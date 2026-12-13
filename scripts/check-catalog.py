#!/usr/bin/env python3
"""Checks the app's bundled catalog without touching the network.

    python3 scripts/check-catalog.py

The catalog is bundled three times: seed-data/ (Android), the iOS app resources and the
core package's test resources. scripts/sync-catalog.sh is the only thing that should
write them. This fails if the copies differ from each other, or if taxonomy.json or
recipes.json no longer match the SHA-256 and size in the bundled manifest.json (a
hand edit). Standard library only.
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COPIES = {
    "seed-data": ROOT / "seed-data",
    "iOS resources": ROOT / "ios/NorseMixology/Resources",
    "core test resources": ROOT / "ios/Packages/NorseMixologyCore/Tests/NorseMixologyCoreTests/Resources",
}
# The test resources hold no manifest.
FILES = {"manifest.json": ["seed-data", "iOS resources"],
         "taxonomy.json": list(COPIES), "recipes.json": list(COPIES)}


def main() -> int:
    errors = []
    for name, holders in FILES.items():
        contents = {}
        for holder in holders:
            path = COPIES[holder] / name
            if not path.is_file():
                errors.append(f"{path.relative_to(ROOT)} is missing")
                continue
            contents[holder] = path.read_bytes()
        if len(set(contents.values())) > 1:
            errors.append(f"{name} differs between {', '.join(contents)}")

    manifest_path = COPIES["iOS resources"] / "manifest.json"
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        for key in ("taxonomy", "recipes"):
            path = COPIES["iOS resources"] / f"{key}.json"
            if not path.is_file():
                continue
            data = path.read_bytes()
            entry = manifest.get(key, {})
            if hashlib.sha256(data).hexdigest() != entry.get("sha256"):
                errors.append(f"{key}.json does not match the sha256 in manifest.json (edited by hand?)")
            if len(data) != entry.get("bytes"):
                errors.append(f"{key}.json is {len(data)} bytes; manifest.json says {entry.get('bytes')}")

    if errors:
        print("Bundled catalog check failed:", *errors, sep="\n  ", file=sys.stderr)
        print("Run 'make catalog' to re-sync from the published catalog.", file=sys.stderr)
        return 1
    print(f"Bundled catalog OK: {manifest['contentVersion']}, generated {manifest['generatedAt']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
