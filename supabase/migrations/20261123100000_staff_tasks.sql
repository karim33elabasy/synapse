-- Staff tasks and reminder calls (beta feedback, 2026-11-18).
--  * task_routines: a repeating task (every day, or on chosen weekdays), with or without a time.
--  * staff_tasks: a one-off task, or one day's occurrence of a routine once someone marked it.
--    An occurrence's id is computed on the PC (uuid v5 of org || routine || date), so two PCs that
--    mark the same day's routine write the same row (field-level last write wins in merge_row).
--  * reminder_calls: one row per call attempt for a booking reminder (outcome, who, when, note).
-- All three are written through merge_row (rules in 20261123100200) and synced to every PC.
-- Assignment: assign_to 'member' (one person), 'role' (everyone with that role, e.g. all
-- receptionists) or 'branch' (everyone at the branch). branch_id (optional) narrows any of them.

create table public.task_routines (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  title              text not null check (char_length(btrim(title)) between 1 and 120),
  note               text check (note is null or char_length(note) <= 500),
  assign_to          text not null default 'role' check (assign_to in ('member', 'role', 'branch')),
  assignee_member_id uuid,
  assignee_role_id   uuid,
  weekdays           jsonb not null default '[]'::jsonb
                       check (jsonb_typeof(weekdays) = 'array' and jsonb_array_length(weekdays) <= 7),
  due_min            smallint check (due_min is null or due_min between 0 and 1439),
  urgent             boolean not null default false,
  is_active          boolean not null default true,
  starts_on          date,
  ends_on            date,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint task_routines_id_org_key unique (id, org_id),
  constraint task_routines_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint task_routines_member_fk foreign key (assignee_member_id, org_id) references public.members (id, org_id),
  constraint task_routines_role_fk foreign key (assignee_role_id, org_id) references public.roles (id, org_id)
);

create index task_routines_org_idx on public.task_routines (org_id);
create index task_routines_branch_fk_idx on public.task_routines (branch_id, org_id);
create index task_routines_member_fk_idx on public.task_routines (assignee_member_id, org_id);
create index task_routines_role_fk_idx on public.task_routines (assignee_role_id, org_id);
create index task_routines_created_by_idx on public.task_routines (created_by);
create index task_routines_updated_by_idx on public.task_routines (updated_by);
create index task_routines_device_idx on public.task_routines (device_id);

create trigger task_routines_stamp before insert or update on public.task_routines
  for each row execute function public.stamp_server_received_at();

alter table public.task_routines enable row level security;
create policy task_routines_select on public.task_routines
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create table public.staff_tasks (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  routine_id         uuid,
  title              text not null check (char_length(btrim(title)) between 1 and 120),
  note               text check (note is null or char_length(note) <= 500),
  assign_to          text not null default 'role' check (assign_to in ('member', 'role', 'branch')),
  assignee_member_id uuid,
  assignee_role_id   uuid,
  due_date           date not null,
  due_min            smallint check (due_min is null or due_min between 0 and 1439),
  urgent             boolean not null default false,
  status             text not null default 'open' check (status in ('open', 'done', 'problem', 'cancelled')),
  done_by            uuid,
  done_at            timestamptz,
  problem_note       text check (problem_note is null or char_length(problem_note) <= 500),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint staff_tasks_id_org_key unique (id, org_id),
  constraint staff_tasks_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint staff_tasks_routine_fk foreign key (routine_id, org_id) references public.task_routines (id, org_id),
  constraint staff_tasks_member_fk foreign key (assignee_member_id, org_id) references public.members (id, org_id),
  constraint staff_tasks_role_fk foreign key (assignee_role_id, org_id) references public.roles (id, org_id),
  constraint staff_tasks_done_by_fk foreign key (done_by, org_id) references public.members (id, org_id)
);

create index staff_tasks_org_date_idx on public.staff_tasks (org_id, due_date);
create index staff_tasks_branch_fk_idx on public.staff_tasks (branch_id, org_id);
create index staff_tasks_routine_fk_idx on public.staff_tasks (routine_id, org_id);
create index staff_tasks_member_fk_idx on public.staff_tasks (assignee_member_id, org_id);
create index staff_tasks_role_fk_idx on public.staff_tasks (assignee_role_id, org_id);
create index staff_tasks_done_by_fk_idx on public.staff_tasks (done_by, org_id);
create index staff_tasks_created_by_idx on public.staff_tasks (created_by);
create index staff_tasks_updated_by_idx on public.staff_tasks (updated_by);
create index staff_tasks_device_idx on public.staff_tasks (device_id);

create trigger staff_tasks_stamp before insert or update on public.staff_tasks
  for each row execute function public.stamp_server_received_at();

alter table public.staff_tasks enable row level security;
create policy staff_tasks_select on public.staff_tasks
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create table public.reminder_calls (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  appointment_id     uuid not null,
  contact_id         uuid,
  rule_key           text not null check (rule_key ~ '^(before|after)_[0-9]{1,3}_(minutes|hours|days)$'),
  outcome            text not null check (outcome in ('reached', 'no_answer', 'changed', 'cancelled')),
  note               text check (note is null or char_length(note) <= 500),
  called_by          uuid,
  called_at          timestamptz not null default now(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint reminder_calls_id_org_key unique (id, org_id),
  constraint reminder_calls_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint reminder_calls_appointment_fk foreign key (appointment_id, org_id) references public.appointments (id, org_id),
  constraint reminder_calls_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint reminder_calls_called_by_fk foreign key (called_by, org_id) references public.members (id, org_id)
);

create index reminder_calls_appointment_idx on public.reminder_calls (appointment_id, org_id);
create index reminder_calls_branch_fk_idx on public.reminder_calls (branch_id, org_id);
create index reminder_calls_contact_fk_idx on public.reminder_calls (contact_id, org_id);
create index reminder_calls_called_by_fk_idx on public.reminder_calls (called_by, org_id);
create index reminder_calls_created_by_idx on public.reminder_calls (created_by);
create index reminder_calls_updated_by_idx on public.reminder_calls (updated_by);
create index reminder_calls_device_idx on public.reminder_calls (device_id);

create trigger reminder_calls_stamp before insert or update on public.reminder_calls
  for each row execute function public.stamp_server_received_at();

alter table public.reminder_calls enable row level security;
create policy reminder_calls_select on public.reminder_calls
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- Whether a task (or routine) is assigned to this member: to them, to their role, or to everyone.
create or replace function public._task_is_mine(
  p_member uuid, p_assign_to text, p_assignee_member uuid, p_assignee_role uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case p_assign_to
    when 'member' then p_assignee_member = p_member
    when 'role' then exists (select 1 from public.members m where m.id = p_member and m.role_id = p_assignee_role)
    when 'branch' then true
    else false end
$$;

revoke all on function public._task_is_mine(uuid, text, uuid, uuid) from public, anon, authenticated;

alter publication powersync add table public.task_routines, public.staff_tasks, public.reminder_calls;
