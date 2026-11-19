-- Doctor absence (specs/011, US2, M4): one saved choice per affected booking.
--
-- `absence_decisions` is an insert-only ledger. Each row is one choice for one booking (or walk-in
-- ticket) of one absence: substitute, new time, cancel, send home, or `keep` (a reversal: "back to
-- needs a decision"). The live decision of a booking is the latest row that no later row reverses.
-- Ids are deterministic on the device (`uuid_v5(org, 'absence_decision|<absence>|<booking>|<round>')`),
-- so two PCs deciding the same row offline write one row; the second insert is ignored.
--
-- The PC sends rows with "insert, ignore duplicates" (like queue_moves): the insert policy checks
-- the clinic, the author and `appointments.manage`; the trigger `_absence_decision_guard` checks
-- the branch reach (`decision_branch_scope`) and that a reversal names the decision of the same
-- absence and booking one round before (`stale_decision`).
--
-- Besides the data-model columns, the row keeps where the booking was (`was_doctor_id`, `was_date`,
-- `was_starts_min`, `was_status`) so "Change choice" can put it back, and `note` (`old_time_taken`
-- when the old place was gone at undo time).
--
-- audit_log gains the entity `absence_decisions` and the action `absence_decision_reversed`.

create table if not exists public.absence_decisions (
  id                   uuid primary key,
  org_id               uuid not null references public.organizations (id),
  absence_id           uuid not null,
  branch_id            uuid not null,
  appointment_id       uuid,
  ticket_id            uuid,
  contact_id           uuid not null,
  kind                 text not null,
  substitute_doctor_id uuid,
  new_appointment_id   uuid,
  new_doctor_id        uuid,
  new_date             date,
  new_starts_min       smallint check (new_starts_min is null or new_starts_min between 0 and 1440),
  new_period_id        uuid,
  new_booking_no       smallint check (new_booking_no is null or new_booking_no between 1 and 999),
  old_price_minor      bigint check (old_price_minor is null or old_price_minor >= 0),
  new_price_minor      bigint check (new_price_minor is null or new_price_minor >= 0),
  was_doctor_id        uuid,
  was_date             date,
  was_starts_min       smallint check (was_starts_min is null or was_starts_min between 0 and 1440),
  was_status           text check (was_status is null or was_status in ('booked', 'confirmed', 'arrived')),
  note                 text check (note is null or note in ('old_time_taken')),
  reverses_id          uuid,
  round                smallint not null default 0 check (round between 0 and 999),
  decided_by           uuid not null references public.members (id),
  decided_at           timestamptz not null,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  created_by           uuid references public.members (id),
  updated_by           uuid references public.members (id),
  device_id            uuid references public.devices (id),
  server_received_at   timestamptz not null default now(),
  constraint absence_decisions_id_org_key unique (id, org_id),
  constraint absence_decisions_absence_fk foreign key (absence_id, org_id)
    references public.doctor_absences (id, org_id),
  constraint absence_decisions_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id),
  constraint absence_decisions_ticket_fk foreign key (ticket_id, org_id)
    references public.queue_tickets (id, org_id),
  constraint absence_decisions_substitute_fk foreign key (substitute_doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint absence_decisions_reverses_fk foreign key (reverses_id, org_id)
    references public.absence_decisions (id, org_id),
  -- kind "`substitute | new_time | cancel | send_home | keep`"
  constraint absence_decisions_kind check (kind in ('substitute', 'new_time', 'cancel', 'send_home', 'keep')),
  -- "Exactly one of `appointment_id` and `ticket_id` is set"
  constraint absence_decisions_one_target check ((appointment_id is null) <> (ticket_id is null)),
  -- "`substitute_doctor_id` required when `kind = substitute`"
  constraint absence_decisions_substitute check (kind <> 'substitute' or substitute_doctor_id is not null),
  constraint absence_decisions_keep_reverses check (kind <> 'keep' or reverses_id is not null)
);

create index if not exists absence_decisions_absence_idx
  on public.absence_decisions (org_id, absence_id, appointment_id, round);
create index if not exists absence_decisions_absence_fk_idx on public.absence_decisions (absence_id, org_id);
create index if not exists absence_decisions_appointment_fk_idx on public.absence_decisions (appointment_id, org_id);
create index if not exists absence_decisions_ticket_fk_idx on public.absence_decisions (ticket_id, org_id);
create index if not exists absence_decisions_substitute_fk_idx on public.absence_decisions (substitute_doctor_id, org_id);
create index if not exists absence_decisions_reverses_fk_idx on public.absence_decisions (reverses_id, org_id);
create index if not exists absence_decisions_decided_by_idx on public.absence_decisions (decided_by);
create index if not exists absence_decisions_created_by_idx on public.absence_decisions (created_by);
create index if not exists absence_decisions_updated_by_idx on public.absence_decisions (updated_by);
create index if not exists absence_decisions_device_idx on public.absence_decisions (device_id);
-- A decision is reversed at most once.
create unique index if not exists absence_decisions_reversed_once
  on public.absence_decisions (reverses_id) where reverses_id is not null;

create trigger absence_decisions_stamp before insert or update on public.absence_decisions
  for each row execute function public.stamp_server_received_at();

create trigger absence_decisions_insert_only before update or delete on public.absence_decisions
  for each row execute function public.forbid_change();

alter table public.absence_decisions enable row level security;

create policy absence_decisions_select on public.absence_decisions
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy absence_decisions_insert on public.absence_decisions
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and decided_by = public.my_member_id(org_id)
    and public.has_permission(org_id, 'appointments.manage')
  );

-- Branch reach and the reversal chain (security definer, runs for every insert).
create or replace function public._absence_decision_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid;
  v_prev public.absence_decisions;
begin
  v_member := public.my_member_id(new.org_id);
  if v_member is not null and not public._member_in_branch(new.org_id, v_member, new.branch_id) then
    raise exception 'decision_branch_scope' using errcode = 'P0001';
  end if;
  if new.reverses_id is null then
    if new.round <> 0 then
      raise exception 'stale_decision' using errcode = 'P0001';
    end if;
  else
    select * into v_prev from public.absence_decisions d
    where d.id = new.reverses_id and d.org_id = new.org_id;
    if v_prev.id is null
       or v_prev.absence_id <> new.absence_id
       or v_prev.appointment_id is distinct from new.appointment_id
       or v_prev.ticket_id is distinct from new.ticket_id
       or v_prev.round <> new.round - 1 then
      raise exception 'stale_decision' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public._absence_decision_guard() from public, anon, authenticated;

drop trigger if exists absence_decisions_guard on public.absence_decisions;
create trigger absence_decisions_guard before insert on public.absence_decisions
  for each row execute function public._absence_decision_guard();

do $do$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'powersync' and schemaname = 'public' and tablename = 'absence_decisions') then
    alter publication powersync add table public.absence_decisions;
  end if;
end
$do$;

-- audit_log: entity absence_decisions and the action absence_decision_reversed, added to the live
-- checks (read back from the live definitions, so nothing already there is lost).
do $do$
declare
  v_vals text[];
begin
  select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
  from pg_constraint c
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_entity_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    select array_agg(m[1]) into v_vals
    from pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
    where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_entity_check';
  end if;
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_entity_check not readable';
  end if;
  if not ('absence_decisions' = any (v_vals)) then
    v_vals := v_vals || array['absence_decisions'];
    alter table public.audit_log drop constraint audit_log_entity_check;
    execute format('alter table public.audit_log add constraint audit_log_entity_check check (entity = any (%L::text[]))', v_vals);
  end if;

  select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
  from pg_constraint c
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    select array_agg(m[1]) into v_vals
    from pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
    where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  end if;
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_action_check not readable';
  end if;
  if not ('absence_decision_reversed' = any (v_vals)) then
    v_vals := v_vals || array['absence_decision_reversed'];
    alter table public.audit_log drop constraint audit_log_action_check;
    execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))', v_vals);
  end if;
end
$do$;
