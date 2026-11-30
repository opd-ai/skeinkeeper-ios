# CI and TestFlight delivery

## Continuous integration

`.github/workflows/ci.yml` runs on pushes and pull requests targeting `main`. It uses GitHub's `xcode-27` macOS runner with Xcode `27.1`, resolves Swift packages, caches Xcode's package caches, and runs `xcodebuild test` for the `Untitled3` scheme on an available iPhone simulator using the iOS 27.1 runtime. It then installs and launches the app, captures a screenshot and launch output, and uploads them as the `simulator-launch-evidence` workflow artifact. The workflow does not use signing secrets and disables code signing for simulator builds, so pull requests can run without release credentials.

The project currently has no Swift Package Manager or CocoaPods dependencies; the cache and resolution steps are included so dependency additions can be handled by CI.

## TestFlight delivery

`.github/workflows/release.yml` runs for tags beginning with `v` (for example, `v1.0.0`) and can also be started manually from the Actions tab. It uses the same `xcode-27` runner and Xcode `27.1` pin. It imports an Apple Distribution certificate into a temporary keychain, installs the app and widget App Store provisioning profiles, archives and exports a signed IPA, and uploads it to App Store Connect with Xcode's bundled `altool` using an App Store Connect API key. `altool` avoids adding a third-party uploader. A final `always()` cleanup step deletes the temporary keychain and signing/key files.

The archive uses the bundle identifiers currently in the Xcode project:

- App: `com.organizationName.Untitled3`
- Widget extension: `com.organizationName.Untitled3.stashwidget`

The profiles must match those identifiers and include the app's enabled capabilities. The app currently declares the iCloud container `iCloud.com.organizationName.Untitled3` and app group `group.com.organizationName.Untitled3.shared`; the widget uses the same app group. Register matching identifiers and capabilities in the Apple Developer account, or update the project identifiers and entitlements to the identifiers registered for the release before creating profiles.

## Required GitHub Actions secrets

Add these under **Repository Settings > Secrets and variables > Actions**. Never put their values in the repository or workflow files.

| Secret | Expected format | How to create it |
| --- | --- | --- |
| `APPLE_TEAM_ID` | The 10-character Apple Developer Team ID. | Find it in Apple Developer account membership details. It is an identifier rather than a password, but the workflow reads it as a secret. |
| `IOS_DISTRIBUTION_CERTIFICATE_BASE64` | One-line Base64 encoding of an Apple Distribution `.p12` file that contains its private key. | Create/download an Apple Distribution certificate in Certificates, Identifiers & Profiles, install it in Keychain Access, export it as a password-protected `.p12`, then Base64-encode the file (for example, on macOS: `base64 -i AppleDistribution.p12 | pbcopy`). |
| `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` | The password used when exporting the `.p12`. | Set it when exporting the certificate from Keychain Access. |
| `IOS_APP_PROVISIONING_PROFILE_BASE64` | One-line Base64 encoding of an App Store distribution `.mobileprovision` profile for `com.organizationName.Untitled3`. | Create an App Store distribution profile in Certificates, Identifiers & Profiles for the app's registered App ID and enabled capabilities, download it, and Base64-encode it (for example: `base64 -i App.mobileprovision | pbcopy`). |
| `IOS_WIDGET_PROVISIONING_PROFILE_BASE64` | One-line Base64 encoding of an App Store distribution `.mobileprovision` profile for `com.organizationName.Untitled3.stashwidget`. | Create an App Store distribution profile for the widget extension's registered App ID, including its shared app-group capability, download it, and Base64-encode it. |
| `APP_STORE_CONNECT_KEY_ID` | The key ID shown for an App Store Connect API key. | In App Store Connect, open **Users and Access > Integrations > App Store Connect API**, create a key with access sufficient to upload builds, and copy its Key ID. |
| `APP_STORE_CONNECT_ISSUER_ID` | The App Store Connect issuer UUID. | Copy it from the App Store Connect API page where the key was created. |
| `APP_STORE_CONNECT_PRIVATE_KEY_BASE64` | One-line Base64 encoding of the downloaded `AuthKey_<KEY_ID>.p8` private key. | Download the `.p8` file when creating the API key and Base64-encode it locally (for example: `base64 -i AuthKey_<KEY_ID>.p8 | pbcopy`). Apple only lets you download this key once; store it securely. |

The release workflow fails early if any required secret is missing. CI does not reference these secrets and remains usable for pull requests without them.

## Manual setup before the first release

1. Enable GitHub-hosted macOS Actions runners for the repository and add the secrets above.
2. Enroll in the Apple Developer Program, register the app and widget identifiers, and enable the iCloud and App Group capabilities declared by the project. Ensure the identifiers and entitlements match the provisioning profiles.
3. Create the App Store Connect app record for the app's bundle identifier and an API key with permission to upload builds.
4. Create and download App Store distribution profiles for both the app and widget extension, and an Apple Distribution certificate with its private key.
5. Push a version tag such as `v1.0.0` or start the `TestFlight delivery` workflow manually.

The repository is public, but the signing credentials stay in GitHub Actions secrets. The release workflow does not create an App Store Connect app record or change project bundle identifiers/capabilities.
