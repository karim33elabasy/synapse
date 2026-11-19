-- Guided steps engine (specs/013, G1): a step ticked by hand or skipped, shared by every PC.
--
-- `guide_marks`: one row per (flow, step, subject). The id is uuid v5 of
-- org || 'guide_mark|' || flow || '|' || step || '|' || subject_id, worked out on the PC, so two PCs
-- ticking the same step write one row. Steps whose done condition comes from the clinic's data (paid,
-- recorded, day opened) never write a mark. A soft delete (`deleted_at`) undoes a tick.
--
-- Written only through merge_row by an active member of the clinic whose branches include `branch_id`
-- (`guide_branch_scope` otherwise). Skipping a required step (`_guide_required_steps()`, the same
-- list as `assets/guide/flows.json`) is refused with `invalid_value`; it then shows in "Needs
-- attention". Live functions are patched at exact anchors; the migration stops when an anchor moved
-- and skips a patch that is already there.

create table if not exists public.guide_marks (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  flow               text not null check (flow ~ '^[a-z_]{2,40}$'),
  step               text not null check (step ~ '^[a-z_]{2,40}$'),
  subject_kind       text not null
                     check (subject_kind in ('ticket', 'appointment', 'visit', 'cash_day', 'absence',
                                             'member_day', 'practice')),
  subject_id         text not null check (char_length(subject_id) between 1 and 80),
  state              text not null check (state in ('done', 'skipped')),
  reason             text check (reason is null or char_length(reason) <= 200),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint guide_marks_id_org_key unique (id, org_id),
  constraint guide_marks_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id)
);

create index if not exists guide_marks_subject_idx on public.guide_marks (org_id, subject_id);
create index if not exists guide_marks_branch_fk_idx on public.guide_marks (branch_id, org_id);
create index if not exists guide_marks_created_by_idx on public.guide_marks (created_by);
create index if not exists guide_marks_updated_by_idx on public.guide_marks (updated_by);
create index if not exists guide_marks_device_idx on public.guide_marks (device_id);

drop trigger if exists guide_marks_stamp on public.guide_marks;
create trigger guide_marks_stamp before insert or update on public.guide_marks
  for each row execute function public.stamp_server_received_at();

alter table public.guide_marks enable row level security;
drop policy if exists guide_marks_select on public.guide_marks;
create policy guide_marks_select on public.guide_marks
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
-- No insert/update/delete policies: written only through merge_row.

do $do$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'powersync' and schemaname = 'public' and tablename = 'guide_marks') then
    alter publication powersync add table public.guide_marks;
  end if;
end
$do$;

-- The steps that can never be skipped (same list as assets/guide/flows.json, checked by pgTAP).
create or replace function public._guide_required_steps()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array[
    'patient_arrived.collect_fee', 'patient_left.collect_rest',
    'doctor_absent.decide_each', 'doctor_absent.call_each',
    'day_start.open_day', 'day_start.count_open',
    'day_end.count_close', 'day_end.close_day'
  ]::text[];
$$;

revoke all on function public._guide_required_steps() from public, anon, authenticated;

do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    -- 1. The columns a PC may write.
    array[$a$    when 'contacts' then array['needs_completion',$a$,
          $a$    when 'guide_marks' then array['branch_id', 'flow', 'step', 'subject_kind', 'subject_id', 'state',
      'reason', 'deleted_at', 'updated_at', 'device_id']
    when 'contacts' then array['needs_completion',$a$],
    -- 2. Any active member may tick a step (the branch is checked below).
    array[$a$    when p_table = 'approvals' then null$a$,
          $a$    when p_table = 'approvals' then null
    when p_table = 'guide_marks' then null$a$],
    -- 3. Branch scope and required steps.
    array[$a$  -- specs/012 R9: a non-cash method pays into an active, non-drawer account of the clinic.$a$,
          $a$  -- specs/013 G1: a tick stays within the member's branches; a required step is never skipped.
  if p_table = 'guide_marks' then
    execute 'select branch_id from public.guide_marks where id = $1' into v_branch using p_id;
    v_branch := coalesce(nullif(p_data ->> 'branch_id', '')::uuid, v_branch);
    if v_branch is null or not public._member_in_branch(v_org, v_member, v_branch) then
      raise exception 'guide_branch_scope' using errcode = 'P0001';
    end if;
    v_branch := null;
    if p_data ->> 'state' = 'skipped'
       and coalesce(p_data ->> 'flow', (select g.flow from public.guide_marks g where g.id = p_id)) || '.' ||
           coalesce(p_data ->> 'step', (select g.step from public.guide_marks g where g.id = p_id))
           = any (public._guide_required_steps()) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  -- specs/012 R9: a non-cash method pays into an active, non-drawer account of the clinic.$a$]
  ];
  i int;
begin
  if v_def like '%''guide_marks''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (guide_marks)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
