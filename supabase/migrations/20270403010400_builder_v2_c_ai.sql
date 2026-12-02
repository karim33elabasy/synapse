-- Spec 025 Phase C (AI upgrade): `create or replace` of site_ai_begin (same signature). Non-destructive; no DELETE /
-- DROP / TRUNCATE.
--   * rewrite_section kinds `restyle` («غيّر ستايل السكشن ده») and `mobile` («اعمل نسخة للموبايل أحسن»): styles only,
--     counted in the clinic's AI allowance like any rewrite;
--   * the site's media paths for every draft_page kind (a whole page may use the picture the owner picked), plus
--     `media_info` {path: {w, h, alt}}: the picture's size and description go to the model, never its bytes.

create or replace function public.site_ai_begin(p_org uuid, p_action text, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  a public.ai_settings;
  q jsonb;
  v_id uuid;
  v_today_requests bigint;
begin
  if coalesce(p_action, '') not in ('draft_page', 'rewrite_section')
     or (p_action = 'draft_page' and coalesce(p_kind, '') not in ('home', 'page', 'landing', 'section'))
     or (p_action = 'rewrite_section' and coalesce(p_kind, '') not in ('improve', 'shorten', 'translate', 'restyle', 'mobile')) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into a from public.ai_settings x where x.id = 1;
  select coalesce(sum(u.requests), 0) into v_today_requests from public.ai_usage u where u.day = current_date;
  if a.id is null or a.key_secret_id is null or (a.paused_until is not null and a.paused_until > now())
     or v_today_requests >= coalesce(a.daily_requests, 0) then
    raise exception 'ai_off' using errcode = 'P0001';
  end if;
  q := public._site_ai_quota(p_org);
  if (q ->> 'day_used')::int >= (q ->> 'day_max')::int then
    raise exception 'quota_day' using errcode = 'P0001';
  end if;
  if (q ->> 'month_used')::int >= (q ->> 'month_max')::int then
    raise exception 'quota_month' using errcode = 'P0001';
  end if;
  insert into public.site_ai_usage (org_id, site_id, member_id, action, kind, model)
  values (p_org, s.id, public.my_member_id(p_org), p_action, p_kind, a.model)
  returning id into v_id;
  return jsonb_build_object(
    'usage_id', v_id,
    'model', a.model,
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'default_lang', s.default_lang,
                               'extra_langs', to_jsonb(s.extra_langs), 'theme', s.theme),
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l where l.code = s.default_lang or l.code = any (s.extra_langs)),
    'data', case when p_action = 'draft_page' then public._site_data(p_org) end,
    -- The site's own media (a picture the owner picked for the AI must be one of these).
    'media', case when p_action = 'draft_page' then (select coalesce(jsonb_agg('/media/' || i.file), '[]'::jsonb)
                                                       from public.site_images i where i.site_id = s.id and i.deleted_at is null) end,
    'media_info', case when p_action = 'draft_page' then (select coalesce(jsonb_object_agg('/media/' || i.file,
                                                            jsonb_build_object('w', i.width, 'h', i.height, 'alt', i.alt ->> s.default_lang)), '{}'::jsonb)
                                                            from public.site_images i where i.site_id = s.id and i.deleted_at is null) end,
    'quota', public._site_ai_quota(p_org));
end;
$$;
