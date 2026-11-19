-- Doctor absence (specs/011, US1, M2): the day row gets a window, a shift start and end, and the
-- absence it belongs to.
--
-- - `absence_id`: the `doctor_absences` row that wrote this day row (a soft reference, so a day row
--   that syncs before its absence is not refused).
-- - `from_min` / `to_min`: part of a day (minutes after the clinic's midnight), only on `absent`.
--   Both null = the whole day.
-- - `start_min`: late, the new start of the shift. `ends_min`: leaving early, the new end. Both sit
--   beside `status`, so they combine with closed or limited.
-- - `leaves_at` rows become `available` + `ends_min` (the status stays allowed for older PCs).
-- - `reason_code` takes the absence reasons (travel, conference, personal added; the live check
--   held emergency, sick, other, and the new one is a superset).
-- - merge_row: the new columns are whitelisted; writing an `absent` row, a row with `absence_id`, or
--   changing a row that is `absent` needs `doctors.absence` (other statuses keep
--   `appointments.manage`). Exact anchors on the live definition.

alter table public.doctor_day_status
  add column if not exists absence_id uuid,
  add column if not exists from_min smallint,
  add column if not exists to_min smallint,
  add column if not exists start_min smallint,
  add column if not exists ends_min smallint;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'doctor_day_status_window') then
    alter table public.doctor_day_status add constraint doctor_day_status_window check (
      (from_min is null and to_min is null)
      or (from_min is not null and to_min is not null and 0 <= from_min and from_min < to_min and to_min <= 1440));
    alter table public.doctor_day_status add constraint doctor_day_status_window_absent check (
      from_min is null or status = 'absent');
    alter table public.doctor_day_status add constraint doctor_day_status_start_min check (
      start_min is null or start_min between 0 and 1440);
    alter table public.doctor_day_status add constraint doctor_day_status_ends_min check (
      ends_min is null or ends_min between 0 and 1440);
    alter table public.doctor_day_status add constraint doctor_day_status_start_before_end check (
      start_min is null or ends_min is null or start_min < ends_min);
  end if;
end
$do$;

create index if not exists doctor_day_status_absence_idx on public.doctor_day_status (absence_id);

-- Reasons: the live check is compared first, so nothing live is lost.
do $do$
declare
  v_def text;
begin
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.doctor_day_status'::regclass and c.conname = 'doctor_day_status_reason_code_check';
  if v_def is not null and position('travel' in v_def) = 0 then
    if v_def <> 'CHECK (((reason_code IS NULL) OR (reason_code = ANY (ARRAY[''emergency''::text, ''sick''::text, ''other''::text]))))' then
      raise exception 'doctor_day_status_reason_code_check changed: %', v_def;
    end if;
    alter table public.doctor_day_status drop constraint doctor_day_status_reason_code_check;
    alter table public.doctor_day_status add constraint doctor_day_status_reason_code_check check (
      reason_code is null
      or reason_code in ('emergency', 'sick', 'other', 'travel', 'conference', 'personal'));
  end if;
end
$do$;

-- Leaving early is now a shift end, not a kind of day.
update public.doctor_day_status
set status = 'available',
    ends_min = (split_part(leaves_at, ':', 1)::int * 60 + split_part(leaves_at, ':', 2)::int),
    leaves_at = null
where status = 'leaves_at' and leaves_at is not null;

-- merge_row: the new columns, and doctors.absence for absent rows. Two exact anchors.
do $do$
declare
  v_def text;
  v_new text;
  v_cols_anchor text := E'''late_min'', ''blocked_since'', ''deleted_at'', ''updated_at'', ''device_id'']';
  v_perm_anchor text := E'    when p_table = ''doctor_day_status'' then ''appointments.manage''\n';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('''ends_min''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_cols_anchor, ''))) / length(v_cols_anchor) <> 1
     or (length(v_def) - length(replace(v_def, v_perm_anchor, ''))) / length(v_perm_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (doctor_day_status window)';
  end if;
  v_new := replace(v_def, v_cols_anchor,
    E'''late_min'', ''blocked_since'', ''absence_id'', ''from_min'', ''to_min'', ''start_min'', ''ends_min'',\n'
    || E'      ''deleted_at'', ''updated_at'', ''device_id'']');
  v_new := replace(v_new, v_perm_anchor,
    E'    when p_table = ''doctor_day_status''\n'
    || E'         and (p_data ->> ''status'' = ''absent'' or nullif(p_data ->> ''absence_id'', '''') is not null\n'
    || E'              or exists (select 1 from public.doctor_day_status s\n'
    || E'                         where s.id = p_id and s.status = ''absent'' and s.deleted_at is null))\n'
    || E'      then ''doctors.absence''\n'
    || v_perm_anchor);
  execute v_new;
end
$do$;
