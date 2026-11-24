# SYNAPSE

Clinic management system: Windows first, tablet-adaptive, offline-first, Arabic and English.

- Product and plan: [`docs/Master Plan.md`](docs/Master%20Plan.md)
- Rules for the code: [`.specify/memory/constitution.md`](.specify/memory/constitution.md),
  [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/DESIGN_SYSTEM.md`](docs/DESIGN_SYSTEM.md),
  [`docs/SUPABASE.md`](docs/SUPABASE.md)
- Current slice: [`specs/001-app-shell-patients`](specs/001-app-shell-patients/quickstart.md)

## Requirements

- Flutter 3.44 or newer (Dart 3.12+). CI and the pinned golden pictures use Flutter 3.47.9.
- Dependency ranges are kept wide on purpose (`intl ^0.20.2`, `sqlite3 ^3.5.2`) so the project
  resolves on both Flutter 3.44 and 3.47; `flutter pub get` picks the newest each SDK allows.
- Windows is the product platform. The macOS runner works for development (the data key is kept in
  the classic keychain, which needs no signing entitlement).

## Linux (development and testing)

Build with `flutter build linux --release`; the bundle is `build/linux/x64/release/bundle/`.

**Dock and launcher icon.** GNOME (Wayland especially) takes the icon from a desktop entry named
after the app id `com.karimelabasy.synapse`, not from the window. Install it once for your user (no
sudo; run it again after moving the bundle):

```bash
linux/packaging/install-desktop-entry.sh                       # the release bundle above
linux/packaging/install-desktop-entry.sh /path/to/bundle/synapse
linux/packaging/install-desktop-entry.sh --uninstall
```

It copies the icons (48 to 512 px, `linux/packaging/icons/`) into `~/.local/share/icons/hicolor/`,
writes `~/.local/share/applications/com.karimelabasy.synapse.desktop` with `Exec=` pointing at the
bundle, and refreshes the icon cache and desktop database when those tools exist. The build also
copies the folder into the bundle, so `<bundle>/packaging/install-desktop-entry.sh` works from a
copied bundle. Start SYNAPSE from the app grid; if the dock still shows the old icon, log out and in
once.

**Everything looks too big.** Settings › This PC › Display size (80 to 125%, this PC only), or Ctrl
and + / - / 0 from anywhere in the app. On Linux the system "Large text" setting is not added on top
(text follows the system size only up to 100%), and a screen narrower than 1280 logical pixels (GNOME
display scaling at 150% or 200%) starts at 90%. Windows keeps 100% and text up to 130% unless the
size is changed. The window fills the screen when the screen is smaller than its 1440 × 900 size.

## Running against a backend (slice 002)

The app reads three public values at build time. Copy `env.example.json` to `env/dev.json`
(`env/` is git-ignored) and fill it in, then:

```bash
flutter run -d windows --dart-define-from-file=env/dev.json
```

`env/dev.json` holds `SUPABASE_URL`, `SUPABASE_ANON_KEY` (the public publishable key) and, once the
PowerSync instance exists, `POWERSYNC_URL`. Without `POWERSYNC_URL` the app runs fully local.

Create a clinic and its first Owner with the admin tool (it asks for the platform admin's own
sign-in; see `docs/SUPABASE.md`):

```bash
dart run tool/admin.dart --env dev create-clinic --name "Clinic name" --branch "Main:MN" \
  --owner-name "Owner Name" --owner-login owner.login --owner-password "first password"
```

The two-PC tests need the real servers and are skipped in a plain run:

```bash
flutter test --tags sync --dart-define-from-file=env/dev.json \
  --dart-define=SYNC_TEST_LOGIN=<owner sign-in name> --dart-define=SYNC_TEST_PASSWORD=<password>
```

Without the file the app still builds; it shows a "not configured" screen in development builds.
Never put the service role key or any password in these files. Backend steps are in
[`docs/SUPABASE.md`](docs/SUPABASE.md).
