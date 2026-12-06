# 027 · Version gate, offline lease, in-app updates, store-only install — plan notes

Owner's requirements A–D (minimum supported version, maximum offline period, update notices and in-app update,
offline countdown) and the store-only addition, built 2026-12-06. Backend runbook: docs/SUPABASE.md
("Version gate, offline lease and store-only install").

## Where things live
- Server: migrations `20270512010000_app_version_gate`, `20270512010100_app_version_gate_store`; Edge Function
  `app-lease` (+ `_shared/app_lease.ts`, `_shared/install_source.ts`); console section «الإصدارات والاتصال».
- App: `lib/core/app_gate/` (domain: lease, rule, use cases; data: verifier, store in `device_settings`, remote,
  updater, install-source probe; presentation: cubit, `AppGateLayer`, lock screen, notice strips).
- Native: `MainActivity.kt` and `MainFlutterWindow.swift` (`synapse/install_source` channel); Windows reads the
  package family name through kernel32 (FFI).

## New package
- `cryptography` (pure Dart): Ed25519 signature check of the lease offline. `crypto` has no Ed25519; hand-written
  curve code was rejected. Android adds `com.google.android.play:integrity` (Play Integrity token).
- `package_info_plus`: the gate compares this build's version, which must be the one the build really carries. Flutter
  writes `pubspec.yaml`'s `version:` (or `--build-name`) into every build (Windows exe resource, Android and Apple
  manifests, `version.json` on Linux); this package reads it back on every platform, so `pubspec.yaml` is the only
  place a release changes (`AppVersion`, read once in `main()`). The hand-edited `APP_VERSION` default it replaces
  drifted from the real build. A generated Dart file was rejected: one more step to forget before every build.

## Constitution check (exceptions)
- III (money is never refused): a write from a version below the minimum, or from a copy not installed from the store
  while store-only is on, is refused by the server with a temporary error (53400) and stays in the PC's queue; it is
  sent after the update. Nothing is dropped or flagged; this is a hold, not a refusal of the row.
- II (offline-first): the PC must reach the server at least once per offline period (owner's requirement B).
- The fixed 14-day offline read-only rule of slice 008 is replaced in syncing builds by the owner's offline period
  (`WatchLicence.offlineByGate`); builds without sync keep the old rule.
