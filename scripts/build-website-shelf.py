#!/usr/bin/env python3
"""Writes website/shelf.js: the bottles on the landing page's shelf and every catalog
recipe they can make, from the bundled catalog (seed-data/). Run it with
`make website-shelf` after `make catalog`.

A recipe is included when all its required ingredients are on the shelf or in PANTRY,
which the page says it takes for granted. Exact ingredients only: no substitutions.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Catalog style name, short label, bottle drawing, drink colour (DrinkTint).
BOTTLES = [
    ("London Dry Gin", "Gin", "round", "clear"),
    ("Neutral Vodka", "Vodka", "tall", "clear"),
    ("White/Blanco Rum", "White rum", "tall", "clear"),
    ("Blanco Tequila", "Tequila", "square", "clear"),
    ("Bourbon", "Bourbon", "square", "amber"),
    ("Rye Whiskey", "Rye", "round", "amber"),
    ("Sweet/Rosso Vermouth", "Sweet vermouth", "wine", "red"),
    ("Dry Vermouth", "Dry vermouth", "wine", "gold"),
    ("Orange Triple Sec", "Triple sec", "square", "gold"),
    ("Bitter Aperitif", "Bitter aperitif", "tall", "red"),
    ("Angostura Bitters", "Angostura", "dropper", "amber"),
    ("Coffee Liqueur", "Coffee liqueur", "round", "coffee"),
]
# Sugar, soda water, lemons, limes and oranges: PantryStaple's styles for them.
PANTRY = {
    "Simple Syrup", "Demerara Syrup", "Sugar Rim", "Club Soda",
    "Fresh Lemon", "Fresh Lime", "Lemon Juice", "Lime Juice", "Lemon Twist", "Lime Wedge",
    "Fresh Orange", "Orange Juice", "Orange Wheel", "Orange Twist",
}
# The strongest colour among a drink's bottles and orange juice wins.
STRENGTH = ["coffee", "red", "orange", "amber", "gold", "clear"]


def main():
    taxonomy = json.loads((ROOT / "seed-data/taxonomy.json").read_text())
    recipes = json.loads((ROOT / "seed-data/recipes.json").read_text())
    names = {s["id"]: s["name"] for c in taxonomy for f in c["families"] for s in f["styles"]}
    for style in [b[0] for b in BOTTLES] + sorted(PANTRY):
        assert style in names.values(), f"{style!r} is not in the catalog"

    index = {style: i for i, (style, *_) in enumerate(BOTTLES)}
    drinks = []
    for recipe in recipes:
        needs = [names[i["ingredientStyleId"]] for i in recipe["ingredients"] if not i["isOptional"]]
        bottles = sorted({index[n] for n in needs if n in index})
        if not bottles or any(n not in index and n not in PANTRY for n in needs):
            continue
        tints = {BOTTLES[i][3] for i in bottles} | ({"orange"} if "Orange Juice" in needs else set())
        drinks.append({
            "name": recipe["name"],
            "glass": recipe["glassType"],
            "tint": min(tints, key=STRENGTH.index),
            "needs": bottles,
        })

    bottles = [{"label": label, "shape": shape, "tint": tint} for _, label, shape, tint in BOTTLES]
    out = "// Written by scripts/build-website-shelf.py from seed-data/. Don't edit by hand.\n"
    for name, rows in (("BOTTLES", bottles), ("DRINKS", drinks)):
        lines = ",\n".join("  " + json.dumps(r, ensure_ascii=False) for r in rows)
        out += f"const {name} = [\n{lines},\n];\n"
    (ROOT / "website/shelf.js").write_text(out)
    print(f"website/shelf.js: {len(bottles)} bottles, {len(drinks)} drinks")


if __name__ == "__main__":
    main()
