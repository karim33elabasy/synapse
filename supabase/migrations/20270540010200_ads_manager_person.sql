-- specs/029 Ads Manager: ONE CRM. A lead and a patient are the same person (public.contacts + lifecycle), in any
-- order of events; ad_leads is only the dedup log of Meta's lead ids, never a second person table. Every person Ads
-- creates or finds goes through _ads_person, the single switch point: when the core Person API (specs/031,
-- migrations 2027056*) lands, only the body of _ads_person changes to call it. Attribution (lead -> booking ->
-- attended -> collected) hangs off the person id through ad_touches / contacts.first_touch_id, as before.
-- Additive: no DROP, DELETE or TRUNCATE. Safe to run again.
create or replace function public._ads_person(p_org uuid, p_name text, p_phone text, p_source jsonb default '{}'::jsonb)
returns table (contact_id uuid, is_new boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contact uuid;
begin
  -- An existing person with this phone (a patient before a lead), else a new lead.
  select c.id into v_contact from public.contacts c
   where c.org_id = p_org and c.phone_e164 = p_phone and c.deleted_at is null and c.merged_into_id is null
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if v_contact is not null then
    return query select v_contact, false;
    return;
  end if;
  v_contact := public._grow_new_lead(p_org, p_name, p_phone, coalesce(nullif(p_source ->> 'channel', ''), 'form'));
  return query select v_contact, true;
end;
$$;
revoke all on function public._ads_person(uuid, text, text, jsonb) from public, anon, authenticated;

create or replace function public.ads_lead_ingest(p_org uuid, p_lead jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_leadgen text := p_lead ->> 'leadgen_id';
  v_form text := case when coalesce(p_lead ->> 'form_id', '') ~ '^[0-9]{1,40}$' then p_lead ->> 'form_id' end;
  v_form_name text := left(nullif(btrim(coalesce(p_lead ->> 'form_name', '')), ''), 200);
  v_ad text := case when coalesce(p_lead ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then p_lead ->> 'ad_id' end;
  v_name text := left(regexp_replace(btrim(coalesce(p_lead ->> 'name', '')), '[<>\s]+', ' ', 'g'), 80);
  v_phone text;
  v_note text := left(nullif(btrim(coalesce(p_lead ->> 'note', '')), ''), 500);
  v_at timestamptz;
  v_contact uuid;
  v_new boolean := false;
  v_touch uuid := gen_random_uuid();
  v_task uuid := gen_random_uuid();
  v_row uuid;
begin
  if jsonb_typeof(p_lead) is distinct from 'object' or coalesce(v_leadgen, '') !~ '^[0-9]{1,40}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.ad_settings s where s.org_id = p_org and s.deleted_at is null) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  begin
    v_at := (p_lead ->> 'created_time')::timestamptz;
  exception when others then
    v_at := null;
  end;
  v_at := least(coalesce(v_at, now()), now());
  v_phone := case when char_length(coalesce(p_lead ->> 'phone', '')) <= 30 then public._grow_phone(p_lead ->> 'phone') end;

  insert into public.ad_leads (org_id, leadgen_id, form_id, form_name, ad_id, lead_created_at, state)
  values (p_org, v_leadgen, v_form, v_form_name, v_ad, v_at, case when v_phone is null then 'no_phone' else 'made' end)
  on conflict (org_id, leadgen_id) do nothing
  returning id into v_row;
  if v_row is null then
    return jsonb_build_object('ok', true, 'result', 'seen');
  end if;
  if v_phone is null then
    return jsonb_build_object('ok', true, 'result', 'no_phone');
  end if;
  if char_length(v_name) < 2 then
    v_name := v_phone;
  end if;

  -- The one person of the CRM (a lead and a patient are the same person): see _ads_person.
  select p.contact_id, p.is_new into v_contact, v_new
    from public._ads_person(p_org, v_name, v_phone,
           jsonb_strip_nulls(jsonb_build_object('channel', 'form', 'source', 'meta_lead_form', 'ad_id', v_ad,
                                                'form_id', v_form, 'leadgen_id', v_leadgen))) p;

  insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, headline, source_type, touched_at)
  values (v_touch, p_org, v_contact, 'form', v_ad, left(coalesce(v_form_name, 'Meta lead form'), 300),
          case when v_ad is not null then 'ad' else 'page' end, v_at);
  update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
  update public.opportunities set touch_id = v_touch
   where contact_id = v_contact and org_id = p_org and touch_id is null and stage = 'lead';

  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), p_org, v_contact, 'form_filled', now(),
          jsonb_strip_nulls(jsonb_build_object('source', 'meta_lead_form', 'leadgen_id', v_leadgen, 'form_id', v_form,
                                               'touch_id', v_touch, 'ad_id', v_ad)), 'system');

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (v_task, p_org, v_contact, 'web_request', 'Lead from an ad form',
          U&'\0637\0644\0628 \0645\0646 \0646\0645\0648\0630\062C \0625\0639\0644\0627\0646', v_note, now(), 'open',
          jsonb_strip_nulls(jsonb_build_object('source', 'meta_lead_form', 'leadgen_id', v_leadgen, 'name', v_name,
                                               'phone', v_phone, 'form', v_form_name, 'ad_id', v_ad)));

  update public.ad_leads set contact_id = v_contact, touch_id = v_touch, task_id = v_task, is_new_lead = v_new
   where id = v_row;
  return jsonb_build_object('ok', true, 'result', 'made', 'new_lead', v_new);
end;
$$;
revoke all on function public.ads_lead_ingest(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.ads_lead_ingest(uuid, jsonb) to service_role;
