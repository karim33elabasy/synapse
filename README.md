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
