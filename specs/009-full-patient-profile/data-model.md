# Data model: Full patient profile (slice 009)

Conventions (unchanged from earlier slices):

- Every synced table has `id uuid` (made on the PC), `org_id`, `created_at`, `updated_at`, `created_by`, `updated_by`,
  `device_id`, `deleted_at`, `server_received_at`. "Synced" means it is in the PowerSync publication and a stream.
- Soft delete only (`deleted_at`). Nothing in this slice is ever hard-deleted.
- Rows with a natural key use a **deterministic id**: `uuid_v5(namespace, key)`. Two offline PCs that make the same
  thing make the same row, and the server keeps the first (`on conflict (id) do nothing` / `merge_row`).
  - Namespace: `7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009` (fixed, stored in Dart `DeterministicId.namespace` and SQL
    `public._uuid_v5`).
- Text the patient says is stored as typed (trimmed). Codes and keys are lower-case ASCII.
- Labels people see come from a `name` + `name_i18n jsonb {ar,en}` pair, the 006 pattern.
- Dates are clinic dates (`date`), times are `timestamptz`. Digits are Western in storage and on screen.

## 1. `contacts` (changed)

New columns. Every one is nullable, so old PCs keep syncing until they update.

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `national_id` | `text` | yes | Normalised: digits and A–Z only, upper case, 4–20 chars. Server checks shape only (`^[0-9A-Z]{4,20}$`); the country check runs on the PC (R1). |
| `email` | `text` | yes | Lower-cased, trimmed, ≤ 254 chars, one `@`. Optional. |
| `family_role` | `text` | yes | One of `mother, father, son, daughter, husband, wife, brother, sister, grandparent, grandchild, other`. Null when `family_id` is null. |
| `guardian_contact_id` | `uuid` → `contacts.id` | yes | A patient in the same clinic, not self. |
| `guardian_name` | `text` | yes | ≤ 120 chars. Used when the guardian is not a patient. |
| `guardian_phone_e164` | `text` | yes | E.164. Same validation as `phone_e164`. |
| `guardian_relation` | `text` | yes | Same list as `family_role`, plus `legal_guardian`. |
| `payer_id` | `uuid` → `payers.id` | yes | Same org. Null = pays himself (cash). |
| `payer_member_no` | `text` | yes | ≤ 40 chars. Card or membership number. |
| `alert_kinds` | `text[]` | yes | **Server-maintained** by trigger from live `contact_alerts`. The app never writes it. Lets every member see that an alert *exists* without seeing its text. |
| `merged_into_id` | `uuid` → `contacts.id` | yes | Set only by `merge_contacts`. Never changed after. |

Changed: `lifecycle` check gains `'merged'`.

**Rules**

- Index `contacts_national_id_idx (org_id, national_id) where national_id is not null and merged_into_id is null and
  deleted_at is null` (non-unique: a duplicate is a warning, FR-024).
- Index `contacts_merged_into_idx (merged_into_id) where merged_into_id is not null`.
- Index `contacts_guardian_idx (guardian_contact_id) where guardian_contact_id is not null`.
- `merge_contact` (the per-field last-writer merge) gains the new columns except `alert_kinds` and `merged_into_id`,
  which it ignores. A change to a merged contact (`merged_into_id is not null`) is refused with `P0009`
  `contact_merged`.
- `contact_search_text` adds `national_id`, `email`, and the trunk forms of the phone for every profile country (R4):
  `+201001234567` also indexes `01001234567` and `1001234567`.
- `first_branch_id` (exists) is shown as "Registered at" on the profile (FR-032).

### Family

A family is the set of live contacts sharing `family_id` (exists, slice 003). No new table.

- Link: set `family_id` on both to the existing family's id, or a new uuid if neither has one. Both get a
  `family_role`.
- Leave: `family_id = null`, `family_role = null`, plus an `events` row `family_left` with the old id.
- Family total owed = sum of the open balance of every live member (worked out live from the money views; never
  stored).
- Shared phone: family members may share `phone_e164`. Search by phone lists the whole family (exists).

### Guardian

- Shown when `age(birth_date) < settings.patients.adult_age` (default 18) or when any guardian column is set.
- Missing guardian under adult age = a yellow chip "No guardian", **never** a block (FR-005).
- Either `guardian_contact_id` **or** the name + phone pair; the UI fills the pair from the linked contact.

## 2. `contact_alerts` (new)

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `contact_id` | `uuid` → `contacts.id` | yes | Same org. Moves to the survivor on merge. |
| `kind` | `text` | yes | `allergy, chronic, medication, pregnancy, other`. |
| `text` | `text` | yes | 1–200 chars after trim. Free text: "Penicillin", "Diabetes type 2". |
| `recorded_at` | `date` | yes | Clinic date it was written. |
| `recheck_on` | `date` | yes | Pregnancy only: `recorded_at + pregnancy_recheck_months`. Null for other kinds. |

**Rules**

- Synced only to members with `patients.alerts.view` (stream `alerts`, §11). RLS select:
  `org_id in (select my_org_ids()) and has_permission(org_id, 'patients.alerts.view')`.
- Insert and update need `patients.alerts.view` **and** `patients.edit` (through `merge_row` whitelist + RLS).
- `pregnancy` is allowed only when the contact's gender is female; the server checks it in `merge_row`.
- Trigger `contact_alerts_kinds_trg` (after insert/update/delete) recomputes `contacts.alert_kinds` for that contact
  as the sorted distinct kinds of live alerts.
- Remove = soft delete. Audit `alert_removed`, without the text.
- Pregnancy past `recheck_on`: the strip shows "Pregnancy — check" until someone confirms (new `recorded_at`,
  `recheck_on`) or removes it.

## 3. `payers` (new)

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `kind` | `text` | yes | `insurance, company, syndicate, government` (filtered by `settings.patients.payer_kinds`). |
| `name` | `text` | yes | 1–80 chars. Unique per org among live rows (case-insensitive). |
| `name_i18n` | `jsonb` | yes | `{ar,en}` optional. |
| `is_active` | `boolean` | yes | Inactive payers stay on existing patients but are not offered. |

**Rules**: write needs `settings.clinic`. A name list only until slice 016 (no prices, no claims).

## 4. `patient_flags` (new) and `contact_flags` (new)

`patient_flags`:

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `name` | `text` | yes | 1–30 chars, unique per org among live rows. |
| `name_i18n` | `jsonb` | yes | `{ar,en}`. |
| `color_index` | `smallint` | yes | 0–7, maps to `AppColors.tagPalette`. |
| `sort` | `smallint` | yes | Display order. |
| `is_active` | `boolean` | yes | |

Seeded per org (deterministic ids `uuid_v5(org||'flag'||key)`): `vip` (VIP / مميز), `often_late` (Often late /
يتأخر عادة).

`contact_flags`:

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `contact_id` | `uuid` | yes | |
| `flag_id` | `uuid` → `patient_flags.id` | yes | Same org. |

**Rules**: id = `uuid_v5(contact_id||flag_id)`, so adding the same flag on two PCs is one row. Remove = soft delete;
add again = clear `deleted_at`. Write needs `patients.edit`. Catalogue write needs `settings.clinic`.

## 5. `channel_consents` (new) and `consent_changes` (new)

Consent belongs to the **address** (phone or email), not the person, because one phone often serves a family (R9).

`channel_consents`:

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `channel` | `text` | yes | `whatsapp, sms, call, email`. |
| `address` | `text` | yes | E.164 phone, or lower-cased email. |
| `status` | `text` | yes | `unknown, agreed, refused`. |
| `source` | `text` | yes | `desk, phone_call, paper_form, patient_request`. |
| `changed_at` | `timestamptz` | yes | Device time of the last change. |

id = `uuid_v5(org_id||channel||address)`. Last change wins (`merge_row`, by `changed_at`).

`consent_changes` (append-only, insert-ignoring-duplicates like `events`):

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `consent_id` | `uuid` | yes | |
| `contact_id` | `uuid` | yes | Who was at the desk when it changed (for the timeline). |
| `from_status` / `to_status` | `text` | yes | |
| `source` | `text` | yes | |

**Rules**: no update or delete policy. A refusal on a shared phone shows on every family member's profile (SC-007).
The later messaging slice reads `channel_consents` before sending anything.

## 6. `contact_merges` (new)

| Column | Type | Synced | Rule |
|--------|------|--------|------|
| `survivor_id` | `uuid` | yes | The older root `(created_at, id)`. |
| `merged_id` | `uuid` | yes | The other root. |
| `choices` | `jsonb` | yes | `{field: 'survivor' \| 'merged'}` for the fields that differed. |
| `reason` | `text` | yes | 0–200 chars. |
| `merged_at` | `timestamptz` | yes | Server time. |

id = `uuid_v5('merge'||least(a,b)||greatest(a,b))`, on the two **roots**. Insert only through `merge_contacts`
(no insert policy for `authenticated`). Read: `patients.view`.

**State transitions** (contact):

```
active ──merge_contacts──▶ merged   (terminal; merged_into_id set; no undo, FR-048)
active ──soft delete──▶ deleted     (unchanged)
merged ──any write──▶ refused P0009
```

**Root**: following `merged_into_id` until null (at most 8 hops; a longer chain raises `P0010`).
- Server: `public._contact_root(uuid) returns uuid` (SQL, stable).
- PC: the CTE in `lib/features/patients/data/datasources/contact_roots_sql.dart`, used by search, profile open and
  every new row the PC writes (a booking made after the merge uses the root). A row written offline against the
  merged id before the PC heard of the merge is kept as is; reads cover it through the id set below.

Money, visits and appointments are **not** rewritten. They keep the merged id. The profile and timeline read
`contact_id in (root + every id whose root is root)`. This keeps money append-only (Principle III).

## 7. `settings.patients` (clinic settings key, through `set_clinic_rules`)

```json
{
  "adult_age": 18,
  "national_id_label": {"ar": "الرقم القومي", "en": "National ID"},
  "national_id_check": "strict",
  "hijri": false,
  "payer_kinds": ["insurance", "company", "syndicate"],
  "pregnancy_recheck_months": 10,
  "heard_from": ["walk_in", "referral", "ad", "website", "other"]
}
```

| Key | Rule |
|-----|------|
| `adult_age` | 15–21. |
| `national_id_label` | Each ≤ 40 chars; absent → the profile's label. |
| `national_id_check` | `strict` (refuse a bad ID on save), `loose` (warn), `off`. Default `strict` for EG, SA, AE, KW; `loose` for JO and XX. |
| `hijri` | bool. Default true only for `SA`. |
| `payer_kinds` | Non-empty subset of the 4 kinds. |
| `pregnancy_recheck_months` | 6–12. |
| `heard_from` | Subset of the 5 keys, order kept. |

The profile is picked by the existing `settings.country` (slice 001, `^[A-Z]{2}$`); unknown code → `XX` with that code's dial prefix. Absent keys take the profile default. Change → audit `patient_rules_changed` with old and new.

## 8. Country profiles (static, not a table)

`contracts/country-profiles.json` is the one source. Dart loads it as a const map (generated by
`tool/gen_country_profiles.dart`, checked in CI with `--check`); SQL has the same data in
`public._country_profile(text) returns jsonb` (immutable). A test compares them.

Each profile: `code, dial, trunk_prefix, mobile_pattern, national_id {label{ar,en}, length, pattern, checksum,
derives}, hijri_default, payer_kinds_default, currency`.

## 9. Timeline (read model, no table)

`patient_timeline_sql.dart`, UNION ALL over the contact's id set (§6):

| Group | Source | `type` |
|-------|--------|--------|
| visits | `visits` | `visit` |
| money | `invoices`, `payments`, `invoice_voids` | `invoice`, `payment`, `deposit`, `refund`, `void` |
| appointments | `appointments`, `queue_tickets` | `booked`, `cancelled`, `no_show`, `arrived` |
| changes | `audit_log` (entity `contacts` etc., if the reader has `admin.view_audit_log`), `events` (`family_left`), `consent_changes`, `contact_merges` | `edited`, `family`, `consent`, `merged` |

Row: `(at timestamptz, id uuid, grp text, type text, branch_id uuid, actor_id uuid, args jsonb)`.
Order `at desc, id desc`. Keyset page of 40: `where (at, id) < (:at, :id)`.

Local indexes (PowerSync `indexes:` in the schema): `visits(contact_id, created_at)`,
`invoices(contact_id, created_at)`, `payments(contact_id, created_at)`, `appointments(contact_id, starts_at)`,
`queue_tickets(contact_id, created_at)`, `contact_alerts(contact_id)`, `contact_flags(contact_id)`,
`contacts(merged_into_id)`, `contacts(family_id)`, `contacts(national_id)`, `channel_consents(address)`.

## 10. Audit

New entities (added to `audit_log_entity_check`): `contacts`, `contact_alerts`, `payers`, `patient_flags`,
`channel_consents`, `contact_merges`.

New actions (added to `audit_log_action_check`): `patient_family_changed`, `patient_guardian_changed`, `alert_added`,
`alert_changed`, `alert_removed`, `payer_changed`, `payer_catalogue_changed`, `flag_changed`,
`flag_catalogue_changed`, `consent_changed`, `patient_merged`, `patient_rules_changed`.

**Rule:** alert text never enters `audit_log` (only kind and id). Audit is written by the server functions, not
the PC.

## 11. Sync streams

- `clinic`: the `contacts` query gains the 11 new columns; new queries for `payers`, `patient_flags`,
  `contact_flags`, `channel_consents`, `consent_changes`, `contact_merges` (all `WHERE org_id IN my_org`).
- `alerts` (new): `contact_alerts` for orgs where the member's role has `patients.alerts.view` (same shape as
  `audit`).

## 12. `lib/core/db/tables.dart`

Add `contactAlerts`, `payers`, `patientFlags`, `contactFlags`, `channelConsents`, `consentChanges`,
`contactMerges`. All except `consentChanges` and `contactMerges` go in `withMetadata`. `consentChanges` uploads with
`insertIgnoringDuplicates`; `contactMerges` is never uploaded as a row (it rides on the `merge_contacts` RPC, §6).

## 13. Validation summary

| Field | PC | Server |
|-------|----|--------|
| National ID | Country rule (length, pattern, checksum, derived date and gender) per `national_id_check` | Shape only |
| Duplicate national ID | Warning with "Open the other patient" | None (allowed) |
| Email | Shape | Shape, lower case |
| Guardian | Not self; same org | Same; FK |
| Alert | Kind list, 1–200 chars, pregnancy female only | Same |
| Payer | Active, kind enabled | Same org |
| Merge | Not same root; no open ticket; permission | Repeats every check (FR-047) |
