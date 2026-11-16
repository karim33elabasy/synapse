# Tasks: Licence States (slice 008)

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md), [data-model.md](data-model.md),
[contracts/](contracts/) (admin, domain, server, ui, `licence-cases.json`), [quickstart.md](quickstart.md),
[supabase-steps.md](supabase-steps.md), [notes.md](notes.md) (created in T001)

**Who implements**: Claude Sonnet 5.5, one phase at a time. Every task names the file to write and an existing
file to copy the pattern from. **(Opus review)** marks licence, money and security logic: when you finish those
tasks, stop and ask the owner to switch to Opus for a review before going on. Do not start the next phase until the
phase's **Checkpoint** passes.

**Owner's requests for this slice (keep them in mind on every task):**

1. Production ready: each phase ends with the full gate and its own checks, not only at the end. No stubs, no
   `TODO`, no hard-coded dates, no `DateTime.now()` in licence code.
2. Flutter and Supabase both: the server is the authority (it refuses or flags), the app mirrors the same rule so
   the PC behaves the same offline. Both sides must pass **the same 45 cases** in `contracts/licence-cases.json`.
3. Egypt and Arab countries: every rule works in the clinic's own time zone and clinic day (`day_change_hour`),
   Arabic plurals are right, digits are Western, dates are Gregorian (plan scenarios S1–S18).
4. Supabase work goes through the Supabase MCP on the dev project `cusbnavrvygblecvqlcj`. The owner approves each
   call; ask, do not skip.

**Tests**: small on purpose (same as 006–007). See "Test budget" at the end. No goldens.

---

## Rules for the implementer (read once; every one of these was learned the hard way in slices 005–007)

- **Branch**: work on `008-licence-states`, never on `main`. Commit only when the owner asks. Commit trailer:
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- **Shell file**: `lib/features/shell/presentation/app_scaffold_shell.dart` is touched by exactly one task (T032).
  Before that task run `git status --short lib/features/shell`; if the file shows as modified, stop and ask the owner.
- **Flutter on PATH**: run `which flutter` first. If it is empty, ask the owner for the path; do not guess.
- **Gate** (run at every Checkpoint, in the background, then wait with `until grep -q EXIT /tmp/gate.log; do sleep
  3; done`):
  `rm -f /tmp/gate.log; (dart format --set-exit-if-changed . && flutter analyze && dart run tool/check_ui_rules.dart
  && bash tool/check_no_stubs.sh && flutter test) > /tmp/gate.log 2>&1; echo EXIT $? >> /tmp/gate.log`
- **`dart fix --apply`**: one file per call (`dart fix --apply lib/x.dart`). Run `git diff pubspec.yaml` after it;
  it must be empty.
- **Strings**: add keys only with `python3 tool/add_strings.py` (en + ar). Arabic is Egyptian, feminine voice, short
  and calm, **except** where `contracts/ui-contract.md` gives the Arabic text: then copy it exactly. No string literal
  in a widget. Licence keys live in `lib/core/strings/licence_strings.dart` under the prefix `licence.*`.
- **Dates and numbers**: `DateFormat.yMMMMd(locale)` (long) or `DateFormat.MMMd(locale)` (strip, "3 Nov"), always
  Gregorian. Western digits in Arabic too: format numbers with the `en` locale. Day counts go through
  `LicenceText.days(n, locale)` only.
- **UI checker bans**: `Text('…${x}')`, `TextStyle(`, `EdgeInsets.only(left:|right:)`, `EdgeInsets.fromLTRB`,
  `Alignment.centerLeft/centerRight`, `Colors.*`, `Color(0x…)`. Use `EdgeInsetsDirectional`,
  `AlignmentDirectional`, theme tokens and the `App*` widgets in `lib/core/widgets`.
- **Five data states** on every screen: loading, empty, error, offline (stale), data. Copy
  `lib/features/settings/presentation/money_settings_screen.dart`.
- **Widget tests**: fake streams use `Stream.value` or `Stream.multi`, never `async*`. Provide the cubit only with
  `BlocProvider(create: …)`. A side sheet needs about 6 × `pump(250 ms)` to settle. Set the test window to
  1280 × 800 with `tester.view.physicalSize` and reset it in `addTearDown`.
- **Cubit `close()`**: cancel subscriptions with `unawaited(s.cancel())`; cancel timers too.
- **get_it**: register new things under a `// slice 008 licence` marker in `lib/core/utils/services_locator.dart`
  and add the same types to `test/core/utils/services_locator_test.dart`.
- **Table names** come only from `lib/core/db/tables.dart`. No table-name string literal anywhere else.
- **Time**: licence code never calls `DateTime.now()`. It takes a `Clock`/`TrustedClock` and `ClinicTime`
  (`lib/core/utils/clinic_time.dart`) as constructor arguments so tests can move time.
- **SQL lessons**:
  - use `array_append(a, x)`, not `a || x`, on text arrays;
  - no `declare` block nested inside an `if`;
  - write `\$` for a dollar sign inside Dart SQL strings;
  - every SECURITY DEFINER function has `set search_path = ''`, uses fully qualified names, and checks
    `org_id in (select public.my_org_ids())` (or `public.is_platform_admin()` for admin functions);
  - errors are `raise exception using errcode = 'P0001', message = '<reason_key>'` (`hint` / `detail` where the
    contract says);
  - internal helpers (`_licence_*`) get `revoke all … from public, anon, authenticated` and no grant;
  - the audit row is written in the same transaction (constitution V); the client never inserts into `audit_log`;
  - money rows are never refused for a licence problem: they are kept and get a `review_flags` row
    (constitution IV, server-contract §4);
  - **exact-replace** for patched functions: read the live body with `pg_get_functiondef`, `replace()` the old block,
    and `raise exception` if the old block is not found (copy `supabase/migrations/20261118101400_*.sql`). Never
    retype a whole function body from memory.
- **Server flow for every migration**:
  1. Write the file in `supabase/migrations/`.
  2. Apply it with Supabase MCP `apply_migration` (project `cusbnavrvygblecvqlcj`, `name` = the file name without
     the version and `.sql`, `query` = the file's text).
  3. Run Supabase MCP `get_advisors` with type `security`, then `performance`. No new ERROR may appear. Write any
     new WARN in `notes.md` with one line on why it is fine or how it was fixed.
  4. If a migration hangs or cannot alter the publication, do **not** retry. Give the file to the owner to paste
     into the SQL editor, then record it with Supabase MCP `execute_sql`:
     `insert into supabase_migrations.schema_migrations (version, name) values ('<version>', '<name>') on conflict do nothing;`
- **pgTAP**: `python3 tool/pgtap_wrap.py supabase/tests/licence_states.test.sql > /tmp/run.sql`, then pass the text
  of `/tmp/run.sql` to Supabase MCP `execute_sql`. The TAP output comes back as an "error"; that is normal. Every
  line must read `ok`. Read ids into variables **before** `set local role authenticated`. Every skipped check needs
  `disabled_reason`. Licence rows for tests are inserted directly as `postgres` inside the wrapped transaction (it
  rolls back), with `created_at` set explicitly.
- **Pattern files** (open them; do not work from memory):

  | Need | Copy from |
  |---|---|
  | Exact-replace patch of a function | `supabase/migrations/20261118101400_*.sql` |
  | `merge_row` latest body | `supabase/migrations/20261118100800_*.sql` (confirm with `grep -l "function public.merge_row" supabase/migrations \| sort \| tail -1`) |
  | `merge_contact` latest body | `grep -l "function public.merge_contact" supabase/migrations \| sort \| tail -1` |
  | `record_money` latest body | `grep -l "function public.record_money" supabase/migrations \| sort \| tail -1` |
  | Clinic date helper | `grep -l "function public._clinic_date" supabase/migrations` |
  | Admin RPC + `platform_audit` | `grep -l "function public.admin_set_licence" supabase/migrations` |
  | Admin functions to patch | `grep -l "function public.admin_list_clinics\|function public.admin_overview" supabase/migrations \| sort` |
  | Sync config | `powersync/sync-config.yaml` (the `clinic` stream) |
  | Local schema | `lib/core/db/schema.dart` (a download-only table, e.g. `roles`) |
  | Write path | `lib/core/db/power_sync_app_database.dart` (`insert`, `update`, `insertEvent`, `executeLocal`) |
  | Server time | `lib/core/sync/data/server_time_service.dart` |
  | Upload classifier | `lib/core/sync/data/upload_classifier.dart` |
  | Local datasource | `lib/features/billing/data/datasources/local_billing_datasource.dart` |
  | Cubit with streams | `lib/features/billing/presentation/cubit/patient_money_cubit.dart` |
  | Side sheet / dialog | `lib/core/widgets/app_side_sheet.dart`, `lib/core/widgets/app_dialog.dart` |
  | Settings screen | `lib/features/settings/presentation/money_settings_screen.dart` |
  | Router guard | `_can` in `lib/core/router/app_router.dart` |
  | Device settings | `grep -rn "device_settings" lib/core` |
  | Admin console | `admin/index.html`, `tool/build_admin_site.py` |
  | pgTAP helpers | `_t`, `_t_pay` in `supabase/tests/money_security.test.sql` |

  If a path above is slightly different in the repo, find it with `grep`/`find` and note the real path in
  `notes.md`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no open dependency).
- **[US#]**: the user story from spec.md. Setup, Foundational, Admin and Polish tasks have no story label.

---

## Phase 1: Setup

- [X] T001 Confirm the branch is `008-licence-states` (`git branch --show-current`) and that slice 007 is merged into it (`git log --oneline -5` shows `2904c1b`). Run `which flutter`. Create `specs/008-licence-states/notes.md` with sections `## Environment` (flutter path, open 007 tasks T062/T063/T065/T066 noted as "carried from 007"), `## Applied migrations`, `## Advisors`, `## pgTAP`, `## Gate runs`, `## Quickstart`, `## Real paths` (append-only log the later tasks write to).
- [X] T002 [P] Create folders, each with a `.gitkeep` until real files land: `lib/core/licence/{domain/entities,domain/usecases,data,presentation/widgets}` and `test/core/licence/`. Copy the layer layout of `lib/core/approvals/`.
- [X] T003 [P] Add table constants `subscriptions = 'subscriptions'` and `platformSettings = 'platform_settings'` to `lib/core/db/tables.dart`, and add both to the download-only list in that file if one exists (otherwise note in `notes.md` how download-only is marked).
- [X] T004 [P] Add route names `readOnly = '/read-only'` and `settingsLicence = '/settings/licence'` next to the other route names used by `lib/core/router/app_router.dart` (copy how `/settings/money` is declared). Wire both to placeholder `AppEmptyState` pages for now.
- [X] T005 [P] Add all slice strings in one run of `python3 tool/add_strings.py` into `lib/core/strings/licence_strings.dart` (class `LicenceStrings`, prefix `licence.*`): the 9 strips with trial variants and "ends today" variants, `/read-only` page, grace reminder dialog, renewal sheet, licence page, print-blocked message, `Failure.licenceReadOnly` text, "The licence had ended" (sync), "Taken after the licence ended" (review flag), state names (Trial, Active, Grace, Expired, Suspended, No licence), plan names. English and Arabic text **exactly** as in `contracts/ui-contract.md` §1–§7 and `contracts/domain-contract.md` §4. Glossary rows: licence, trial, grace, expired, suspended, read-only, renew, clinic code.

**Checkpoint**: gate green (nothing should change behaviour yet).

---

## Phase 2: Foundational (blocks every story)

### 2a. Server (Opus review)

- [X] T006 Write `tool/gen_licence_cases.dart`: reads `specs/008-licence-states/contracts/licence-cases.json` and prints a SQL block for pgTAP (one `is(...)` per case comparing `public.licence_state(...)` fields, and one per judged-time case for `public._licence_judged_at`). It inserts each case's rows into a fresh test org inside the transaction with explicit `created_at`. Output goes between the markers `-- BEGIN GENERATED CASES` / `-- END GENERATED CASES` in `supabase/tests/licence_states.test.sql` (the tool rewrites only that block). Add `dart run tool/gen_licence_cases.dart --check` that exits 1 if the block is stale; it becomes part of the Polish gate.
- [X] T007 (Opus review) Write `supabase/migrations/20261119100000_licence_state.sql` per server-contract §1–§3 and data-model §2.1–§2.3:
  - `public.licence_state(p_org uuid, p_at timestamptz default now())` returns a composite type `public.licence_result` (state text, ends_on date, grace_until date, days_left int, can_write bool, can_print bool, can_export bool, pending_status text, has_row bool); `stable`, `security definer`, `set search_path = ''`; raises `not_allowed` when `p_org not in (select public.my_org_ids())` and not `public.is_platform_admin()`; `grant execute … to authenticated` only.
  - Effective row: `today = public._clinic_date(p_at, p_org)`; candidates `starts_on <= today`; a `suspended` or `expired` row is a candidate only if `public._clinic_date(created_at, p_org) < today`; winner = latest `created_at`, tie → higher `id`; no candidate → `active`, `has_row = false`, `can_write = true`.
  - State: trial/active and `today <= ends_on` → that state; `ends_on+1 .. ends_on+7` → `grace` (`grace_until = ends_on + 7`); later → `expired`; a hand-set `grace` row → `grace` while `today <= ends_on`, else `expired`; `expired` → `expired`; `suspended` → `suspended`. `can_write` in trial/active/grace; `can_print` false only in suspended; `can_export` always true. `pending_status` = the status of a suspended/expired row created today (counts from tomorrow).
  - `public._licence_judged_at(p_device_ts timestamptz)`: `case when p_device_ts is null or p_device_ts < now() - interval '14 days' then now() else least(p_device_ts, now()) end`.
  - `public._licence_assert_write(p_org uuid, p_device_ts timestamptz default null)`: raises `licence_ended` (`P0001`, `hint` = the state) when `not (public.licence_state(p_org, public._licence_judged_at(p_device_ts))).can_write`.
  - `public._licence_can_write(p_org uuid, p_device_ts timestamptz)` returns boolean (for policies).
  - The three `_licence_*` helpers: no grant to `authenticated`.
  Apply with the server flow.
- [X] T008 (Opus review) Write `supabase/migrations/20261119100100_platform_settings.sql` per server-contract §5 and data-model §4: table `public.platform_settings (key text primary key, value jsonb not null, updated_at timestamptz not null default now())`, RLS on, policy `platform_settings_read` `for select to authenticated using (key = 'licence_contact')`, **no** insert/update/delete policies. Setter `public.admin_set_platform_setting(p_key text, p_value jsonb)`: `is_platform_admin()` else `not_allowed`; key must be `licence_contact` else `invalid_setting`; validate the shape and raise `invalid_setting` with the field name in `detail` on the first failure: `phone` "E.164, required"; `whatsapp` "E.164"; `hours_en`, `hours_ar` "Free text, up to 60 characters each"; `methods[]` with `kind` ∈ `bank_transfer`, `instapay`, `vodafone_cash`, `fawry`, `cash_office`, `other`, plus `label_en`, `label_ar`, `detail` "(up to 120 characters each). Up to 8 entries." Upsert, set `updated_at = now()`, and insert into `platform_audit` with `action = 'set_platform_setting'`, `detail = jsonb_build_object('before', <old value>, 'after', p_value)` (extend the `platform_audit` action check constraint if it has one; copy the latest check-constraint change). Seed one `licence_contact` row with clearly fake placeholder values. Apply with the server flow.
- [X] T009 Write `supabase/migrations/20261119100200_licence_sync.sql`: add `public.subscriptions` and `public.platform_settings` to the `powersync` publication, skipping a table already in `pg_publication_tables`; then assert (raise if false) that the live `merge_row` body does not route either table (these tables are download-only). Apply with the server flow; if the publication cannot be altered from MCP, follow step 4 of the server flow and tell the owner (supabase-steps.md).
- [X] T010 Update `powersync/sync-config.yaml`: in the `clinic` stream add `SELECT id, org_id, plan, period, status, starts_on, ends_on, amount_minor, currency, created_at FROM subscriptions WHERE org_id IN my_org` (copy the shape of the other `clinic` queries); add a new global stream `platform` with `auto_subscribe: true` and `SELECT key AS id, value, updated_at FROM platform_settings WHERE key = 'licence_contact'`. `notes` and `created_by` must never appear (FR-020). Then **ask the owner** to deploy it in the PowerSync dashboard and record the answer in `notes.md`.
- [X] T011 Write `supabase/tests/licence_states.test.sql` with checks 1, 2, 12 and 15 from server-contract "pgTAP" (generated case block from T006 for 1–2; RLS checks for 12; cross-org `not_allowed` for 15). Leave numbered placeholders for 3–11, 13, 14 as `skip(…)` with `disabled_reason` naming the task that fills them (T052 for 3–11 and 14, T062 for 13). Run it; every line `ok`. Log in `notes.md`.

### 2b. App foundation

- [X] T012 [P] Add download-only tables `subscriptions` (id, org_id, plan, period, status, starts_on, ends_on, amount_minor, currency, created_at) and `platform_settings` (id, value, updated_at) to `lib/core/db/schema.dart`, using the `Tables.*` constants (copy a download-only table such as `roles`).
- [X] T013 [P] Create the domain entities in `lib/core/licence/domain/entities/`: `licence_state.dart` (enum `trial, active, grace, expired, suspended` with `fromValue`), `licence_period.dart` (`LicencePeriod`: id, plan, period, status, startsOn, endsOn, amountMinor, currency, createdAt), `licence_result.dart` (data-model §2.1: state, endsOn, graceUntil, daysLeft, canWrite, canPrint, canExport, pendingStatus, hasRow), `licence_view.dart` (data-model §2.4: + offlineDays, offlineReadOnly, strip, period, contact; `canWrite = rule.canWrite && !offlineReadOnly`, `canPrint = rule.canPrint`), `licence_contact.dart` (phone, whatsapp, hoursEn, hoursAr, methods; `LicenceContact.builtIn`; `fromJson` that falls back to `builtIn` on any bad field), `licence_strip.dart` (sealed: `endingSoon(days, isTrial)`, `inGrace(until)`, `pendingSuspension`, `pendingExpiry`, `expired(endedOn)`, `suspended`, `offlineWarn(days, left)`, `offlineReadOnly(days)`, `clockWrong`, `none`). Pure Dart, Equatable, no Flutter, no PowerSync.
- [X] T014 (Opus review) Write `lib/core/licence/domain/licence_rule.dart`: `LicenceRule.evaluate(List<LicencePeriod> rows, DateTime today, {required DateTime Function(LicencePeriod) createdDay})` → `LicenceResult`, the exact twin of T007; and `LicenceRule.judgedAt(DateTime? deviceTs, DateTime serverNow)` (twin of `_licence_judged_at`). Dates are date-only (`DateTime.utc(y, m, d)`).
- [X] T015 Write `test/core/licence/licence_cases_test.dart`: load `specs/008-licence-states/contracts/licence-cases.json` with `File(...)`, run all 40 rule cases through `LicenceRule.evaluate` and all 5 judged-time cases through `LicenceRule.judgedAt`; one `test` per case named by its `id`. All 45 green.
- [X] T016 [P] Write `lib/core/licence/domain/trusted_clock.dart`: `TrustedClock({required DateTime Function() pcNow, required LicenceClockStore store})` with `now()` = `max(pcNow + offset, latestSeenAt)` (never backwards in a run or across restarts), `offlineDays(today)` = whole clinic days of `max(trustedNow − serverSeenAt, runMs)` (0 when `serverSeenAt` is missing), `clockLooksWrong` = `pcNow + offset < latestSeenAt − 10 min`. `LicenceClockStore` is an abstract interface (domain) over the device keys `licence.server_seen_at`, `licence.offset_ms`, `licence.latest_seen_at`, `licence.run_ms_since_contact`.
- [X] T017 [P] Write `lib/core/licence/domain/offline_rule.dart`: `OfflineRule.readOnly(offlineDays, firstOverDay, today)` true when offline days > 14 **and** `today` is after `firstOverDay` (never mid-day, FR-003a); `OfflineRule.warn(offlineDays)` true for days 10–14 (FR-012). `firstOverDay` is persisted under `licence.offline_over_day` and cleared on contact.
- [X] T018 [P] Write `lib/core/licence/domain/licence_text.dart`: `LicenceText.days(int n, String locale)`: English "1 day", "2 days"; Arabic يوم واحد، يومان، 3 أيام … 10 أيام، 11 يومًا … 99 يومًا، 100 يوم (use the CLDR rule: 0 → `0 يوم`, 1, 2, 3–10, 11–99, 100+ by `n % 100`); Western digits in both.
- [X] T019 [P] Write `test/core/licence/trusted_clock_test.dart` and `test/core/licence/offline_rule_test.dart` per domain-contract §6 (rollback, CMOS 2010, forward jump, offset after sync, restart keeps `latest_seen_at`, run counter; day 9/10/14/15, crossing at 15:00 locks the next clinic day only, night shift past midnight before `dayChangeHour`), plus `LicenceText.days` cases (1, 2, 3, 10, 11, 99, 100, 101, 102, 111) in `test/core/licence/licence_text_test.dart`.
- [X] T020 Write `lib/core/licence/data/licence_local_datasource.dart`: watch `Tables.subscriptions` (all rows for the org) and `Tables.platformSettings` (`id = 'licence_contact'`) via the PowerSync `watch` pattern of `local_billing_datasource.dart`; read/write the device keys through `executeLocal`; implement `LicenceClockStore`. Then `lib/core/licence/data/licence_repository_impl.dart` + `lib/core/licence/domain/licence_repository.dart` (`Either<Failure, T>`).
- [X] T021 Write `lib/core/licence/domain/usecases/watch_licence.dart` (`WatchLicence`): combines rows + contact + a 1-minute ticker + unlock/member-switch signals from `SessionBloc` into `LicenceView`, using `TrustedClock.now()` → `ClinicTime.today(...)` → `LicenceRule.evaluate` → `OfflineRule` → `LicenceStripRule.pick` (T023). On any read error emit the last good view, or Active with `hasRow = false`. Also `tick_trusted_clock.dart` (`TickTrustedClock`: every minute and on app close saves `latest_seen_at` and `run_ms_since_contact`) and `record_server_contact.dart` (`RecordServerContact(serverNow)`: saves `server_seen_at`, `offset_ms`, raises `latest_seen_at`, resets `run_ms_since_contact` and `licence.offline_over_day`).
- [X] T022 Write `lib/core/licence/presentation/licence_cubit.dart` (app-wide, state = `LicenceView`, created once at startup and provided above the router). Close cancels the subscription and the ticker. Test in `test/core/licence/licence_cubit_test.dart` (expired rows → read-only view; read error keeps last view).
- [X] T023 [P] Write `lib/core/licence/domain/licence_strip_rule.dart`: `LicenceStripRule.pick(view, {required bool canManageClinic})` returns at most one strip by the priority in ui-contract §2 (1 suspended, 2 expired, 3 offlineReadOnly, 4 pendingSuspension, 5 pendingExpiry, 6 offlineWarn, 7 inGrace, 8 endingSoon when `daysLeft <= 14`, 9 clockWrong). Rows 5, 7, 8 need `canManageClinic`. Test in `test/core/licence/strip_rule_test.dart` (priority, gating).
- [X] T024 (Opus review) Write `lib/core/licence/data/licence_write_guard.dart`: `LicenceWriteGuard` holds the latest `LicenceView` (fed by `LicenceCubit`); `check(String table)` throws `LicenceReadOnlyException` when `!view.canWrite`. Call it at the top of `insert` and `update` in `lib/core/db/power_sync_app_database.dart` (inside the transaction, so `writeTransaction` rolls back). Leave `insertEvent`, `executeLocal`, `deleteDevOnly` and the upload path unguarded. Add `Failure.licenceReadOnly()` to `lib/core/failure/` and map `LicenceReadOnlyException` to it where repos map DB exceptions (find the shared mapper with `grep -rn "Failure.unexpected\|catch (e" lib/core/failure lib/core/db`). Test in `test/core/licence/licence_write_guard_test.dart`: refused insert/update rolls back; `insertEvent` and `executeLocal` pass.
- [X] T025 (Opus review) Add `static const Set<Permission> writes` to `lib/core/auth/domain/entities/permission.dart`: patientsCreate, patientsEdit, catalogManage, doctorsManage, appointmentsManage, queueManage, visitsRecord, billingCollect, billingVoid, billingRefund, billingReview, cashManage, staffManage, adminApproveRequests. **Not** in it: views, `settingsClinic` (it also opens the licence page and strips; clinic-settings saves are stopped by T024 and the server guard), `devicesRegister`, `syncDiscard`, `adminViewAuditLog`. Change `_can` in `lib/core/router/app_router.dart` to return false for a `writes` permission when `!context.read<LicenceCubit>().state.canWrite`. Add a router `redirect`: a route whose builder is gated by a `writes` permission opened while `!canWrite` goes to `/read-only`. Test in `test/core/router/licence_gate_test.dart` (`/patients/new` → `/read-only` when expired; opens when active).
- [X] T026 [P] Write `lib/core/widgets/app_alert_strip.dart` (`AppAlertStrip`): full width, tone `info | warning | danger` from theme tokens, leading icon, message, optional trailing action button, `EdgeInsetsDirectional`, cannot be covered (DESIGN_SYSTEM.md:223). Add it to the widget gallery if one exists (`grep -rn "AppHint(" lib/features/dev 2>/dev/null`).
- [X] T027 Register under `// slice 008 licence` in `lib/core/utils/services_locator.dart`: `LicenceLocalDatasource`, `LicenceRepository`, `TrustedClock`, `WatchLicence`, `TickTrustedClock`, `RecordServerContact`, `LicenceWriteGuard` (singleton, also passed to the database), `LicenceCubit`; add the same types to `test/core/utils/services_locator_test.dart`. Provide `LicenceCubit` above `MaterialApp.router` in `lib/app.dart`.

**Checkpoint**: gate green; pgTAP checks 1, 2, 12, 15 `ok`; 45 Dart cases green; owner confirmed sync config deployed. Stop for **Opus review** of T007, T008, T014, T024, T025.

---

## Phase 3: User Story 1 — Clinic becomes read-only after the licence ends (Priority: P1) 🎯 MVP

**Goal**: an Expired clinic can view, print and export everything but cannot change anything, and a renewal brings it
back within one sync with no restart.

**Independent test**: quickstart Q1, Q2, Q6.

- [X] T028 [P] [US1] Write `lib/core/licence/domain/usecases/open_renewal_contact.dart` (`OpenRenewalContact(kind)`): `tel:<phone>` or `https://wa.me/<digits>?text=<message>` via `url_launcher`; message "Hello, I want to renew the licence for <clinic name> (<clinic code>)." / "مرحبًا، أريد تجديد ترخيص <اسم العيادة> (<رمز العيادة>)." chosen by locale; returns `Left(Failure.cannotOpenLink())` when `launchUrl` is false or throws. Add `cannotOpenLink` to `Failure` if missing. Register under the slice 008 marker.
- [X] T029 [US1] Write `lib/core/licence/presentation/widgets/renewal_sheet.dart` (an `AppSideSheet`) per ui-contract §4: phone with Call, WhatsApp with Open, hours by locale, "Ways to pay" list (label by locale + detail), clinic code with Copy. If a link cannot be opened, show the number with Copy and a toast. Contact from `LicenceView.contact` (falls back to `LicenceContact.builtIn`).
- [X] T030 [US1] Replace the `/read-only` placeholder with `lib/core/licence/presentation/read_only_page.dart` per ui-contract §1: lock icon, "This clinic is read-only", reason line by state (expired: "Your licence ended on <date>."; suspended; offline), "You can still view, print and export everything.", buttons Call Synapse, WhatsApp, Licence details (→ `/settings/licence`), Back. When `canWrite` becomes true while on this page, pop back automatically.
- [X] T031 [US1] Write `lib/core/licence/presentation/widgets/licence_app_strip.dart` (`LicenceAppStrip`): `BlocBuilder<LicenceCubit, LicenceView>` rendering `view.strip` with `AppAlertStrip`; this task implements the `expired` strip text ("Your licence ended on 3 Nov. You can view, print and export. Renew to make changes.") with the Renew action opening the renewal sheet; other strip kinds render through the same switch and are filled in by later stories (the switch must be exhaustive now: render their text already if the strings exist, never a blank).
- [X] T032 [US1] Mount `LicenceAppStrip` above the router outlet in `lib/features/shell/presentation/app_scaffold_shell.dart` (check `git status` first, see Rules) so it shows on every signed-in screen and cannot be covered by side sheets. Signed-in screens only; not the lock screen.
- [X] T033 [US1] Open forms keep typed text and disable Save while `!canWrite`: add a small `LicenceWriteScope` widget in `lib/core/licence/presentation/widgets/licence_write_scope.dart` exposing `canWrite` to descendants, and use it in the Save/Submit buttons of the existing form sheets (find them with `grep -rln "AppButton.primary" lib/features/*/presentation/widgets`). Disabled Save shows the reason via the strip, not a dialog.
- [X] T034 [US1] Hide write buttons that are not behind `_can` (any button that calls a use case writing a synced table but is shown without a permission check). Find them with `grep -rn "onPressed" lib/features | grep -v "_can"` reviewed per screen; wrap each in the `LicenceWriteScope` check. List every touched file in `notes.md`.
- [X] T035 [US1] Confirm export never checks the licence (SC-007): `grep -rn "canWrite\|LicenceCubit" lib/features/*/presentation/*export*` must be empty; confirm printing in Expired works (`DocumentPrinter` unchanged until US4).
- [X] T036 [US1] Widget tests in `test/core/licence/read_only_ui_test.dart`: expired strip in en and ar at 1280 px (text, Western digits, Gregorian date, RTL action on the left); `/read-only` page buttons; renewal sheet shows contact and copies the code; Save disabled on an open form with typed text kept; view switches to active → Save enabled with no rebuild of the route.

**Checkpoint**: gate green; walk Q1, Q2 and Q6 on one PC against dev (admin sets the rows) and tick them in `notes.md`.

---

## Phase 4: User Story 2 — Owner is warned before the end and during grace (Priority: P2)

**Goal**: members with `settings.clinic` see the countdown, the grace strip and one reminder a clinic day; others see
nothing.

**Independent test**: quickstart Q3, Q5.

- [X] T037 [P] [US2] Fill the `endingSoon` (licence and trial wording; `days_left = 0` → "ends today" / "ينتهي اليوم"; "Your trial ends in 5 days" / "تنتهي الفترة التجريبية خلال 5 أيام"), `inGrace` ("Your licence ended. Everything works until 10 Nov. Renew now.") and `pendingExpiry` ("Your licence ends tonight. From tomorrow the clinic is read-only.") cases in `licence_app_strip.dart`, all using `LicenceText.days`. `canManageClinic` comes from `SessionBloc` (`member.can(Permission.settingsClinic)`).
- [X] T038 [P] [US2] Write `lib/core/licence/domain/reminder_rule.dart`: `ReminderRule.due(view, {required bool canManageClinic, required DateTime? lastReminded, required DateTime today})` true when state is Grace, `canManageClinic`, and `lastReminded != today` (FR-018). Write `lib/core/licence/domain/usecases/mark_reminded.dart` (`MarkReminded(memberId, today)` → device key `licence.reminded.<member_id>` via `executeLocal`). Register both.
- [X] T039 [US2] Write `lib/core/licence/presentation/widgets/grace_reminder_dialog.dart` per ui-contract §3 ("Your licence has ended", "The clinic keeps working until <date>.", "After that it becomes read-only.", "<n> days left."; buttons "Remind me tomorrow" and "Renew now"; both call `MarkReminded`; "Renew now" then opens the renewal sheet). Show it once after unlock: hook into the existing unlock flow (find it with `grep -rn "SessionUnlocked" lib/features/shell lib/core/auth/presentation`) using a `BlocListener` that checks `ReminderRule.due`. It never blocks work.
- [X] T040 [US2] Tests in `test/core/licence/grace_reminder_test.dart`: `ReminderRule.due` (owner first unlock → true; same day → false; next clinic day after `dayChangeHour` → true; receptionist → false); widget test of `endingSoon` (5 days, 0 days, trial) and `inGrace` in en and ar at 1280 px; receptionist sees no strip.

**Checkpoint**: gate green; walk Q3 and Q5 and tick them in `notes.md`.

---

## Phase 5: User Story 3 — Offline PCs and wrong clocks cannot extend a licence (Priority: P3)

**Goal**: a PC that stays offline more than 14 days, or whose clock is moved, turns read-only from the next clinic
day and recovers at the next sync.

**Independent test**: quickstart Q8, Q9, Q10.

- [X] T041 [US3] (Opus review) Call `RecordServerContact(serverNow)` from `ServerTimeService.raise` in `lib/core/sync/data/server_time_service.dart` and after each successful upload ack in the upload connector (find with `grep -rn "uploadData\|completeTransaction\|complete()" lib/core/sync`). Inject the use case; do not import Flutter into the service.
- [X] T042 [US3] Run `TickTrustedClock` every minute from `LicenceCubit`'s ticker and on app close (`AppLifecycleListener.onExitRequested` or the existing close hook; find with `grep -rn "AppLifecycle" lib`).
- [X] T043 [P] [US3] Fill the `offlineWarn` ("This PC has not connected for 10 days. Connect to the internet within 4 days to keep making changes."), `offlineReadOnly` ("This PC has not connected for 15 days. Connect to the internet to make changes.") and `clockWrong` ("This PC's date looks wrong. Check the date and time in Windows.") cases in `licence_app_strip.dart` (no action button).
- [X] T044 [US3] Add a debug-only test hook for Q8: `--dart-define=LICENCE_CLOCK_SHIFT_DAYS=<n>` read once in `lib/core/licence/data/licence_clock_debug.dart`, applied to `pcNow` only when `kDebugMode`; release builds ignore it (assert with a unit test that the release constant path returns 0). Document in `quickstart.md` Q8 how to use it.
- [X] T045 [US3] Add "This PC last connected <relative time>" to the data the licence page will use (`LicenceView.serverSeenAt`) and make sure the clinic switch on a multi-clinic PC keeps per-PC clock keys but re-evaluates per clinic (S11).
- [X] T046 [US3] Tests in `test/core/licence/offline_flow_test.dart`: `WatchLicence` with fake store and fake clock: day 10 warn, day 14 15:00 still writes, day 15 read-only, contact → full work at once; PC clock set to 2010 → `clockWrong` and offline days unchanged; strips in en and ar at 1280 px.

**Checkpoint**: gate green; walk Q8, Q9, Q10 (owner runs Q9/Q10 on a Windows test PC) and tick them in `notes.md`.

---

## Phase 6: User Story 4 — Suspension (Priority: P4)

**Goal**: a suspension recorded today counts from the clinic's next day; then no writes, no printing, export still
works; the reason never shows.

**Independent test**: quickstart Q4.

- [X] T047 [P] [US4] Fill the `suspended` ("Your clinic's account is suspended. Contact Synapse." / "تم إيقاف حساب العيادة. تواصل مع Synapse.") and `pendingSuspension` ("This clinic's account will be suspended from tomorrow.") cases in `licence_app_strip.dart`, action Contact → renewal sheet. Confirm nothing reads `notes` (it is not synced, FR-020).
- [X] T048 [US4] Block printing only when suspended: inject `LicenceCubit` state (or a `bool Function() canPrint`) into `DocumentPrinter` in `lib/core/documents/document_printer.dart`; when `!canPrint`, return false and show the toast "Printing is off while the account is suspended. You can still export." / "الطباعة متوقفة أثناء إيقاف الحساب. يمكنك التصدير." Printing stays on in Expired and offline read-only. Write the print `insertEvent` only when it really printed.
- [X] T049 [US4] Tests in `test/core/licence/suspension_test.dart`: `DocumentPrinter` refuses in Suspended and prints in Expired and Grace; suspended strip in en and ar at 1280 px; pending suspension today still writes.

**Checkpoint**: gate green; walk Q4 and tick it in `notes.md`.

---

## Phase 7: User Story 5 — The server enforces the licence on every upload (Priority: P5) (Opus review)

**Goal**: a modified or offline client cannot write after the licence ends; money is kept and flagged; parked rows
can be sent again after renewal.

**Independent test**: quickstart Q7, Q11; pgTAP 3–11, 14.

- [X] T050 [US5] (Opus review) Write `supabase/migrations/20261119100300_record_money_licence.sql` with the exact-replace pattern: in the live `record_money` body replace
  ```sql
  select s.ends_on, s.status into v_lic
  from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;
  if found and v_lic.status <> 'grace' and v_lic.ends_on < (v_at at time zone 'UTC')::date then
    v_flags := array_append(v_flags, 'licence_expired');
  end if;
  ```
  with
  ```sql
  v_lic := public.licence_state(v_org, public._licence_judged_at(v_at));
  if not v_lic.can_write then
    v_flags := array_append(v_flags, 'licence_expired');
  end if;
  ```
  and change the `v_lic` declaration to `public.licence_result`. Raise if the old block is not found (stop and tell the owner `record_money` changed since slice 007). It never refuses. Apply with the server flow.
- [X] T051 [US5] (Opus review) Write `supabase/migrations/20261119100400_licence_write_guards.sql` (exact-replace for each function body; raise if a marker is missing):
  - `merge_row` (latest body, 20261118100800): after the org check, before the table switch, `perform public._licence_assert_write(v_org, (p_row->>'updated_at')::timestamptz);` (use the variable names that exist in the body).
  - `merge_contact`: the same with the row's `updated_at`.
  - Insert policies on `price_changes` (`with check (… and public._licence_can_write(org_id, changed_at))`) and `queue_moves` (`… _licence_can_write(org_id, at)`): drop and re-create keeping the existing conditions.
  - `perform public._licence_assert_write(<org>);` at the start (after the org/permission check) of `save_role`, `copy_role`, `delete_role_reassign`, `set_member_role`, `set_role_money`, `staff_create_member`, `staff_set_role`, `staff_set_active`, `staff_set_gender`, `set_clinic_rules`, `seed_cash_accounts`, `decide_review_flag`.
  - Do **not** touch `events`, `audit_log`, `set_my_pin`, `clear_must_change_password`, `register_device`, `enroll_member_device`, `server_now`, `set_idle_lock_minutes` (FR-009).
  Apply with the server flow.
- [X] T052 [US5] Fill pgTAP checks 3–11 and 14 in `supabase/tests/licence_states.test.sql` (server-contract list). Run; every line `ok`. Log in `notes.md`.
- [X] T053 [US5] (Opus review) In `lib/core/sync/data/upload_classifier.dart` add `SyncReasons.licenceEnded = 'licence_ended'`; map `P0001` with message `licence_ended` → `UploadDecision.park(SyncReasons.licenceEnded, serverCode: …)`; map `42501` on `price_changes` or `queue_moves` while `!LicenceWriteGuard.view.canWrite` → the same park (otherwise unchanged `not_allowed`). Inject the guard. Extend `test/core/sync/upload_classifier_test.dart`.
- [X] T054 [US5] Needs attention: in `lib/features/sync_issues/presentation/needs_attention_screen.dart` and `issue_sheet.dart` show "The licence had ended" / "كان الترخيص منتهيًا" for `licence_ended`, and enable "Try again" only when `LicenceCubit.state.canWrite` (FR-025).
- [X] T055 [US5] Review flag text: change the English and Arabic text of `BillingStrings.ruleLicenceExpired` (`lib/core/strings/billing_strings.dart:143`) to "Taken after the licence ended" / "تم تحصيله بعد انتهاء الترخيص" via `tool/add_strings.py` (update mode, or edit both JSON files if the tool has none; note which in `notes.md`).
- [X] T056 [US5] Test in `test/features/sync_issues/licence_issue_test.dart`: a parked `licence_ended` entry shows the text; Try again disabled while expired and enabled after the view turns active.

**Checkpoint**: gate green; pgTAP 1–12, 14, 15 `ok`; walk Q7 (owner helps with the modified client, or use a pgTAP-style SQL call stamped as an old device time) and Q11 (Riyadh / Cairo night shift) and tick them. Stop for **Opus review** of T050, T051, T053.

---

## Phase 8: User Story 6 — Licence page in Settings (Priority: P6)

**Goal**: the owner sees state, plan, end date, next period and history with amounts; others see the state line.

**Independent test**: quickstart Q12 (PC part).

- [X] T057 [P] [US6] Write `lib/core/licence/domain/usecases/watch_licence_history.dart` (`WatchLicenceHistory`: every `LicencePeriod`, newest first by `starts_on` then `created_at`, FR-027). Register it.
- [X] T058 [US6] Write `lib/features/settings/presentation/licence_page.dart` (+ `lib/features/settings/presentation/manager/licence_page_cubit.dart`) per ui-contract §5, replacing the `/settings/licence` placeholder: Renew button; State, Plan, Ends "<date> (<n> days left)", "Next period starts <date>" when a future row exists (case `renewal-ahead-of-end`), "This PC last connected <relative>"; History table (`AppTable`) with period, status (Suspended shows no reason) and amount in the row's currency using the clinic money format (`lib/core/currency/`). Members without `settings.clinic` see only the State line. Five data states.
- [X] T059 [US6] Add a "Licence" entry to `lib/features/settings/presentation/settings_screen.dart` visible to every signed-in member (the page itself gates the details).
- [X] T060 [US6] Widget test `test/features/settings/licence_page_test.dart`: owner sees history with "12,000 EGP" style amounts and "Next period starts"; receptionist sees only the state line; en and ar at 1280 px.

**Checkpoint**: gate green; walk Q12 (PC part) and tick it.

---

## Phase 9: Admin console (worked-out state + renewal contact)

- [X] T061 (Opus review) Write `supabase/migrations/20261119100500_admin_licence_state.sql` per admin-contract and server-contract §6 (exact-replace or full re-create of the latest bodies; copy their grants and checks): `admin_list_clinics` and `admin_clinic_detail` add `licence_state`, `licence_days_left`, `licence_ends_on`, `grace_until`, `pending_status`, `has_licence` from `public.licence_state(org_id)` and keep `licence_status` (raw latest row, one more release); `admin_overview` adds `licences: {trial, active, grace, expired, suspended, no_licence, ending_14d, in_grace}` (counts only). Apply with the server flow.
- [X] T062 Fill pgTAP check 13 in `supabase/tests/licence_states.test.sql`. Run the whole file; all 15 `ok`. Log in `notes.md`.
- [X] T063 Update the `platform-admin` Edge Function only if it whitelists RPC names or fields (`grep -rn "admin_list_clinics\|admin_set_licence" supabase/functions`): add `admin_set_platform_setting`. Deploy with Supabase MCP `deploy_edge_function` (owner approves).
- [X] T064 Update `admin/index.html`: clinic chip shows the worked-out state (Trial, Active, Grace (until 10 Nov), Expired, Suspended, No licence); pending text "Suspended from tomorrow" / "Expires tonight"; filters Trial, Active, Grace, Expired, Suspended, No licence, Ending in 14 days; overview counts per state; the `admin_set_licence` form gets the note "Suspension and expiry count from the clinic's next day."; a **Renewal contact** form in Settings (phone, WhatsApp, hours EN/AR, up to 8 payment methods with kind/labels/detail) that calls `admin_set_platform_setting('licence_contact', …)` and shows `invalid_setting` next to the field named in `detail`. The console never works out the state itself. Rebuild with `python3 tool/build_admin_site.py`.
- [ ] T065 Ask the owner to fill the real phone, WhatsApp, hours and payment methods in the console (supabase-steps.md) and confirm the PC renewal sheet shows them after one sync. Log in `notes.md`.

**Checkpoint**: gate green; pgTAP 15/15; console chips match the PCs for every test clinic (Q12 admin part).

---

## Phase 10: Polish and production readiness

- [X] T066 [P] Add `dart run tool/gen_licence_cases.dart --check` to the gate notes and run it; the pgTAP case block matches the JSON.
- [X] T067 [P] Run `bash tool/check_no_stubs.sh` and `grep -rn "DateTime.now()" lib/core/licence` (must be empty) and `grep -rn "'subscriptions'\|'platform_settings'" lib | grep -v tables.dart` (must be empty).
- [X] T068 Final advisors (security + performance) after all six migrations; every new WARN explained in `notes.md`. Confirm `list_migrations` shows `20261119100000`–`20261119100500`.
- [ ] T069 DESIGN_SYSTEM §13 pass on the strip, `/read-only`, renewal sheet, grace dialog and licence page: 1366 / 1024 / 800 px × light / dark × en / ar. Fix overflow; record in `notes.md`.
- [X] T070 [P] Add a "Slice 008" section to `docs/SUPABASE.md`: the six migrations, `licence_state` and the helpers, guarded vs always-allowed paths, `platform_settings` and its setter, sync changes, the pgTAP file, and the owner steps from `supabase-steps.md`.
- [ ] T071 Quickstart walk: Q1–Q12 on the two Test Clinic A PCs and the Test Clinic B PC, then Q1, Q3, Q4 and Q8 again in Arabic at 1280 px (no untranslated text, RTL right, Western digits, Gregorian dates). Tick each in `notes.md` with date and PC.
- [ ] T072 Full gate one last time; pgTAP 15/15. Write a final report (tasks done, checks, anything left to the owner) and ask the owner whether to commit. Do not commit without a yes.

**Checkpoint**: everything above green; owner signs off.

---

## Dependencies and execution order

- **Phase 1 → Phase 2** (2a server and 2b app can run side by side; T011 needs T006–T009; T024–T025 need T022).
- **Phase 2 blocks every story.**
- **US1 (Phase 3)** needs only Phase 2. It is the MVP.
- **US2, US3, US4** need Phase 2 and T031 (the strip widget) from US1; otherwise independent of each other.
- **US5** needs Phase 2a (server functions) and T024 (guard for the classifier); independent of US2–US4.
- **US6** needs Phase 2; T045 (US3) adds "last connected" but the page shows "—" without it.
- **Admin (Phase 9)** needs T007–T008; independent of the app stories.
- **Polish** needs everything.

Within a phase: migration → apply → advisors → pgTAP; domain → data → use case → cubit → widget → test.

## Parallel opportunities

- Phase 1: T002, T003, T004, T005 together after T001.
- Phase 2: server track (T006–T011) alongside app track (T012–T027). Inside the app track: T013, T016, T017, T018, T023, T026 together; T019 after T016–T018.
- After Phase 3's T031: US2 (T037–T040), US3 (T041–T046), US4 (T047–T049) and US6 (T057–T060) in parallel; US5 server tasks (T050–T052) and Admin (T061–T065) in parallel with all of them.
- Example (US2 + US4 at once): T037 and T047 both edit `licence_app_strip.dart` — do those two one after the other; T038 and T048 are different files and run in parallel.

## Implementation strategy

1. **MVP** = Phase 1 + Phase 2 + Phase 3 (US1). The clinic turns read-only on expiry, can still print and export,
   and renewal restores it within one sync. Demo with Q1, Q2, Q6.
2. **Increment 2**: US5 server enforcement (closes the modified-client gap) — do this before shipping to real clinics.
3. **Increment 3**: US2 warnings and US4 suspension.
4. **Increment 4**: US3 offline and clock protection.
5. **Increment 5**: US6 licence page and the admin console.
6. Polish, quickstart walk, owner sign-off.

## Test budget

| Kind | Files | Count (about) |
|---|---|---|
| Shared cases (Dart) | `test/core/licence/licence_cases_test.dart` | 45 |
| Unit | trusted_clock, offline_rule, licence_text, strip_rule, licence_write_guard, upload_classifier (added cases), grace_reminder (rule part) | 40 |
| Cubit | `licence_cubit_test.dart` | 3 |
| Router | `test/core/router/licence_gate_test.dart` | 2 |
| Widget | read_only_ui, grace_reminder (strip part), offline_flow (strips), suspension, licence_issue, licence_page | 20 |
| pgTAP | `supabase/tests/licence_states.test.sql` | 15 checks (+ 45 generated case assertions inside checks 1–2) |
| Manual | quickstart Q1–Q12 + 4 Arabic repeats | 16 |
