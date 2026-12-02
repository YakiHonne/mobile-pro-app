# Mobile releases

Run **iOS release** or **Android release** from GitHub Actions, choosing a commit/ref and `internal` or `production`. Each workflow releases its named platform. Set `version: X.Y.Z+N` in `pubspec.yaml` and `appVersion` in `lib/utils/constants.dart`, increment the build number for each upload, and add exactly one matching `## [X.Y.Z] - YYYY-MM-DD` section at the top of `CHANGELOG.md`. Update the in-app notes in `lib/views/settings/whats_new_screen.dart` to match. The selected commit must contain these workflow files. Store notes use the changelog section with category headings removed and all changes grouped together. An optional `release_notes` input replaces the store notes for that run; GitHub's release body always uses the full changelog section. Play limits notes to 500 characters and Apple to 4,000, so the workflow fails before building if the selected store's limit is exceeded. Use a shorter override if necessary.

Android uploads only to the selected Play track. iOS always uploads a normal App Store distribution build to TestFlight; configure an internal group in App Store Connect to automatically receive new builds. Production additionally distributes to the configured external TestFlight groups and submits that exact build for App Store review with automatic release after approval. External beta review and App Store review can delay distribution; required metadata, agreements, export compliance, and group configuration must already be complete in the store consoles. Store uploads cannot reuse a build number, including after a partially successful run. Review the store consoles before retrying with an incremented build number.

After a successful Android production submission, the Android workflow creates a GitHub release titled `vX.Y.Z (build N)`, tagged `vX.Y.Z`, on the dispatched commit, and attaches three ABI-specific APKs named `yakipro-X.Y.Z-N-<abi>-release.apk` (`arm64-v8a`, `armeabi-v7a`, `x86_64`). These sideload APKs use `IAP_ENABLED=false`; the Play Store bundle retains the default in-app purchase configuration. iOS releases do not create GitHub releases. An existing tag pointing elsewhere fails before publishing. If GitHub release creation fails after Play submission, create the release and attach the APKs manually; do not blindly rerun the store upload.

## GitHub environments

Create three environments in **Settings → Environments** named exactly `app-store`, `play-store` and `desktop-build`. The iOS job selects `app-store`, the Android job selects `play-store`, and the desktop job selects `desktop-build`. Add credentials as environment secrets within the corresponding environment. Repository and organization secrets can also be inherited by a job, so remove same-named secrets from those scopes if strict separation is required. Add `APP_ENV` (and the GlitchTip settings below for the store environments) to each environment. Neither store environment separates internal and production releases; any protection rules apply to both tracks.

### App Store setup (`app-store`)

Bundle ID `com.yakihonne.pro`, Apple team `JU5BUTKJC2`, target `Runner` only. Add these under **Environment secrets**:

- `APP_ENV`: full contents of the app's `.env` file.
- `GLITCHTIP_AUTH_TOKEN`: GlitchTip API token with access to upload debug files to the project. This is separate from the `GLITCH_TIP_DSN` in `.env`.
- `GLITCHTIP_URL` (base URL of your GlitchTip instance), `GLITCHTIP_ORG` (organization slug) and `GLITCHTIP_PROJECT` (project slug). The workflow passes these and the token to Sentry CLI to upload native debug files without creating a separate error-tracking release.
- `IOS_CERTIFICATE_BASE64`: base64-encoded `.p12` export containing the Apple Distribution certificate and its private key.
- `IOS_CERTIFICATE_PASSWORD`: password used when exporting the `.p12`.
- `IOS_RUNNER_PROFILE_BASE64`: base64-encoded App Store distribution provisioning profile for `com.yakihonne.pro`.
- `IOS_KEYCHAIN_PASSWORD`: a new random password used for the temporary CI keychain.
- `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_CONTENT`: the App Store Connect API key ID, issuer ID, and complete `.p8` private key contents. Use a team API key with sufficient access to upload builds, manage TestFlight and submit the app.
- `TESTFLIGHT_EXTERNAL_GROUPS`: comma-separated names of existing external TestFlight groups (required for production).

The profile must belong to Apple team `JU5BUTKJC2`, include the distribution certificate, and support the app's enabled capabilities. Set up an internal TestFlight group to automatically receive new builds. Production also requires completed App Store metadata, agreements and export-compliance information.

### Play Store setup (`play-store`)

Package `com.yakihonne.pro`. Add these environment secrets: `APP_ENV`, `GLITCHTIP_AUTH_TOKEN`, `GLITCHTIP_URL`, `GLITCHTIP_ORG`, `GLITCHTIP_PROJECT`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`, and `PLAY_SERVICE_ACCOUNT_JSON`. Grant the Google service account Play Console access to the app and releases. The workflow writes `android/key.properties` (`storeFile`, `keyAlias`, `keyPassword`, `storePassword`) from these secrets; SDK levels come from Flutter's Gradle plugin.

### Desktop setup (`desktop-build`)

Add `APP_ENV`. The **Desktop release** workflow builds Windows, Linux and macOS and uploads them as 7-day artifacts together with debug symbols. Windows and Linux are unsigned bundles. macOS is packaged as a DMG; by default it is unsigned.

Run with `sign_macos` enabled to Developer ID sign, notarize and staple the macOS DMG (bundle ID `com.yakihonne.pro`, team `JU5BUTKJC2`). This needs these `desktop-build` secrets: `MACOS_CERTIFICATE_P12_BASE64` and `MACOS_CERTIFICATE_PASSWORD` (Developer ID Application certificate and key), `MACOS_PROVISIONING_PROFILE_BASE64` (Developer ID profile for `com.yakihonne.pro`), and `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_CONTENT` (App Store Connect API key used by `notarytool`). Pass a `notary_submission_id` instead to fetch an Apple notarization log without building. The sandboxed app needs the `network.client` and `files.user-selected.read-write` entitlements in `macos/Runner/*.entitlements`. See `md/MACOS_CODE_SIGNING_PLAN.md` for background.

## Notes

On macOS, `base64 -i path/to/file | tr -d '\n' | pbcopy` copies a binary file's base64 representation for pasting into a secret. For text secrets, paste the entire file or key, including line breaks. Keep signing materials and the `.env` out of git. All dependencies, including the git forks, resolve from `pubspec.lock` (`flutter pub get --enforce-lockfile`), so no sibling checkouts are needed. The workflows pin Flutter 3.41.7; the iOS workflow selects Xcode 26.3 — update the selected version if the runner image changes. The workflow uploads debug symbols to GlitchTip before submitting to a store.
