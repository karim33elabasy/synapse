-- specs/024 US6 (T044, FR-043–FR-045): the server half of the page's generic event, through 018's outcome queue and
-- sender (meta-ads), so 018 / 023's guards hold as built: the patient's "Share with Meta" (`contacts.ads_share`), do
-- not message, stop, the clinic's "Send outcomes" switch, the platform switch, blocked event names, test mode (Meta's
-- test code), sample mode (sample transport, never Meta), the 7-day limit.
--   * One outcome per site submission: kind `contact`, action_source `website`, event name = platform setting
--     `sites.meta_event` (`Contact`), event_id = the browser's `source.event_id` (the pixel's eventID, so Meta counts
--     it once) or a stable id from the submission.
--   * Payload (`_ads_event` website branch): event_source_url = the site's origin only (never a page path),
--     user_data = hashed phone, hashed person id, hashed country, fbc from the click id. No custom_data, no content,
--     no value, no page, service or doctor (FR-044). meta-ads' `cleanEvent` keeps only these keys and drops any event
--     holding a health word.
--   * Queued only when the clinic is connected in live or sample mode with a dataset and the person shares.
-- HOLDS DROP CONSTRAINT (ad_outcomes kind / action_source / reason checks): NOT applied by the agent; the owner applies
-- it. Until then pages send only the browser event (when a pixel is set) and nothing server-side.

alter table public.ad_outcomes drop constraint if exists ad_outcomes_kind_check;
alter table public.ad_outcomes add constraint ad_outcomes_kind_check
  check (kind in ('qualified', 'booked', 'arrived', 'paid', 'contact'));
alter table public.ad_outcomes drop constraint if exists ad_outcomes_action_source_check;
alter table public.ad_outcomes add constraint ad_outcomes_action_source_check
  check (action_source in ('business_messaging', 'physical_store', 'website')
         and (action_source = 'business_messaging'
              or (action_source = 'physical_store' and touch_id is null and kind in ('booked', 'paid'))
              or (action_source = 'website' and kind = 'contact')));

create or replace function public._site_outcome_queue()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.ad_settings;
  c public.contacts;
  v_name text := coalesce(nullif(public._site_settings() ->> 'meta_event', ''), 'Contact');
  v_event uuid;
begin
  begin
    if new.contact_id is null then
      return new;
    end if;
    select * into a from public.ad_settings x where x.org_id = new.org_id and x.deleted_at is null;
    if a.id is null or a.mode not in ('live', 'sample') or a.state <> 'connected' or a.dataset_id is null then
      return new;
    end if;
    select * into c from public.contacts x where x.id = new.contact_id;
    if c.id is null or not coalesce(c.ads_share, true) then
      return new;
    end if;
    if v_name !~ '^[A-Za-z]{2,40}$' then
      return new;
    end if;
    v_event := case when coalesce(new.source ->> 'event_id', '') ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    then (new.source ->> 'event_id')::uuid
                    else extensions.uuid_generate_v5(extensions.uuid_ns_url(), 'site_contact|' || new.id::text) end;
    insert into public.ad_outcomes (org_id, contact_id, touch_id, kind, source_key, source_id, event_id, event_name,
                                    event_time, state, action_source)
    values (new.org_id, new.contact_id, new.touch_id, 'contact', 'sub:' || new.id::text, new.id, v_event, v_name,
            new.created_at, 'waiting', 'website')
    on conflict (org_id, kind, source_key) do nothing;
  exception when others then
    -- A tracking error never stops a request (018's rule).
    null;
  end;
  return new;
end;
$$;
revoke all on function public._site_outcome_queue() from public, anon, authenticated;

drop trigger if exists site_submissions_outcome on public.site_submissions;
create trigger site_submissions_outcome after insert on public.site_submissions
  for each row execute function public._site_outcome_queue();

-- _ads_event: the 018 / 023 branches unchanged, plus `website`.
create or replace function public._ads_event(p_outcome uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $function$
  select case when o.action_source = 'website' then
    jsonb_strip_nulls(jsonb_build_object(
      'event_name', o.event_name,
      'event_time', floor(extract(epoch from o.event_time))::bigint,
      'event_id', o.event_id::text,
      'action_source', 'website',
      'event_source_url', (select 'https://' || x.subdomain || '.' || (public._site_settings() ->> 'root_domain') || '/'
                             from public.site_submissions ss join public.sites x on x.id = ss.site_id
                            where ss.id = o.source_id),
      'user_data', jsonb_build_object(
        'ph', case when public._ads_hash_phone(c.phone_e164) is not null
                   then jsonb_build_array(public._ads_hash_phone(c.phone_e164)) end,
        'external_id', jsonb_build_array(encode(extensions.digest(o.contact_id::text, 'sha256'), 'hex')),
        'country', case when lower(btrim(coalesce(org.settings ->> 'country', ''))) ~ '^[a-z]{2}$'
                        then jsonb_build_array(encode(extensions.digest(lower(btrim(org.settings ->> 'country')),
                                                                        'sha256'), 'hex')) end,
        'fbc', (select case when coalesce(ss.source ->> 'fbclid', '') ~ '^[\x21-\x7e]{1,300}$'
                            then 'fb.1.' || floor(extract(epoch from ss.created_at) * 1000)::bigint::text || '.'
                                 || (ss.source ->> 'fbclid') end
                  from public.site_submissions ss where ss.id = o.source_id))))
  when o.action_source = 'physical_store' then
    jsonb_strip_nulls(jsonb_build_object(
      'event_name', o.event_name,
      'event_time', floor(extract(epoch from o.event_time))::bigint,
      'event_id', o.event_id::text,
      'action_source', 'physical_store',
      'user_data', jsonb_build_object(
        'ph', case when public._ads_hash_phone(c.phone_e164) is not null
                   then jsonb_build_array(public._ads_hash_phone(c.phone_e164)) end,
        'external_id', jsonb_build_array(encode(extensions.digest(o.contact_id::text, 'sha256'), 'hex')),
        'country', case when lower(btrim(coalesce(org.settings ->> 'country', ''))) ~ '^[a-z]{2}$'
                        then jsonb_build_array(encode(extensions.digest(lower(btrim(org.settings ->> 'country')),
                                                                        'sha256'), 'hex')) end),
      'custom_data', case when o.kind = 'paid' then jsonb_build_object(
        'currency', o.currency,
        'value', round(o.value_minor::numeric / power(10::numeric, public._ads_currency_exponent(o.currency)),
                       public._ads_currency_exponent(o.currency))) end))
  else
    jsonb_strip_nulls(jsonb_build_object(
      'event_name', o.event_name,
      'event_time', floor(extract(epoch from o.event_time))::bigint,
      'event_id', o.event_id::text,
      'action_source', 'business_messaging',
      'messaging_channel', 'whatsapp',
      'user_data', jsonb_build_object(
        'whatsapp_business_account_id', coalesce(
          (select cc.business_id from public.channel_connections cc
            where cc.org_id = o.org_id and cc.channel = 'whatsapp' and cc.deleted_at is null and cc.business_id is not null
            order by cc.created_at limit 1),
          case when s.mode = 'sample' then '000000000000008' end),
        'ctwa_clid', nullif(t.click_id, ''),
        'page_id', s.page_id,
        'ph', case when public._ads_hash_phone(c.phone_e164) is not null
                   then jsonb_build_array(public._ads_hash_phone(c.phone_e164)) end),
      'custom_data', case when o.kind = 'paid' then jsonb_build_object(
        'currency', o.currency,
        'value', round(o.value_minor::numeric / power(10::numeric, public._ads_currency_exponent(o.currency)),
                       public._ads_currency_exponent(o.currency))) end))
  end
    from public.ad_outcomes o
    join public.ad_settings s on s.org_id = o.org_id
    join public.organizations org on org.id = o.org_id
    left join public.contacts c on c.id = o.contact_id
    left join public.ad_touches t on t.id = o.touch_id
   where o.id = p_outcome
$function$;
