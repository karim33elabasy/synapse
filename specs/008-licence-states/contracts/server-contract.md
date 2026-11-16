# Server contract: Licence states (slice 008)

Dev project `cusbnavrvygblecvqlcj`. Each step: migration file first, the same SQL to dev, advisors, record in
`docs/SUPABASE.md` §8 "Slice 008", pgTAP. Security-definer functions set `search_path = ''` and name every object
with its schema. Patched functions use the exact-replace pattern from `20261118101400`: the migration fails if the
old body is not found, so a body that changed elsewhere is never overwritten silently.

## Migrations (in order)

| # | File | What |
|---|---|---|
| 1 | `20261119100000_licence_state.sql` | `licence_state(org, at)`, `_licence_judged_at(device_ts)`, `_licence_assert_write(org, device_ts)` |
| 2 | `20261119100100_platform_settings.sql` | Table, RLS, seed `licence_contact`, `admin_set_platform_setting` |
| 3 | `20261119100200_licence_sync.sql` | Adds `subscriptions` and `platform_settings` to the `powersync` publication; asserts `merge_row` does not list either |
| 4 | `20261119100300_record_money_licence.sql` | `record_money` flags through `licence_state` |
| 5 | `20261119100400_licence_write_guards.sql` | Guards in `merge_row`, `merge_contact`, two insert policies, 12 clinic RPCs |
| 6 | `20261119100500_admin_licence_state.sql` | `admin_list_clinics`, `admin_clinic_detail`, `admin_overview` return the worked-out state |

## 1. `public.licence_state(p_org uuid, p_at timestamptz default now())`

- `stable`, security definer (it reads `subscriptions`, which members cannot select).
- Returns one row with the fields in data-model §2.1.
- Body follows data-model §2.2 and §2.3. `today` = `public._clinic_date(p_at, p_org)`.
- `execute` granted to `authenticated` only. A member may ask only about their own org: if
  `p_org` is not in `public.my_org_ids()` and the caller is not a platform admin, it raises `not_allowed`.
- Must give the same answer as `LicenceRule` for every case in `licence-cases.json`.

## 2. `public._licence_judged_at(p_device_ts timestamptz) returns timestamptz`

```sql
case when p_device_ts is null or p_device_ts < now() - interval '14 days'
     then now() else least(p_device_ts, now()) end
```

- A change made while the licence was valid and uploaded later is judged at the time it was made (FR-011).
- A device time in the future is clamped to `now()`. A device time older than 14 days is judged at arrival, because a
  PC cannot stay offline longer than 14 days while still writing (R8).
- Internal: no grant to `authenticated`.

## 3. `public._licence_assert_write(p_org uuid, p_device_ts timestamptz default null)`

- Raises `licence_ended` (SQLSTATE `P0001`, `hint` = the state) when
  `not (licence_state(p_org, _licence_judged_at(p_device_ts))).can_write`.
- Internal: no grant to `authenticated`.

### Refused when the licence does not allow writing

| Where | Device time used |
|---|---|
| `merge_row` (latest body in `20261118100800`), before the table switch | the row's `updated_at` |
| `merge_contact` | the row's `updated_at` |
| Insert policy on `price_changes` | `changed_at` (`with check (... and public._licence_can_write(org_id, changed_at))`) |
| Insert policy on `queue_moves` | `at` |
| `save_role`, `copy_role`, `delete_role_reassign`, `set_member_role`, `set_role_money` | none (now) |
| `staff_create_member`, `staff_set_role`, `staff_set_active`, `staff_set_gender` | none (now) |
| `set_clinic_rules`, `seed_cash_accounts`, `decide_review_flag` | none (now) |

The policies use a boolean twin, `_licence_can_write(org, ts)`, because a policy cannot raise. A refused insert then
comes back as an RLS error, which the upload classifier maps to `licence_ended` when
`LicenceWriteGuard.view.canWrite` is false (domain-contract §5).

`v_eff` and the rest of `merge_row` are unchanged. The guard runs once per row, after the org check and before any write.

### Always allowed (FR-009)

- Inserts into `events` and `audit_log`. A read-only clinic still records sign-ins, exports and prints.
- `set_my_pin`, `clear_must_change_password`, `register_device`, `enroll_member_device`, `server_now`,
  `set_idle_lock_minutes`.
- `record_money`: see §4.
- Every select. Nothing is hidden in any state (SC-007).

## 4. `record_money` (patched, never refuses)

Replace the block from `20261118100700`:

```sql
select s.ends_on, s.status into v_lic
from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;
if found and v_lic.status <> 'grace' and v_lic.ends_on < (v_at at time zone 'UTC')::date then
  v_flags := array_append(v_flags, 'licence_expired');
end if;
```

with:

```sql
v_lic := public.licence_state(v_org, public._licence_judged_at(v_at));
if not v_lic.can_write then
  v_flags := array_append(v_flags, 'licence_expired');
end if;
```

- The row is always kept, including cash-account entries (Principle III, FR-024).
- Grace never flags (FR-026). Suspended now flags too.

## 5. `platform_settings`

```sql
create table public.platform_settings (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.platform_settings enable row level security;
create policy platform_settings_read on public.platform_settings
  for select to authenticated using (key = 'licence_contact');
-- no insert, update or delete policies
```

### `public.admin_set_platform_setting(p_key text, p_value jsonb)`

- Security definer. Only `public.is_platform_admin()`, otherwise `not_allowed`.
- `p_key` must be `licence_contact`, otherwise `invalid_setting`.
- Validates the shape in data-model §4. Any failure raises `invalid_setting` with the field name in `detail`.
- Upserts the row, sets `updated_at = now()` and writes `platform_audit (action = 'set_platform_setting', detail = {before, after})`.

## 6. Admin functions (patched)

`admin_list_clinics` and `admin_clinic_detail` add, from `licence_state(org, now())`:
`licence_state`, `licence_days_left`, `licence_ends_on`, `grace_until`, `pending_status`, `has_licence`.
The old `licence_status` (the raw latest status) is kept for one release, then removed.

`admin_overview` adds counts per state plus `no_licence`, `ending_14d` (Trial or Active with `days_left` ≤ 14) and
`in_grace`. See admin-contract.

`admin_set_licence` is unchanged.

## Sync

`powersync/sync-config.yaml`:

```yaml
streams:
  clinic:
    queries:
      # added to the existing list
      - SELECT id, org_id, plan, period, status, starts_on, ends_on, amount_minor, currency, created_at FROM subscriptions WHERE org_id IN my_org

  # Slice 008: the renewal contact. Global, the same for every signed-in PC.
  platform:
    auto_subscribe: true
    queries:
      - SELECT key AS id, value, updated_at FROM platform_settings WHERE key = 'licence_contact'
```

- `notes` and `created_by` never sync (FR-020).
- `subscriptions` and `platform_settings` are download-only. `merge_row` refuses them with `invalid_table`.
- PC schema: `Tables.subscriptions` and `Tables.platformSettings` are added to `lib/core/db/schema.dart` as
  local-only for writes (the upload queue never holds them).
- PowerSync publication: migration 3 runs `alter publication powersync add table public.subscriptions, public.platform_settings` (skipping one already added).

## Errors

| Code | When | PC handling |
|---|---|---|
| `licence_ended` | §3 | parked, "The licence had ended" |
| `invalid_setting` | §5 | console form shows the field |
| `not_allowed` | wrong org or not admin | existing |

## pgTAP (`supabase/tests/licence_states.test.sql`)

The case block is generated by `tool/gen_licence_cases.dart` from `contracts/licence-cases.json`. Do not edit it by hand.

1. All 40 rule cases give the expected state, dates, days left and flags.
2. All 5 judged-time cases give the expected judged time.
3. `merge_row` in Expired → `licence_ended`, and nothing is written.
4. `merge_contact` in Suspended → `licence_ended`.
5. Inserts into `price_changes` and `queue_moves` in Expired are refused.
6. `record_money` in Expired and in Suspended → the row is kept and flagged `licence_expired`, including cash-account entries.
7. In Grace: no flag and no refusal (FR-026).
8. In Expired: inserts into `events` and `audit_log` and `set_my_pin` succeed.
9. A change stamped 3 days ago, during the active period, arriving after expiry → accepted.
10. A change claiming to be 20 days old → judged at arrival → refused.
11. Each of the 12 clinic RPCs in §3 raises `licence_ended` in Expired.
12. RLS: a member cannot select `subscriptions`. `platform_settings` returns only `licence_contact`, and insert,
    update and delete fail.
13. The admin functions return the worked-out state. A non-admin calling them, or `admin_set_platform_setting`, gets
    `not_allowed`. A bad shape gets `invalid_setting`.
14. Suspension recorded mid-day: a write today is accepted, and the same write tomorrow is refused.
15. `licence_state` for another org by a member → `not_allowed`.
