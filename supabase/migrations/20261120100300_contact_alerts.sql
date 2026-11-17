-- Slice 009 / T017: contact_alerts (DM 2, SC 2). Written through merge_row only.
create table public.contact_alerts (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null,
  kind               text not null check (kind in ('allergy', 'chronic', 'medication', 'pregnancy', 'other')),
  text               text not null check (char_length(btrim(text)) between 1 and 200),
  recorded_at        date not null,
  recheck_on         date,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint contact_alerts_pregnancy_check check ((kind = 'pregnancy') = (recheck_on is not null)),
  constraint contact_alerts_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id)
);

create index contact_alerts_contact_idx on public.contact_alerts (contact_id, org_id);
create index contact_alerts_org_idx on public.contact_alerts (org_id);
create index contact_alerts_created_by_idx on public.contact_alerts (created_by);
create index contact_alerts_updated_by_idx on public.contact_alerts (updated_by);
create index contact_alerts_device_idx on public.contact_alerts (device_id);

create trigger contact_alerts_stamp before insert or update on public.contact_alerts
  for each row execute function public.stamp_server_received_at();

alter table public.contact_alerts enable row level security;
create policy contact_alerts_select on public.contact_alerts
  for select to authenticated
  using (org_id in (select public.my_org_ids())
    and public.has_permission(org_id, 'patients.alerts.view'));

-- Keeps contacts.alert_kinds = sorted distinct kinds of live alerts. Server-maintained.
create or replace function public._contact_alert_kinds_sync()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_id uuid;
begin
  foreach v_id in array array(select distinct x from unnest(array[
      case when tg_op in ('UPDATE', 'DELETE') then old.contact_id end,
      case when tg_op in ('INSERT', 'UPDATE') then new.contact_id end]) x where x is not null)
  loop
    update public.contacts c
       set alert_kinds = (
         select array_agg(k order by k) from (
           select distinct a.kind k from public.contact_alerts a
           where a.contact_id = v_id and a.deleted_at is null) s)
     where c.id = v_id
       and c.alert_kinds is distinct from (
         select array_agg(k order by k) from (
           select distinct a.kind k from public.contact_alerts a
           where a.contact_id = v_id and a.deleted_at is null) s);
  end loop;
  return null;
end;
$fn$;

revoke all on function public._contact_alert_kinds_sync() from public, anon, authenticated;

create trigger contact_alerts_kinds_trg after insert or update or delete on public.contact_alerts
  for each row execute function public._contact_alert_kinds_sync();
