-- Doctor absence, first slice (specs/011): a per-day override for one doctor at one branch.
--
-- Reception (appointments.manage) can say, for today, that a doctor takes no more bookings
-- (closed), takes at most N patients (limited), leaves at a time (leaves_at), or is not available
-- (absent: an emergency, sick, other). "Back today" writes status 'available'. One live row per
-- (org, branch, doctor, date): the app computes the id (_uuid_v5 of org || 'doctor_day|' || branch ||
-- '|' || doctor || '|' || date), so two PCs write the same row and merge_row merges it field by field.
--
-- The server refuses a NEW appointment for that doctor and day while the override forbids it
-- (P0001 `doctor_day_closed`, `doctor_day_full`, `doctor_leaves_early`). Moves and cancels of
-- existing bookings are updates and are never refused here.

create table public.doctor_day_status (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  doctor_id          uuid not null,
  date               date not null,
  status             text not null default 'available'
                     check (status in ('available', 'closed', 'limited', 'leaves_at', 'absent')),
  max_bookings       integer check (max_bookings is null or max_bookings between 1 and 500),
  leaves_at          text check (leaves_at is null or leaves_at ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  reason_code        text check (reason_code is null or reason_code in ('emergency', 'sick', 'other')),
  reason_text        text check (reason_text is null or char_length(reason_text) <= 200),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_day_status_id_org_key unique (id, org_id),
  constraint doctor_day_status_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint doctor_day_status_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_day_status_limited_max check (status <> 'limited' or max_bookings is not null),
  constraint doctor_day_status_leaves_time check (status <> 'leaves_at' or leaves_at is not null),
  constraint doctor_day_status_absent_reason check (status <> 'absent' or reason_code is not null),
  constraint doctor_day_status_other_text check (
    reason_code is distinct from 'other' or status <> 'absent'
    or char_length(btrim(coalesce(reason_text, ''))) > 0)
);

create unique index doctor_day_status_live_key
  on public.doctor_day_status (org_id, branch_id, doctor_id, date) where deleted_at is null;
create index doctor_day_status_branch_date_idx on public.doctor_day_status (org_id, branch_id, date);
create index doctor_day_status_branch_fk_idx on public.doctor_day_status (branch_id, org_id);
create index doctor_day_status_doctor_fk_idx on public.doctor_day_status (doctor_id, org_id);
create index doctor_day_status_created_by_idx on public.doctor_day_status (created_by);
create index doctor_day_status_updated_by_idx on public.doctor_day_status (updated_by);
create index doctor_day_status_device_idx on public.doctor_day_status (device_id);

create trigger doctor_day_status_stamp before insert or update on public.doctor_day_status
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_day_status enable row level security;
create policy doctor_day_status_select on public.doctor_day_status
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
-- No insert/update/delete policies: written only through merge_row (appointments.manage).

alter publication powersync add table public.doctor_day_status;

-- merge_row: whitelist the table (appointments.manage). Patched on the live definition at two
-- anchors; raises when an anchor is missing so a changed function is never half-patched.
do $do$
declare
  v_def text;
  v_new text;
  v_cols_anchor text := E'      ''deleted_at'', ''updated_at'', ''device_id'']\n    else null\n  end;';
  v_perm_anchor text := E'    else ''doctors.manage'' end;';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('''doctor_day_status''' in v_def) > 0 then
    return;
  end if;
  if position(v_cols_anchor in v_def) = 0 or position(v_perm_anchor in v_def) = 0 then
    raise exception 'merge_row anchor not found (doctor_day_status)';
  end if;
  v_new := replace(v_def, v_cols_anchor,
    E'      ''deleted_at'', ''updated_at'', ''device_id'']\n'
    || E'    when ''doctor_day_status'' then array[''branch_id'', ''doctor_id'', ''date'', ''status'',\n'
    || E'      ''max_bookings'', ''leaves_at'', ''reason_code'', ''reason_text'', ''deleted_at'', ''updated_at'', ''device_id'']\n'
    || E'    else null\n  end;');
  v_new := replace(v_new, v_perm_anchor,
    E'    when p_table = ''doctor_day_status'' then ''appointments.manage''\n'
    || E'    else ''doctors.manage'' end;');
  execute v_new;
end
$do$;

-- audit_log: the new entity and action, added to the live checks (others may have widened them).
do $do$
declare
  v_vals text[];
begin
  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_entity_check';
  if not ('doctor_day_status' = any (v_vals)) then
    v_vals := v_vals || array['doctor_day_status'];
    alter table public.audit_log drop constraint audit_log_entity_check;
    execute format('alter table public.audit_log add constraint audit_log_entity_check check (entity = any (%L::text[]))', v_vals);
  end if;

  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  if not ('doctor_day_status_set' = any (v_vals)) then
    v_vals := v_vals || array['doctor_day_status_set', 'queue_doctor_changed'];
    alter table public.audit_log drop constraint audit_log_action_check;
    execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))', v_vals);
  end if;
end
$do$;

-- The guard: a NEW appointment for a doctor whose day is closed, full, over or absent is refused.
create or replace function public._appointment_doctor_day_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.doctor_day_status;
  v_count integer;
  v_tz text;
  v_local timestamp;
begin
  if new.status in ('cancelled', 'no_show') then
    return new;
  end if;
  select * into v_s from public.doctor_day_status s
  where s.org_id = new.org_id and s.branch_id = new.branch_id and s.doctor_id = new.doctor_id
    and s.date = new.date and s.deleted_at is null
  limit 1;
  if v_s.id is null or v_s.status = 'available' then
    return new;
  end if;
  if v_s.status = 'absent' then
    raise exception 'doctor_day_closed' using errcode = 'P0001';
  end if;
  -- An urgent patient is still seen while the doctor is in.
  if new.kind = 'urgent' then
    return new;
  end if;
  if v_s.status = 'closed' then
    raise exception 'doctor_day_closed' using errcode = 'P0001';
  end if;
  if v_s.status = 'limited' then
    select count(*) into v_count from public.appointments a
    where a.org_id = new.org_id and a.branch_id = new.branch_id and a.doctor_id = new.doctor_id
      and a.date = new.date and a.id <> new.id and a.deleted_at is null
      and a.status not in ('cancelled', 'no_show');
    if v_count >= v_s.max_bookings then
      raise exception 'doctor_day_full' using errcode = 'P0001';
    end if;
  end if;
  if v_s.status = 'leaves_at' then
    if new.starts is not null and (new.starts >= v_s.leaves_at or new.ends > v_s.leaves_at) then
      raise exception 'doctor_leaves_early' using errcode = 'P0001';
    end if;
    if new.booking_mode = 'walk_in' then
      select coalesce(o.timezone, 'Africa/Cairo') into v_tz from public.organizations o where o.id = new.org_id;
      v_local := now() at time zone v_tz;
      if v_local::date = new.date and to_char(v_local, 'HH24:MI') >= v_s.leaves_at then
        raise exception 'doctor_leaves_early' using errcode = 'P0001';
      end if;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public._appointment_doctor_day_guard() from public, anon, authenticated;

drop trigger if exists appointments_doctor_day on public.appointments;
create trigger appointments_doctor_day
  before insert on public.appointments
  for each row execute function public._appointment_doctor_day_guard();
