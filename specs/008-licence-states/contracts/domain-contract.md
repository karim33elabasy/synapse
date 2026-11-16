# Domain contract: Licence states (slice 008)

Code lives in `lib/core/licence/` (domain, data, presentation), following the layering of slices 002–007. The domain
layer imports no Flutter and no PowerSync. Every rule is pure and takes its time and rows as arguments.

## 1. Rules (pure, unit-tested)

| Rule | Contract |
|---|---|
| `LicenceRule.evaluate(rows, today, {createdDay})` | Implements data-model §2.2–§2.3. `rows` are `LicencePeriod`s; `createdDay(row)` gives the clinic date of `created_at`. Returns `LicenceResult` (state, endsOn, graceUntil, daysLeft, canWrite, canPrint, canExport, pendingStatus, hasRow). It must match **every** case in `licence-cases.json`, through `test/core/licence/licence_cases_test.dart`, which reads the JSON. |
| `LicenceRule.judgedAt(deviceTs, serverNow)` | The Dart twin of `_licence_judged_at`. Used only by tests and the "Needs attention" text. Matches the 5 judged-time cases. |
| `TrustedClock.now()` | `max(pcNow + offset, latestSeenAt)`. Never goes backwards within a run or across restarts. |
| `TrustedClock.offlineDays(today)` | Whole clinic days of `max(trustedNow − serverSeenAt, runMs)`. 0 when `serverSeenAt` is missing. |
| `TrustedClock.clockLooksWrong` | `pcNow + offset < latestSeenAt − 10 min`. |
| `OfflineRule.readOnly(offlineDays, firstOverDay, today)` | true when offline days > 14 **and** `today` is after the clinic day on which the limit was crossed (FR-003a: never mid-day). |
| `OfflineRule.warn(offlineDays)` | true from day 10 to day 14 (FR-012). |
| `LicenceStripRule.pick(view, {canManageClinic})` | Returns at most one `LicenceStrip` by the priority in ui-contract §2. Pre-end and grace strips need `canManageClinic` (`settings.clinic`, FR-017, FR-019). Read-only, suspended and offline strips show to all. |
| `ReminderRule.due(view, member, lastReminded, today)` | true when the state is Grace, the member has `settings.clinic`, and `lastReminded != today` (FR-018). |
| `LicenceText.days(n, locale)` | English: "1 day", "2 days". Arabic: يوم واحد، يومان، 3 أيام … 10 أيام، 11 يومًا … 100 يوم. Western digits in both. |

`ClinicTime` (`lib/core/utils/clinic_time.dart`) gives `today` from the trusted now, the IANA zone and
`ClinicRules.dayChangeHour`. Nothing in this slice calls `DateTime.now()` directly.

## 2. Entities

| Entity | Fields |
|---|---|
| `LicenceState` | enum `trial`, `active`, `grace`, `expired`, `suspended` |
| `LicencePeriod` | id, plan, period, status, startsOn, endsOn, amountMinor, currency, createdAt |
| `LicenceResult` | data-model §2.1 |
| `LicenceView` | data-model §2.4 |
| `LicenceContact` | phone, whatsapp, hours (en, ar), methods; `LicenceContact.builtIn` |
| `LicenceStrip` | sealed: `endingSoon(days)`, `inGrace(until)`, `pendingSuspension`, `pendingExpiry`, `expired(endedOn)`, `suspended`, `offlineWarn(days, left)`, `offlineReadOnly`, `clockWrong`, `none` |

## 3. Use cases

| Use case | Does | Failures |
|---|---|---|
| `WatchLicence` | Streams `LicenceView`. Re-evaluates on any change to `subscriptions` or `platform_settings`, every minute, on unlock and on member switch. | none: a read error gives the last good view, or Active with `hasRow = false` |
| `WatchLicenceHistory` | Streams every `LicencePeriod`, newest first, for the licence page (FR-027). | none |
| `RecordServerContact(serverNow)` | Called by `ServerTimeService.raise` and after each upload ack. Saves `server_seen_at`, `offset_ms`, raises `latest_seen_at`, resets `run_ms_since_contact`. | none (device-only) |
| `TickTrustedClock` | Every minute and on close: saves `latest_seen_at` and `run_ms_since_contact`. | none |
| `MarkReminded(memberId, today)` | Writes `licence.reminded.<member_id>`. | none |
| `OpenRenewalContact(kind)` | Opens `tel:` or `https://wa.me/<digits>?text=<message>` through `url_launcher`. The message names the clinic and its code. | `Failure.cannotOpenLink` → the number is shown to copy |

All device-only writes use `executeLocal`, which the guard never blocks.

## 4. Write guard

`LicenceWriteGuard` (`lib/core/licence/data/licence_write_guard.dart`):

- Holds the latest `LicenceView` from `WatchLicence`.
- `DbTransaction.insert` and `DbTransaction.update` call `guard.check(table)` before any synced-table write. When
  `!view.canWrite`, they throw `LicenceReadOnlyException`. `writeTransaction` rolls back and the repo maps it to
  `Left(Failure.licenceReadOnly())`.
- **Open in every state:** `insertEvent` (sign-in, export and print events), `executeLocal` (device settings,
  counters), the sync upload itself, and `set_my_pin` / `clear_must_change_password`, which are RPCs, not local
  writes (FR-009).
- The router (ui-contract §1) hides the doors first. The guard catches a button that a screen forgot.

`Failure.licenceReadOnly()` text: "The licence does not allow changes right now." /
"الترخيص لا يسمح بالتعديل الآن."

## 5. Sync classifier

`lib/core/sync/data/upload_classifier.dart`:

- `SyncReasons.licenceEnded = 'licence_ended'`.
- `P0001` with message `licence_ended` → `UploadDecision.park(SyncReasons.licenceEnded)`.
- An RLS refusal (`42501`) on `price_changes` or `queue_moves` while `LicenceWriteGuard.view.canWrite` is false →
  the same park. Otherwise it stays `not_allowed`.
- A parked entry is kept. "Needs attention" offers "Try again" once `canWrite` is true again (FR-025).

## 6. Tests

| File | Covers |
|---|---|
| `test/core/licence/licence_cases_test.dart` | all 45 JSON cases |
| `test/core/licence/trusted_clock_test.dart` | rollback, CMOS 2010, forward jump, offset after sync, restart keeps `latest_seen_at`, run counter |
| `test/core/licence/offline_rule_test.dart` | day 9 / 10 / 14 / 15, crossing at 15:00 locks next clinic day only, night shift past midnight before `dayChangeHour` |
| `test/core/licence/strip_rule_test.dart` | priority, `settings.clinic` gating, Arabic plurals |
| `test/core/licence/licence_write_guard_test.dart` | refused insert/update rolls back; `insertEvent` and `executeLocal` pass |
| `test/core/sync/upload_classifier_test.dart` | `licence_ended` parks |
