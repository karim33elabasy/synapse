# Server contract: Full patient profile (slice 009)

Dev project `cusbnavrvygblecvqlcj`. Each step: migration file first, the same SQL to dev, advisors, record in
`docs/SUPABASE.md` §8 "Slice 009", pgTAP. Security-definer functions set `search_path = ''` and name every object
with its schema. Changed functions use the exact-replace pattern from `20261118101400` / `20261119100400` (a
`do $mig$` block; each old text must match exactly once or the migration stops).

## Migrations

| # | File | What |
|---|------|------|
| 1 | `20261120100000_patient_helpers.sql` | `create extension if not exists "uuid-ossp" with schema extensions`; `_uuid_v5(text)`; `_country_profile(text)`; `_contact_root(uuid)`. |
| 2 | `20261120100100_contacts_profile_columns.sql` | 11 new `contacts` columns, `lifecycle` check with `merged`, 3 indexes, check constraints. |
| 3 | `20261120100200_payers_flags.sql` | `payers`, `patient_flags`, `contact_flags`; RLS; FK from `contacts.payer_id`; `seed_patient_flags(org)` and call it for every existing org and from `create_organization`. |
| 4 | `20261120100300_contact_alerts.sql` | `contact_alerts`; RLS; trigger `contact_alerts_kinds_trg`. |
| 5 | `20261120100400_channel_consents.sql` | `channel_consents`, `consent_changes`; RLS (consent_changes insert-only). |
| 6 | `20261120100500_contact_merges.sql` | `contact_merges`; RLS (select only). |
| 7 | `20261120100600_patient_permissions.sql` | `patients.alerts.view`, `patients.merge` in `permission_catalogue()`; grant both to the seeded Owner and Manager roles; `patients.alerts.view` to Doctor and Receptionist. |
| 8 | `20261120100700_patient_audit_checks.sql` | Rebuild `audit_log_entity_check` and `audit_log_action_check` with the full lists (§8). |
| 9 | `20261120100800_merge_contact_profile.sql` | Exact-replace patch of `merge_contact` (§4). |
| 10 | `20261120100900_merge_row_profile.sql` | Exact-replace patch of `merge_row` (§5) and `set_clinic_rules` (§6). |
| 11 | `20261120101000_merge_contacts.sql` | `merge_contacts` RPC (§7). |
| 12 | `20261120101100_patient_profile_sync.sql` | Add the 7 tables to publication `powersync`; `contact_search_text` with national ID, email, trunk forms (§3). |

## 1. Helpers (migration 1)

- `public._uuid_v5(p_name text) returns uuid` — `immutable`, `extensions.uuid_generate_v5('7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009', p_name)`.
  Revoked from `anon`, granted to `authenticated` (pure function, no data). The Dart `DeterministicId.global` must give
  the same output; `contracts/merge-cases.json` holds fixed pairs.
- `public._country_profile(p_code text) returns jsonb` — `immutable`. Returns the profile from
  `contracts/country-profiles.json` (pasted as a literal); unknown code → `XX` with `dial` looked up from a small map
  of Arab and common dial codes, else null dial.
- `public._contact_root(p_id uuid) returns uuid` — `stable`, `security definer`, follows `merged_into_id` up to 8
  hops, raises `P0010 merge_chain_too_long` beyond. Not granted to `anon`.

## 2. Tables and RLS (migrations 2–6)

All new tables: RLS on, `org_id` FK to `organizations`, standard metadata columns, `updated_at` trigger.

| Table | select | insert / update |
|-------|--------|-----------------|
| `payers` | `org_id in my_org_ids()` | through `merge_row` only, `has_permission(org,'settings.clinic')` |
| `patient_flags` | same | same |
| `contact_flags` | same | `merge_row`, `patients.edit` |
| `contact_alerts` | `org_id in my_org_ids() and has_permission(org_id,'patients.alerts.view')` | `merge_row`, `patients.alerts.view` and `patients.edit` |
| `channel_consents` | `org_id in my_org_ids()` | `merge_row`, `patients.edit` |
| `consent_changes` | same | insert only, `patients.edit`, `_licence_can_write(org)`; no update/delete policy |
| `contact_merges` | `org_id in my_org_ids() and has_permission(org_id,'patients.view')` | none (only `merge_contacts`) |

Policies use `(select auth.uid())` and `(select public.my_org_ids())` wrappers (advisor rule). Every FK column gets an
index.

Check constraints (examples): `contact_alerts.kind in (...)`, `char_length(btrim(text)) between 1 and 200`,
`(kind = 'pregnancy') = (recheck_on is not null)`; `payers.kind in (...)`; `patient_flags.color_index between 0
and 7`; `channel_consents.status in (...)`, `channel in (...)`; `contacts.national_id ~ '^[0-9A-Z]{4,20}$'`;
`contacts.email ~ '^[^@\s]+@[^@\s]+$' and email = lower(email)`; `contacts.family_role in (...)`;
`contacts.guardian_contact_id <> id`; `contacts.merged_into_id <> id`.

## 3. Search text (migration 12)

`contact_search_text(...)` gains `national_id`, `email` and, for `phone_e164` and `phone2`, the local forms of every
profile country's dial code: `+20 100…` → `0100…`, `100…`; `+966 5…` → `05…`, `5…`. Same function is mirrored in Dart
(`ContactSearchText.build`, exists) and both are tested with the same 12 rows. A backfill updates `search_text` for
existing rows in batches of 1,000.

## 4. `merge_contact` patch (migration 9)

- Column list gains `national_id, email, family_role, guardian_contact_id, guardian_name, guardian_phone_e164,
  guardian_relation, payer_id, payer_member_no`.
- New guard after the licence guard: `if v_row.merged_into_id is not null then raise exception 'contact_merged'
  using errcode = 'P0009'; end if;`
- FK checks (same org) for `guardian_contact_id`, `payer_id`.
- Audit: family change → `patient_family_changed`; guardian change → `patient_guardian_changed`; payer change →
  `payer_changed` (old and new ids only).
- `alert_kinds`, `merged_into_id`, `lifecycle = 'merged'` in the payload are ignored.

Anchor: `if p_data ? 'updated_by' and (p_data ->> 'updated_by')::uuid is distinct from v_member then`.

## 5. `merge_row` patch (migration 10)

- Whitelist (`case p_table`) gains: `payers`, `patient_flags`, `contact_flags`, `contact_alerts`,
  `channel_consents`, with their column lists. Permission per table as §2.
- FK checks (`v_fk_cols` / `v_fk_tables`): `contact_id` → `contacts`, `flag_id` → `patient_flags`.
- `contact_alerts`: pregnancy only for `gender = 'female'` (`P0011 pregnancy_needs_female`); contact must not be
  merged (`P0009`).
- `channel_consents`: last change wins by `changed_at` (not by `updated_at`); audit `consent_changed`.
- Audit for alerts: `alert_added` / `alert_changed` / `alert_removed` with `{kind}` only.
- Catalogue writes: `payer_catalogue_changed`, `flag_catalogue_changed`; `contact_flags`: `flag_changed`.

Anchor: `if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then`.

## 6. `set_clinic_rules` patch (migration 10)

Accepts key `patients` (§7 of the data model). Validates every key and range, rejects unknown keys
(`22023 invalid_patient_rules`). Audit `patient_rules_changed`.

Anchor: `if p_patch is null or jsonb_typeof(p_patch) <> 'object' then`.

## 7. `merge_contacts` (migration 11)

```
public.merge_contacts(p_id uuid, p_a uuid, p_b uuid, p_choices jsonb, p_reason text, p_device_ts timestamptz)
returns jsonb  -- {survivor_id, merged_id, already: bool}
```

`security definer`, `search_path = ''`, granted to `authenticated` only.

1. `v_a := _contact_root(p_a)`, `v_b := _contact_root(p_b)`. Equal → return `{already:true}` (two PCs, same
   merge).
2. Both rows `for update`, ordered by id (no deadlock).
3. Checks, in order: same org (`P0001 not_found` otherwise, reveals nothing); caller is member with `patients.merge`
   (`42501`); `_licence_assert_write(org, p_device_ts)`; neither deleted; no `queue_tickets` for either id set in
   `waiting, called, in_room` (`P0012 merge_ticket_open`); `p_id = _uuid_v5('merge'||least||greatest)`
   (`22023`).
4. Survivor = older by `(created_at, id)`; other = merged.
5. `insert into contact_merges ... on conflict (id) do nothing`; no row inserted → return `{already:true}`.
6. Apply `p_choices`: for each field chosen `merged`, copy the merged value onto the survivor through the same
   column code as `merge_contact`. Allowed fields: `full_name, phone_e164, phone2, gender, birth_date, area, notes,
   national_id, email, payer_id, payer_member_no, guardian_*`.
7. A dropped phone that differs from both survivor phones goes to `phone2` when that is empty, else to `notes`
   ("Old phone: …").
8. Move to survivor: `contact_alerts.contact_id`; `contact_flags` (insert survivor's id `uuid_v5(survivor||flag)`
   on conflict do nothing, soft-delete the old); `contacts.guardian_contact_id` pointing at merged; `family_id`
   (survivor keeps its own; if it had none it takes the merged one).
9. Merged row: `merged_into_id = survivor`, `lifecycle = 'merged'`, `search_text` keeps its code so an old code
   still finds the survivor (FR-045).
10. Audit `patient_merged` `{survivor, merged, fields}`; `events` row `patient_merged`.

Visits, invoices, payments, appointments and tickets are **not** changed (money stays append-only).

Upload route: the PC writes a `contact_merges` row locally (PowerSync CRUD); `upload_classifier` sends it to
`UploadRemote.mergeContacts` → `rpc('merge_contacts', ...)`. A refusal goes to "Needs attention" with the code.

## 8. Audit checks (migration 8)

Drop then add both checks with the **full** lists: the current list from `20261118100400_audit_action_check.sql`
(and any later migration that rebuilt it — grep first) plus the 12 new actions; the entity list from
`20261118100300_audit_entity_check.sql` (plus later) plus the 6 new entities. The migration first selects any
existing row that would fail and stops if one exists.

## 9. Sync config (`powersync/sync-config.yaml`)

- `clinic` stream: `contacts` query gains `national_id, email, family_role, guardian_contact_id, guardian_name,
  guardian_phone_e164, guardian_relation, payer_id, payer_member_no, alert_kinds, merged_into_id`. New queries:
  `payers`, `patient_flags`, `contact_flags`, `channel_consents`, `consent_changes`, `contact_merges` with
  `WHERE org_id IN my_org`.
- `alerts` stream (new):
  `alerts_org: SELECT m.org_id FROM members m JOIN roles r ON r.id = m.role_id WHERE m.user_id = auth.user_id() AND
  m.is_active AND r.permissions ->> 'patients.alerts.view' = 'true'`, then
  `SELECT * FROM contact_alerts WHERE org_id IN alerts_org`.
- When a role loses `patients.alerts.view`, PowerSync removes the rows from that PC on the next sync (SC check Q6).

## 10. Error codes

| Code | Name | Shown as |
|------|------|----------|
| `P0009` | `contact_merged` | "This patient was merged into {code}. Open {code}." |
| `P0010` | `merge_chain_too_long` | Generic + Needs attention |
| `P0011` | `pregnancy_needs_female` | "Pregnancy can only be added for a female patient." |
| `P0012` | `merge_ticket_open` | "Finish or remove today's queue ticket first." |
| `42501` | permission | Existing message |
| `22023` | `invalid_patient_rules` / bad merge id | Existing invalid-value message |

## 11. pgTAP — `supabase/tests/patient_profile.test.sql`

About 60 checks in one rolled-back transaction:

1. `_uuid_v5` matches the fixed pairs in `merge-cases.json`.
2. `_country_profile('EG')` dial `+20`, length 14; unknown code falls back to `XX`.
3. New contact columns accept good values, refuse bad national ID shape, bad email, self as guardian.
4. `merge_contact` writes the new columns; refuses on merged contact (`P0009`); payer from another org refused.
5. Alerts: member without `patients.alerts.view` sees 0 rows; with it sees them; `alert_kinds` updates on insert,
   update, soft delete; pregnancy for male refused; audit row has no text.
6. Flags: same flag twice → one row; flag from another org refused.
7. Consent: last `changed_at` wins; `consent_changes` cannot be updated or deleted.
8. Merge: refused without `patients.merge`; refused with an open ticket; refused in read-only licence; refused
   across orgs (not_found); older survives regardless of argument order; second identical call returns
   `already`; A→B then B→C resolves roots; alerts, flags, guardian links move; visits and payments untouched;
   merged row refuses writes.
9. `set_clinic_rules('patients')` accepts the example, refuses `adult_age = 30`, unknown key.
10. Search text contains `01001234567` for `+201001234567`, and the national ID.
11. Audit checks accept every new action and entity.
