-- Review A item 15: patient merge end to end.
--
-- 1. ONE fold routine, `_fold_contact`, used by the three merge paths: `merge_contacts` (reception's
--    merge), `link_lead` (a lead linked to a patient) and `_wa_link_phone` (the automatic fold when a
--    WhatsApp number matches a patient). Every path now moves the same child rows, closes the merged
--    row, writes a `contact_merges` ledger row (`mode` = merge | lead_link | auto_wa), one
--    `audit_log` row (with the reason) and one timeline event. Before, the WhatsApp fold wrote none.
-- 2. `merge_contacts` requires a reason (3+ letters) and puts it in the audit row (Constitution V).
-- 3. `contact_ids_of(root)`: every id of a merged chain. The automation tags and conditions
--    (`_engine_computed_tag`, `engine_condition`, `_growth_suggestions`) count a merged twin's visits
--    and bookings, so a survivor is no longer tagged "no visit for 6 months" while its visits sit on
--    the merged id.
-- 4. Backfill: merged contacts with no ledger row get one (and an audit row).
--
-- Visits, appointments, tickets and money stay on their own ids (money is append-only); readers are
-- root-aware (the app uses ContactRoot.ids, the server contact_ids_of).
-- The live functions are patched in place (anchor found exactly once, skipped when the marker is
-- there), so later changes to them are kept. Safe to run again.

alter table public.contact_merges add column if not exists mode text not null default 'merge';
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'contact_merges_mode_check') then
    alter table public.contact_merges add constraint contact_merges_mode_check
      check (mode in ('merge', 'lead_link', 'auto_wa'));
  end if;
end $$;

create or replace function public.contact_ids_of(p_root uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  with recursive chain(id, hops) as (
    select p_root, 0
    union
    select c.id, chain.hops + 1 from public.contacts c
    join chain on c.merged_into_id = chain.id
    where chain.hops < 8
  )
  select id from chain;
$$;
revoke all on function public.contact_ids_of(uuid) from public, anon;
grant execute on function public.contact_ids_of(uuid) to authenticated;

-- The child rows of [p_merged] follow [p_survivor]; the merged row is closed; ledger, audit and event.
create or replace function public._fold_contact(
  p_org uuid,
  p_survivor uuid,
  p_merged uuid,
  p_actor uuid,
  p_mode text,
  p_reason text,
  p_fields jsonb,
  p_at timestamptz,
  p_merge_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.contacts%rowtype;
  v_m public.contacts%rowtype;
  v_reason text := left(btrim(coalesce(p_reason, '')), 200);
begin
  if p_mode not in ('merge', 'lead_link', 'auto_wa') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into v_s from public.contacts where id = p_survivor and org_id = p_org;
  select * into v_m from public.contacts where id = p_merged and org_id = p_org;
  if v_s.id is null or v_m.id is null or v_s.id = v_m.id then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  -- The ledger (merge_contacts wrote its own row first, as its idempotency guard).
  insert into public.contact_merges (id, org_id, survivor_id, merged_id, choices, reason, merged_at, mode,
                                     created_by, updated_by)
  values (p_merge_id, p_org, v_s.id, v_m.id, '{}'::jsonb, v_reason, p_at, p_mode, p_actor, p_actor)
  on conflict (id) do nothing;

  -- alerts, flags, guardian links
  update public.contact_alerts set contact_id = v_s.id, updated_at = now(), updated_by = p_actor
   where org_id = p_org and contact_id = v_m.id;
  insert into public.contact_flags (id, org_id, contact_id, flag_id, created_by, updated_by)
  select public._uuid_v5(v_s.id::text || cf.flag_id::text), p_org, v_s.id, cf.flag_id, p_actor, p_actor
    from public.contact_flags cf
   where cf.org_id = p_org and cf.contact_id = v_m.id and cf.deleted_at is null
  on conflict (id) do nothing;
  update public.contact_flags set deleted_at = now(), updated_at = now(), updated_by = p_actor
   where org_id = p_org and contact_id = v_m.id and deleted_at is null;
  update public.contacts set guardian_contact_id = v_s.id, updated_at = now(), updated_by = p_actor
   where org_id = p_org and guardian_contact_id = v_m.id and id <> v_s.id;
  update public.contacts set guardian_contact_id = null, updated_at = now(), updated_by = p_actor
   where id = v_s.id and org_id = p_org and guardian_contact_id in (v_s.id, v_m.id);

  -- growth rows
  update public.channel_identities set contact_id = v_s.id, updated_at = now()
   where org_id = p_org and contact_id = v_m.id;
  update public.conversations set contact_id = v_s.id, needs_person = false, updated_at = now()
   where org_id = p_org and contact_id = v_m.id;
  update public.ad_touches set contact_id = v_s.id, updated_at = now() where org_id = p_org and contact_id = v_m.id;
  update public.opportunities set contact_id = v_s.id, updated_at = now(), updated_by = p_actor
   where org_id = p_org and contact_id = v_m.id;
  insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at, expires_at,
                                   created_by, updated_by)
  select public._uuid_v5(p_org::text || 'contact_tag|' || v_s.id || '|' || ct.tag_id), p_org, v_s.id, ct.tag_id,
         ct.added_by_kind, ct.added_by, ct.added_at, ct.expires_at, ct.created_by, p_actor
    from public.contact_tags ct where ct.org_id = p_org and ct.contact_id = v_m.id
  on conflict (org_id, contact_id, tag_id) do nothing;
  delete from public.contact_tags where org_id = p_org and contact_id = v_m.id;
  update public.contacts set
    first_touch_id = (select t.id from public.ad_touches t where t.id in (v_s.first_touch_id, v_m.first_touch_id)
                      order by t.touched_at limit 1),
    do_not_message = v_s.do_not_message or v_m.do_not_message,
    talked_at = least(v_s.talked_at, v_m.talked_at),
    ready_at = least(v_s.ready_at, v_m.ready_at),
    lifecycle = case when v_s.lifecycle = 'lead' and v_m.lifecycle <> 'lead' then 'active' else lifecycle end,
    updated_at = now(), updated_by = coalesce(p_actor, updated_by)
   where id = v_s.id and org_id = p_org;

  -- engine rows
  perform public._engine_end_run(x.id, 'merged', 'merged')
     from public.flow_runs x
    where x.org_id = p_org and x.contact_id = v_m.id and x.status in ('active', 'waiting')
      and exists (select 1 from public.flow_runs y where y.org_id = p_org and y.contact_id = v_s.id
                  and y.status in ('active', 'waiting') and y.is_test = x.is_test
                  and (y.flow_id = x.flow_id or (not x.is_test and y.kind = x.kind)));
  update public.flow_runs set contact_id = v_s.id, updated_at = now() where org_id = p_org and contact_id = v_m.id;
  update public.flow_sends set contact_id = v_s.id, updated_at = now() where org_id = p_org and contact_id = v_m.id;
  update public.flow_tasks x set status = 'cancelled', outcome_note = coalesce(x.outcome_note, 'duplicate_after_merge'),
         updated_at = now()
   where x.org_id = p_org and x.contact_id = v_m.id and x.status = 'open' and x.suggestion_key is not null
     and exists (select 1 from public.flow_tasks y where y.org_id = p_org and y.contact_id = v_s.id
                 and y.status = 'open' and y.suggestion_key = x.suggestion_key);
  update public.flow_tasks set contact_id = v_s.id, updated_at = now() where org_id = p_org and contact_id = v_m.id;
  update public.conversation_ratings set contact_id = v_s.id where org_id = p_org and contact_id = v_m.id;
  update public.engine_queue set contact_id = v_s.id where org_id = p_org and contact_id = v_m.id and processed_at is null;

  -- Meta outcomes: a journey both had keeps the earlier row
  delete from public.ad_outcomes x using public.ad_outcomes y
   where x.org_id = p_org and y.org_id = p_org and x.kind = y.kind and x.kind in ('qualified', 'booked', 'arrived')
     and x.touch_id = y.touch_id and x.contact_id in (v_s.id, v_m.id) and y.contact_id in (v_s.id, v_m.id)
     and x.contact_id <> y.contact_id and (x.event_time, x.created_at, x.id) > (y.event_time, y.created_at, y.id);
  update public.ad_outcomes x
     set contact_id = v_s.id,
         source_key = case when x.kind = 'paid' or x.touch_id is null then x.source_key else v_s.id::text || ':' || x.touch_id::text end,
         updated_at = now()
   where x.org_id = p_org and x.contact_id = v_m.id;

  -- "Share with Meta" stays off when either file had it off
  if not (coalesce(v_s.ads_share, true) and coalesce(v_m.ads_share, true)) then
    update public.contacts
       set ads_share = false,
           ads_share_at = case when coalesce(v_s.ads_share, true) then now() else ads_share_at end,
           ads_share_by = case when coalesce(v_s.ads_share, true) then p_actor else ads_share_by end
     where id = v_s.id and org_id = p_org;
    perform public._ads_cancel_outcomes(p_org, v_s.id);
  end if;

  -- close the merged row (keeps its search_text so it can still be found)
  update public.contacts set merged_into_id = v_s.id, lifecycle = 'merged',
    updated_at = now(), updated_by = coalesce(p_actor, updated_by)
   where id = v_m.id and org_id = p_org;

  perform public._engine_live_flows(v_s.id);
  perform public._engine_live_flows(v_m.id);

  -- audit (ids, field names, mode and reason) and timeline event
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, reason, created_by, updated_by)
  values (p_org, p_actor, 'contacts', v_s.id, 'patient_merged',
          jsonb_build_object('survivor', v_s.id, 'merged', v_m.id, 'fields', coalesce(p_fields, '[]'::jsonb),
                             'mode', p_mode, 'reason', v_reason),
          nullif(v_reason, ''), p_actor, p_actor);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, data,
                             source, created_by, updated_by)
  values (public._uuid_v5('merge_event' || p_merge_id::text), p_org, v_s.id,
          case when p_mode = 'merge' then 'patient_merged' else 'lead_linked' end, p_at, p_actor,
          case when p_mode = 'merge' then jsonb_build_object('merged_id', v_m.id)
               else jsonb_build_object('lead_id', v_m.id, 'mode', p_mode) end,
          case when p_mode = 'merge' then 'merge' else 'system' end, p_actor, p_actor)
  on conflict (id) do nothing;
end;
$$;
revoke all on function public._fold_contact(uuid, uuid, uuid, uuid, text, text, jsonb, timestamptz, uuid)
  from public, anon, authenticated;

-- merge_contacts: a reason is required; steps 8-10 become the shared fold.
do $mig$
declare
  v_def text;
  v_a1 text := $a$  if jsonb_typeof(v_choices) <> 'object' or char_length(coalesce(p_reason, '')) > 200 then$a$;
  v_from text := '  -- 8. move alerts, flags, guardian links';
  v_to text := $a$  return jsonb_build_object('survivor_id', v_s.id, 'merged_id', v_m.id, 'already', false);$a$;
  v_i int;
  v_j int;
begin
  select pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure) into v_def;
  if position('review-A15-fold' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a1, ''))) / length(v_a1) <> 1
     or (length(v_def) - length(replace(v_def, v_from, ''))) / length(v_from) <> 1
     or (length(v_def) - length(replace(v_def, v_to, ''))) / length(v_to) <> 1 then
    raise exception 'merge_contacts: anchors not found exactly once (review A15)';
  end if;
  v_def := replace(v_def, v_a1,
    E'  -- review-A15-fold: a reason is required (Constitution V)\n'
    || E'  if char_length(btrim(coalesce(p_reason, \'\'))) < 3 then\n'
    || E'    raise exception \'reason_required\' using errcode = \'P0001\';\n'
    || E'  end if;\n' || v_a1);
  v_i := position(v_from in v_def);
  v_j := position(v_to in v_def);
  v_def := left(v_def, v_i - 1)
    || E'  -- 8-10. the shared fold (review A item 15): child rows, close the merged row, audit with the reason, event\n'
    || E'  perform public._fold_contact(v_org, v_s.id, v_m.id, v_member, \'merge\', p_reason, to_jsonb(v_applied), v_eff, p_id);\n\n'
    || substr(v_def, v_j);
  execute v_def;
end;
$mig$;

-- link_lead: the shared fold (it moved fewer rows and wrote no ledger and no audit row).
create or replace function public.link_lead(p_lead uuid, p_patient uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  l public.contacts;
  p public.contacts;
begin
  select * into l from public.contacts where id = p_lead;
  select * into p from public.contacts where id = p_patient;
  if l.id is null or p.id is null or l.org_id <> p.org_id or l.id = p.id then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_org := l.org_id;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public.has_permission(v_org, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if l.lifecycle = 'merged' then return; end if;

  perform public._fold_contact(v_org, p_patient, p_lead, v_member, 'lead_link', 'Lead linked to patient', '[]'::jsonb,
                               now(), public._uuid_v5('merge' || least(p_lead, p_patient)::text || greatest(p_lead, p_patient)::text));
  update public.contacts set lifecycle = case when lifecycle = 'lead' then 'active' else lifecycle end,
         updated_at = now(), updated_by = v_member
  where id = p_patient;
  perform public.set_temperature(p_patient);
end;
$$;

-- _wa_link_phone: the automatic fold now leaves a ledger, an audit row (system, reason "auto") and an event.
do $mig$
declare
  v_def text;
  v_from text := $a$    update public.channel_identities set contact_id = v_match where contact_id = c.id;$a$;
  v_to text := $a$  elsif c.id is not null and c.lifecycle = 'lead' and coalesce(c.phone_e164, '') = '' then$a$;
  v_i int;
  v_j int;
begin
  select pg_get_functiondef('public._wa_link_phone(uuid,text)'::regprocedure) into v_def;
  if position('review-A15-fold' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_from, ''))) / length(v_from) <> 1
     or (length(v_def) - length(replace(v_def, v_to, ''))) / length(v_to) <> 1 then
    raise exception '_wa_link_phone: anchors not found exactly once (review A15)';
  end if;
  v_i := position(v_from in v_def);
  v_j := position(v_to in v_def);
  v_def := left(v_def, v_i - 1)
    || E'    -- review-A15-fold: the shared fold, with a ledger, an audit row and an event\n'
    || E'    perform public._fold_contact(i.org_id, v_match, c.id, null, \'auto_wa\', \'auto: the WhatsApp number matched a patient\',\n'
    || E'      \'[]\'::jsonb, now(), public._uuid_v5(\'merge\' || least(v_match, c.id)::text || greatest(v_match, c.id)::text));\n'
    || substr(v_def, v_j);
  execute v_def;
end;
$mig$;

-- Automation tags and conditions count a merged twin's visits and bookings.
do $mig$
declare
  f record;
  v_def text;
  v_n int;
begin
  for f in select * from (values
      ('public._engine_computed_tag(uuid,text)', 'v.contact_id = p_contact', 'v.contact_id in (select public.contact_ids_of(p_contact))', 5),
      ('public._engine_computed_tag(uuid,text)', 'a.contact_id = p_contact', 'a.contact_id in (select public.contact_ids_of(p_contact))', 1),
      ('public.engine_condition(uuid,jsonb,jsonb)', 'v.contact_id = p_contact', 'v.contact_id in (select public.contact_ids_of(p_contact))', 7),
      ('public.engine_condition(uuid,jsonb,jsonb)', 'a.contact_id = p_contact', 'a.contact_id in (select public.contact_ids_of(p_contact))', 1),
      ('public._growth_suggestions(uuid,timestamp with time zone,boolean,boolean)', 'a.contact_id = c.id', 'a.contact_id in (select public.contact_ids_of(c.id))', 1)
    ) as x(sig, old, new, expect)
  loop
    select pg_get_functiondef(f.sig::regprocedure) into v_def;
    v_n := (length(v_def) - length(replace(v_def, f.old, ''))) / length(f.old);
    if v_n = 0 and position(f.new in v_def) > 0 then
      continue;  -- already patched
    end if;
    if v_n <> f.expect then
      raise exception '%: % found % times, expected % (review A15)', f.sig, f.old, v_n, f.expect;
    end if;
    execute replace(v_def, f.old, f.new);
  end loop;
end;
$mig$;

-- Backfill: merged contacts with no ledger row (the WhatsApp fold wrote none) get one, and an audit row.
with missing as (
  select c.id as merged_id, c.merged_into_id as survivor_id, c.org_id, c.updated_at
  from public.contacts c
  where c.merged_into_id is not null
    and not exists (select 1 from public.contact_merges m where m.merged_id = c.id)
),
ledger as (
  insert into public.contact_merges (id, org_id, survivor_id, merged_id, choices, reason, merged_at, mode)
  select public._uuid_v5('merge' || least(x.merged_id, x.survivor_id)::text || greatest(x.merged_id, x.survivor_id)::text),
         x.org_id, x.survivor_id, x.merged_id, '{}'::jsonb, 'auto: backfilled (review A15)', x.updated_at, 'auto_wa'
  from missing x
  on conflict (id) do nothing
  returning org_id, survivor_id, merged_id
)
insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, reason)
select l.org_id, null, 'contacts', l.survivor_id, 'patient_merged',
       jsonb_build_object('survivor', l.survivor_id, 'merged', l.merged_id, 'fields', '[]'::jsonb,
                          'mode', 'auto_wa', 'reason', 'auto: backfilled (review A15)'),
       'auto: backfilled (review A15)'
from ledger l;
