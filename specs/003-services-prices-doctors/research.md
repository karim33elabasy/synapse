# Research: Services, Prices and Doctors

**Date**: 2026-11-12 · **Spec**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md)

Each entry: the decision, why, and what else was weighed. "Checked" names what the decision rests
on; "To prove" names what implementation must still show.

## R1. How catalog and doctor changes travel to the server

- **Decision**: one generic server function, `merge_row(table, id, op, data, device_ts)`, applies
  PowerSync upload entries for the six mergeable tables of this slice with the same field-level
  "made last wins" rule as `merge_contact` (slice 002, research R5). Each mergeable table keeps a
  server-only `field_times jsonb`. The function holds a fixed whitelist: for each table, the
  columns the app may write and the permission it needs. Table and column names are applied with
  `format('%I')` only after the whitelist matched.
- **Rationale**: six copies of `merge_contact` would drift. One reviewed function with one test
  suite is safer. `contacts` keeps its own function (it computes `search_text` and has its own
  history).
- **Checked**: `supabase/migrations/20261112022425_create_merge_contact.sql`;
  `lib/core/sync/data/upload_remote.dart` (`mergeContact`, `insertIgnoringDuplicates`) and the
  table switch in `synapse_connector.dart`.
- **Alternatives**: direct PostgREST upsert under RLS (rejected: whole-row last-write-wins loses a
  concurrent edit of a different field, and RLS cannot express "this column only"); one function
  per table (rejected above).

## R2. Rows that must be unique while created offline

- **Decision**: rows whose identity is a pair or triple get a **deterministic id**: a UUID v5 of
  the clinic id and the natural key. Applies to branch prices `(item, branch)`, doctor prices
  `(item, doctor)`, doctor service rules `(doctor, item)`, and the regular schedule `(doctor)`.
  Removing such a row sets `deleted_at`; adding it again revives the same id.
- **Rationale**: two PCs that both set "Dr. Salma's price for consultation" offline write the same
  id, so the server merges them field by field instead of keeping two competing rows. A unique
  index on the natural key then never fails at upload.
- **Alternatives**: random ids plus a unique index (rejected: the second PC's upload is refused and
  lands in "Needs attention" for an ordinary action); random ids and "newest wins" when reading
  (rejected: every reader must repeat the rule).

## R3. Money for Egypt, then the Gulf, then the world

- **Decision**: amounts are integers in the currency's minor unit (`*_minor bigint` on the server,
  `INTEGER` locally). The exponent comes from the clinic currency through one table in
  `core/utils/money.dart` following ISO 4217: 2 for EGP, SAR, AED, QAR, USD, EUR; 3 for KWD, BHD,
  OMR, JOD; 0 for JPY. A `Money` value object carries amount and currency; arithmetic only between
  equal currencies; percentages round half-up at the minor unit, then to the chosen step.
- **Display**: `AppMoney` widget and `AppFormat.money()`: Western digits, grouping, the currency's
  local symbol or code from the translation files (`ج.م` / `EGP`, `ر.س` / `SAR`, `د.إ` / `AED`,
  `د.ك` / `KWD` …), always left-to-right.
- **Parsing**: `MoneyInput.parse(text, currency)`: Western and Arabic-Indic digits, `.` `,` and
  Arabic decimal separator `٫`, thousands separators ignored, trailing currency words and symbols
  ignored; more decimals than the currency allows is a validation error, not a silent round.
- **Ceiling**: one million in the main unit, a typing-error guard, per spec FR-016.
- **Rationale**: Kuwaiti dinar has 1,000 fils; assuming two decimals would corrupt Gulf prices.
  Integers avoid float drift (constitution III).
- **Tax**: prices are what the patient pays. VAT (Saudi Arabia 15%, UAE 5%; Egypt healthcare
  largely exempt) is handled on invoices in slice 005 and the Gulf release, through a clinic tax
  setting. No tax column is added now (constitution XI).

## R4. Region defaults (country, week start, time zone)

- **Decision**: `organizations.settings` gains `country` (ISO 3166 alpha-2, default `EG`) and
  `week_start` (1 = Monday … 7 = Sunday, ISO weekday). A clinic without `week_start` uses the
  country default from `core/utils/region_defaults.dart`: EG → 6 (Saturday); SA, KW, QA, BH, OM →
  7 (Sunday); AE and others → 1 (Monday). Time zone already exists on `organizations`.
- **Rationale**: the UAE moved its working week to Monday–Friday in 2022; Saudi Arabia works
  Sunday–Thursday; Egypt's clinics commonly treat Saturday as the first day. A hard-coded Saturday
  would be wrong outside Egypt.
- **Scope**: no settings screen in this slice; we set `country` when creating a clinic. The value is
  read, never edited, by this slice.

## R5. Translatable names for any language

- **Decision**: departments and catalog items have `name` (required, the clinic's own wording) and
  `name_i18n jsonb` (optional names by language code: `{"en": "Scaling and polishing"}`). Display:
  `name_i18n[current language]`, else `name`. Presets fill both from the bundled list.
- **Rationale**: Arabic and English now; French, Urdu or Turkish later is data, not a migration
  (constitution VII, "adding a language is adding one file").
- **Alternatives**: `name_ar` / `name_en` columns (rejected: a migration per language).

## R6. The suggested specialty list

- **Decision**: a bundled, versioned asset `assets/presets/clinic_catalog.json` (vertical `clinic`,
  `version`, specialties with `key`, names by language, colour index, services with `key`, names,
  `kind`, `duration_min`). Applying a preset writes ordinary department and catalog rows that keep
  `preset_key` so a later preset version can offer new services without duplicating old ones.
- **Rationale**: works before the first sync and offline; reviewed in git by the pilot clinics;
  no global (non-tenant) table on the server to secure. A preset update ships with the app.
- **Alternatives**: a global `catalog_presets` server table synced to all PCs (rejected for now:
  a tenant-less stream and its policies for little gain; revisit with the admin console, slice 020).
- **Content**: ten specialties (spec Assumptions); dentistry reviewed by the dental pilot before
  release; translations reviewed with `docs/glossary.md`.

## R7. What a doctor offers

- **Decision**: `doctors.offers_all_of_specialty boolean default true` plus `doctor_services` rows
  with `rule` `include` or `exclude` (deterministic id per doctor and item). Offered =
  (all active services of the doctor's specialty, if the flag is on, minus excludes) plus includes
  (active). A pure Dart function `OfferedServices.resolve()` computes it; SQL mirrors it in a view
  for slice 004.
- **Rationale**: a service added to dentistry next month is automatically offered by every dentist
  without touching each doctor, which is what owners expect. Storing only exceptions keeps sync
  traffic small.
- **Alternatives**: materialise one row per doctor and service (rejected: new services must be
  pushed to every doctor; large writes on bulk changes).

## R8. Schedules, periods, overnight and overlap

- **Decision**: `doctor_schedules` (doctor, `kind` `regular` | `dated`, `valid_from`, `valid_to`,
  optional label) and `doctor_periods` (schedule, doctor, branch, `weekday` ISO 1–7, `starts`
  `HH:MM`, `ends` `HH:MM`, `ends_next_day` derived: `ends <= starts`; optional room and label).
  Times of day in the clinic's time zone (spec FR-032), never instants.
- **Overlap**: checked in Dart (`PeriodRules.overlaps`) on minutes of the week, with a period that
  ends next day spilling into the next weekday and Sunday wrapping to Monday. Overlaps between
  periods created on two PCs offline are allowed to arrive and are flagged, as the spec requires,
  so the server does not enforce non-overlap.
- **Dated schedules**: may not cover the same date as another dated schedule of the same doctor
  (checked in Dart; flagged if two PCs create overlapping ranges offline).
- **In use**: a period is "in use" when its schedule is in force on or before today. Changing or
  ending it requires a reason and writes an `audit_log` row (`action = period_changed`,
  `period_ended`). New periods and future-only schedules ask nothing.
- **Alternatives**: one row per date (rejected: rule-based weeks are how clinics think);
  timestamp ranges with `tstzrange` exclusion constraints (rejected: wrong under offline merging
  and for times of day).

## R9. Price history

- **Decision**: insert-only table `price_changes` (scope `clinic` | `branch` | `doctor`, item,
  branch, doctor, `old_minor`, `new_minor` (null = removed / needs a price), `currency`, `bulk_id`,
  `note`, stamps). Written by the app in the same local transaction as the price change, uploaded
  with `insertIgnoringDuplicates`, downloaded to every PC so history works offline.
- **Rationale**: the server's merge may later reject or reorder the price change, but the history
  of what each person did stays true. When two PCs change the same price offline both history rows
  exist and the final price is the later one (spec edge case).
- **Bulk**: one `bulk_id` (UUID) shared by all rows of a bulk change; applied in one local
  transaction (spec FR-019 "all or none" on the PC). On upload, each row merges independently.

## R10. Who may change what

- **Decision**: two permission keys, `catalog.manage` and `doctors.manage`. Migration updates
  `role_templates()` (owner: both true) and every existing owner role. `merge_row` checks the key
  for the table; RLS on `price_changes` and on `audit_log` inserts checks it too. Receptionists read
  everything through the clinic stream (no view key needed).
- **Checked**: `public.role_templates()` and `public.has_permission()` on the dev project
  (`cusbnavrvygblecvqlcj`, read 2026-11-12).

## R11. Search on services

- **Decision**: `catalog_items.search_text` = `SearchNormalizer.normalize` of `name`, every value in
  `name_i18n`, and `code`, written on the PC (it is derived data used only for search) and recomputed
  by `merge_row` on the server through a `catalog_search_text()` SQL mirror so a value never
  depends on one PC's version.
- **Rationale**: the same forgiving Arabic search patients have (slice 001 research R4).

## R12. Where the new screens live

- **Decision**: a live **Doctors** rail destination (Today, This week, the list, profiles),
  because reception uses it daily; **Services and prices** under Settings, because it is set-up
  work. The rail order becomes Today, Patients, Doctors, Calendar, Queue, Money, Reports, Settings.
- **Settings home** lists "Services and prices", "This PC" and "Staff" (slice 002) as cards.

## R13. Speed targets

- **Decision**: catalog lists use live queries limited to the clinic's catalog (hundreds of rows);
  bulk change of 500 items in one transaction must finish in under 1 second on the PC (measured in a
  test against the encrypted database, like slice 001 T097). This Week loads at most 60 doctors ×
  7 days from indexed columns.

## R14. Supabase work through the plugin

- **Decision**: migrations are written as files in `supabase/migrations` (named by
  `supabase migration new` timestamps) and applied to the dev project with the Supabase MCP
  `apply_migration`, as in slice 002 (`specs/002-signin-clinic-sync/notes.md`). pgTAP files in
  `supabase/tests` are run through `execute_sql` inside a transaction that rolls back. Advisors
  (`get_advisors`, security and performance) are run after every migration and their result is
  recorded in `docs/SUPABASE.md`. Production is untouched.
- **Checked**: the plugin lists the dev project's tables (2026-11-12): organizations, branches,
  roles, members, devices, member_devices, platform_admins, audit_log, contacts, events.

## R15. Packages

No new package. `uuid` (already present) provides UUID v5 for deterministic ids.
