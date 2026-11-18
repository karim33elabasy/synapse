-- Calls to make after a change (beta feedback, 2026-11-18): when a doctor is not available and
-- reception applies the change, every patient touched becomes one call item, synced to every PC.
--  * call_items: one row per patient to phone (why, what changed for them, open or closed). The id
--    is computed on the PC (uuid v5 of org || 'call_item|' || source || '|' || appointment), so two
--    PCs that apply the same absence write the same row. "Back today" closes the open ones
--    (status 'closed'); merge_row merges field by field.
--  * The phone call attempts reuse reminder_calls: rule_key 'doctor_absent' and the new column
--    call_item_id. One row per attempt, never overwritten, so two PCs never lose a "no answer" and a
--    "reached" (Told) on any PC ends the item. The app retries "no answer" after 1 hour, 3 tries.
-- Both are written through merge_row with appointments.manage (the receptionist who books).

create table public.call_items (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  appointment_id     uuid not null,
  contact_id         uuid,
  reason             text not null default 'doctor_absent' check (reason in ('doctor_absent')),
  -- The doctor_day_status row behind it (the absence), when there is one.
  source_id          uuid,
  doctor_id          uuid,
  date               date not null,
  change             text not null
                     check (change in ('cancelled', 'sent_home', 'other_doctor', 'later', 'not_changed')),
  new_doctor_id      uuid,
  new_date           date,
  new_starts_min     smallint check (new_starts_min is null or new_starts_min between 0 and 1439),
  status             text not null default 'open' check (status in ('open', 'closed')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint call_items_id_org_key unique (id, org_id),
  constraint call_items_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint call_items_appointment_fk foreign key (appointment_id, org_id) references public.appointments (id, org_id),
  constraint call_items_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint call_items_source_fk foreign key (source_id, org_id) references public.doctor_day_status (id, org_id),
  constraint call_items_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint call_items_new_doctor_fk foreign key (new_doctor_id, org_id) references public.doctors (id, org_id)
);

create index call_items_branch_status_idx on public.call_items (org_id, branch_id, status);
create index call_items_branch_fk_idx on public.call_items (branch_id, org_id);
create index call_items_appointment_fk_idx on public.call_items (appointment_id, org_id);
create index call_items_contact_fk_idx on public.call_items (contact_id, org_id);
create index call_items_source_fk_idx on public.call_items (source_id, org_id);
create index call_items_doctor_fk_idx on public.call_items (doctor_id, org_id);
create index call_items_new_doctor_fk_idx on public.call_items (new_doctor_id, org_id);
create index call_items_created_by_idx on public.call_items (created_by);
create index call_items_updated_by_idx on public.call_items (updated_by);
create index call_items_device_idx on public.call_items (device_id);

create trigger call_items_stamp before insert or update on public.call_items
  for each row execute function public.stamp_server_received_at();

alter table public.call_items enable row level security;
create policy call_items_select on public.call_items
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
-- No insert/update/delete policies: written only through merge_row (appointments.manage).

-- The attempts: reminder_calls learns the item it belongs to and the 'doctor_absent' rule.
alter table public.reminder_calls add column call_item_id uuid;
alter table public.reminder_calls
  add constraint reminder_calls_call_item_fk foreign key (call_item_id, org_id)
  references public.call_items (id, org_id);
create index reminder_calls_call_item_fk_idx on public.reminder_calls (call_item_id, org_id);

do $do$
declare
  v_def text;
begin
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.reminder_calls'::regclass and c.conname = 'reminder_calls_rule_key_check';
  if v_def is not null and v_def not like '%doctor_absent%' then
    alter table public.reminder_calls drop constraint reminder_calls_rule_key_check;
  end if;
  if v_def is null or v_def not like '%doctor_absent%' then
    alter table public.reminder_calls add constraint reminder_calls_rule_key_check check (
      rule_key ~ '^(before|after)_[0-9]{1,3}_(minutes|hours|days)$' or rule_key = 'doctor_absent');
  end if;
end
$do$;

alter table public.reminder_calls add constraint reminder_calls_item_rule check (
  (rule_key = 'doctor_absent') = (call_item_id is not null));

alter publication powersync add table public.call_items;

-- merge_row: whitelist call_items and reminder_calls.call_item_id (appointments.manage). Patched on
-- the live definition at two exact anchors; stops when an anchor is missing, skips when applied.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    array[$a$    when 'reminder_calls' then array['branch_id', 'appointment_id', 'contact_id', 'rule_key', 'outcome', 'note',
      'called_by', 'called_at', 'deleted_at', 'updated_at', 'device_id']$a$,
          $a$    when 'reminder_calls' then array['branch_id', 'appointment_id', 'contact_id', 'rule_key', 'outcome', 'note',
      'called_by', 'called_at', 'deleted_at', 'updated_at', 'device_id', 'call_item_id']
    when 'call_items' then array['branch_id', 'appointment_id', 'contact_id', 'reason', 'source_id', 'doctor_id',
      'date', 'change', 'new_doctor_id', 'new_date', 'new_starts_min', 'status', 'deleted_at', 'updated_at',
      'device_id']$a$],
    array[$a$    when p_table = 'reminder_calls' then 'appointments.manage'$a$,
          $a$    when p_table in ('reminder_calls', 'call_items') then 'appointments.manage'$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%''call_items''%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (call_items)', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
