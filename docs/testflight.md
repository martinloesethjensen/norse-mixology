# TestFlight checklist

What's already in the repo, and what Martin has to do by hand in Xcode and App Store Connect to get the first build to testers.

Items marked **(guess)** are my best reading of Apple's current rules or of this project's intent. Check them before relying on them.

## Already in the repo

- **Privacy manifest**: `ios/NorseMixology/PrivacyInfo.xcprivacy`, bundled as a resource of the app target.
  - No tracking, no tracking domains, no collected data types. The app sends no user data anywhere: the catalog refresh is a plain download, and photos stay on the device.
  - Required-reason APIs declared:
    - `UserDefaults`, reason `CA92.1` (read/write the app's own data). Used by `Pantry` and `TasteProfileStore`.
    - Disk space, reason `E174.1` (check there is room to write files). Used by `BackupSpace` before writing a backup. **(guess)** `85F4.1` (show disk space to the user) does not apply, since the app only shows a "not enough space" message, not an amount.
  - File timestamp APIs are only used in tests, so they aren't declared.
  - GRDB (7.11.1) ships its own privacy manifest, which Xcode merges into the app's privacy report. **(guess)** Confirm under Organizer > Archive > Generate Privacy Report after the first archive.
- **Export compliance**: `ITSAppUsesNonExemptEncryption = NO` in `ios/NorseMixology/Info.plist`, so App Store Connect stops asking the encryption question on each upload. The app only uses HTTPS (via `URLSession`) and hash/signature checks on the catalog, which are exempt. **(guess)** If you ever add your own encryption (for example encrypted backups), flip this to `YES` and file the export docs.
- **Versioning**: `MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 1` in `ios/project.yml`.
- **App icon**: `AppIcon` (light, dark, tinted) in `Assets.xcassets`.

## What Martin has to do

### 1. Apple Developer account
- [ ] Make sure the Apple Developer Program membership is active (paid, 99 USD/year). TestFlight needs it.
- [ ] Note your **Team ID** (developer.apple.com > Account > Membership details).

### 2. Signing team in the project
`project.yml` sets no signing team today, so Xcode will ask for one when you archive.
- [ ] Either pick the team in Xcode (target NorseMixology > Signing & Capabilities > Team, with "Automatically manage signing" on), **or** make it permanent by adding to `ios/project.yml` under `settings.base`, then running `xcodegen generate` in `ios/`:
  ```yaml
  DEVELOPMENT_TEAM: ABCDE12345   # your Team ID
  CODE_SIGN_STYLE: Automatic
  ```
  Picking it in Xcode only changes `project.pbxproj`, so CI's drift check will fail if you commit that. Prefer the `project.yml` route if you commit it.

### 3. Bundle ID
- [ ] Bundle ID is `dev.martinloeseth.NorseMixology`. With automatic signing, Xcode registers it on first archive. Otherwise register it yourself under developer.apple.com > Identifiers. **(guess)** You don't need to own `martinloeseth.dev` for this; the ID just has to be unique.

### 4. App record in App Store Connect
- [ ] appstoreconnect.apple.com > Apps > "+" > New App:
  - Platform: iOS
  - Name: "Norse Mixology" **(guess: the name may already be taken; any variant works for TestFlight and can change before release)**
  - Primary language: English
  - Bundle ID: `dev.martinloeseth.NorseMixology`
  - SKU: anything unique to you, for example `norse-mixology-ios`
  - User access: Full access

### 5. Archive and upload
- [ ] In Xcode, choose the "Any iOS Device (arm64)" destination, then Product > Archive.
- [ ] In the Organizer: Distribute App > App Store Connect > Upload. Let Xcode manage signing.
- [ ] Every later upload needs a higher build number: bump `CURRENT_PROJECT_VERSION` in `project.yml` and regenerate.
- [ ] The build shows up in App Store Connect > TestFlight after processing (usually 5 to 30 minutes). Because of the export compliance key, it should go straight to "Ready to Test".

### 6. Testers
- [ ] **Internal testing** (you and up to 100 people on your App Store Connect team): create an internal group, add yourself, add the build. No review needed. Install via the TestFlight app on the iPhone.
- [ ] **External testing** (anyone with an email or public link), only if you want it: needs a Beta App Review for the first build. Fill in Test Information: beta description, feedback email, and contact details. **(guess)** A privacy policy URL is not needed for TestFlight, but it is for the App Store release.

## Worth knowing before the first build

- **iPhone only**: the project currently targets iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`). That's being changed in a separate piece of work. TestFlight works either way, but an iPad-capable app needs iPad screenshots at App Store release.
- **Catalog refresh**: the app reads `https://catalog.norsemixology.app/v1/`, and applies an update only if it is signed by the key in `CatalogConfig.signingKeys` (norse-catalog, `docs/signing.md`). Until the first signed release is published, testers keep the catalog bundled in the build.
- **App Privacy questionnaire** in App Store Connect ("Data Not Collected" matches the manifest) is only required for the App Store release, not for TestFlight. **(guess)**
