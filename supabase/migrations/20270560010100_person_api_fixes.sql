-- specs/031 Person API, two corrections found by its own test.
--  1. The lead fold trigger fires on "update of lifecycle" even when the value did not change, and the shared
--     fold names lifecycle in its SET: only a real change is looked at now (the fold was calling itself).
--  2. person_touch: a profile name from a messaging channel (WhatsApp, Messenger, Instagram, a comment) is a
--     nickname, not evidence of a different person, so it is not used to tell people on one phone apart; and a
--     WhatsApp platform id that is a phone number counts as the phone when none was given.
create or replace function public._person_fold_leads()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  l record;
begin
  -- "update of" fires when the column is merely named in SET: only a real change (or a new row) is looked at,
  -- which also keeps the fold from calling itself.
  if tg_op = 'UPDATE' and old.phone_e164 is not distinct from new.phone_e164
     and old.lifecycle is not distinct from new.lifecycle then
    return null;
  end if;
  if pg_trigger_depth() > 4 then return null; end if;
  if new.lifecycle in ('lead', 'merged', 'archived') or new.deleted_at is not null or new.merged_into_id is not null
     or coalesce(new.phone_e164, '') = '' then
    return null;
  end if;
  if (select count(*) from public.contacts x
       where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null
         and x.lifecycle not in ('lead', 'merged', 'archived')
         and (x.phone_e164 = new.phone_e164 or x.phone2 = new.phone_e164)) <> 1 then
    return null;
  end if;
  for l in select x.id from public.contacts x
            where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null and x.id <> new.id
              and x.lifecycle = 'lead' and x.phone_e164 = new.phone_e164
              and public.person_same_name(x.full_name, new.full_name)
  loop
    perform public._fold_contact(new.org_id, new.id, l.id, null, 'auto_wa',
      'auto: the lead''s phone and name matched a patient', '[]'::jsonb, now(),
      public._uuid_v5('merge' || least(new.id, l.id)::text || greatest(new.id, l.id)::text));
  end loop;
  return null;
end;
$$;
revoke all on function public._person_fold_leads() from public, anon, authenticated;

do $mig$
declare
  v_def text := pg_get_functiondef('public.person_touch(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$  if v_email is not null and (v_email !~ '^[^@\s]+@[^@\s]+$' or char_length(v_email) > 254) then$a$,
          $a$  if v_phone is null and v_ichannel = 'whatsapp' and coalesce(v_puid, '') ~ '^\+?[0-9]{8,15}$' then
    v_phone := public.phone_e164('+' || ltrim(v_puid, '+'), v_region);
  end if;
  if v_email is not null and (v_email !~ '^[^@\s]+@[^@\s]+$' or char_length(v_email) > 254) then$a$],
    array[$a$public.person_same_name(v_name, x.full_name)$a$,
          $a$public.person_same_name(case when v_channel in ('whatsapp', 'messenger', 'instagram', 'comment')
                                                      then null else v_name end, x.full_name)$a$]
  ];
  i int;
begin
  if v_def like '%ltrim(v_puid%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'person_touch anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.person_touch(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.person_touch(uuid, jsonb) to service_role;
