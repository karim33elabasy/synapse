# Research: Licence states

**Feature**: 008-licence-states | **Date**: 2026-11-16 | **Plan**: [plan.md](plan.md)

Each section records a **Decision**, **Why**, and **Rejected** options. No item in the Technical Context was left as
NEEDS CLARIFICATION. The one open question in the spec (Q1, when read-only starts) was answered "B": the day in
progress finishes, and read-only starts on the next clinic day (FR-003a).

---

## R1 · One rule, written twice and tested as one

**Decision**
- The rule lives in two places:
  - SQL: `public.licence_state(p_org uuid, p_at timestamptz)`, security definer, `search_path = ''`, revoked from
    `authenticated` and `anon`. Server functions call it.
  - Dart: `LicenceRules.stateAt(periods, now, clinicTime)` in `lib/core/licence/domain/licence_rules.dart`, pure
    with no I/O.
- Both are tested against **one case table**, `contracts/licence-cases.json`:
  - The Dart test reads the JSON directly.
  - `tool/gen_licence_cases.dart` writes the case block of `supabase/tests/licence_states.test.sql` from the same
    JSON.
  - CI runs the generator and fails if the committed SQL differs (`git diff --exit-code`).

**Why**
- The PC must decide offline, so the rule has to exist in Dart.
- The server must decide for a modified app, so it has to exist in SQL.
- Two copies drift only if nothing checks them. A shared table is the cheapest check that covers SC-004.

**Rejected**
- **Only on the server, with the PC asking.** This breaks offline (Principle II).
- **Only on the PC.** A modified app could skip it (SC-005).
- **Store a computed `state` column, updated nightly.** Rejected for the reasons in R4.
- **Compile one rule to both languages.** No tool exists for this, and the rule is about 40 lines.

---

## R2 · Which licence row counts

**Decision**

Let *today* be the clinic date of the moment being judged (R3).

1. The **candidates** are the clinic's rows with `starts_on ≤ today`.
2. A candidate with status `suspended` or `expired` counts only if `clinic_date(created_at) < today`. These are the
   only statuses that take rights away, so they wait for the next clinic day (FR-003a).
3. The **effective row** is the candidate with the latest `created_at`. Ties are broken by `id`.
4. If there is no effective row, the clinic is **Active**, with `source = none`. "No licence" is the admin
   console's label for a clinic with no rows at all (FR-004).
5. The state then follows from the effective row:

| Effective row status | today ≤ ends_on | ends_on < today ≤ ends_on + 7 | today > ends_on + 7 |
|---|---|---|---|
| trial | Trial | Grace (until ends_on + 7) | Expired |
| active | Active | Grace (until ends_on + 7) | Expired |
| grace (hand-set) | Grace (until ends_on) | Expired | Expired |
| expired (hand-set) | Expired | Expired | Expired |
| suspended | Suspended | Suspended | Suspended |

6. The permissions follow from the state:
   - **write:** Trial, Active and Grace only.
   - **print:** every state except Suspended.
   - **export:** always.
7. **Days left:**
   - Trial and Active: `ends_on − today`.
   - Grace: `grace_until − today`.
   - Other states: none.
8. **Pending change:** if a `suspended` or `expired` row exists that would count from tomorrow, the rule also returns
   `pending_status`, so the console can show "Suspended from tomorrow".

**Why**
- The latest-created row is how the admin console already records history: a renewal is a new row.
- Waiting for `starts_on` lets us record a payment in advance without giving days away.
- The next-day rule for `suspended` and `expired` is the owner's answer to Q1.
- Renewals and un-suspensions apply at once (SC-002). Only a loss of rights waits.

**Rejected**
- **The row with the latest `ends_on`.** A suspension would then never win over a long paid period.
- **The row that covers today** (`starts_on ≤ today ≤ ends_on`). Grace and expiry need the row after it ends, so
  this still needs the latest-row rule.
- **Applying a suspension at once.** This was rejected by the Q1 answer: reception must not lose a patient's visit
  mid-day.

---

## R3 · The clinic day and time zones

**Decision**
- *today* = `((at at time zone org.timezone) − day_change_hour hours)::date`. This is exactly
  `public._clinic_date(org, at)`, which already exists (`20261118101400`). Cash days use the same function.
- On the PC, the same value comes from `ClinicTime.at(instant, timezone)` shifted by
  `ClinicRules.dayChangeHour` (0–6, default 4).
- The time zone is the IANA name in `organizations.timezone`, default `Africa/Cairo`. Postgres and the Dart
  `timezone` package both use the IANA database, so they agree on daylight saving.
- **Covered zones:**
  - Egypt `Africa/Cairo`: UTC+2, or UTC+3 in summer from the last Friday of April to the last Thursday of October,
    since 2023.
  - KSA `Asia/Riyadh`, Kuwait `Asia/Kuwait`, Qatar `Asia/Qatar` and Bahrain `Asia/Bahrain`: UTC+3.
  - UAE `Asia/Dubai` and Oman `Asia/Muscat`: UTC+4.
  - Jordan `Asia/Amman` (UTC+3 all year since 2022) and Syria `Asia/Damascus`.
  - Lebanon `Asia/Beirut` (has summer time).
  - Iraq `Asia/Baghdad`; Libya `Africa/Tripoli` (UTC+2).
  - Morocco `Africa/Casablanca` (UTC+1, with a change in Ramadan); Tunisia `Africa/Tunis`; Algeria
    `Africa/Algiers`.
  - Sudan `Africa/Khartoum`.
- The tzdata version on the PC comes from the `timezone` package. Its version is pinned in `pubspec.lock`.
  - When a country changes its rule (as Egypt did in 2023), we update the package.
  - Until then, the PC can be off by one hour near midnight. The server stays correct, and the next day is right
    again on both.
- The weekend (Friday, or Friday and Saturday) does **not** move any date.

**Why**
- A Cairo clinic must not be cut off at 2 a.m. local time, which is what the UTC check in `record_money` does today.
- `day_change_hour` already solves Ramadan night shifts for cash days. Using the same day for the licence means
  one "clinic day" across the app.
- Morocco's Ramadan change is the hardest case. tzdata models it, so we need no code of our own.

**Rejected**
- **UTC dates.** They end licences mid-shift in every Arab country.
- **A fixed offset per clinic.** It breaks with summer time in Egypt and Lebanon.
- **Skipping the weekend in grace.** It is more complex to explain and gives more to people who do not pay.
  7 calendar days always include at least 4 working days, even with a two-day weekend and a holiday.

---

## R4 · No stored state and no cron job

**Decision**
- Nothing stores the state. Every reader works it out from the rows and the time: the PC on each tick (R7), the
  server on each write, and the console on each load.
- No pg_cron job is used.

**Why**
- FR-003 says the state changes on its own, at the right date.
- A job that runs at 00:00 UTC is wrong for every zone, and a job per zone is fragile.
- A missed run would leave a clinic wrong for a day.
- Working it out costs one indexed lookup (R5).

**Rejected**
- **A nightly job writing `subscriptions.current_state`.** It is wrong between midnight and the run, and needs
  monitoring.
- **Database triggers on time.** Postgres has none.

---

## R5 · Getting the licence to every PC

**Decision**
- Add `public.subscriptions` to the `powersync` publication.
- Add it to the `clinic` stream in `powersync/sync-config.yaml` with an explicit column list:
  `id, org_id, plan, period, status, starts_on, ends_on, amount_minor, currency, created_at`.
- **Leave out:**
  - `notes`: it holds the suspension reason (FR-020) and our private remarks;
  - `created_by`: this is our staff id.
- **Keep** `amount_minor` and `currency`: the licence page lists past periods with what the clinic paid (FR-027).
  It is the clinic's own payment, not a secret from it.
- The PC's local table holds only these columns. The PC never uploads to it: `subscriptions` is not in the
  `merge_row` table switch, so any upload is refused with `invalid_table`. In the app it is only read.
- No new index: `subscriptions_org_idx on public.subscriptions (org_id, created_at desc)` already exists
  (`20261113120000_create_platform_admin_console.sql:21`) and serves the rule.
- The RLS select policy stays admin-only. PowerSync reads through its replication role, and the stream filter
  limits rows to `my_org`.

**Why**
- The PC needs the dates, status and amounts offline. It must not see why a clinic was suspended.
- Sync already brings a renewal to every online PC within one round (SC-002).

**Rejected**
- **An RPC the PC calls on start.** This does not work offline and adds a network wait.
- **Syncing the whole row.** It leaks the reason and our staff id.
- **A view `subscriptions_public`.** PowerSync streams replicate tables, not views, so a column list does the same
  job.

---

## R6 · A clock the PC cannot cheat

**Decision**

`TrustedClock` keeps four values in `device_settings` (data-model §3):

| Key | Meaning |
|---|---|
| `licence.server_seen_at` | The server time at the last successful contact (checkpoint or upload ack) |
| `licence.offset_ms` | The server time minus the PC time at that contact |
| `licence.latest_seen_at` | The highest trusted time ever observed |
| `licence.run_ms_since_contact` | The running time accumulated since the last contact (monotonic stopwatch, saved every minute and on close) |

- **Trusted now** = `max(pc_now + offset, latest_seen_at)`. It is saved back as `latest_seen_at` every minute.
- **Days offline** = `max(trusted_now − server_seen_at, run_ms_since_contact)`, counted in whole clinic days.
  - The PC turns read-only from the next clinic day after this passes 14 days (FR-003a, FR-012).
  - A warning shows from day 10 (FR-013).
- **On each contact:**
  - `server_seen_at` and `latest_seen_at` become the server time;
  - `offset_ms` is recomputed;
  - the running counter resets to 0.
- The server time comes from the existing `ServerTimeService`, which already reads the server's time at sync.
  `TrustedClock` subscribes to its `raise`.
- If `pc_now + offset` is more than 10 minutes below `latest_seen_at`, a new "PC date looks wrong" strip (ui-contract §2)
  shows. Nothing is locked for this alone.
- **Accepted limit.**
  - If the clock jumps **forward** while offline (for example a wrong year typed in), `latest_seen_at` rises and the
    PC may turn read-only early.
  - It recovers on the next contact, because the server time then wins.
  - This errs on the side of the licence, and it is visible.

**Why**
- **Dead CMOS batteries** are common on older clinic PCs in Egypt. After a power cut the PC may boot in 2000 or
  2010.
  - Without `latest_seen_at`, the licence would look valid for years and the offline count would go negative.
  - With it, nothing moves backwards.
- **Load shedding** turns PCs off for hours. Running time alone would stretch 14 days into weeks, so the
  wall-clock count must also apply. Taking the larger of the two closes both doors: a clock set back, and a PC kept
  off.
- **A wrong Windows time zone** (UTC instead of Cairo) is fixed by the offset.

**Rejected**
- **Trusting the PC clock.** This fails FR-014.
- **An NTP query from the app.** It needs the network, which is exactly what is missing, and is often blocked.
- **The Windows boot time or event log.** It is platform-specific and fragile, and a user can change it.
- **Locking at once on a backwards clock.** Too harsh for a dead battery. Showing a warning is enough, because
  the trusted time never goes back.

---

## R7 · One gate in the app

**Decision**
- **`LicenceCubit`** (in `lib/core/licence/presentation`):
  - It watches the synced `subscriptions` rows, `ClinicRules`, `TrustedClock` and the current member.
  - It emits `LicenceView`: state, dates, days left, `canWrite`, `canPrint`, `canExport`, `offlineDays`, and which
    strip to show.
  - It re-evaluates on every row change, every minute, and on unlock. That is cheap: the rule is pure.
- **Router:**
  - `_can(context, permission)` returns `false` for any permission in `Permission.writes` when `!view.canWrite`.
  - Every existing `lock && _can(...)` flag therefore closes with no per-screen code.
  - Write routes (`…/new`, `…/edit`, the checkout and so on) redirect to `/read-only`, which explains why and offers
    the contact details.
- **Guard:**
  - `LicenceWriteGuard.check(table)` runs in `DbTransaction.insert` and `DbTransaction.update`
    (`lib/core/db/app_database.dart`), the doors every local synced write goes through. It is not on
    `writeTransaction` itself, because `ServerTimeService.raise` and other device-only writes share that call.
    `MainUsecase` is only an interface, so it is not used.
  - A refused write throws, the transaction rolls back, and the repo returns `Left(Failure.licenceReadOnly())`.
    This catches buttons a screen forgot to hide. `insertEvent`, `executeLocal` and `audit_log` stay open.
  - **Exempt:** sign-in, lock, switching user, `set_my_pin`, the language setting, sync itself, and the local
    device settings (FR-009).
- **Printing:** `DocumentPrinter.print` checks `canPrint` and shows "Printing is off while the licence is
  suspended". Export does not check (FR-006, FR-007).
- **Strips:**
  - The new `AppAlertStrip` from `docs/DESIGN_SYSTEM.md` sits above the router outlet in the shell, so no page can
    cover it (FR-016).
  - The strip shown depends on the state and the member's permissions (ui-contract §2).
- **Reminder:**
  - The grace reminder dialog opens on the first unlock of each clinic day by a member with `settings.clinic`.
  - The mark is stored in `device_settings` under `licence.reminded.<member_id>` = clinic date (FR-018).
- **Typed text:** a form that turns read-only while open keeps its fields and disables Save, with a strip that
  says why. Its text is not discarded.

**Why**
- One fold in `_can` reuses the 007 role gates, which already cover every write door. Adding a check per screen
  would miss some.
- The guard is the safety net, and the server (R8) is the authority.

**Rejected**
- **A separate `LicenceGate` widget around each button.** That is hundreds of call sites, and easy to forget.
- **Logging the user out when expired.** This breaks FR-006 (view and export) and SC-007.

---

## R8 · Refusing late changes on every non-money write path

**Decision**

The PC uploads through four server paths (`lib/core/sync/data/synapse_connector.dart`). Each gets the rule:

| Path | Tables | Licence rule |
|---|---|---|
| `merge_row` (latest: `20261118100800`) | departments, catalog_items, item_prices, doctors, doctor_services, doctor_schedules, doctor_periods, doctor_booking_settings, appointments, queue_tickets, payment_methods, visits, visit_items, cash_accounts, approvals | **Refuse** `licence_ended` |
| `merge_contact` | contacts (patients) | **Refuse** `licence_ended` |
| Direct insert (RLS `with check`) | price_changes, queue_moves | **Refuse**: the insert policy adds the licence check |
| Direct insert (RLS `with check`) | events, audit_log | **Allow**. Sign-in, lock, print and export are logged here (FR-009). |
| `record_money` | invoices, invoice_lines, invoice_voids, payments, cash_days, cash_day_closings, cash_transfers | **Flag** `licence_expired`, never refuse (R9) |

- **Clinic RPCs that change data** get the same guard at the time of the call. The call is online, so the judged
  time is `now()`:
  - `save_role`, `copy_role`, `delete_role_reassign`, `set_member_role` and `set_role_money`;
  - `staff_create_member`, `staff_set_role`, `staff_set_active` and `staff_set_gender`;
  - `set_clinic_rules`, `seed_cash_accounts` and `decide_review_flag`.
- **These stay allowed** (FR-009): `set_my_pin`, `clear_must_change_password`, `register_device`,
  `enroll_member_device`, `server_now`, and `set_idle_lock_minutes` (a device convenience).
- **One helper** does the check everywhere:
  `public._licence_assert_write(p_org uuid, p_device_ts timestamptz)`.
  - It raises `licence_ended` (P0001) when the clinic cannot write.
  - **Judged time:**
    ```
    v_judged := case when p_device_ts is null or p_device_ts < now() - interval '14 days'
                     then now() else least(p_device_ts, now()) end;
    ```
  - It is used only for the licence. `v_eff` in `merge_row`, which decides the last-write-wins times, is unchanged.
- Each function is patched with the house exact-replace pattern from `20261118101400`: insert one `perform` line
  after the org is resolved.
- **Client side:**
  - `SyncReasons.licenceEnded = 'licence_ended'` is added to the upload classifier.
  - A refused entry is parked in "Needs attention" with "The licence had ended", like `not_allowed` today (FR-025).
  - The typed data is kept in the entry and can be retried after renewal.

**Why**
- The server decides, whatever the app does (SC-005).
- The 14-day clamp matches the offline limit. A change can be legitimately at most 14 days old, so an older claim
  is either a broken clock or an attempt to backdate.

**Rejected**
- **Judging by arrival time only.** This would refuse honest offline work done during an active period that
  arrives after the end (FR-022).
- **Refusing money.** Money already taken from a patient must never be lost (Principle III).
- **Changing `v_eff`.** This would alter the 007 conflict behaviour, which is out of scope.

---

## R9 · `record_money`: the flag uses the same rule

**Decision**
- Patch `record_money` (current text from `20261118101400`) and replace the licence lines from `20261118100700`:
  ```
  v_lic := public.licence_state(v_org, v_judged);
  if not v_lic.can_write then v_flags := array_append(v_flags, 'licence_expired'); end if;
  ```
  `v_judged` uses the same clamp as R8.
- The money is never refused. The flag shows in the admin console and in the clinic's review list as "Taken after
  the licence ended".
- The patch fails loudly if the old text does not match exactly once, as in `20261118101400`.

**Why**
- Today's check is UTC-only, ignores grace for paid periods (it treats day 1 of grace as expired), and ignores
  suspended.
- One rule for both functions keeps SC-004 true.

**Rejected**
- **A new flag `licence_suspended`.** Nothing reads it differently, and the reviewer sees the same thing.
- **Rewriting `record_money` whole.** Too large a diff on the most important function. A patch is reviewable.

---

## R10 · Admin console

**Decision**
- **Patch the admin functions:**
  - `admin_list_clinics` returns `licence_state`, `licence_days_left`, `licence_ends_on`, `grace_until`,
    `pending_status` and `has_licence`.
  - `admin_clinic_detail` returns the same values plus the row history (as today).
  - `admin_overview` returns counts per state, plus "No licence", "Ending in 14 days" and "In grace".
- **`admin/index.html`:**
  - The status chip uses the worked-out state, not the row's status.
  - Filter groups: Trial, Active, Grace, Expired, Suspended, No licence.
  - "Ending in 14 days" keeps its list but uses the clinic date.
  - A "Renewal contact" form edits `platform_settings` (R11).
  - A pending suspension shows as "Suspended from tomorrow".
- `admin_set_licence` stays as it is (`reason_required` for a suspension without a note).

**Why**
- FR-027 and FR-028 require the console to agree with the app. Showing the raw row status disagrees on every
  expired clinic whose row still says `active`.

**Rejected**
- **Computing the state in JavaScript.** That would be a third copy of the rule.

---

## R11 · Renewal contact details

**Decision**
- **New table:**
  ```
  public.platform_settings(
    key        text primary key,
    value      jsonb not null,
    updated_at timestamptz not null default now()
  )
  ```
  - RLS on; `select` for `authenticated` where `key in ('licence_contact')`; no write policies.
  - Written only by `admin_set_platform_setting(p_key, p_value)`, which is security definer and checks the
    platform admin.
- **Seed row** `licence_contact`:
  ```json
  {
    "phone": "+20…",
    "whatsapp": "+20…",
    "hours_en": "Sun–Thu 10:00–18:00",
    "hours_ar": "الأحد–الخميس 10:00–18:00",
    "methods": [
      {"kind": "bank_transfer", "label_en": "Bank transfer", "label_ar": "تحويل بنكي", "detail": "IBAN EG…"},
      {"kind": "instapay", "label_en": "InstaPay", "label_ar": "إنستاباي", "detail": "name@instapay"},
      {"kind": "vodafone_cash", "label_en": "Vodafone Cash", "label_ar": "فودافون كاش", "detail": "010…"},
      {"kind": "fawry", "label_en": "Fawry", "label_ar": "فوري", "detail": "code …"}
    ]
  }
  ```
  - The real numbers are filled in by the owner in the console. The migration seeds placeholders.
  - `methods` is a list, so Gulf methods (STC Pay, mada or a local bank) can be added for a Gulf clinic later with
    no schema change.
- **Sync:** a global stream `platform` (no parameters) with `select key, value, updated_at from platform_settings
  where key = 'licence_contact'`.
- **Fallback:** if the row has not synced yet, the app shows the contact compiled in at build time.

**Why**
- Payment in Egypt is manual and changes often: a new Vodafone Cash number, a bank change. Shipping an app update
  for a phone number is wrong.
- WhatsApp is how clinics actually reach us. The strip's action opens `wa.me/<number>` with a prefilled message
  that includes the clinic name.

**Rejected**
- **A column on `organizations`.** The contact is ours, not the clinic's.
- **Hard-coding it.** Changes would need a release.

---

## R12 · Arabic, digits and dates

**Decision**
- All strings live in `lib/core/strings/licence_strings.dart` in Arabic and English, following the house strings
  pattern.
- Dates use `intl` `DateFormat.yMMMMd(locale)`, Gregorian, with Arabic month names in `ar`.
- Digits stay Western (0–9) in both languages, the house rule (`lib/app.dart`, `language_switcher.dart`). Clinic
  staff read phone numbers, receipts and dates in Western digits across Egypt and the Gulf.
- The day count uses Arabic plural forms through easy_localization `plural()`:
  - "يوم واحد" for one day;
  - "يومان" for two;
  - "3 أيام" for 3–10;
  - "11 يومًا" for 11 and more.
- RTL: the strip's action button sits on the reading end, using `EdgeInsetsDirectional`.

**Why**
- Arabic plurals have six forms. Getting "3 day" wrong in Arabic looks careless on the one message that asks for
  money.

**Rejected**
- **Hijri dates.** Invoices and the licence are Gregorian in every target country's private clinics, and a Hijri
  date can shift by a day with moon sighting.
