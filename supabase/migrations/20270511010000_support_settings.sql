-- Support and contact details of the Synapse team, managed centrally in the admin console and shown in every
-- clinic's app (Settings › Help and support; the licence renewal contact takes its phone, WhatsApp and hours from
-- here when they are set, and falls back to `licence_contact` otherwise).
--
-- 1. platform_settings key `support_contact` (no new table). Shape, every part optional:
--      {"phones":   [{"label": "Sales", "number": "+201…"}],      up to 5; E.164, or a 5-digit Egyptian hotline
--       "whatsapp": [{"label": "Support", "number": "+201…"}],    up to 5; E.164
--       "emails":   [{"label": "Support", "address": "a@b.com"}], up to 5
--       "availability_en": "…", "availability_ar": "…",          up to 300 characters each
--       "message_en": "…", "message_ar": "…",                    up to 500 characters each
--       "social": {"facebook"|"instagram"|"tiktok"|"youtube"|"linkedin"|"x"|"website": "https://…"}}
--    Phone rules: +20 is a mobile (+2010/11/12/15 and 8 digits) or a landline (+20 and 8–9 digits starting 2–9);
--    +966 8–9 digits or 800 and 7 digits; +971 8–9 digits; +965/+974/+973/+968 8 digits; other codes plain E.164.
--    WhatsApp numbers follow the same rules, except +20 must be a mobile and no hotline.
--    Social links are https only, and each network's link must be on that network's own host.
-- 2. Readable by every signed-in member (a second select policy; the licence_contact one is unchanged), synced to
--    the app by the `platform` stream (powersync/sync-config.yaml). No write policy: written only by
--    platform_support_set, which checks the platform admin and writes platform_audit.
-- 3. platform_support_get / platform_support_set, called by the platform-admin Edge Function (`support_get`,
--    `support_set`) as the caller.
-- Seeds nothing: the owner fills the values in the console. Non-destructive (no drop, delete or truncate).

create policy platform_settings_read_support on public.platform_settings
  for select to authenticated
  using (key = 'support_contact');

-- A support phone (p_hotline: a 5-digit Egyptian hotline such as 19xxx is allowed too) or a WhatsApp number.
create or replace function public._support_number_ok(p_number text, p_whatsapp boolean)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_number is null then false
    when not p_whatsapp and p_number ~ '^1[0-9]{4}$' then true
    when p_number !~ '^\+[1-9][0-9]{7,14}$' then false
    when p_number like '+20%' then
      case when p_whatsapp then p_number ~ '^\+201[0125][0-9]{8}$'
           else p_number ~ '^\+20(1[0125][0-9]{8}|[2-9][0-9]{7,8})$' end
    when p_number like '+966%' then p_number ~ '^\+966([1-9][0-9]{7,8}|800[0-9]{7})$'
    when p_number like '+971%' then p_number ~ '^\+971[1-9][0-9]{7,8}$'
    when p_number ~ '^\+(965|974|973|968)' then p_number ~ '^\+(965|974|973|968)[1-9][0-9]{7}$'
    else true
  end;
$$;
revoke all on function public._support_number_ok(text, boolean) from public, anon, authenticated;

-- An https link on the network's own host (`website`: any host).
create or replace function public._support_link_ok(p_kind text, p_url text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_host text;
begin
  if p_url is null or char_length(p_url) > 300
     or p_url !~ '^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(:[0-9]{1,5})?([/?#][^[:space:]]*)?$' then
    return false;
  end if;
  v_host := lower(substring(p_url from '^https://([A-Za-z0-9.-]+)'));
  return case p_kind
    when 'facebook'  then v_host ~ '(^|\.)(facebook\.com|fb\.com)$'
    when 'instagram' then v_host ~ '(^|\.)instagram\.com$'
    when 'tiktok'    then v_host ~ '(^|\.)tiktok\.com$'
    when 'youtube'   then v_host ~ '(^|\.)(youtube\.com|youtu\.be)$'
    when 'linkedin'  then v_host ~ '(^|\.)linkedin\.com$'
    when 'x'         then v_host ~ '(^|\.)(x\.com|twitter\.com)$'
    when 'website'   then true
    else false
  end;
end;
$$;
revoke all on function public._support_link_ok(text, text) from public, anon, authenticated;

-- The stored value, every key present (empty when nothing is set).
create or replace function public._support_empty()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"phones":[],"whatsapp":[],"emails":[],"availability_en":"","availability_ar":"","message_en":"","message_ar":"","social":{}}'::jsonb;
$$;
revoke all on function public._support_empty() from public, anon, authenticated;

create or replace function public.platform_support_get()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return public._support_empty()
         || coalesce((select s.value from public.platform_settings s where s.key = 'support_contact'), '{}'::jsonb)
         || jsonb_build_object('updated_at',
              (select s.updated_at from public.platform_settings s where s.key = 'support_contact'));
end;
$$;
revoke all on function public.platform_support_get() from public, anon;
grant execute on function public.platform_support_get() to authenticated;

-- Checks and saves the whole support block; returns what was stored. Errors: not_allowed, invalid_value (detail
-- names the field, such as `phones.1.number`).
create or replace function public.platform_support_set(p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor  uuid := (select auth.uid());
  v_before jsonb;
  v_out    jsonb := public._support_empty();
  v_list   text;
  v_item   jsonb;
  v_i      integer;
  v_items  jsonb;
  v_field  text;
  v_text   text;
  v_kind   text;
  v_social jsonb := '{}'::jsonb;
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_value is null or jsonb_typeof(p_value) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'value';
  end if;
  if exists (select 1 from jsonb_object_keys(p_value) k
              where k not in ('phones', 'whatsapp', 'emails', 'availability_en', 'availability_ar',
                              'message_en', 'message_ar', 'social')) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'key';
  end if;

  -- Phones, WhatsApp numbers and emails: lists of {label, number|address}.
  foreach v_list in array array['phones', 'whatsapp', 'emails'] loop
    v_items := coalesce(p_value -> v_list, '[]'::jsonb);
    if jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items) > 5 then
      raise exception 'invalid_value' using errcode = 'P0001', detail = v_list;
    end if;
    v_field := case v_list when 'emails' then 'address' else 'number' end;
    for v_i in 0 .. jsonb_array_length(v_items) - 1 loop
      v_item := v_items -> v_i;
      if jsonb_typeof(v_item) <> 'object'
         or exists (select 1 from jsonb_object_keys(v_item) k where k not in ('label', v_field))
         or jsonb_typeof(coalesce(v_item -> 'label', '""'::jsonb)) <> 'string'
         or char_length(coalesce(v_item ->> 'label', '')) > 60
         or jsonb_typeof(v_item -> v_field) is distinct from 'string' then
        raise exception 'invalid_value' using errcode = 'P0001', detail = v_list || '.' || (v_i + 1);
      end if;
      v_text := btrim(v_item ->> v_field);
      if (v_list = 'emails' and (char_length(v_text) > 254
            or v_text !~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$'))
         or (v_list <> 'emails' and not public._support_number_ok(v_text, v_list = 'whatsapp')) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = v_list || '.' || (v_i + 1) || '.' || v_field;
      end if;
      v_out := jsonb_set(v_out, array[v_list], (v_out -> v_list)
               || jsonb_build_array(jsonb_build_object('label', btrim(coalesce(v_item ->> 'label', '')), v_field, v_text)));
    end loop;
  end loop;

  -- The texts.
  foreach v_field in array array['availability_en', 'availability_ar', 'message_en', 'message_ar'] loop
    if p_value ? v_field then
      if jsonb_typeof(p_value -> v_field) <> 'string'
         or char_length(p_value ->> v_field) > (case when v_field like 'message%' then 500 else 300 end) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = v_field;
      end if;
      v_out := jsonb_set(v_out, array[v_field], to_jsonb(btrim(p_value ->> v_field)));
    end if;
  end loop;

  -- Social links: any subset of the known networks; an empty text leaves the network out.
  if p_value ? 'social' then
    if jsonb_typeof(p_value -> 'social') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'social';
    end if;
    for v_kind, v_item in select * from jsonb_each(p_value -> 'social') loop
      if v_kind not in ('facebook', 'instagram', 'tiktok', 'youtube', 'linkedin', 'x', 'website')
         or jsonb_typeof(v_item) <> 'string' then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'social.' || v_kind;
      end if;
      v_text := btrim(v_item #>> '{}');
      if v_text = '' then
        continue;
      end if;
      if not public._support_link_ok(v_kind, v_text) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'social.' || v_kind;
      end if;
      v_social := v_social || jsonb_build_object(v_kind, v_text);
    end loop;
    v_out := jsonb_set(v_out, '{social}', v_social);
  end if;

  select s.value into v_before from public.platform_settings s where s.key = 'support_contact';
  insert into public.platform_settings (key, value, updated_at)
  values ('support_contact', v_out, now())
  on conflict (key) do update set value = excluded.value, updated_at = now();

  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'support_set', null, jsonb_build_object('before', v_before, 'after', v_out));
  return v_out;
end;
$$;
revoke all on function public.platform_support_set(jsonb) from public, anon;
grant execute on function public.platform_support_set(jsonb) to authenticated;
