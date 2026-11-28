-- Leads vs patients (specs/016 lifecycle): anyone who writes on any channel is a contact with lifecycle 'lead'
-- until the first booking, the first queue ticket or the first visit; then the server makes them a patient
-- ('active'), so every PC agrees. A merge where either side is a patient leaves a patient.
-- Non-destructive: replaced functions, new triggers (created only when missing), a one-time catch-up UPDATE.

create or replace function public._grow_lead_to_patient()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.contact_id is null then return null; end if;
  update public.contacts set lifecycle = 'active', updated_at = now()
   where id = public._contact_root(new.contact_id) and lifecycle = 'lead';
  update public.opportunities set stage = case when tg_table_name in ('queue_tickets', 'visits') then 'attended' else 'booked' end,
         stage_at = now()
  where contact_id = new.contact_id and stage = 'lead' and deleted_at is null;
  return null;
end;
$$;

do $$
begin
  if not exists (select 1 from pg_trigger where tgname = 'visits_grow_lead' and tgrelid = 'public.visits'::regclass) then
    create trigger visits_grow_lead after insert on public.visits
      for each row execute function public._grow_lead_to_patient();
  end if;
end $$;

-- A contact folded into another (merge or lead link): when the folded one was a patient, the survivor is too.
create or replace function public._grow_merge_keeps_patient()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.lifecycle = 'merged' and old.lifecycle in ('active', 'inactive', 'archived') and new.merged_into_id is not null then
    update public.contacts set lifecycle = 'active', updated_at = now()
     where id = public._contact_root(new.merged_into_id) and lifecycle = 'lead';
  end if;
  return null;
end;
$$;
revoke all on function public._grow_merge_keeps_patient() from public, anon, authenticated;

do $$
begin
  if not exists (select 1 from pg_trigger where tgname = 'contacts_merge_keeps_patient' and tgrelid = 'public.contacts'::regclass) then
    create trigger contacts_merge_keeps_patient after update of lifecycle on public.contacts
      for each row when (new.lifecycle = 'merged' and old.lifecycle is distinct from 'merged')
      execute function public._grow_merge_keeps_patient();
  end if;
end $$;

-- Catch-up: a lead that already has a booking, a ticket or a visit is a patient.
update public.contacts c set lifecycle = 'active', updated_at = now()
 where c.lifecycle = 'lead' and c.deleted_at is null
   and (exists (select 1 from public.appointments a where a.contact_id = c.id and a.deleted_at is null)
        or exists (select 1 from public.queue_tickets q where q.contact_id = c.id and q.deleted_at is null)
        or exists (select 1 from public.visits v where v.contact_id = c.id and v.deleted_at is null));
