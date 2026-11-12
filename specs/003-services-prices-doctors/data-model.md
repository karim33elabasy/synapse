# Data Model: Services, Prices and Doctors

**Date**: 2026-11-12 · **Spec**: [spec.md](spec.md) · **Research**: [research.md](research.md)

Names follow `docs/Master Plan.md` §6.2–6.4 with the changes listed at the end. Every business
table has the standard columns of `docs/SUPABASE.md` §4.1 (`id`, `org_id`, `created_at`,
`updated_at`, `created_by`, `updated_by`, `device_id`, `server_received_at`, `deleted_at` where
rows can be removed) and RLS "member of the clinic may read". "Mergeable" tables are written only
through `merge_row` (research R1) and keep a server-only `field_times jsonb`.

## Server tables (all synced to the clinic's PCs unless noted)

### `departments` (mergeable; permission `catalog.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `name` | text | Required; 2 to 60 characters, trimmed |
| `name_i18n` | jsonb | `{}` default; keys are language codes, values 2 to 60 characters |
| `color_index` | smallint | 0 to 7, the design system's department hues |
| `preset_key` | text, null | Key in the bundled preset (`dentistry`); null for the clinic's own |
| `is_active` | boolean | default true |

Unique: (`org_id`, `preset_key`) where `preset_key` is not null and `deleted_at` is null.

### `catalog_items` (mergeable; permission `catalog.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `department_id` | uuid | → `departments`, same org |
| `kind` | text | `service` in this slice (check allows `service`, `diagnosis`, `course`, `product`) |
| `service_type` | text, null | `consultation`, `follow_up`, `procedure`, `session`, `other`; required when `kind = service` |
| `name` | text | Required; 2 to 80 characters |
| `name_i18n` | jsonb | As departments |
| `code` | text, null | Up to 12 characters, upper-cased |
| `duration_min` | smallint, null | 5 to 480, multiple of 5; required when `kind = service` |
| `default_price_minor` | bigint, null | ≥ 0 and ≤ 1,000,000 × 10^exponent; null = needs a price |
| `preset_key` | text, null | Key in the bundled preset (`dentistry.scaling`) |
| `search_text` | text | Recomputed by the server (research R11) |
| `is_active` | boolean | default true |

Index: (`org_id`, `department_id`), (`org_id`, `is_active`). Unique: (`org_id`, `preset_key`)
where not null and not deleted.

### `item_prices` (mergeable; permission `catalog.manage`; deterministic id)

Branch price **or** doctor price; payer prices arrive in slice 016.

| Column | Type | Rules |
| --- | --- | --- |
| `item_id` | uuid | → `catalog_items` |
| `branch_id` | uuid, null | → `branches`; set for a branch price |
| `doctor_id` | uuid, null | → `doctors`; set for a doctor price |
| `payer_id` | uuid, null | Always null in this slice |
| `price_minor` | bigint | ≥ 0, ≤ ceiling |

Check: exactly one of `branch_id`, `doctor_id` is not null. Id = UUIDv5(org, `branch:<item>:<branch>`
or `doctor:<item>:<doctor>`). Unique: (`org_id`, `item_id`, `branch_id`, `doctor_id`, `payer_id`)
nulls not distinct, where `deleted_at` is null.

### `price_changes` (insert-only; synced; insert policy needs `catalog.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `item_id` | uuid | |
| `scope` | text | `clinic`, `branch`, `doctor` |
| `branch_id`, `doctor_id` | uuid, null | Per scope |
| `old_minor`, `new_minor` | bigint, null | null = no price (needs a price / removed) |
| `currency` | text | ISO 4217 at the time of the change |
| `bulk_id` | uuid, null | Shared by every row of one bulk change |
| `note` | text, null | Up to 200 characters |
| `changed_at` | timestamptz | Device time |

Insert-only trigger (`docs/SUPABASE.md` §5.4). Index: (`org_id`, `item_id`, `changed_at` desc).

### `doctors` (mergeable; permission `doctors.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `name` | text | Required; 2 to 80 characters |
| `title` | text, null | Up to 20 characters ("Dr.", "Prof.", "د.") |
| `department_id` | uuid | → `departments` |
| `phone_e164` | text, null | Valid phone (slice 001 rules) |
| `notes` | text, null | Up to 1,000 characters |
| `branch_ids` | jsonb, null | Array of branch ids; null = every branch |
| `offers_all_of_specialty` | boolean | default true (research R7) |
| `is_active` | boolean | default true; false = no longer working |
| `search_text` | text | Normalised name and phone digits |

`booking_policy_id`, `share_model`, `share_config` from §6.3 are added by slices 004 and 015.

### `doctor_services` (mergeable; permission `doctors.manage`; deterministic id)

| Column | Type | Rules |
| --- | --- | --- |
| `doctor_id` | uuid | |
| `item_id` | uuid | |
| `rule` | text | `include` or `exclude` |

Id = UUIDv5(org, `offer:<doctor>:<item>`). Soft delete removes the exception.

### `doctor_schedules` (mergeable; permission `doctors.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `doctor_id` | uuid | |
| `kind` | text | `regular` or `dated` |
| `valid_from`, `valid_to` | date, null | Both set for `dated`, `valid_from ≤ valid_to`; both null for `regular` |
| `label` | text, null | Up to 40 characters ("Ramadan") |

The regular schedule's id = UUIDv5(org, `regular:<doctor>`), so it exists once per doctor.

### `doctor_periods` (mergeable; permission `doctors.manage`)

| Column | Type | Rules |
| --- | --- | --- |
| `schedule_id`, `doctor_id` | uuid | Same doctor as the schedule |
| `branch_id` | uuid | Must be one of the doctor's branches (checked in Dart; flagged if not) |
| `weekday` | smallint | ISO 1 (Monday) to 7 (Sunday) |
| `starts`, `ends` | text | `HH:MM`, 24-hour, minutes multiple of 5 |
| `room` | text, null | Up to 20 characters |
| `label` | text, null | Up to 20 characters; otherwise derived from `starts` |

Derived (not stored): `endsNextDay = ends <= starts`; length 15 min to 16 h.

### `audit_log` (existing; new actions)

New `entity` values: `departments`, `catalog_items`, `doctors`, `doctor_periods`. New `action`
values: `department_changed`, `item_changed`, `doctor_changed`, `period_changed`,
`period_ended`. `reason` is required for `period_changed` and `period_ended` on periods in use.
Insert policy also accepts `catalog.manage` / `doctors.manage` for those entities.

### `organizations.settings` (existing jsonb; new keys)

`country` (ISO 3166 alpha-2, default `EG`), `week_start` (ISO weekday 1–7, optional; default from
country, research R4).

### `roles.permissions` (existing; new keys)

| Key | Owner | Receptionist |
| --- | --- | --- |
| `catalog.manage` | true | false |
| `doctors.manage` | true | false |

## Local tables on the PC (PowerSync schema)

All eight server tables above are normal synced tables declared with `trackMetadata: true`
(`audit_log` stays upload-only as in slice 002). `price_changes` is a **normal synced table**, not
PowerSync `insertOnly` (insert-only tables are never filled from the server, so history would not
reach other PCs); it is insert-only by rule: the app only inserts, the connector refuses any other
operation, and the server trigger refuses update and delete. `field_times` never reaches the PC.
The `organizations` stream query must also carry `currency` and `timezone` (money and Today use
them). Names in `core/db/tables.dart`, columns in
`core/db/cols/`.

## Domain entities

| Entity | Fields | Notes |
| --- | --- | --- |
| `Money` | minor (int), currency (`CurrencyCode`) | `+`, `-`, `percent(p, rounding)`, `isZero`; `CurrencyCode` has `exponent`, `symbolKey` |
| `RoundingStep` | none, 1, 5, 10, 50 (main units) | Applied after percent |
| `DepartmentEntity` | id, name, nameI18n, colorIndex, presetKey, isActive | `displayName(lang)` |
| `ServiceEntity` | id, departmentId, serviceType, name, nameI18n, code, durationMin, clinicPrice (Money?), presetKey, isActive | `needsPrice`, `isFree`, `displayName(lang)` |
| `ItemPriceEntity` | id, itemId, branchId?, doctorId?, price | `scope` getter |
| `PriceChangeEntity` | id, itemId, scope, branchId?, doctorId?, oldPrice?, newPrice?, bulkId?, note?, changedAt, changedByName | |
| `DoctorEntity` | id, name, title, departmentId, phone?, notes?, branchIds? (null = all), offersAllOfSpecialty, isActive | `worksIn(branchId)` |
| `DoctorServiceRuleEntity` | doctorId, itemId, rule | |
| `ScheduleEntity` | id, doctorId, kind, validFrom?, validTo?, label? | `covers(date)` |
| `PeriodEntity` | id, scheduleId, doctorId, branchId, weekday, starts (`TimeOfDayMin`), ends, room?, label? | `endsNextDay`, `lengthMin`, `partOfDay` |
| `PresetSpecialty` / `PresetService` | key, names, colorIndex / key, names, serviceType, durationMin | From the bundled asset |
| `AppliedPrice` | price (Money?), reason (`doctor`, `branch`, `clinic`, `none`), source id | Result of `PriceResolver` |
| `DoctorDay` | doctor, periods today, state (`now`, `later`, `finished`) | For Today |

## Pure domain rules (unit-tested with shared case tables; SQL mirrors where marked)

| Rule | Where |
| --- | --- |
| `PriceResolver.resolve(item, branch?, doctor?)`: doctor price → branch price → clinic price → none | Dart; SQL `effective_price()` mirror for slice 005 |
| `MoneyInput.parse(text, currency)` and `Money.percent(p, step)` | Dart |
| `OfferedServices.resolve(doctor, items, rules)` | Dart; SQL view mirror for slice 004 |
| `PeriodRules.validate(period)` (length, steps), `PeriodRules.overlaps(a, b)` (week minutes, overnight spill, Sunday→Monday wrap) | Dart |
| `ScheduleResolver.inForce(doctor, date)`: dated schedule covering the date, else regular | Dart |
| `ScheduleResolver.dayView(branch, date, now)`: now / later / finished | Dart |
| `RegionDefaults.weekStart(country)` | Dart |
| `PresetMerge.newServices(preset, existing)`: skip by `preset_key` and by same normalised name in the department | Dart |
| Deterministic ids: `DeterministicId.of(orgId, key)` (UUID v5) | Dart |

## Validation rules

| Field | Rule | Message key |
| --- | --- | --- |
| Department name | 2 to 60 | `catalog.validation.department_name` |
| Service name | 2 to 80 | `catalog.validation.service_name` |
| Duration | 5 to 480, step 5 | `catalog.validation.duration` |
| Price | parses; ≥ 0; ≤ ceiling; not more decimals than the currency | `catalog.validation.price_invalid`, `…price_negative`, `…price_too_high`, `…price_decimals` |
| Bulk percent | −90 to +300, not 0 | `catalog.validation.bulk_percent` |
| Bulk note | up to 200 | `common.validation.too_long` |
| Doctor name | 2 to 80 | `doctors.validation.name` |
| Doctor phone | optional; valid | `patients.validation.phone_invalid` (reused) |
| Period times | `HH:MM`, step 5; length 15 min to 16 h | `doctors.validation.period_length` |
| Period overlap | none within the same schedule | `doctors.validation.period_overlap` (names the other period) |
| Dated range | `from ≤ to`; no overlap with another dated schedule | `doctors.validation.dated_range`, `…dated_overlap` |
| Reason (period in use) | not empty, up to 200 | `common.validation.reason_required` |

## Changes to the Master Plan schema

- `catalog_items.default_price` → `default_price_minor bigint`; `item_prices.price` →
  `price_minor bigint` (research R3).
- `departments` and `catalog_items` gain `name_i18n`, `preset_key`, `color_index` (departments);
  `catalog_items` gains `search_text`; `default_tag_ids` waits for slice 021.
- `doctor_shifts` becomes `doctor_schedules` + `doctor_periods` (research R8); `valid_from` and
  `valid_to` move to the schedule.
- `doctors.branch_ids` is `jsonb` (null = all branches); new `offers_all_of_specialty`,
  `doctor_services`, `search_text`, `notes`.
- New insert-only `price_changes`.
These are applied to `docs/Master Plan.md` §6.2–6.4 in the same change as the migrations.
