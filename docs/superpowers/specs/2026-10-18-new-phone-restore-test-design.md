# New-Phone Restore Test — Design

**Date:** 2026-10-18
**Status:** Draft, pending review. Re-checked against `main` at `4c75fe3` on 2026-12-23.
**Scope:** iOS only. Roadmap item **E**, follow-up to the backup file ([backup design](2026-10-13-backup-design.md), built and merged). Core tests plus small fixes the tests turn up. No new screens.

---

## 1. Intent

The user's real case is getting a new iPhone: they restore from the old phone (iCloud backup or Quick Start) and expect everything to be there. Since roadmap item C that includes data that cannot be rebuilt: ratings, notes and photos, plus the cabinet, favourites and shopping list.

The backup-file design already says the store stays inside device backups and "verified by a test". What exists today is narrower than that:

- `StoreBackupCheck.ensureIncluded` clears the "excluded from backup" flag on **the store file only**. Its test uses a dummy file, not a real SwiftData store.
- Full-size photos are `@Attribute(.externalStorage)`, which SwiftData writes as separate files in a hidden folder beside the store. Nothing checks that folder.
- `CatalogBootstrapTests` prove the catalog rebuilds from the bundle. Nothing proves that favourites, takes and photos still resolve against the rebuilt catalog.

So the claim "a restored phone has everything" is currently believed, not shown. This work shows it, and fixes whatever the test finds.

## 2. Goals, non-goals, anti-goals

**Goals**
- One repeatable automated test (in `NorseMixologyCore`, runs with `swift test`, so CI runs it) that simulates a device restore end to end and passes only if every kind of user data comes back intact and reattached.
- A short manual checklist for the one thing automation cannot prove: Apple's real backup and restore.
- Carry the taste profile in the backup file, so a file restore on a new phone does not repeat the quiz (§8).
- Fix any gap the test exposes, within the backup rules below.

**Non-goals**
- iCloud sync (SwiftData + CloudKit). Separate sub-project.
- Testing Apple's backup service itself. The simulator cannot run it; the test models the documented rules.
- UI changes. Android.

**Anti-goals (a failure even if the tests are green)**
- A test that never exercises external storage: small photo data stays inside the store, so the test would pass while the real risk goes untested.
- A test that copies everything, so exclusion flags never matter.
- "Fixing" a failure by including the catalog in backups. The catalog stays excluded; it is rebuilt, not restored.

## 3. The restore simulation

A test helper builds a **restore image** from a live on-disk data folder and opens the app's store from it, the way a freshly restored phone would:

1. Create a real on-disk SwiftData store in a temporary folder with all five models (`CabinetItem`, `FavouriteRecipe`, `ShoppingItem`, `RecipeTake`, `RecipePhoto`), taken from one model list in `NorseMixologyCore` that the app's `ModelContainer` also uses, so the test and the app cannot drift apart when a model is added (my call, see §10), laid out like the app's Application Support folder, with the `Catalog` folder beside it (prepared the way the app does, so it carries the exclude flag).
2. Copy into a second, empty folder **only what iOS would back up**: skip anything whose `isExcludedFromBackup` is true (and everything under it), and skip `Caches` and `tmp`. Include the store file, its `-wal` and `-shm` files (or close the container first so they are folded in — builder's choice), the external-storage folder, and `Preferences`.
3. Open a new `ModelContainer` on the copied store and run the checks in §4.

The helper should apply the rule rather than hard-code a file list, so a future file in a new place is covered by the same rule.

## 4. What the test must show

Using realistic data (several of each record, notes with accents and emoji, ratings 0 to 5 in half steps, cabinet items marked running low, recipes that exist in the shipped catalog):

1. **Every record comes back with identical field values**, all five kinds.
2. **Photo bytes survive exactly.** The saved `full` data equals the restored `full` data, byte for byte, and so does the thumbnail.
3. **The photo really used external storage.** Before copying, assert the external-storage file exists on disk. Use photo data large enough to cross SwiftData's threshold (stored externally rather than inline; the threshold is a SwiftData detail the builder should confirm). This is the guard against a vacuous test.
4. **The whole store folder is in the backed-up set.** If the external-storage folder or its files carry an exclude flag, or `StoreBackupCheck` only protects the store file, extend the check so it covers the store and its external-storage files, and run it at launch as it is today. SwiftData may create the external-storage folder only when the first large photo is saved, after the launch check has run, so an extra re-check after the first photo is saved is acceptable. A small change in the app target is acceptable too; keep the logic itself in `NorseMixologyCore` (my call, see §10).
5. **The catalog is absent after restore and rebuilds offline.** The restore image contains no `Catalog` folder. Run `CatalogBootstrap` with no network (updater not involved) and the **real shipped bundle** (`seed-data`), and expect `.loaded`.
6. **Everything reattaches.** Every restored `recipeId` (favourites, takes, photos) resolves to a recipe in the rebuilt catalog, and every cabinet and shopping `ingredientStyleId` resolves to a style in its taxonomy. The test data uses real ids taken from the shipped catalog, not made-up ones.
7. **Preferences survive.** Because the restore image copies `Preferences`, save a taste profile and a set of pantry staples through an injected `UserDefaults` suite before copying, and expect the same profile (including `hasCompletedOnboarding`) and the same pantry to load from the copied preferences. Without this, copying `Preferences` would be decoration (my call, see §10).

## 5. Id stability guard

Favourites, takes, photos, cabinet and shopping rows all point at catalog ids. Those ids live in `seed-data/*.json` (they are version-5 UUIDs that the `norse-catalog` repo derives from the name, `uid("recipe:" + name)` in its `generate.py`, so renaming a recipe there gives it a new id). If a future catalog change regenerates or drops an id, a restored phone would show missing recipes even though the data is safe.

Add a guard test:
- A checked-in snapshot of every recipe id and every ingredient-style, family and category id in the shipped catalog (a test resource). Cabinet items store all three kinds of ingredient id, and matching groups by the family id. `scripts/update-catalog-ids.py`, run by `make catalog`, adds new ids; nothing removes one.
- The test fails if any id in the snapshot is missing from the shipped catalog, unless it is listed in an explicit **retired ids** list with a one-line reason. The first snapshot is simply the current shipped catalog. History check (2026-12-23): two recipe ids have been dropped, both by the trademark rename of 2026-12-09 (Dark 'n' Stormy `8e8cc766-a738-5aa7-b0c5-07872048127c` became Stormy Highball; Bacardi Cocktail `f2e96480-2c92-5e18-9554-ecb3186af8c6` became Rum Grenadine Sour). They start on the retired list. The app has not been released, so only test data can point at them. No taxonomy style id has been dropped. New ids are always allowed; adding them means regenerating the snapshot, which the failing message should say how to do.

This guard sees the catalog bundled in this repo. It does not see a signed catalog downloaded at runtime (off until a signing key exists); keeping ids stable there is `norse-catalog`'s job.

The existing behaviour for a recipe that really is gone (a take restores with its cached name, a favourite shows dimmed) stays as the backup design specifies. This guard is about not losing ids by accident.

## 6. Failure modes

| Failure | Expected | Covered by |
|---|---|---|
| Photo data too small to go external | Test fails its own setup | §4.3 |
| Store copied without its `-wal` / `-shm` | Recent records missing | Helper copies them or closes the container first; check §4.1 |
| External-storage folder missing or excluded | Photo row exists but image is empty | §4.2 byte comparison, §4.4 |
| Catalog missing, no network | Rebuilt from bundle | §4.5 |
| Shipped catalog loses an id | Guard fails the build | §5 |
| Id dropped on purpose | Listed as retired with a reason | §5 |

## 7. Manual check (cannot be automated)

The simulator cannot run Apple's backup. The automated test proves the app stores data where backups include it; it does not prove Apple restores it. Record a short checklist in the build notes for the next real phone move or a Finder backup and restore of a device: open Settings, Cabinet, Favourites, Shopping, a recipe with a take and photos, and confirm each is present and the photos open full size; confirm the catalog loads without a network.

## 8. Taste profile in the backup file (included, decided by the author)

Today the quiz answers live in `UserDefaults` and are left out of the `.nmbackup` file by choice. A device restore keeps them; a file restore on a new phone would show the quiz again. The author decided to include the profile in this build. It is a separate small piece from §3 to §7 and can be planned and tested on its own.

- Add an optional `tasteProfile` object to the manifest (the five axes and `hasCompletedOnboarding`). `formatVersion` stays at its current value, 2: older readers ignore unknown keys (backup design §2) and a newer reader treats a missing key as "no profile".
- Export writes the profile only if it holds real answers (onboarding completed and at least one axis away from the neutral 0.5). A skipped or never-completed profile is not worth carrying.
- Restore rule, in keeping with "never overwrite": apply the backed-up profile unless the phone's own profile already holds real answers. A neutral profile counts as no answers, whether it is a never-completed one or the neutral completed profile that Skip, or an upgrade of an existing install, saves. **This rule is my call**; the author chose to include the profile but did not weigh in on the rule. I first wrote it as "only if onboarding is not completed", then found that on a new phone the quiz must be finished or skipped before Settings (where Restore lives) can be reached, so that wording would almost never apply; hence the neutral-counts-as-empty version.
- The restore summary counts the profile (for example "Taste profile restored"), and an empty restore still reads "Already up to date" when nothing changed.
- The quiz is skipped on that phone only when a completed profile was restored; nothing else changes the onboarding path.
- Restore is started from Settings, which holds its own copy of the profile and pantry. Settings must reload them when a restore finishes, or the next slider move saves the old neutral profile over the restored one.
- First run is now two steps (quiz, then pantry). A profile restored while the quiz is up skips the quiz and goes on to the pantry step, unless the same restore also brought a pantry (see below).
- Tests: a backup round trip carries the profile; restoring onto a phone whose profile holds real answers leaves it alone; restoring onto a phone with no profile, or a neutral one, applies it, and if the quiz is on screen it closes; an older backup file with no `tasteProfile` still restores everything else; a backup with a malformed profile is refused as damaged rather than half-applied.

### Pantry staples in the backup file (added 2026-12-23, decided by the author)

Pantry staples arrived after this spec was first written and live in `UserDefaults` like the taste profile, so a device restore keeps them and the file did not carry them.

- Optional `pantry` array of staple raw values in the manifest. Export writes it only when the pantry is not empty. `formatVersion` stays 2.
- Restore **adds** the backed-up staples to the ones on the phone and never removes one (the never-delete rule). As with a deleted favourite, restoring again brings back a staple the user unticked.
- A staple this app does not know is ignored, as `PantryStore` already does. A `pantry` that is not a list of strings makes the file damaged.
- The summary counts the staples, and a restore that only adds staples is not "Already up to date".
- Nothing on screen may later save a stale pantry over a restored one: Settings reloads it, and during first run the pantry step is skipped or left behind when the restore brought staples that would otherwise be overwritten by Continue.
- Tests: round trip, empty pantry omitted, add without removing, second restore changes nothing, unknown staple ignored, malformed refused, failed save leaves the pantry untouched.

## 9. Left to the builder

Test helper and file names, whether to close the container or copy `-wal`/`-shm`, the exact photo size, the snapshot file format and location, and how the id snapshot is regenerated.

## 10. Calls I made (for the author to check)

- A shared model list in Core, used by the app container and the test, instead of a test-only list that could drift.
- The restore test also checks that `Preferences` (taste profile and onboarding flag) survive the copy.
- If the backed-up set turns out to miss external-storage files, the fix may touch the app target a little and may re-check after the first photo save; the logic stays in Core.
- The id snapshot starts as the current shipped catalog.
- The restore rule for the taste profile (§8): apply unless the phone already holds real answers (neutral counts as none), and export only a profile with real answers.

## 11. Out of scope

iCloud sync, scheduled or automatic backups, encrypting the file, testing on a physical device in CI, changing the catalog's exclusion from backup, and Android.
