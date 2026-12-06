# Release builds (GitHub Actions)

The **Release** workflow (`.github/workflows/release.yml`) builds every package of SYNAPSE.

## What it makes

| Platform | Files |
|---|---|
| Windows x64 | `SYNAPSE-<v>-windows-x64-setup.exe` (installer), `-windows-x64.zip` (portable), `-windows-x64-store.msix` (Microsoft Store; the Store signs it) |
| Windows ARM64 | `-windows-arm64.zip` (optional: a failure here does not stop the release) |
| macOS | `-macos-universal.dmg` and `.zip`: one app for Apple silicon and Intel |
| Linux x64 / ARM64 | `-linux-x64.tar.gz`, `-linux-x64.deb`, `-linux-arm64.tar.gz`, `-linux-arm64.deb` (ARM64 optional) |
| Android | `-android-arm64-v8a.apk`, `-armeabi-v7a.apk`, `-x86_64.apk`, `-android-universal.apk`, `-android-play.aab` (Play Store) |

Plus `SHA256SUMS.txt`. The workflow runs no tests (the Build workflow does that on every push to main). Every build carries the version (`--build-name`) and takes
its build number from `pubspec.yaml`.

## Releasing a new version

Edit **only** the `version:` line in `pubspec.yaml`: `version: X.Y.Z+N`.

- `X.Y.Z` is the version people see (three numbers). Raise it for every release.
- `+N` is the build number. Raise it by one after **every** release, even a re-release of the same version (Android
  and the Microsoft Store refuse a number they have seen).

Nothing else holds the version. Flutter writes it into every build (the Windows exe, Android, macOS, Linux), and
the app reads it back at start (`AppVersion`, package_info_plus): the `x-synapse-version` header, the version gate,
the PC's registration, This PC and the version at the bottom of the rail all show the same number. The Windows
installer and the Microsoft Store package get it from the workflows (`/DAppVersion`, `msix:create --version X.Y.Z.0`),
and `test/core/config/app_version_single_source_test.dart` fails if a copy of the number is written anywhere else.

## How to start it

- **From GitHub:** Actions › Release › Run workflow › leave the version empty to use `pubspec.yaml`, or type one (for example `2.0.0`). Choose "release": draft (only you see it) or published (anyone with the
  link can download every file).
- **By hand only:** nothing starts a release by itself (no tag trigger); the owner asks for each one.

The files are on the run's page under **Artifacts** (`SYNAPSE-<v>-all` holds everything), kept 30 days.

## Signing (optional secrets)

Without these secrets the builds are still made, as noted on the run's summary page. Add them in GitHub:
Settings › Secrets and variables › Actions › New repository secret.

### Android (needed for the Play Store and for updates over an installed app)

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the upload keystore, `base64 -i upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | its password |
| `ANDROID_KEY_ALIAS` | the key alias (for example `upload`) |
| `ANDROID_KEY_PASSWORD` | the key password |

Make the keystore once and keep it safe (losing it means a new Play listing):
`keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`.
Without it the APKs are signed with the debug key: fine for testing, not for the Play Store.
`android/app/build.gradle.kts` reads `android/key.properties` (git-ignored); the workflow writes and then deletes it.

### macOS (no "unidentified developer" warning)

Needs a paid Apple Developer account.

| Secret | Value |
|---|---|
| `MACOS_CERTIFICATE_P12_BASE64` | the "Developer ID Application" certificate with its private key, exported from Keychain Access as .p12, then `base64 -i cert.p12` |
| `MACOS_CERTIFICATE_PASSWORD` | the .p12 export password |
| `APPLE_TEAM_ID` | the team id (developer.apple.com › Membership) |
| `APPLE_ID` | the Apple ID email used for notarisation |
| `APPLE_APP_PASSWORD` | an app-specific password (appleid.apple.com › Sign-In and Security) |

With the certificate the app is signed with hardened runtime; with the Apple ID too it is notarised and
stapled. Without them it is ad-hoc signed: the first open needs right-click › Open (or
`xattr -dr com.apple.quarantine /Applications/SYNAPSE.app`).

### Windows

The `.msix` is signed by Microsoft when uploaded to Partner Center (docs/windows-release.md). The installer and
zip are not code-signed, so SmartScreen may warn until a code-signing certificate is added.

## Platform notes

- Linux `.deb` installs to `/opt/synapse` with a menu entry; it needs GTK 3, libsecret, jsoncpp and ALSA
  (pulled in by apt). The `.tar.gz` runs anywhere with those libraries: extract and run `./synapse`.
- ARM64 Windows and Linux builds use GitHub's ARM runners (free for public repositories).
