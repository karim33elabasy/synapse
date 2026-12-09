-- Spec 030: a person the website (or WhatsApp, a call ...) made and a booking turned "active" is still the SAME person
-- when reception later registers them by phone. Core's fold (`_person_fold_leads`, spec 031) folds LEADS into the
-- registered patient; a booked website visitor is no longer a lead, so reception's registration made a second person.
-- This extra trigger (kept apart from core's function) folds such touch-made people (codes WEB- WA- FB- IG- AD- CM- TEL-
-- WI-) into the person the clinic registers, when exactly one registered person holds the phone and the names can be the
-- same. History follows the survivor (`_fold_contact`: ledger, audit, `lead_linked`).
create or replace function public._site_fold_web_people()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  l record;
  v_made text := '^(WEB|WA|FB|IG|AD|CM|TEL|WI)-';
begin
  if tg_op = 'UPDATE' and old.phone_e164 is not distinct from new.phone_e164
     and old.lifecycle is not distinct from new.lifecycle then
    return null;
  end if;
  if pg_trigger_depth() > 4 then return null; end if;
  if new.lifecycle in ('lead', 'merged', 'archived') or new.deleted_at is not null or new.merged_into_id is not null
     or coalesce(new.phone_e164, '') = '' or new.code ~ v_made then
    return null;
  end if;
  if (select count(*) from public.contacts x
       where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null
         and x.lifecycle not in ('lead', 'merged', 'archived') and x.code !~ v_made
         and (x.phone_e164 = new.phone_e164 or x.phone2 = new.phone_e164)) <> 1 then
    return null;
  end if;
  for l in select x.id from public.contacts x
            where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null and x.id <> new.id
              and x.lifecycle = 'active' and x.code ~ v_made and x.phone_e164 = new.phone_e164
              and public.person_same_name(x.full_name, new.full_name)
  loop
    perform public._fold_contact(new.org_id, new.id, l.id, null, 'auto_wa',
      'auto: a website person''s phone and name matched the registered patient', '[]'::jsonb, now(),
      public._uuid_v5('merge' || least(new.id, l.id)::text || greatest(new.id, l.id)::text));
  end loop;
  return null;
end;
$$;
revoke all on function public._site_fold_web_people() from public, anon, authenticated;

create or replace trigger contacts_site_fold_web
  after insert or update of lifecycle, phone_e164 on public.contacts
  for each row execute function public._site_fold_web_people();
