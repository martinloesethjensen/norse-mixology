# New-Phone Restore Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove a restored phone has every kind of user data intact and reattached to the rebuilt catalog, close any gap the proof finds, and carry the taste profile and pantry staples in the `.nmbackup` file.

**Architecture:** A test-side "restore image" helper copies only what iOS would back up from a real on-disk SwiftData store into a fresh folder; tests then reopen it, rebuild the catalog from the shipped bundle offline, and check records, photo bytes, preferences and id resolution. A snapshot test guards catalog ids. The backup file gains an optional `tasteProfile` field, restored only onto a phone with no real answers, and an optional `pantry` field whose staples are added to the phone's.

**Tech Stack:** Swift 5.9, SwiftData, XCTest (`swift test` in `ios/Packages/NorseMixologyCore`), SwiftUI app target, AppleArchive (existing).

**Spec:** `docs/superpowers/specs/2026-10-18-new-phone-restore-test-design.md` (read it with this plan; related: `2026-10-13-backup-design.md`, `2026-10-06-pantry-staples-design.md`).

**Baseline:** re-checked against `main` at `4c75fe3` on 2026-12-23: 397 core tests pass and `make build` succeeds. Read `AGENTS.md` first.

## Global Constraints

- iOS only. Android is paused; touch nothing under `android/`.
- The catalog stays excluded from backups. Never "fix" a failure by including it.
- Restore never deletes anything on the phone and never half-applies: a failed save rolls back and leaves preferences untouched.
- `BackupManifest.formatVersion` stays `2`; the new `tasteProfile` field is optional and additive (older readers ignore unknown keys, newer readers treat a missing key as "no profile").
- Restore rule for the taste profile: apply the backed-up profile unless the phone's own profile already holds real answers. "Real answers" = `hasCompletedOnboarding == true` and at least one axis not exactly `0.5`. A neutral profile counts as none.
- Export writes the profile only when it holds real answers, and the pantry only when it is not empty.
- Restore rule for the pantry: the result is the union of the phone's staples and the backup's. Never remove one. Unknown staple values are ignored. Applied only after the store save succeeds.
- Test photo data must be large enough that SwiftData stores it externally; every test that relies on that first asserts the external file exists.
- No new Swift files in the app target (`ios/NorseMixology`). If one turns out to be needed: never edit the Xcode project by hand; run `make project` and commit the result. All new files below are in `NorseMixologyCore` (a Swift package).
- Never edit the bundled catalog by hand; only `make catalog` writes it.
- Core test command: `make test-swift` (or `swift test --filter <Name>` in `ios/Packages/NorseMixologyCore`). App build check: `make build`.
- Commit messages end with `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.

## Review Focus

Inputs and conditions the spec implies that no task's headline tests would otherwise exercise; each has its pinning test in the owning task.

1. A backup whose taste profile has an out-of-range or non-finite axis must be refused as damaged, not applied (Task 6).
2. Restoring the same file twice, after the user has answered the quiz in between, must not overwrite the new answers (Task 7).
3. A backup that holds only a taste profile (empty store parts) must still apply it and not report "Already up to date" (Task 7).
4. A restore whose store save fails must leave the stored taste profile untouched (Task 7).
5. A restore that applies a profile while the quiz is on screen must move on to the pantry step (Task 8, simulator check).
6. After a restore from Settings, moving a taste slider or a pantry toggle must not write the old values back (Task 8, simulator check).
7. Continue on the first-run pantry step must not overwrite a pantry that a restore just added (Task 8, simulator check).

---

## File Structure

- Create `Sources/NorseMixologyCore/Persistence/AppSchema.swift`: the one list of persistent models.
- Modify `Sources/NorseMixologyCore/Backup/StoreBackupCheck.swift`: cover the whole store folder.
- Modify `Sources/NorseMixologyCore/ViewModels/RecipeTakeViewModel.swift`: re-check backup inclusion after photos are added.
- Modify `Sources/NorseMixologyCore/Models/UserTasteProfile.swift`: `hasRealAnswers`.
- Modify `Backup/BackupManifest.swift`, `BackupWriter.swift`, `BackupReader.swift`, `BackupMerger.swift`, `ViewModels/BackupViewModel.swift`: the taste profile and pantry in the file.
- Create tests: `RestoreImage.swift` (helper), `RestoreImageTests.swift`, `NewPhoneRestoreTests.swift`, `CatalogIdSnapshotTests.swift`, `Resources/catalog-ids.json`, `BackupTasteProfileTests.swift`.
- Modify app: `NorseMixologyApp.swift`, `ContentView.swift`, `Settings/SettingsView.swift`, `Settings/RestoreSummarySheet.swift`, `Localizable.xcstrings`; docs `NORSE_MIXOLOGY_BUILD.md`.

All Core paths are under `ios/Packages/NorseMixologyCore/`; tests under `Tests/NorseMixologyCoreTests/`.

---

### Task 1: One shared model list

**Files:**
- Create: `Sources/NorseMixologyCore/Persistence/AppSchema.swift`
- Modify: `ios/NorseMixology/NorseMixologyApp.swift` (the `ModelContainer` call), `ios/NorseMixology/ContentView.swift` and `ios/NorseMixology/Settings/SettingsView.swift` (preview containers), `Tests/NorseMixologyCoreTests/BackupTestSupport.swift` (`BackupTestStore.schema`)
- Test: `Tests/NorseMixologyCoreTests/AppSchemaTests.swift`

**Interfaces:**
- Produces: `public enum AppSchema { public static let models: [any PersistentModel.Type]; public static var schema: Schema }`

- [ ] **Step 1: Write `AppSchemaTests.testSchemaListsEveryStoredModel`**: assert `Set(AppSchema.schema.entities.map(\.name))` equals `["CabinetItem", "FavouriteRecipe", "ShoppingItem", "RecipeTake", "RecipePhoto"]`.
- [ ] **Step 2: Run** `swift test --filter AppSchemaTests`. Expected: FAIL (`AppSchema` not defined).
- [ ] **Step 3: Implement `AppSchema`** in the file above with exactly those five types; `schema` is `Schema(models)`.
- [ ] **Step 4: Use it.** App: `ModelContainer(for: AppSchema.schema)` (default configuration, same store as before). Previews in `ContentView.swift` and `SettingsView.swift` likewise. `BackupTestStore.schema` becomes `AppSchema.schema`.
- [ ] **Step 5: Run** `make test-swift` then `make build`. Expected: all pass, build exits 0.
- [ ] **Step 6: Commit** `core: one shared model list for the app and the tests`.

---

### Task 2: Restore image helper

**Files:**
- Create: `Tests/NorseMixologyCoreTests/RestoreImage.swift`
- Test: `Tests/NorseMixologyCoreTests/RestoreImageTests.swift`

**Interfaces:**
- Produces (test target): `enum RestoreImage { static func make(from source: URL, to destination: URL) throws }` — copies the tree at `source` into `destination` the way an iOS device backup would: skips any item whose `isExcludedFromBackup` is true (and, for a directory, everything under it), skips top-level `Caches` and `tmp` folders, copies everything else including dot-folders. Applies the rule to each item rather than listing file names.

- [ ] **Step 1: Write the helper's tests** in `RestoreImageTests`:
  - `testAFlaggedFolderAndEverythingInsideIsSkipped`: folder `Catalog` flagged excluded with `catalog.sqlite` inside → absent from the image.
  - `testAFlaggedFileIsSkippedButSiblingsAreCopied`.
  - `testCachesAndTmpAreSkipped` and `testHiddenFoldersAreCopied` (a `.store_SUPPORT/_EXTERNAL_DATA/x` file is present).
  - `testFileContentsAreIdentical`.
- [ ] **Step 2: Run** `swift test --filter RestoreImageTests`. Expected: FAIL (helper missing).
- [ ] **Step 3: Implement `RestoreImage.make`** with a recursive walk using `FileManager` and `URLResourceValues(.isExcludedFromBackupKey, .isDirectoryKey)`; do not follow symlinks.
- [ ] **Step 4: Run** the filter. Expected: PASS.
- [ ] **Step 5: Commit** `tests: a restore-image helper that applies the backup exclusion rule`.

---

### Task 3: The new-phone restore test

**Files:**
- Test: `Tests/NorseMixologyCoreTests/NewPhoneRestoreTests.swift`

**Interfaces:**
- Consumes: `RestoreImage.make`, `AppSchema.schema`, `BackupFixtures`/`BackupTestStore` patterns, `CatalogPaths`, `CatalogBootstrap.run(paths:bundled:)`, `BundledCatalog`, `LoadedCatalog`, `TaxonomyIndex(categories:)`, `TasteProfileStore.save(_:defaults:)`/`load(defaults:)`, `TestImages` if useful. Read the shipped catalog the way `AppBundleCatalogTests.appResource` does (`ios/NorseMixology/Resources/{manifest,taxonomy,recipes}.json`, not the test copies).
- Produces: a private fixture inside this file, `makeLiveFolder() throws -> LiveFolder`, reused by Task 4's test: builds a temp root with `Library/Application Support/` containing the SwiftData store (explicit URL `store.sqlite`, schema `AppSchema.schema`), a `Catalog` folder prepared through `CatalogPaths.prepareDirectory()` so it carries the exclude flag, and `Library/Preferences/` holding a `UserDefaults(suiteName:)` plist.

Test data: real ids from the shipped catalog (three recipe ids, two style ids), a take with accents, emoji and rating 3.5, a favourite, a shopping item, two cabinet items (one with `isRunningLow: true`), and one photo whose `full` is about 400 KB of non-repeating bytes with a small `thumbnail`.

- [ ] **Step 1: Write the tests**, each building the live folder, closing/releasing the container (so WAL is folded in; if you copy `-wal`/`-shm` instead, say so in a comment), running `RestoreImage.make` into a fresh root, and opening a new `ModelContainer` on the copied store:
  - `testFixtureReallyUsesExternalStorage`: before the copy, a file of about the photo's size exists under the store's hidden support folder. Fails the build if SwiftData kept the data inline.
  - `testEveryRecordComesBackWithTheSameValues`: all five kinds, field by field.
  - `testPhotoBytesSurviveExactly`: restored `full` and `thumbnail` equal the saved data.
  - `testTheCatalogFolderIsNotInTheRestoreImage`.
  - `testCatalogRebuildsOfflineFromTheShippedBundle`: bootstrap with fresh `CatalogPaths` and the shipped bundle returns `.loaded` with `meta.source == .bundled`.
  - `testRestoredRecordsStillPointAtRealRecipesAndStyles`: every favourite/take/photo `recipeId` is in `catalog.recipes.map(\.id)`; every cabinet and shopping `ingredientStyleId` is in `TaxonomyIndex(categories: catalog.categories).stylesById`.
  - `testPreferencesSurviveTheCopy`: save `UserTasteProfile(sweetness: 0.85, bitterness: 0.15, citrus: 0.5, smokiness: 0.85, herbal: 0.15, hasCompletedOnboarding: true)` through the suite, copy, load from the copied plist's suite; equals the original; also save `[.sugar, .lemonsAndLimes]` with `PantryStore.save(_:defaults:)` and expect it back. (Suite name derived from the plist's file name; read the copied file by opening a `UserDefaults(suiteName:)` over a copy placed where the suite looks, or decode the plist directly — builder's choice, the assertion is equality of the decoded profile.)
- [ ] **Step 2: Run** `swift test --filter NewPhoneRestoreTests`. Expected: every test PASSES except possibly the external-storage ones; if `testFixtureReallyUsesExternalStorage` fails, raise the photo size and re-run, do not weaken the assertion.
- [ ] **Step 3: Record what the run shows** about whether the external files and sidecars are flagged excluded in a comment at the top of the file; Task 4 acts on it.
- [ ] **Step 4: Commit** `tests: simulate a new-phone restore end to end`.

---

### Task 4: Protect the whole store, not just the store file

**Files:**
- Modify: `Sources/NorseMixologyCore/Backup/StoreBackupCheck.swift`, `Sources/NorseMixologyCore/ViewModels/RecipeTakeViewModel.swift` (`addPhotos(_:for:)`), `ios/NorseMixology/NorseMixologyApp.swift` (launch call keeps working)
- Test: `Tests/NorseMixologyCoreTests/BackupWriterTests.swift` (existing store test stays), new cases in `NewPhoneRestoreTests.swift`

**Interfaces:**
- Consumes: Task 3's `makeLiveFolder()`.
- Produces: `StoreBackupCheck.ensureIncluded(_ storeURL: URL) -> Bool` (same signature, `@discardableResult`) now also clears the exclude flag on the `-wal`, `-shm` sidecars and on the hidden `.<store name>_SUPPORT` folder and every file inside it, returning true if it changed anything; and `public static func ensureIncluded(in container: ModelContainer) -> Bool` which resolves the store URL from `container.configurations.first?.url` and calls the above.

- [ ] **Step 1: Write the failing tests** in `NewPhoneRestoreTests`:
  - `testAFlaggedExternalStorageFolderIsPutBackIntoBackups`: from the live folder, flag the support folder and an external file excluded, call `StoreBackupCheck.ensureIncluded(storeURL)` (expect true), then `RestoreImage.make` and expect the external file in the image; a second call returns false.
  - `testNothingInTheLiveStoreIsFlaggedAfterNormalUse`: in the unmodified live folder, no store file, sidecar or external file has `isExcludedFromBackup == true`. (If this fails, the fix below is the real fix.)
- [ ] **Step 2: Run** the two tests. Expected: the first FAILS (check ignores the support folder).
- [ ] **Step 3: Implement the extension** described under Produces; reuse the existing flag-clearing code, apply it per item.
- [ ] **Step 4: Re-check after the first photo is saved.** At the end of `RecipeTakeViewModel.addPhotos` (after the saves), call `StoreBackupCheck.ensureIncluded(in: modelContext.container)`. Test `RecipeTakeViewModelTests.testAddingAPhotoLeavesTheStoreIncludedInBackups` (file exists in the suite): the existing suite is in-memory, so this test builds its own on-disk store. Add a `TestImages.noiseJPEG(width:height:)` helper (random pixels; the flat grey `jpeg` compresses to a few KB and stays inline), add a 1600×1600 one through the view model, assert the external file exists, then assert nothing under the store is flagged.
- [ ] **Step 5: Run** `swift test`. Expected: all pass.
- [ ] **Step 6: Commit** `core: keep the whole SwiftData store inside device backups`.

---

### Task 5: Catalog id guard

**Files:**
- Create: `Tests/NorseMixologyCoreTests/Resources/catalog-ids.json`, `Tests/NorseMixologyCoreTests/CatalogIdSnapshotTests.swift`
- Modify: `ios/Packages/NorseMixologyCore/Package.swift` (add the resource to the test target's `resources` the way `taxonomy.json` is)

**Interfaces:**
- Produces: `catalog-ids.json` shaped `{ "recipes": [uuid...], "styles": [uuid...], "retired": [{ "id": uuid, "reason": string }] }`.

- [ ] **Step 1: Write the tests**, reading the shipped files via the `AppBundleCatalogTests` path pattern and the snapshot via `Bundle.module`:
  - `testEverySnapshotIdIsStillInTheShippedCatalog`: each id in `recipes` and `styles` that is not in `retired` exists in the shipped `recipes.json` / taxonomy styles. The failure message names the id and says: if it was renamed, keep its old id in `norse-catalog`; if the removal is intended, add it to `retired` with a reason.
  - `testRetiredIdsAreReallyGone`: an id listed in `retired` that is still shipped fails (keeps the list honest).
  - `testSnapshotIsSorted` (so diffs stay readable).
- [ ] **Step 2: Generate the snapshot** from the current shipped catalog with a one-off script (not committed), taking every recipe id and every ingredient-style id from `ios/NorseMixology/Resources/`. Before keeping it, confirm no taxonomy style id was ever dropped across `git log -- seed-data/taxonomy.json` (spec §5 checked recipes only); if some were, list them in `retired` (checked 2026-12-23: none). Put the two dropped recipe ids in `retired` with reason "renamed for trademark reasons before release": `8e8cc766-a738-5aa7-b0c5-07872048127c` and `f2e96480-2c92-5e18-9554-ecb3186af8c6`.
- [ ] **Step 3: Run** `swift test --filter CatalogIdSnapshotTests`. Expected: PASS. Then temporarily delete one id from the shipped copy in a scratch run to see the failure message, and revert.
- [ ] **Step 4: Commit** `tests: guard catalog ids against accidental loss`.

---

### Task 6: Taste profile and pantry in the backup file (format, export, validation)

**Files:**
- Modify: `Sources/NorseMixologyCore/Models/UserTasteProfile.swift`, `Backup/BackupManifest.swift`, `Backup/BackupWriter.swift`, `Backup/BackupReader.swift`
- Test: `Tests/NorseMixologyCoreTests/BackupTasteProfileTests.swift`

**Interfaces:**
- Produces:
  - `UserTasteProfile.hasRealAnswers: Bool` (public): completed and any axis `!= 0.5`.
  - `BackupManifest.tasteProfile: UserTasteProfile?` (public var; init gains `tasteProfile: UserTasteProfile? = nil` as the last parameter).
  - `BackupWriter.write(container:appVersion:now:temporaryDirectory:availableSpace:defaults:)` gains `defaults: UserDefaults = .standard`, last parameter; it puts `TasteProfileStore.load(defaults:)` into the manifest only when `hasRealAnswers`.
  - `BackupReader` rejects a manifest whose `tasteProfile` has any axis outside `0...1` or non-finite, throwing `BackupError.damaged`.
  - `BackupSummary.hasTasteProfile: Bool`.
  - `BackupManifest.pantry: [String]?` (public var; init gains `pantry: [String]? = nil` after `tasteProfile`). The writer puts `PantryStore.load(defaults:).map(\.rawValue).sorted()` into it only when not empty.
  - `BackupSummary.pantryStaples: Int`: how many entries are known `PantryStaple` values.

- [ ] **Step 1: Write the failing tests** in `BackupTasteProfileTests`:
  - `testHasRealAnswers`: false for `UserTasteProfile()`, false for neutral axes with `hasCompletedOnboarding: true`, false for real axes but not completed, true for completed with `sweetness: 0.85`.
  - `testExportCarriesAProfileWithRealAnswers`: write with an injected suite holding a real profile, read the file back with `BackupReader.open`; `manifest.tasteProfile` equals it and `summary.hasTasteProfile` is true.
  - `testExportOmitsANeutralOrUnfinishedProfile`: `manifest.tasteProfile == nil`.
  - `testAnOlderFileWithNoProfileStillOpens`: open the committed `backup-v1.nmbackup` fixture → `tasteProfile == nil`.
  - `testExportCarriesThePantry`: suite holds `[.sugar, .eggs]` → `manifest.pantry == ["eggs", "sugar"]`, `summary.pantryStaples == 2`.
  - `testExportOmitsAnEmptyPantry`: `manifest.pantry == nil`.
  - `testAnUnknownStapleIsNotCounted`: hand-made manifest with `"pantry": ["sugar", "unicorn"]` → opens, `summary.pantryStaples == 1`.
  - `testAPantryThatIsNotAListOfStringsIsRefused`: `"pantry": [1, 2]` → `BackupError.damaged`.
  - `testAMalformedProfileIsRefusedAsDamaged`: hand-made manifest JSON with `"tasteProfile": {"sweetness": 1.5, ...}` and another with `"sweetness": "high"` → both `BackupError.damaged` (build via `BackupFixtures.archive`).
- [ ] **Step 2: Run** `swift test --filter BackupTasteProfileTests`. Expected: FAIL (fields missing).
- [ ] **Step 3: Implement** the interfaces above. Reader: validate in `BackupReader.validate`, beside the cabinet flavour-axis check.
- [ ] **Step 4: Run** `swift test`. Expected: all pass (existing backup tests unchanged).
- [ ] **Step 5: Commit** `core: carry the taste profile and pantry in the backup file`.

---

### Task 7: Restoring the taste profile and pantry

**Files:**
- Modify: `Sources/NorseMixologyCore/Backup/BackupMerger.swift`, `Sources/NorseMixologyCore/ViewModels/BackupViewModel.swift`
- Test: `Tests/NorseMixologyCoreTests/BackupTasteProfileTests.swift` (restore cases)

**Interfaces:**
- Consumes: Task 6.
- Produces:
  - `RestoreResult.tasteProfileRestored: Bool = false`; `isEmpty` also requires it to be false.
  - `RestoreResult.pantryAdded: Int = 0` (staples that were not on the phone before); `isEmpty` also requires it to be 0.
  - `BackupMerger.merge(_:into:save:defaults:)` gains `defaults: UserDefaults = .standard` after `save`. The profile is applied only after the store save succeeds, or when there was nothing to save; a thrown save leaves `defaults` untouched.
  - `BackupViewModel.init(container:appVersion:temporaryDirectory:save:defaults:onRestored:)` gains `defaults: UserDefaults = .standard` before `onRestored`, passed to the writer and the merger.

- [ ] **Step 1: Write the failing tests** (each with its own injected suite and `BackupTestStore`):
  - `testAProfileIsAppliedToAPhoneWithNone`: result `tasteProfileRestored == true`, `isEmpty == false`, suite now holds the backup's profile.
  - `testANeutralCompletedProfileIsReplaced` (the Skip case).
  - `testRealAnswersOnThePhoneAreNeverOverwritten`: result `tasteProfileRestored == false`, suite unchanged.
  - `testRestoringTwiceAfterTheUserAnsweredKeepsTheNewAnswers` (Review Focus 2): restore, then save different real answers, restore the same file again; the suite holds the newer answers and the second result `isEmpty`.
  - `testAProfileOnlyBackupStillApplies` (Review Focus 3): manifest with only a profile, empty store parts; `tasteProfileRestored == true`, not "up to date".
  - `testAFailedSaveLeavesPreferencesUntouched` (Review Focus 4): pass a `save` that throws; expect `BackupError.restoreFailed` and both the profile and the pantry in the suite unchanged.
  - `testPantryStaplesAreAddedNotReplaced`: phone has `[.salt]`, backup `[.sugar, .eggs]` → phone holds all three, `pantryAdded == 2`.
  - `testRestoringAPantryTwiceAddsNothing`: second result `pantryAdded == 0` and `isEmpty`.
  - `testAPantryOnlyBackupIsNotUpToDate`: empty store parts → `pantryAdded > 0`, `isEmpty == false`.
  - `testAnUnknownStapleIsIgnoredOnRestore`: `["sugar", "unicorn"]` → phone gains only `.sugar`.
  - `testViewModelFinishedStateCarriesTheProfileFlag`: through `BackupViewModel` with an injected suite, `state.restoreResult?.tasteProfileRestored == true`.
- [ ] **Step 2: Run** the new tests. Expected: FAIL.
- [ ] **Step 3: Implement.** Decide "apply" from `backup.manifest.tasteProfile` and `TasteProfileStore.load(defaults:).hasRealAnswers`; keep the existing early return when the store result is empty from skipping the profile step (apply the profile and pantry before returning in that case, in the same success path). The pantry is `PantryStore.load ∪ backup staples`, saved with `PantryStore.save`.
- [ ] **Step 4: Run** `swift test`. Expected: all pass.
- [ ] **Step 5: Commit** `core: restore the taste profile and pantry`.

---

### Task 8: App wiring, summary lines, manual checklist, notes

**Files:**
- Modify: `ios/NorseMixology/Settings/RestoreSummarySheet.swift` (`summaryView` and `resultView`), `ios/NorseMixology/ContentView.swift`, `ios/NorseMixology/Settings/SettingsView.swift`, `ios/NorseMixology/Localizable.xcstrings` (via `make strings`), `NORSE_MIXOLOGY_BUILD.md`

**Interfaces:**
- Consumes: `BackupSummary.hasTasteProfile`, `BackupSummary.pantryStaples`, `RestoreResult.tasteProfileRestored`, `RestoreResult.pantryAdded`, `BackupViewModel.State.restoreResult`, `BackupViewModel` from the environment (already injected in `NorseMixologyApp`).

- [ ] **Step 1: Summary lines.** In the "before restoring" list add `line("Taste profile")` when `summary.hasTasteProfile`; in the "after" list add `line("Restored your taste profile")` when `result.tasteProfileRestored`. Likewise `line("\(summary.pantryStaples) pantry staples")` when above 0, and `line("Added \(result.pantryAdded) pantry staples")` when above 0. The "Already up to date" case is unchanged because `isEmpty` now covers both.
- [ ] **Step 2: Skip the quiz.** In `ContentView`, read `BackupViewModel` from the environment and on change of `state.restoreResult`, when there is one and `showOnboarding` is true: if `pantryAdded > 0` and (`tasteProfileRestored` or `showPantryStep`), set `showOnboarding = false`; else if `tasteProfileRestored`, set `showPantryStep = true`; else change nothing (the pantry step reads the saved pantry when it appears). Animate like the existing step changes. Then, whenever `tasteProfileRestored` or `pantryAdded > 0`, call `refresh()` so recipes re-match and re-sort. `backupPresenter()` is already attached to `ContentView`, so the restore sheet is reachable during the quiz.
- [ ] **Step 2b: Reload Settings.** `SettingsView` holds `profile` and `pantry` in `@State`, loaded once. On change of `state.restoreResult`, reload both from `TasteProfileStore.load()` and `PantryStore.load()`, or the next slider move or toggle saves the old values over the restored ones.
- [ ] **Step 3: Strings.** Run `make build` (or build in Xcode), then `make strings` so the four new strings are in the String Catalog.
- [ ] **Step 4: Build** with `make build`. Expected: exit 0. Run `make test-swift` once more. Expected: all pass.
- [ ] **Step 5: Simulator check (Review Focus 5).** On a fresh install showing the quiz, open a `.nmbackup` that carries a real taste profile (make it on another simulator state through Settings → Back up): a backup with a profile and no pantry moves on to the pantry step; one with both closes onboarding, and Settings (gear on Tonight) shows the answers and staples. A backup with a pantry, opened while the pantry step is showing, closes onboarding with the staples kept. Then, on a phone that skipped the quiz, restore from Settings: the sliders update in place, and moving one keeps the other restored values. On a phone with real answers, restoring leaves them alone. Record what you saw.
- [ ] **Step 6: Docs.** In `NORSE_MIXOLOGY_BUILD.md` add a short "New-phone restore" section: what the automated test proves and does not, the id-guard rule (retire an id deliberately, never silently), the taste-profile and pantry restore rules, and the manual checklist from spec §7 (Settings, Cabinet, Favourites, Shopping, a recipe with a take and photos opening full size, catalog loading without a network).
- [ ] **Step 7: Commit** `iOS: show and apply the restored taste profile and pantry; restore notes`.
