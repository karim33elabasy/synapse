# Implementation Plan: Services, Prices and Doctors

**Branch**: `claude/stoic-gates-nedwap` (spec directory `003-services-prices-doctors`) | **Date**: 2026-11-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-services-prices-doctors/spec.md`

## Summary

Give every clinic its price list and its doctors in one sitting, and give reception a live view of
who works when. The owner starts from a suggested specialty list, prices services in a keyboard
entry mode or in bulk with a preview, adds doctors with their offered services and own prices, and
enters weekly working hours with overnight periods and dated (seasonal) schedules. Every change is
made on the PC, works offline, syncs through slice 002's connector, and is checked again by the
server.

Technical approach: seven new mergeable tables and one insert-only history table on Supabase,
written through one generic, whitelisted `merge_row` function with field-level "made last wins";
deterministic ids for pair-keyed rows so offline creation never duplicates; integer minor-unit
money with per-currency exponents ready for the Gulf; pure Dart rules for prices, offered services,
period overlap and schedule resolution, each mirrored in SQL where slices 004–005 need them.
Decisions and evidence: [research.md](research.md).

## Market path: Egypt → Gulf → world

This slice is built so that launching in the Gulf and beyond needs data, not rework:

| Concern | Built now | Used later |
| --- | --- | --- |
| Money | Integer minor units; exponent per ISO 4217 currency (2 for EGP/SAR/AED/QAR, 3 for KWD/BHD/OMR) | Any currency by adding one row to the table |
| Week | Week start from clinic country (Sat EG, Sun SA/KW/QA/BH/OM, Mon AE/others) | Clinic setting screen (slice 012) |
| Language | `name` + `name_i18n` per language code | French, Urdu, Turkish… as data |
| Time | Working hours are times of day in the clinic time zone | Any time zone, no DST drift |
| Tax | Prices are what the patient pays | VAT on invoices (slice 005, Gulf release) |
| Content | Preset asset per vertical with names by language | Country-specific presets (e.g. Saudi naming) by adding files |

## Technical Context

**Language/Version**: Dart 3.12+ on Flutter 3.44+ (CI 3.47.9); SQL (Postgres 17 on Supabase)

**Primary Dependencies**: existing only (`flutter_bloc`, `get_it`, `dartz`, `go_router`,
`powersync`, `supabase_flutter`, `easy_localization`, `uuid` for UUID v5). No new package.

**Storage**: Supabase Postgres (dev project `cusbnavrvygblecvqlcj`) with RLS; PowerSync local
SQLite (encrypted) on each PC; tables in [data-model.md](data-model.md)

**Testing**: `flutter_test`, `mocktail`, `bloc_test`; real-database data-source tests; sync tests
tagged `sync`; pgTAP through the Supabase plugin; goldens for new screens and components

**Target Platform**: Windows desktop first, tablet layouts; macOS for development

**Project Type**: desktop app + Supabase backend (single repository)

**Performance Goals**: any list or search shows results within 100 ms locally; bulk change of 500
services applies in under 1 s; This week renders 60 doctors × 7 days under 200 ms; changes reach
another online PC within 1 minute (SC-008)

**Constraints**: offline-first for every action of the slice; server refuses writes without
permission; no float money; Arabic and English; keyboard-complete; design-system only

**Scale/Scope**: per clinic up to 1,000 services, 60 doctors, 10 branches; 7 user stories;
8 server tables; about 10 new screens and sheets; 9 new shared components

**Unknowns**: none blocking. To prove while building: `merge_row`'s whitelist under pgTAP
(research R1) and the PowerSync stream picking up the eight new tables (needs slice 002's
PowerSync instance, slice 002 task T064).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Checked against `.specify/memory/constitution.md` v1.2.0.

| # | Principle | Result | How |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | Seven stories, each ends in a usable screen; order below is by story |
| II | Offline-first | Pass | Every write is local first; live queries; deterministic ids (R2); offline test per story |
| III | Money append-only | Pass | Prices are settings, not money movements; their history is insert-only (`price_changes`); integer minor units (R3) |
| IV | Database is the authority | Pass | RLS on all eight tables; `merge_row` checks org, actor and permission; pgTAP isolation and permission tests; `docs/SUPABASE.md` updated in the same commits |
| V | Nothing is lost | Pass | Field-level merge keeps per-field history; price history for every change; reason + audit row for schedule changes in use |
| VI | Reception UX contract | Pass | Today view for reception; keyboard price entry; plain reasons; hints on confusing fields |
| VII | Arabic and English | Pass | Strings classes and JSON; `name_i18n` for content; RTL week grid mirrored |
| VIII | Clean architecture | Pass | Two features (`catalog`, `doctors`), three layers each; one use case per action |
| IX | Generic core | Pass | `departments` and `catalog_items` stay generic (`kind`); clinic content is a preset asset |
| X | Tests | Pass | Unit (rules), data source (real DB), cubits, widget flows, goldens, pgTAP, sync tag |
| XI | Scope discipline | Pass | Diagnoses, booking policy, absence, shares, insurance prices, doctor+branch prices deferred (spec Assumptions) |
| XII | Phase 2 | Not applicable | |
| XIII | Premium, consistent design | Pass | New components in the gallery with goldens; screen checklist per screen |

Gate result: **pass**. Re-checked after Phase 1: unchanged. One deliberate exception is recorded in
Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/003-services-prices-doctors/
├── plan.md · research.md · data-model.md · quickstart.md
├── contracts/ (server-contract.md, domain-contract.md, ui-contract.md)
├── checklists/requirements.md
└── tasks.md            # /speckit-tasks
```

### Source Code (repository root)

```text
assets/presets/clinic_catalog.json          # suggested specialties and services, names by language
lib/core/utils/money.dart                   # CurrencyCode, Money, MoneyInput, RoundingStep
lib/core/utils/region_defaults.dart
lib/core/utils/deterministic_id.dart
lib/core/widgets/app_money.dart · app_time_field.dart · app_week_grid.dart · app_select.dart
lib/core/widgets/app_checkbox.dart · app_tabs.dart · app_reason_dialog.dart
lib/core/sync/data/                         # connector: mergeRow route, price_changes upload
lib/core/db/schema.dart · tables.dart · cols/ # eight new tables
lib/features/catalog/
  domain/ (entities, params, repo, usecases, rules: price_resolver, preset_merge, bulk_plan)
  data/   (models, datasources: local_catalog, preset_source; catalog_sql; repo_impl)
  presentation/ (catalog_screen, choose_specialties_screen, price_entry_screen,
                 service_detail_sheet, bulk_change_sheet, what_price_dialog, manager/, widgets/)
lib/features/doctors/
  domain/ (entities, params, repo, usecases, rules: offered_services, period_rules, schedule_resolver)
  data/   (models, datasources: local_doctors; doctors_sql; repo_impl)
  presentation/ (doctors_screen [today, week, all], doctor_profile_screen, doctor_sheet,
                 period_editor, manager/, widgets/)
lib/features/settings/presentation/settings_screen.dart   # adds the Services and prices card
supabase/migrations/ (15 files, contracts/server-contract.md) · supabase/tests/catalog_security.test.sql
powersync/sync-config.yaml                  # eight queries added to the clinic stream
test/… mirrors lib/; test/goldens/ new screens and components
```

**Structure Decision**: two new features rather than one, because catalog (owner set-up) and
doctors (daily reception view) have different screens, permissions and users; doctors depends on
catalog's domain only (constitution VIII rule: domain-to-domain allowed).

## Implementation order (vertical, one story at a time)

| Step | Story | Through all layers | You can see |
| --- | --- | --- | --- |
| 0 | Foundation | Money, region defaults, deterministic ids; migrations `create_catalog`, `create_doctors`, `create_merge_row`, permissions, audit, settings, publication applied to dev with advisors; pgTAP; connector route; PowerSync schema and stream | Server and sync ready; `flutter test` green |
| 1 | US1 specialties | Preset asset (dentistry reviewed), preset merge, choose-specialties screens, catalog list read-only for receptionist | A real service list from two clicks |
| 2 | US2 prices | Price entry, `AppMoneyField`, history, bulk plan and apply, sheet | Every service priced; bulk raise with preview |
| 3 | US6 list | New/edit service, search, turn off/on, specialty dependencies | Clinic's own services |
| 4 | US3 doctors | Doctors list, sheet, profile Details + Services and prices, own prices, offered-services rule | Doctors with their services |
| 5 | US4 hours | Schedules, periods, `AppTimeField`, overlap, copy, dated schedules, reason dialog | A doctor's real week |
| 6 | US5 who works | Today and This week, `AppWeekGrid`, branch switcher | Reception's daily view |
| 7 | US7 what price | Resolver dialog; SQL `effective_price` and offered-services view mirrors with pgTAP | The price and its reason |
| 8 | Acceptance | Two-PC offline test, Gulf currency test, screen checklist, glossary, docs, goldens | Slice demo |

## Supabase work through the plugin

| Action | Tool | When |
| --- | --- | --- |
| Inspect before change | `list_tables`, `execute_sql` (read) | Step 0 |
| Apply each migration file | `apply_migration` with the file's SQL and name | Step 0, step 7 |
| Security and performance advisors | `get_advisors` | After every migration |
| pgTAP | `execute_sql` in `begin … rollback` | After every migration |
| Record | `docs/SUPABASE.md` slice log and change log | Same commit |

Production is not touched in this slice.

## Risks

| Risk | Handling |
| --- | --- |
| Dynamic SQL in `merge_row` | Whitelist first, `format('%I')`, no user text as identifiers; pgTAP with hostile table/column names |
| Bulk change merges row by row on the server | Each row merges independently; history keeps the bulk id; the PC applies all-or-nothing; a partly refused bulk shows in "Needs attention" with the rows |
| PowerSync instance not ready (slice 002 T064) | Steps 1–7 run locally and against the dev database through tests; the two-PC check waits |
| Preset content quality | Dental list reviewed by the pilot clinic before release; others marked "draft" in the asset until reviewed |
| Overlaps created offline on two PCs | Flagged on the profile (spec edge case); not blocked by the server |

## Documentation updated with this plan

- `docs/Master Plan.md` §6.2–6.4: schema changes listed at the end of data-model.md (applied with
  the migrations in step 0).
- `docs/SUPABASE.md`: slice 003 section in the slice log when migrations are applied.
- `docs/glossary.md`: catalog and doctor terms (step 8).
- `docs/backlog.md`: doctor + branch prices; server-side preset table; clinic week-start setting.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
| --- | --- | --- |
| `merge_row` is `security definer` with dynamic table names | Mergeable tables have no write policy (as `contacts`); one audited function beats seven copies | Per-table functions drift; RLS upserts lose concurrent field edits (research R1) |
