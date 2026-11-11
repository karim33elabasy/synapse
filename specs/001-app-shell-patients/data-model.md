# Data Model: App Shell and Patients on This Device

**Date**: 2026-11-11 · **Spec**: [spec.md](spec.md) · **Research**: [research.md](research.md)

Only what this slice shows is created. Column names match `docs/Master Plan.md` §6 so slice 002 can
connect the same tables to the server. All timestamps are UTC ISO-8601 text; ids are UUID v4 made
on the device.

## Tables

### `contacts` (will sync from slice 002)

The generic record behind a patient. Only the columns this slice uses are declared now; the rest of
Master Plan §6.3 is added by the slices that need them.

| Column | Type | Rules |
| --- | --- | --- |
| `id` | text (uuid) | Primary key, made on the device |
| `org_id` | text (uuid) | Temporary organisation id in this slice |
| `code` | text | Patient number `LOC-A-000001`; unique; never changes after insert |
| `full_name` | text | Required; trimmed, single spaces; 2 to 120 characters |
| `phone_e164` | text | Required; valid number in E.164; **not unique** |
| `phone2` | text, null | Optional; valid E.164 when present; must differ from `phone_e164` |
| `gender` | text, null | `male`, `female` or null |
| `birth_date` | text, null | `YYYY-MM-DD`; not in the future; not more than 120 years ago |
| `birth_date_is_estimate` | integer (0/1) | 1 when the date was derived from an age in years |
| `area` | text, null | Free text, up to 80 characters |
| `notes` | text, null | Free text, up to 2,000 characters |
| `family_id` | text (uuid), null | Shared by patients of one family |
| `source` | text | `walk_in` in this slice |
| `lifecycle` | text | `active` in this slice |
| `first_branch_id` | text (uuid) | Temporary branch id in this slice |
| `search_text` | text | Normalised name, phone digits and code (research R4); rewritten on every save |
| `created_at`, `updated_at` | text | Device time |
| `created_by`, `updated_by` | text (uuid) | Temporary member id in this slice |
| `device_id` | text (uuid) | Temporary device id in this slice |
| `deleted_at` | text, null | Always null in this slice (no delete action) |

Indexes: `code`, `phone_e164`, `family_id`, `updated_at`.

Rules that span rows:

- **Age entry**: an age of N years is stored as `birth_date` = 1 July of (current year − N) with
  `birth_date_is_estimate = 1`. Displayed age is always computed from `birth_date`.
- **Family link**: when "family member" is chosen, the new patient takes the `family_id` of the
  existing patients on that phone. If they have none, a new `family_id` is created and written to
  all of them and to the new patient, in the same transaction.
- **Phone change on edit**: the same check as registration runs against the new number.
- **Schema additions to the master plan**: `search_text` and `birth_date_is_estimate` are new
  columns; Master Plan §6.3 is updated in this slice.

### `events` (will sync from slice 002)

Append-only history. Rows are inserted, never changed.

| Column | Type | Rules |
| --- | --- | --- |
| `id` | text (uuid) | Primary key |
| `org_id` | text (uuid) | Temporary organisation id |
| `contact_id` | text (uuid) | The patient |
| `event_type_key` | text | `contact_created` or `contact_updated` in this slice |
| `occurred_at` | text | Device time |
| `branch_id` | text (uuid) | Temporary branch id |
| `actor_member_id` | text (uuid) | Temporary member id |
| `data` | text (JSON) | `contact_created`: `{}`. `contact_updated`: `{"changes": {"<column>": {"from": …, "to": …}}}` for changed columns only; for a family link also `{"reason": "family_link"}` |
| `source` | text | `manual` |
| `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id` | | Same stamps as every table |

Index: (`contact_id`, `occurred_at`).

Every write to `contacts` inserts its event in the same transaction (FR-036). `search_text`,
`updated_at` and `updated_by` are not listed as changes.

### `local_counters` (this device only, never synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id` | text | The counter name, for example `contact:LOC-A` |
| `value` | integer | Last serial issued |

Read, incremented and written in the same transaction as the row that uses the serial. On start the
value is raised to the highest serial found in `contacts.code` for the prefix (research R6).

### `device_settings` (this device only, never synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id` | text | Setting name: `theme_mode` |
| `value` | text | `light`, `dark` |

Language is remembered by the translation package itself (research R7).

## Temporary identity

Fixed constants in `core/auth/temporary_identity.dart`, used for every stamp until slice 002:

| Value | Constant |
| --- | --- |
| Organisation id | `00000000-0000-4000-8000-000000000001` |
| Branch id / code | `00000000-0000-4000-8000-000000000002` / `LOC` |
| Member id | `00000000-0000-4000-8000-000000000003` |
| Device id / code | `00000000-0000-4000-8000-000000000004` / `A` |

They are read through a `CurrentIdentity` interface, so slice 002 replaces the implementation, not
the callers.

## Domain entities

| Entity | Fields | Notes |
| --- | --- | --- |
| `PatientEntity` | id, code, fullName, phone, phone2, gender, birthDate, isBirthDateEstimate, area, notes, familyId, createdAt, updatedAt | Getters: `ageYears`, `hasFamily`. `fake` for tests and the gallery |
| `PatientSummaryEntity` | id, code, fullName, phone | What lists and search results carry |
| `PatientGender` | `male`, `female` | Enum with `value` / `fromValue`, unknown → null |
| `PhoneNumber` | e164, national | Value object produced by `PhoneUtil.parse`; never built from raw text elsewhere |
| `RegisterPatientParams` | fullName, phoneInput, familyOfPatientId? | `familyOfPatientId` set when "family member" was chosen |
| `UpdatePatientParams` | id, fullName, phoneInput, phone2Input?, gender?, birthDate?, ageYears?, area?, notes?, familyOfPatientId? | Exactly one of birthDate / ageYears may be set |
| `PatientHistoryEntryEntity` | id, type, occurredAt, changedFields | For the profile's history section |
| `AlertEntity` | id, titleKey, bodyKey, createdAt, isRead | In memory in this slice |
| `ThemeModeSetting` | light, dark | |

## Validation rules (one place: domain validators, mirrored by form hints)

| Field | Rule | Message key |
| --- | --- | --- |
| Name | Not empty after trimming; at least 2 characters; at most 120 | `patients.validation.name_required`, `…name_too_short`, `…name_too_long` |
| Phone | Parses to a valid number for its region (Egypt by default) | `patients.validation.phone_invalid` |
| Second phone | Valid when present; differs from the first | `…phone2_invalid`, `…phone2_same` |
| Birth date | Not in the future; not more than 120 years ago | `…birth_date_future`, `…birth_date_too_old` |
| Age | Whole number 0 to 120 | `…age_invalid` |
| Area, notes | Length limits | `…too_long` |

A failed rule returns a `ValidationFailure(field, messageKey)`; nothing is written.

## State and transitions

Patients have no workflow states in this slice. The only transitions are:

- not registered → registered (`contact_created`);
- registered → details changed (`contact_updated`), any number of times;
- no family → in a family (`contact_updated` with reason `family_link`).
