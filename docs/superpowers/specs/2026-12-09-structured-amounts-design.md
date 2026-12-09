# Structured Amounts — Design

**Date:** 2026-12-09
**Status:** Implemented 2026-12-09. Core tests run in CI; the UI hasn't been checked on a device yet.
**Scope:** iOS only. Issue #4. Covers ml/oz display and batch scaling. Shopping quantities come later.

---

## 1. Goal and decisions

The catalog already publishes a structured amount on every ingredient line, next to the display string:

```json
{ "amount": "22ml", "quantity": 22.0, "unit": "ml" }
```

The validator allows the units `ml dash tsp pinch leaf sprig piece top`. A `top` line has a `null` quantity. The app still showed `amount` verbatim, so it couldn't convert to ounces or scale for a batch.

| Decision | Choice | Why |
|---|---|---|
| Model | `RecipeIngredient.quantity: Double?` and `unit: IngredientUnit?`; `amount` stays | `amount` is the fallback and the source of a piece's noun ("1 wedge") |
| Decoding | Lenient on the two new keys only | An unknown unit or a bad quantity drops both keys, never the recipe or the catalog. A future unit (e.g. `barspoon`) shows its `amount` on older apps |
| Storage | `quantity REAL` and `unit TEXT` on `recipe_ingredient`; `CatalogSchema.version` 1 → 2 | The bootstrap rebuilds a database whose version differs, from the bundled catalog. The updater re-fetches the remote catalog as usual |
| Ounces | 30 ml = 1 oz, rounded to the nearest ¼ ⅓ ½ ⅔ ¾; pours under 6 ml in teaspoons | Bartender measures, not 29.57 ml. 22 ml → ¾ oz, 45 ml → 1½ oz, 5 ml → 1 tsp |
| Scaling | `servings` 1…12, multiplied before rounding | 22.5 ml × 6 = 4½ oz, not 6 × ¾ |
| Counted units | Multiply and pluralise (dash/dashes, leaf/leaves); `piece` keeps the catalog noun | "1 wedge" × 2 → "2 wedges" |
| `top` | Never scales | |
| No structured amount | `amount`, plus "× N" when scaled | Never silently understated |
| Base spirit | `AmountParsing` uses `quantity` when `unit == .ml`, else the old string parse | Same answers for today's catalog; robust to future display strings |
| Preference | `@AppStorage("volumeUnit")`: `ml` (default) or `oz` | A display preference, like the pantry. No SwiftData change and not in backups |
| Batch size | `@State` on the recipe screen; resets when it closes | A "make 6" is for tonight, not a setting |

## 2. Core (`NorseMixologyCore`)

- `Models/Recipe.swift`:
  - `IngredientUnit`;
  - the new fields on `RecipeIngredient`, defaulting to `nil` in `init`;
  - custom `init(from:)`;
  - `validated(quantity:unit:)`, shared with the DB reader.
- `Models/IngredientAmount.swift`:
  - `VolumeUnit`;
  - `AmountFormatter.display(_:servings:volume:)`.
- Catalog: the schema, importer and reader carry the two columns.

## 3. App

- **Settings → Recipes → Measurements:** a picker for millilitres or ounces. Its footer explains the rounding.
- **Recipe screen:** a "Makes N" stepper beside the Ingredients heading. It wraps below the heading at large text sizes.
- **`IngredientRowView`:** formats its line with `AmountFormatter`.

New strings: "Makes %lld", "Number of drinks", "Measurements", "Millilitres (ml)", "Ounces (oz)", "Recipes" and the footer. Run `ios/scripts/sync-strings.sh` after a build. The formatter's unit words ("dashes", "oz") aren't localised yet, like the catalog's own strings.

## 4. Tests

`IngredientAmountTests` covers:

- a test per unit;
- the oz fraction table;
- teaspoon fallback;
- scale-before-round;
- clamping;
- unstructured fallback;
- decoding: old catalog, unknown unit, invalid quantities, `top` with a stray quantity;
- an encode round trip;
- every catalog line formatting like its `amount` at one serving, with "2 dash" becoming "2 dashes".

`CatalogDatabaseTests.testRoundTripEqualsTheJSONLoaders` already compares the database with the JSON, so it now covers the new columns too.

## 5. Later

- **Shopping quantities:** sum the structured amounts across listed recipes. The shopping list is per style today, with no amounts.
- **Possible `barspoon` unit:** it needs a catalog validator change first.
