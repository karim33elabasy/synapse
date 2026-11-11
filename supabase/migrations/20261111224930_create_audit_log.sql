-- Insert-only history of sensitive actions (data-model.md "audit_log").
-- PCs upload rows (discards); functions write the others. Never read by PCs in this slice.

create table public.audit_log (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null references public.organizations (id),
  actor_member_id    uuid references public.members (id),
  entity             text not null check (entity in ('members', 'devices', 'organizations', 'sync_issues')),
  entity_id          uuid,
  action             text not null check (action in (
    'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
    'device_registered', 'idle_lock_changed', 'sync_change_discarded')),
  reason             text,
  diff               jsonb not null default '{}'::jsonb,
  at                 timestamptz not null default now(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint audit_log_reason_check check (
    action not in ('member_disabled', 'sync_change_discarded')
    or char_length(btrim(coalesce(reason, ''))) > 0
  )
);

create index audit_log_org_idx on public.audit_log (org_id);

create trigger audit_log_stamp before insert or update on public.audit_log
  for each row execute function public.stamp_server_received_at();

create trigger audit_log_insert_only before update or delete on public.audit_log
  for each row execute function public.forbid_change();

alter table public.audit_log enable row level security;

-- No select policy: PCs never read it in this slice.
create policy audit_log_insert on public.audit_log
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and actor_member_id = public.my_member_id(org_id)
    and updated_by = public.my_member_id(org_id)
    and (action <> 'sync_change_discarded' or public.has_permission(org_id, 'sync.discard'))
  );
