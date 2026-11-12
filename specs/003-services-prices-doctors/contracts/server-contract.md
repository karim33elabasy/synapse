# Server Contract: Services, Prices and Doctors

Supabase project `synapse` (dev, ref `cusbnavrvygblecvqlcj`). Conventions: `docs/SUPABASE.md` §4.
All migrations are files in `supabase/migrations`, applied with the Supabase MCP `apply_migration`
using the same SQL, then advisors are run (research R14).

## Migrations (in order)

| File (name part) | Contents |
| --- | --- |
| `create_catalog` | `departments`, `catalog_items`, `item_prices`, `price_changes`; RLS select for members; insert-only trigger on `price_changes`; insert policy on `price_changes` (`updated_by = my_member_id(org_id)` and `has_permission(org_id, 'catalog.manage')`); `catalog_search_text()` |
| `create_doctors` | `doctors`, `doctor_services`, `doctor_schedules`, `doctor_periods`; RLS select for members; `field_times` on every mergeable table |
| `create_merge_row` | `merge_row()` (below) |
| `extend_permissions_catalog` | `role_templates()` gains `catalog.manage`, `doctors.manage` for owner; `update roles set permissions = permissions || …` where `key = 'owner'` |
| `extend_audit_log_catalog` | Widen the `entity` and `action` checks; insert policy accepts the new entities with their permission |
| `extend_org_settings_region` | Default `settings` gains `country: 'EG'`; existing rows get `country` when missing; check on `week_start` 1–7 when present |
| `publication_catalog` | Add the eight tables to the `powersync` publication |
| `create_effective_price` | `effective_price(item, branch, doctor)` mirror of `PriceResolver` and view `v_doctor_offered_services` mirror of `OfferedServices`, both `security invoker` (for slices 004 and 005) |

## `merge_row(p_table text, p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz) returns timestamptz`

- `security definer`, `set search_path = ''`, `revoke all … from public, anon`, `grant execute …
  to authenticated`.
- Whitelist (constant inside the function):

| Table | Writable columns | Create / edit permission |
| --- | --- | --- |
| `departments` | name, name_i18n, color_index, preset_key, is_active, deleted_at, updated_at, device_id | `catalog.manage` |
| `catalog_items` | department_id, kind, service_type, name, name_i18n, code, duration_min, default_price_minor, preset_key, is_active, deleted_at, updated_at, device_id | `catalog.manage` |
| `item_prices` | item_id, branch_id, doctor_id, price_minor, deleted_at, updated_at, device_id | `catalog.manage` |
| `doctors` | name, title, department_id, phone_e164, notes, branch_ids, offers_all_of_specialty, is_active, deleted_at, updated_at, device_id | `doctors.manage` |
| `doctor_services` | doctor_id, item_id, rule, deleted_at, updated_at, device_id | `doctors.manage` |
| `doctor_schedules` | doctor_id, kind, valid_from, valid_to, label, deleted_at, updated_at, device_id | `doctors.manage` |
| `doctor_periods` | schedule_id, doctor_id, branch_id, weekday, starts, ends, room, label, deleted_at, updated_at, device_id | `doctors.manage` |

- Unknown table, `op` other than `PUT` / `PATCH`, or a non-object `data` → `raise 'invalid_op'`.
- Org from the existing row, else `data.org_id`; caller must be a member (`my_member_id`), else
  `not_allowed`; `updated_by` sent and different from the caller → `actor_mismatch`.
- Missing permission → `not_allowed` (the connector parks the change in "Needs attention").
- Foreign keys sent (`department_id`, `item_id`, `doctor_id`, `branch_id`, `schedule_id`,
  `device_id`, every id in `branch_ids`) must belong to the same org, else `not_allowed`.
- Field merge exactly as `merge_contact`: effective time = `least(device_ts, now())`; a column is
  applied when its effective time ≥ the stored one in `field_times`.
- Values are validated by table checks; a check violation raises Postgres `23514`, which the
  connector parks with a plain message.
- `catalog_items.search_text` and `doctors.search_text` recomputed after each write.
- Returns `now()`.

## Sync stream (`powersync/sync-config.yaml`, clinic stream)

Add queries (explicit columns, never `field_times`):

```text
departments, catalog_items, item_prices, price_changes,
doctors, doctor_services, doctor_schedules, doctor_periods   WHERE org_id IN my_org
```

## Errors the app shows

| Server result | Connector | User sees |
| --- | --- | --- |
| `not_allowed` | park | "You are not allowed to change this. Ask the clinic owner." (`sync.reason.not_allowed`) |
| `actor_mismatch` | park | as slice 002 |
| `23514` check violation | park | "This value was refused by the clinic: {field}" (`sync.reason.invalid_value`) |
| network / 5xx | retry | nothing (waiting count) |

## pgTAP tests (`supabase/tests`)

| File | Proves |
| --- | --- |
| `catalog_isolation.test.sql` | Clinic A cannot read B's rows in all eight tables; `merge_row` refuses a row of B |
| `catalog_permissions.test.sql` | Receptionist: every `merge_row` table refused, `price_changes` insert refused; owner allowed |
| `merge_row.test.sql` | Field merge: later wins per column; earlier loses; device clock ahead clamps to arrival; foreign key of another org refused; unknown table / column ignored or refused; deterministic id from two "PCs" merges into one row |
| `effective_price.test.sql` | Doctor → branch → clinic → null order |
| `price_changes_insert_only.test.sql` | Update and delete refused |
