-- Growth engine part 3 (specs/018, M10): the owner's choices of 2026-11-25 (spec.md "Owner questions" 2 and 8).
--   A. "Send everything normally in Egypt and the Gulf": no Gulf default-off. Every clinic sends outcomes by default;
--      the owner can still switch it off by hand (the switch and its merge_row route stay).
--        * ad_settings: send_outcomes = true where it is false and no person ever touched it (send_outcomes_at null).
--        * _ads_country_follow(): does nothing any more (`return new;`); the trigger stays, no drop.
--        * create_clinic: the (ads) insert seeds send_outcomes = true (patch at the live text).
--        * _ads_clinic_guard (used by _ads_outcome_make at queue time and ads_claim_outcomes at send time): the
--          `gulf_off` reason is no longer produced; a switch that is off is always `sending_off`. The `gulf_off`
--          value stays allowed by the ad_outcomes check so the rows already written keep their reason.
--   B. Meta names more suitable for a clinic, from Meta's fixed business-messaging list (research R12):
--      qualified → QualifiedLead, booked → OrderCreated, arrived → OrderDelivered (now sent), paid → Purchase (value
--      and currency, unchanged). Refunds are still never sent.
--        * platform_settings.ads_event_map set to the new map (outcomes queued from now on use it).
--        * ads_set_event_map: every name of Meta's list is accepted for qualified, booked and arrived (as before,
--          OrderCreated and OrderDelivered included) except Purchase; paid takes only Purchase (or "not sent").
-- Patches are made at exact anchors of the live definitions, raise unless each anchor is found exactly once, and are
-- skipped when the marker `(ads owner choices)` is already there. No drop, delete or truncate. Safe to run again.
-- Needs M1–M9.

-- A1. Clinics whose switch nobody ever touched send by default.
update public.ad_settings
   set send_outcomes = true, updated_at = now()
 where send_outcomes = false and send_outcomes_at is null;

-- A2. A change of country no longer changes the switch. The trigger organizations_ads_country stays.
create or replace function public._ads_country_follow()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- (ads owner choices) every clinic sends by default whatever its country (specs/018 decision 2, 2026-11-25).
  return new;
end;
$$;
revoke all on function public._ads_country_follow() from public, anon, authenticated;

-- A3. create_clinic seeds the switch on.
do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text,jsonb,uuid,text,text)'::regprocedure);
  v_anchor text := $a$  -- (ads) the ad settings row; Gulf clinics start with sending off (specs/018 decision 2).
  insert into public.ad_settings (id, org_id, send_outcomes)
  select public._uuid_v5(v_org::text || 'ad_settings'), v_org, not public._ads_gulf_country(o.settings ->> 'country')
$a$;
begin
  if v_def like '%(ads owner choices)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'create_clinic anchor not found exactly once (ads owner choices)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (ads) the ad settings row; (ads owner choices) every clinic starts with sending on (specs/018 decision 2).
  insert into public.ad_settings (id, org_id, send_outcomes)
  select public._uuid_v5(v_org::text || 'ad_settings'), v_org, true
$a$);
end;
$mig$;

-- A4. No `gulf_off` at queue time (_ads_outcome_make) or at send time (ads_claim_outcomes): both read this guard.
do $mig$
declare
  v_def text := pg_get_functiondef('public._ads_clinic_guard(uuid)'::regprocedure);
  v_anchor text := $a$    when not s.send_outcomes then
      case when s.send_outcomes_at is null and public._ads_gulf_country(o.settings ->> 'country') then 'gulf_off'
           else 'sending_off' end
$a$;
begin
  if v_def like '%(ads owner choices)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_ads_clinic_guard anchor not found exactly once (ads owner choices)';
  end if;
  execute replace(v_def, v_anchor, $a$    -- (ads owner choices) the switch off is the owner's choice, whatever the country.
    when not s.send_outcomes then 'sending_off'
$a$);
end;
$mig$;

-- B1. Paid takes only Purchase (or "not sent"); Purchase is for paid only (it carries the value).
do $mig$
declare
  v_def text := pg_get_functiondef('public.ads_set_event_map(jsonb)'::regprocedure);
  v_anchor text := $a$  insert into public.platform_settings (key, value, updated_at) values ('ads_event_map', p_map, now())
$a$;
begin
  if v_def like '%(ads owner choices)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'ads_set_event_map anchor not found exactly once (ads owner choices)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (ads owner choices) paid carries the amount: only Purchase (or not sent); Purchase is for paid only.
  if (jsonb_typeof(p_map -> 'paid') <> 'null' and p_map ->> 'paid' <> 'Purchase')
     or 'Purchase' in (p_map ->> 'qualified', p_map ->> 'booked', p_map ->> 'arrived') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
$a$ || v_anchor);
end;
$mig$;

-- B2. The new platform-wide names (outcomes queued from now on).
insert into public.platform_settings (key, value, updated_at)
values ('ads_event_map',
        '{"qualified": "QualifiedLead", "booked": "OrderCreated", "arrived": "OrderDelivered", "paid": "Purchase"}'::jsonb,
        now())
on conflict (key) do update set value = excluded.value, updated_at = now();
