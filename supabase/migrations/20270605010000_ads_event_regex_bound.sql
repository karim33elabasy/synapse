-- Fix: Postgres regular expressions allow at most 255 repetitions (RE_DUP_MAX). _ads_event, the builder of the
-- conversions-API payload, used {1,300} for the fbclid check (migration 20270323010300), so building any event
-- raised "invalid regular expression: invalid repetition count(s)" and no ads event could be sent. Bound is now 255
-- (fbclid values are far shorter). Body otherwise identical to the live function.
CREATE OR REPLACE FUNCTION public._ads_event(p_outcome uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
        'fbc', (select case when coalesce(ss.source ->> 'fbclid', '') ~ '^[\x21-\x7e]{1,255}$'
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
