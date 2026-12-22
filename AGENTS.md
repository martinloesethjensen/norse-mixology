# Working in this repo

`make` lists every command. Use the targets rather than the scripts behind them.

| Command | What it does |
|---|---|
| `make check` | The checks CI runs, except the build and Swift tests (bundled catalog, Xcode project drift) |
| `make test-swift` | NorseMixologyCore's Swift tests (macOS) |
| `make build` | Build the iOS app for the simulator, unsigned, as CI does (macOS) |
| `make project` / `make check-project` | Regenerate / verify `ios/NorseMixology.xcodeproj` from `ios/project.yml` |
| `make catalog` | Pull the published catalog into the three bundled copies |
| `make catalog-check` | Check the bundled copies agree and match their manifest (offline) |
| `make strings` | Refresh `Localizable.xcstrings` after a build in Xcode (macOS) |
| `make icons` | Render icon PNGs from the SVG masters in `ios/design/` |
| `make android` | Build the parked Android app |

## Rules

1. **Never edit the Xcode project by hand.** Edit `ios/project.yml`, run `make project` and commit
   both. CI fails on drift. Adding a file to the app target needs this; package files don't.
2. **Never edit the bundled catalog by hand.** `seed-data/`, `ios/NorseMixology/Resources/` (manifest,
   taxonomy, recipes) and the core test resources are written only by `make catalog`, from the
   published [norse-catalog](https://github.com/martinloesethjensen/norse-catalog). Catalog changes are
   made there; CI rejects copies that disagree or don't match their manifest. `make catalog` refuses a
   manifest not signed by a key in `CatalogConfig.signingKeys` (OpenSSL 3 needed: on macOS
   `brew install openssl@3` and set `OPENSSL`).
5. **Never change `CatalogConfig.signingKeys`** except to add or retire a key the owner made with
   `make keygen` in norse-catalog (see that repo's `docs/signing.md`). With no key the remote refresh
   fails closed, by design.
3. **The word "lime" is banned in app Swift files** (`EmberPaletteTests`); the catalog's fruit names are fine.
4. **New user-facing strings** go into `Localizable.xcstrings` via `make strings` after a build.
