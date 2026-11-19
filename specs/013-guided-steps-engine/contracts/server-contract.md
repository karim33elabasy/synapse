# Server contract: Guided Steps Engine (013)

There are two migrations. Both patch live functions at exact anchors: the migration raises when an anchor is not found
exactly once, and skips a patch that is already applied.

## G1 `guide_marks`

- `create table public.guide_marks` as in data-model.md, with RLS on.
- Policy: select for `org_id in my_org_ids()`. There is no direct insert or update; writes go through `merge_row`.
- `merge_row` whitelist: `flow`, `step`, `subject_kind`, `subject_id`, `state`, `reason`, `branch_id`, `deleted_at`,
  `updated_at`, `device_id`.
  - The writer must be an active member whose branches include `branch_id`. Otherwise it gets `not_permitted`.
  - `state = 'skipped'` on a step in `_guide_required_steps()` gets `invalid_value`.
- `_guide_required_steps()` is an immutable SQL function that returns `text[]` of `flow.step` keys. It is revoked from
  public, anon and authenticated, and the pgTAP file checks it against the definition file.
- The `guide_marks` stream is added to `powersync/sync-config.yaml` with every column.

## G2 Help and guide settings

- `alter table public.members add column help_mode text`, plus the check `help_mode in ('on','off')`.
- `add column help_days smallint not null default 0`, plus the check `0..999`.
- `add column help_last_day date`.
- `set_my_help(p_mode text) returns void`: security definer, empty search_path, granted to authenticated. Errors:
  `invalid_input`, `not_allowed`.
- `note_help_day(p_day date) returns smallint` returns the new count. It is security definer and granted to
  authenticated. It returns `invalid_input` when `p_day` is more than one day from the clinic's date.
- `set_clinic_rules` gains the key `guide`:
  - it merges each key on its own;
  - it checks the ranges in research R10;
  - it checks that `off_steps` contains none of `_guide_required_steps()`;
  - `close_at` is `^([01][0-9]|2[0-3]):[0-5][0-9]$` or null.

  An error returns `invalid_input`.
- The `members` stream gains `help_mode`, `help_days` and `help_last_day`.

## pgTAP `supabase/tests/013_guide.test.sql`

1. A member of clinic A cannot write a mark in clinic B (`not_permitted`).
2. A member outside the branch cannot write a mark there.
3. Skipping a required step gets `invalid_value`.
4. Two writes with the same id leave one row.
5. `set_my_help('on')` changes every member row of the account. `'maybe'` gets `invalid_input`.
6. `note_help_day` counts once per day.
7. `set_clinic_rules` with `guide.off_steps = ['day_end.close_day']` gets `invalid_input`. `long_wait_min = 3` gets
   `invalid_input`. A valid patch merges.
