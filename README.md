# Norse Mixology

A mixology app where you tell it what's in your cabinet and it finds the cocktails you can make — with smart substitution for what you're missing, computed entirely on-device.

## Platforms

| Platform | Location | Stack |
|---|---|---|
| iOS / iPadOS | [`ios/`](ios/) | Swift, SwiftUI, SwiftData, min iOS 17 |
| Android (**parked**) | [`android/`](android/) | Kotlin, Jetpack Compose, Room, min API 26 |

**Android is parked** until after the iOS launch ([#3](https://github.com/martinloesethjensen/norse-mixology/issues/3)). The code stays in the repo and still builds, but new features are iOS-only and aren't ported. The parity backlog is tracked in #3 and #2.

## Architecture

Local-first with no backend. The ingredient taxonomy and recipe catalog (`taxonomy.json` / `recipes.json`) ship in the app, and the recipe-matching/substitution engine runs entirely on-device. On iOS the catalog also refreshes from a static, hash-verified copy published by the [`norse-catalog`](https://github.com/martinloesethjensen/norse-catalog) repo. The refresh is a plain download: no cabinet, favourites or other user data is sent. A Rust backend for sync and shared content updates is planned for a later release; see `NORSE_MIXOLOGY_BUILD.md` at the repo root for the full architecture reference.

## Local development

### iOS

Requires Xcode and [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
make project        # regenerates ios/NorseMixology.xcodeproj from ios/project.yml
open ios/NorseMixology.xcodeproj
```

Run `make` to list the other commands (tests, catalog sync, strings, icons); `AGENTS.md` has the rules.

### Android

Requires Android Studio (or the `android` CLI) with SDK platform 26+.

```bash
make android        # cd android && ./gradlew :app:assembleDebug
```

## Website

[`website/`](website/) is the landing page and privacy policy at [norsemixology.app](https://norsemixology.app): plain HTML, CSS and JavaScript, no build step. The front page is `index.html`, `home.css` and `site.js`; its app screens in `screens/` are real screenshots, so retake them when those screens change. Merging a change to it publishes it. `make website` serves it locally, and `make website-shelf` rebuilds the front page's drinks from the bundled catalog.

**Keep `website/privacy/index.html` true.** Any change to what the app stores, sends or downloads needs the matching change there, before that version ships. It isn't published for now: `website.yml` leaves it out until the app is close to release.

## Docs

`NORSE_MIXOLOGY_BUILD.md` is the living architecture reference this repo is built against. Full design rationale, the ingredient taxonomy, and per-phase build checklists live in the project's Obsidian vault.
