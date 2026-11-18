-- Doctor absence, money step (specs/011 limits, beta feedback): the money decision of a moved or
-- sent-home patient that waits for a manager's approval is kept as a synced row, so once approved it
-- can be finished from any PC ("Do now": "Finish refund for X" / "Collect difference"), or from the
-- patient's money screen, even after the "Dr X today" sheet was closed.
--
--  * money_tasks: one row per patient's money decision (id made on the PC). `choice` is what reception
--    chose (refund / keep_credit / collect_difference / refund_difference), `difference_minor` the
--    new doctor's price difference, `plan` the snapshot the money rows are written from: the payments
--    (id, invoice_id, amount_minor, refunded_minor, method_id), the bills (invoice_ids), the currency
--    and the approvals asked (asks: kind, entity, entity_id, amount_minor). Every money row the task
--    writes takes an id derived from the task id on the PC (uuid v5), so running it twice (two PCs,
--    a retry) writes each row once: record_money keeps the first and answers 'exists'.
--  * status waiting -> done (done_by, done_at) or dropped. A done task never goes back; a dropped
--    one is not reopened by a late 'waiting' (trigger, silent).
--  * Written through merge_row by who asked (requested_by = the caller, actor_mismatch otherwise), or
--    by a member with appointments.manage, billing.refund, billing.void or billing.collect.

create table public.money_tasks (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  appointment_id     uuid not null,
  contact_id         uuid,
  choice             text not null
                     check (choice in ('refund', 'keep_credit', 'collect_difference', 'refund_difference')),
  difference_minor   bigint not null default 0 check (difference_minor >= 0),
  plan               jsonb not null default '{}'::jsonb check (jsonb_typeof(plan) = 'object'),
  reason_text        text check (reason_text is null or char_length(reason_text) <= 300),
  requested_by       uuid not null references public.members (id),
  status             text not null default 'waiting' check (status in ('waiting', 'done', 'dropped')),
  done_by            uuid references public.members (id),
  done_at            timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint money_tasks_id_org_key unique (id, org_id),
  constraint money_tasks_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint money_tasks_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id),
  constraint money_tasks_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id)
);

create index money_tasks_branch_status_idx on public.money_tasks (org_id, branch_id, status);
create index money_tasks_branch_fk_idx on public.money_tasks (branch_id, org_id);
create index money_tasks_appointment_fk_idx on public.money_tasks (appointment_id, org_id);
create index money_tasks_contact_fk_idx on public.money_tasks (contact_id, org_id);
create index money_tasks_requested_by_idx on public.money_tasks (requested_by);
create index money_tasks_done_by_idx on public.money_tasks (done_by);
create index money_tasks_created_by_idx on public.money_tasks (created_by);
create index money_tasks_updated_by_idx on public.money_tasks (updated_by);
create index money_tasks_device_idx on public.money_tasks (device_id);

create trigger money_tasks_stamp before insert or update on public.money_tasks
  for each row execute function public.stamp_server_received_at();

-- A done task stays done; a dropped one is not reopened by a late 'waiting'.
create or replace function public._money_tasks_keep_done()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'done' and new.status is distinct from 'done' then
    new.status := 'done';
    new.done_by := old.done_by;
    new.done_at := old.done_at;
  elsif old.status = 'dropped' and new.status = 'waiting' then
    new.status := 'dropped';
  end if;
  return new;
end;
$$;

revoke all on function public._money_tasks_keep_done() from public, anon, authenticated;

create trigger money_tasks_keep_done before update on public.money_tasks
  for each row execute function public._money_tasks_keep_done();

alter table public.money_tasks enable row level security;
create policy money_tasks_select on public.money_tasks
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
-- No insert/update/delete policies: written only through merge_row.

alter publication powersync add table public.money_tasks;

-- merge_row: whitelist money_tasks, its own permission check (who asked, or a member who may manage
-- bookings or money) and done_by = the caller. Exact-anchor patch of the live definition; skips when
-- applied, stops when an anchor moved.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'doctor_day_status' then array['branch_id', 'doctor_id', 'date', 'status',$a$,
          $a$    when 'money_tasks' then array['branch_id', 'appointment_id', 'contact_id', 'choice', 'difference_minor',
      'plan', 'reason_text', 'requested_by', 'status', 'done_by', 'done_at', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_day_status' then array['branch_id', 'doctor_id', 'date', 'status',$a$],
    array[$a$  if p_table in ('approvals', 'staff_tasks') then
    null;$a$,
          $a$  if p_table in ('approvals', 'staff_tasks', 'money_tasks') then
    null;$a$],
    array[$a$  if p_table = 'staff_tasks' then
    select to_jsonb(t) into v_old from public.staff_tasks t where t.id = p_id;$a$,
          $a$  -- Money of a moved patient kept for a manager's approval: who asked, or who may manage it.
  if p_table = 'money_tasks' then
    select to_jsonb(t) into v_old from public.money_tasks t where t.id = p_id;
    if v_old is null then
      if nullif(p_data ->> 'requested_by', '')::uuid is distinct from v_member then
        raise exception 'actor_mismatch' using errcode = 'P0001';
      end if;
    elsif p_data ? 'requested_by' and (p_data ->> 'requested_by') is distinct from (v_old ->> 'requested_by') then
      raise exception 'bad_transition' using errcode = 'P0001';
    end if;
    if (v_old is null or (v_old ->> 'requested_by')::uuid is distinct from v_member)
       and not public.has_permission(v_org, 'appointments.manage')
       and not public.has_permission(v_org, 'billing.refund')
       and not public.has_permission(v_org, 'billing.void')
       and not public.has_permission(v_org, 'billing.collect') then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'done_by', '') is not null
       and (p_data ->> 'done_by')::uuid is distinct from v_member
       and (v_old is null or (p_data ->> 'done_by') is distinct from (v_old ->> 'done_by')) then
      raise exception 'actor_mismatch' using errcode = 'P0001';
    end if;
  end if;

  if p_table = 'staff_tasks' then
    select to_jsonb(t) into v_old from public.staff_tasks t where t.id = p_id;$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%''money_tasks''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    v_anchor := pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (money_tasks)', i;
    end if;
    v_new := replace(v_new, v_anchor, pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
