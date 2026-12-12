-- specs/031 Treatment plans (dental first): a plan for one patient, made of steps grouped in stages (visits),
-- proposed by the doctor, then accepted or declined (with a reason) by the patient, then done step by step.
--  * treatment_plans: who, which doctor, title, status (proposed / accepted / declined / done / cancelled), the
--    decision (when, by whom, why declined).
--  * treatment_plan_items: one step: a service of the catalogue (or a few words), the tooth or teeth (FDI), the stage
--    it belongs to, the price estimated when it was planned, done / skipped, the visit that did it (the invoice is
--    reached through the visit: money stays with the billing tables), and the lab side of a step (sent, due,
--    received, try-in dates).
-- Written on the PC and sent through merge_row (visits.record), synced to every PC of the clinic.
-- Additive only: no DROP of any kind (create or replace trigger, policies made when missing).

create table if not exists public.treatment_plans (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  contact_id         uuid not null,
  doctor_id          uuid,
  title              text not null check (char_length(btrim(title)) between 1 and 120),
  notes              text check (notes is null or char_length(notes) <= 1000),
  status             text not null default 'proposed'
                       check (status in ('proposed', 'accepted', 'declined', 'done', 'cancelled')),
  proposed_at        timestamptz not null default now(),
  decided_at         timestamptz,
  decided_by         uuid,
  decline_reason     text check (decline_reason is null or decline_reason in (
                       'price', 'other_clinic', 'far_or_timing', 'fear', 'later', 'no_answer', 'not_interested',
                       'other')),
  decline_note       text check (decline_note is null or char_length(decline_note) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint treatment_plans_id_org_key unique (id, org_id),
  constraint treatment_plans_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint treatment_plans_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint treatment_plans_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint treatment_plans_decided_by_fk foreign key (decided_by, org_id) references public.members (id, org_id)
);

create index if not exists treatment_plans_contact_idx on public.treatment_plans (contact_id, org_id);
create index if not exists treatment_plans_org_status_idx on public.treatment_plans (org_id, status)
  where deleted_at is null;
create index if not exists treatment_plans_branch_fk_idx on public.treatment_plans (branch_id, org_id);
create index if not exists treatment_plans_doctor_fk_idx on public.treatment_plans (doctor_id, org_id);
create index if not exists treatment_plans_decided_by_fk_idx on public.treatment_plans (decided_by, org_id);
create index if not exists treatment_plans_created_by_idx on public.treatment_plans (created_by);
create index if not exists treatment_plans_updated_by_idx on public.treatment_plans (updated_by);
create index if not exists treatment_plans_device_idx on public.treatment_plans (device_id);

create or replace trigger treatment_plans_stamp before insert or update on public.treatment_plans
  for each row execute function public.stamp_server_received_at();

alter table public.treatment_plans enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'treatment_plans'
                 and policyname = 'treatment_plans_select') then
    create policy treatment_plans_select on public.treatment_plans
      for select to authenticated
      using (org_id in (select public.my_org_ids()));
  end if;
end $$;

create table if not exists public.treatment_plan_items (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  plan_id            uuid not null,
  item_id            uuid,
  label              text check (label is null or char_length(label) <= 120),
  site               text check (site is null or char_length(site) <= 120),
  stage              smallint not null default 1 check (stage between 1 and 60),
  sort               smallint not null default 0,
  qty                smallint not null default 1 check (qty between 1 and 99),
  price_minor        bigint not null default 0 check (price_minor >= 0),
  status             text not null default 'planned' check (status in ('planned', 'done', 'skipped')),
  done_at            timestamptz,
  visit_id           uuid,
  notes              text check (notes is null or char_length(notes) <= 300),
  lab_name           text check (lab_name is null or char_length(lab_name) <= 80),
  lab_sent_on        date,
  lab_due_on         date,
  lab_received_on    date,
  lab_try_in_on      date,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint treatment_plan_items_id_org_key unique (id, org_id),
  constraint treatment_plan_items_what_check
    check (item_id is not null or char_length(btrim(coalesce(label, ''))) >= 1),
  constraint treatment_plan_items_plan_fk foreign key (plan_id, org_id)
    references public.treatment_plans (id, org_id),
  constraint treatment_plan_items_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint treatment_plan_items_visit_fk foreign key (visit_id, org_id) references public.visits (id, org_id)
);

create index if not exists treatment_plan_items_plan_idx on public.treatment_plan_items (plan_id, org_id);
create index if not exists treatment_plan_items_item_fk_idx on public.treatment_plan_items (item_id, org_id);
create index if not exists treatment_plan_items_visit_fk_idx on public.treatment_plan_items (visit_id, org_id);
create index if not exists treatment_plan_items_org_idx on public.treatment_plan_items (org_id);
create index if not exists treatment_plan_items_created_by_idx on public.treatment_plan_items (created_by);
create index if not exists treatment_plan_items_updated_by_idx on public.treatment_plan_items (updated_by);
create index if not exists treatment_plan_items_device_idx on public.treatment_plan_items (device_id);

create or replace trigger treatment_plan_items_stamp before insert or update on public.treatment_plan_items
  for each row execute function public.stamp_server_received_at();

alter table public.treatment_plan_items enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'treatment_plan_items'
                 and policyname = 'treatment_plan_items_select') then
    create policy treatment_plan_items_select on public.treatment_plan_items
      for select to authenticated
      using (org_id in (select public.my_org_ids()));
  end if;
end $$;

-- merge_row learns the two tables (exact-anchor rewrite of the live function; skipped when already applied).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$,
          $a$    when 'treatment_plans' then array['branch_id', 'contact_id', 'doctor_id', 'title', 'notes', 'status',
      'proposed_at', 'decided_at', 'decided_by', 'decline_reason', 'decline_note', 'deleted_at', 'updated_at',
      'device_id']
    when 'treatment_plan_items' then array['plan_id', 'item_id', 'label', 'site', 'stage', 'sort', 'qty',
      'price_minor', 'status', 'done_at', 'visit_id', 'notes', 'lab_name', 'lab_sent_on', 'lab_due_on',
      'lab_received_on', 'lab_try_in_on', 'deleted_at', 'updated_at', 'device_id']
    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$],
    array[$a$    when p_table = 'contacts' then 'patients.edit'$a$,
          $a$    when p_table in ('treatment_plans', 'treatment_plan_items') then 'visits.record'
    when p_table = 'contacts' then 'patients.edit'$a$]
  ];
  i int;
begin
  if v_def like '%treatment_plan_items%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- The person's stage: "in treatment" is an accepted plan with a step still to do (or an open journey at "plan").
create or replace function public._person_in_treatment(p_org uuid, p_ids uuid[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.treatment_plans p
                  where p.org_id = p_org and p.contact_id = any (p_ids) and p.deleted_at is null
                    and p.status = 'accepted'
                    and exists (select 1 from public.treatment_plan_items i
                                 where i.plan_id = p.id and i.deleted_at is null and i.status = 'planned'))
      or exists (select 1 from public.opportunities o
                  where o.org_id = p_org and o.contact_id = any (p_ids) and o.deleted_at is null and o.stage = 'plan')
$$;
revoke all on function public._person_in_treatment(uuid, uuid[]) from public, anon, authenticated;

create or replace function public._plan_stage_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'treatment_plans' then
    perform public.person_stage_refresh(new.contact_id);
  else
    perform public.person_stage_refresh((select p.contact_id from public.treatment_plans p where p.id = new.plan_id));
  end if;
  return null;
end;
$$;
revoke all on function public._plan_stage_event() from public, anon, authenticated;

create or replace trigger treatment_plans_person_stage after insert or update of status, contact_id, deleted_at
  on public.treatment_plans for each row execute function public._plan_stage_event();
create or replace trigger treatment_plan_items_person_stage after insert or update of status, deleted_at
  on public.treatment_plan_items for each row execute function public._plan_stage_event();

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'powersync' and tablename = 'treatment_plans') then
    alter publication powersync add table public.treatment_plans, public.treatment_plan_items;
  end if;
end $$;
