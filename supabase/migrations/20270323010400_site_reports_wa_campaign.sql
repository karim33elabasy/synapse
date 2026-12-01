-- specs/024 US6 (T043, FR-026 phase 2): one WhatsApp code per page AND campaign. A visitor who arrives with a campaign
-- (utm_campaign, or a QR code's campaign) gets the WhatsApp button's code of that page and campaign from the edge
-- (`GET /_api/wa-code` → sites-public `wa_code` → `site_wa_code`, rows in `site_campaign_codes`); the first inbound message holding it gives the
-- person a WhatsApp touch for that page whose headline is the campaign (as a form touch's is), so the lead joins the
-- campaign. Unknown or old codes are ignored (FR-026). A campaign holding a health word gets the page's own code.
-- Non-destructive.

-- Kept apart from `site_page_codes` (one fixed code per page, unique per site and page).
create table if not exists public.site_campaign_codes (
  code text primary key check (code ~ '^SP-[A-Z0-9]{6}$'),
  org_id uuid not null references public.organizations (id),
  site_id uuid not null references public.sites (id),
  page_slug text not null check (page_slug = '' or page_slug ~ '^[a-z0-9-]{1,40}$'),
  campaign text not null check (campaign ~ '^[A-Za-z0-9._-]{1,60}$'),
  created_at timestamptz not null default now(),
  unique (site_id, page_slug, campaign)
);
create index if not exists site_campaign_codes_org_idx on public.site_campaign_codes (org_id);
alter table public.site_campaign_codes enable row level security;
create policy site_campaign_codes_select on public.site_campaign_codes for select to authenticated
  using (public.has_permission(org_id, 'sites.view'));
revoke all on public.site_campaign_codes from anon, authenticated;
grant select on public.site_campaign_codes to authenticated;

/** Worker (service role): the code of a live page for a campaign; the page's own code when the campaign is unusable. */
create or replace function public.site_wa_code(p_host text, p_page text, p_campaign text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_live(p_host);
  v_page text := coalesce(p_page, '');
  v_code text;
  v_page_code text;
  v_have text;
begin
  if s.id is null or v_page !~ '^(|[a-z0-9-]{1,40})$'
     or not exists (select 1 from public.site_versions v, jsonb_array_elements(v.pages) e
                     where v.site_id = s.id and v.number = s.live_version and e ->> 'slug' = v_page) then
    return null;
  end if;
  select c.code into v_page_code from public.site_page_codes c where c.site_id = s.id and c.page_slug = v_page;
  if coalesce(p_campaign, '') !~ '^[A-Za-z0-9._-]{1,60}$' or public._site_health_word(p_campaign) is not null then
    return jsonb_build_object('code', v_page_code);
  end if;
  select c.code into v_have from public.site_campaign_codes c
   where c.site_id = s.id and c.page_slug = v_page and c.campaign = p_campaign;
  if v_have is not null then
    return jsonb_build_object('code', v_have);
  end if;
  v_code := public._site_page_code(s.id, v_page || '|' || p_campaign);
  if (select count(*) from public.site_campaign_codes c where c.site_id = s.id) >= 500
     or exists (select 1 from public.site_page_codes c where c.code = v_code) then
    return jsonb_build_object('code', v_page_code);
  end if;
  insert into public.site_campaign_codes (code, org_id, site_id, page_slug, campaign)
  values (v_code, s.org_id, s.id, v_page, p_campaign)
  on conflict do nothing;
  select c.code into v_have from public.site_campaign_codes c
   where c.site_id = s.id and c.page_slug = v_page and c.campaign = p_campaign;
  return jsonb_build_object('code', coalesce(v_have, v_page_code));
end;
$$;
revoke all on function public.site_wa_code(text, text, text) from public, anon, authenticated;
grant execute on function public.site_wa_code(text, text, text) to service_role;

-- The messages trigger of 20270305100300 with the campaign as the touch's headline (else `page:<slug>` as before).
create or replace function public._site_messages_code_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_code text;
  pc record;
  cv public.conversations;
  v_touch uuid := gen_random_uuid();
  v_sub text;
begin
  if new.direction <> 'in' or new.body is null or new.body !~ 'SP-[A-Z0-9]{6}' then
    return null;
  end if;
  begin
    v_code := substring(new.body from 'SP-[A-Z0-9]{6}');
    select c.code, c.site_id, c.page_slug, null::text as campaign into pc
      from public.site_page_codes c where c.code = v_code and c.org_id = new.org_id
    union all
    select c.code, c.site_id, c.page_slug, c.campaign
      from public.site_campaign_codes c where c.code = v_code and c.org_id = new.org_id
    limit 1;
    select * into cv from public.conversations c where c.id = new.conversation_id;
    if pc.code is null or cv.contact_id is null
       or exists (select 1 from public.messages m where m.conversation_id = new.conversation_id
                  and m.direction = 'in' and m.id <> new.id and m.occurred_at <= new.occurred_at) then
      return null;
    end if;
    select s.subdomain into v_sub from public.sites s where s.id = pc.site_id;
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, headline, source_url, source_type,
                                   touched_at)
    values (v_touch, new.org_id, cv.contact_id, cv.identity_id, 'whatsapp',
            coalesce(pc.campaign, 'page:' || case when pc.page_slug = '' then 'home' else pc.page_slug end),
            'https://' || v_sub || '.' || (public._site_settings() ->> 'root_domain') || '/'
              || case when pc.page_slug = '' then '' else pc.page_slug || '/' end,
            'page', new.occurred_at);
    update public.contacts set first_touch_id = v_touch where id = cv.contact_id and first_touch_id is null;
    update public.conversations set first_touch_id = coalesce(first_touch_id, v_touch) where id = cv.id;
    update public.opportunities set touch_id = v_touch
     where contact_id = cv.contact_id and touch_id is null and stage = 'lead';
  exception when others then
    return null;
  end;
  return null;
end;
$function$;
