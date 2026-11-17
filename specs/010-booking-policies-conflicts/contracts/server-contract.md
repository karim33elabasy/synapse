# Server contract: All booking policies and conflicts

Postgres 17 on Supabase. All functions: `security definer`, `set search_path = ''`, `revoke all … from public`,
`grant execute … to authenticated`. Errors are raised with stable codes (`P0001` + message key) that the app maps
to Arabic/English text. Data model: [data-model.md](../data-model.md).

## Migrations (prefix `20261121`)

| File | Content |
|------|---------|
| `100000_booking_policy_settings.sql` | table, checks, `_booking_policy_value_ok()`, indexes, RLS, stamp trigger; drop `doctor_booking_settings` |
| `100100_appointments_policy_columns.sql` | new appointment, queue ticket and contact columns; replaced `appointments_times`; `appointments_extra`; indexes |
| `100200_members_doctor_link_and_role.sql` | `members.doctor_id`; role key check + `doctor`; preset seeding in `seed_org_roles()` |
| `100300_permissions_overbook_booking_room.sql` | three keys in the catalogue; `role_template_limits()` updated |
| `100400_room_signals.sql` | table, RLS, index |
| `100500_booking_conflicts.sql` | table, RLS, indexes |
| `100600_detect_booking_conflicts.sql` | `resolve_booking_policy()`, `detect_booking_conflicts()`, statement triggers on `appointments` and `doctor_periods` |
| `100700_approvals_overbook.sql` | approvals kind check + `overbook` |
| `100800_rpc_set_booking_policy.sql` | `set_booking_policy()` |
| `100900_merge_row_booking.sql` | exact-anchor rewrite of `merge_row`: whitelist, extra/overbook checks, own-doctor scope, queue backward guard |
| `101000_cron_close_past_conflicts.sql` | `close_past_booking_conflicts()` + pg_cron job |

## `resolve_booking_policy(p_org uuid, p_branch uuid, p_doctor uuid) returns jsonb` — stable

Returns `{"<key>": {"v": <value>, "from": "doctor|department|branch|institution|default"}, …}` for all 11 keys.
Must give the same output as Dart `PolicyResolver` for every case in
[policy-resolver-cases.json](policy-resolver-cases.json). Caller must be a member of `p_org`.

## `set_booking_policy(...) returns jsonb`

```
p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid,
p_key text, p_value jsonb,            -- null = go back to following
p_apply_down text default 'none',     -- none | all | choose
p_apply_ids uuid[] default null       -- for 'choose'
```

| Check | Error |
|-------|-------|
| caller lacks `booking.settings` (Branch manager: scope outside own branches) | `forbidden` |
| unknown key, or key not allowed at level | `bad_key` |
| `_booking_policy_value_ok` false | `bad_value` |
| scope ids not matching level / not in org | `bad_scope` |

Returns `{"changed": <n>, "ids": [...]}`. One `audit_log` row per changed row (action `booking_policy.set` or
`booking_policy.follow`), before/after values. Idempotent: same call twice changes nothing the second time.

## `detect_booking_conflicts(p_org, p_doctor, p_branch, p_date) returns void`

Internal (not granted to `authenticated`). Computes the set described in
[conflict-cases.json](conflict-cases.json), then:

- inserts new ids `on conflict (id) do update set status='open', closed_at=null, closed_reason=null` (re-open);
- closes open rows for the same key that are not in the set (`closed_reason='resolved'`,
  `resolved_by` = the member of the last change if known);
- inserts one alert per newly opened id (`alerts` kind `booking_conflict`, recipients = holders of
  `appointments.manage` in the branch), `on conflict do nothing`.

Triggers: `appointments_detect_conflicts` AFTER INSERT OR UPDATE `REFERENCING NEW TABLE AS n` FOR EACH STATEMENT —
calls once per `select distinct org_id, doctor_id, branch_id, date from n` (and old keys on update for moves).
`doctor_periods_detect_conflicts` the same for period changes (today and future dates only).

**Budget**: ≤ 20 ms per key with 500 active bookings that day (checked with `EXPLAIN (ANALYZE, BUFFERS)`).

## `merge_row` changes (`appointments`, `queue_tickets`, `contacts`, `room_signals`, `visits`, `visit_items`)

| Rule | Error |
|------|-------|
| `appointments` insert with `is_extra=true`: caller has `appointments.overbook`, or `extra_approval_id` points to an approved `overbook` approval whose `subject_id` = this id | `overbook_forbidden` |
| `is_extra=true` and resolved `allow_over=false` | `overbook_off` |
| `booking_mode`/`period_id`/`policy_snapshot` changed on update without new `booking_no` (move patch) | `immutable_field` |
| `queue_tickets` status from `done`/`left` to anything without `undo_of` in the patch | `stale_transition` |
| caller has `room.use` and not `appointments.manage`: row's `doctor_id` ≠ caller's `members.doctor_id` (`visits`, `visit_items`, `room_signals`) | `not_your_room` |
| caller has `room.use` only and writes `appointments`, `invoices`, `payments` | `forbidden` |

`over_max` exceeded and duplicate `booking_no` are **not** refused (offline must survive); they become conflicts.

## `close_past_booking_conflicts() returns int`

Closes open conflicts with `date < (now() at time zone org tz)::date`, `closed_reason='day_passed'`. pg_cron
`'30 0 * * *'` (UTC; covers Egypt and the Gulf before opening).

## Sync rules (`powersync/sync-config.yaml`, stream `clinic`)

```
booking_policy_settings: select * from booking_policy_settings where org_id = bucket.org_id
room_signals:            select * from room_signals where org_id = bucket.org_id and date >= current_date - 1
booking_conflicts:       select * from booking_conflicts where org_id = bucket.org_id
                           and (status = 'open' or closed_at > now() - interval '30 days')
```

Remove `doctor_booking_settings`.

## pgTAP (`supabase/tests/`)

| File | Proves |
|------|--------|
| `010_policy_resolver.test.sql` | every case in policy-resolver-cases.json; `set_booking_policy` apply-down none/all/choose; audit rows; `bad_key`, `forbidden` |
| `010_numbering.test.sql` | duplicate `booking_no` accepted; `same_number` conflict opens; cancelling one closes it |
| `010_conflicts.test.sql` | every case in conflict-cases.json; deterministic id; re-open; one alert; cron closes past days |
| `010_overbook.test.sql` | permission vs approval vs neither; `overbook_off`; approvals kind |
| `010_doctor_scope.test.sql` | `not_your_room`; doctor cannot write appointments; role key `doctor`; 25 permission keys; RLS on new tables |
