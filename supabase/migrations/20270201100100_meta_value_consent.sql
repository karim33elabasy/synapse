-- specs/023 M1 (US1): the patient's "Share with Meta" switch. On by default; the owner (reports.money_ads) turns it off
-- for a person and nothing more is sent to Meta for them: no new outcome is queued (M2) and their waiting outcomes are
-- marked skipped with the reason no_consent (a state change, never a delete). A merge keeps it off when either file
-- had it off.
--
-- What this file adds:
--   * contacts.ads_share (not null, default true), ads_share_at, ads_share_by (who and when it last changed).
--   * _ads_merge_share: the PC's offline write. The PC patches contacts.ads_share; the upload goes through
--     merge_contact, which hands any patch carrying ads_share to this route (anchor patch, marker "(ads_share)").
--     reports.money_ads, the licence, the actor from the session, last writer by the PC's time (field_times), one
--     audit_log consent_changed row {kind: ads_share, from, to} when the value changes.
--   * _ads_cancel_outcomes: the person's waiting outcomes become skipped / no_consent.
--   * merge_contacts (anchor patch, marker "(ads_share)"): the survivor keeps the switch off if either file had it off;
--     018's patch keeps the key of an outcome with no ad touch (specs/023 M2 queues those) instead of building a null.
-- Needs 20270201100000_meta_value_checks (M0) for the reason no_consent at run time (until then the cancel leaves the
-- rows waiting and the sender's claim skips them). No drop, delete or truncate. Safe to run again.

alter table public.contacts add column if not exists ads_share boolean not null default true;
alter table public.contacts add column if not exists ads_share_at timestamptz;
alter table public.contacts add column if not exists ads_share_by uuid references public.members (id);
create index if not exists contacts_ads_share_by_idx on public.contacts (ads_share_by);
comment on column public.contacts.ads_share is
  'specs/023: the person''s bookings and payments may be sent to Meta (hashed). Off: nothing is sent for them.';

-- The person's outcomes that wait for Meta are not sent any more (a state change). Before M0 the reason is refused;
-- the rows then stay waiting and the sender's claim skips them (ads_claim_outcomes, M2).
create or replace function public._ads_cancel_outcomes(p_org uuid, p_contact uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer := 0;
begin
  begin
    update public.ad_outcomes set state = 'skipped', reason = 'no_consent', claimed_at = null, updated_at = now()
     where org_id = p_org and contact_id = p_contact and state = 'waiting';
    get diagnostics n = row_count;
  exception when check_violation then
    n := 0;
  end;
  return n;
end;
$$;

-- The owner's switch from a PC (merge_contact route): the value only, as true/false or 1/0.
create or replace function public._ads_merge_share(p_id uuid, p_data jsonb, p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_raw text := lower(coalesce(p_data ->> 'ads_share', ''));
  v_on boolean;
  v_member uuid;
begin
  if v_raw not in ('true', 'false', '1', '0') then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  v_on := v_raw in ('true', '1');
  select * into c from public.contacts x where x.id = p_id for update;
  if c.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(c.org_id);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(c.org_id, v_eff);
  if c.merged_into_id is not null then
    raise exception 'contact_merged' using errcode = 'P0009';
  end if;
  if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;
  if not public.has_permission(c.org_id, 'reports.money_ads') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if coalesce((c.field_times ->> 'ads_share')::timestamptz, '-infinity'::timestamptz) > v_eff then
    return now();  -- a later change already won
  end if;
  update public.contacts
     set ads_share = v_on,
         ads_share_at = case when v_on is distinct from c.ads_share then now() else ads_share_at end,
         ads_share_by = case when v_on is distinct from c.ads_share then v_member else ads_share_by end,
         field_times = coalesce(field_times, '{}'::jsonb) || jsonb_build_object('ads_share', v_eff),
         updated_by = v_member, updated_at = now()
   where id = c.id;
  if v_on is distinct from c.ads_share then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (c.org_id, v_member, 'contacts', c.id, 'consent_changed',
            jsonb_build_object('kind', 'ads_share', 'from', c.ads_share, 'to', v_on), v_member, v_member);
    if not v_on then
      perform public._ads_cancel_outcomes(c.org_id, c.id);
    end if;
  end if;
  return now();
end;
$$;

-- merge_contact: a patch carrying ads_share goes to the route above; any other column of the same patch is merged as
-- before first.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contact(uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor text := $a$  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
$a$;
begin
  if v_def like '%(ads_share)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_contact anchor not found exactly once (ads_share)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$  -- (ads_share) "Share with Meta" (specs/023 M1) has its own route: reports.money_ads, who and when.
  if p_data ? 'ads_share' then
    if p_op = 'PUT' or exists (select 1 from jsonb_object_keys(p_data - 'ads_share') k
                                where k not in ('id', 'org_id', 'updated_at', 'updated_by', 'device_id')) then
      perform public.merge_contact(p_id, p_op, p_data - 'ads_share', p_device_ts);
    end if;
    return public._ads_merge_share(p_id, p_data, p_device_ts);
  end if;
$a$);
end;
$mig$;
revoke all on function public.merge_contact(uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_contact(uuid, text, jsonb, timestamptz) to authenticated;

-- merge_contacts: the switch stays off when either file had it off, and the survivor's waiting outcomes stop; an
-- outcome with no ad touch keeps its own key (its booking or payment) instead of person:touch.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure);
  v_anchor text := $a$  -- 9. close the merged row$a$;
  v_key_old text := $a$source_key = case when x.kind = 'paid' then x.source_key else$a$;
  v_key_new text := $a$source_key = case when x.kind = 'paid' or x.touch_id is null then x.source_key else$a$;
begin
  if v_def like '%(ads_share)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_contacts anchor not found exactly once (ads_share)';
  end if;
  if (length(v_def) - length(replace(v_def, v_key_old, ''))) / length(v_key_old) <> 1 then
    raise exception 'merge_contacts outcome key not found exactly once (ads_share)';
  end if;
  execute replace(replace(v_def, v_key_old, v_key_new), v_anchor, $a$  -- 8e. (ads_share) "Share with Meta" stays off when either file had it off (specs/023 M1)
  if not (coalesce(v_s.ads_share, true) and coalesce(v_m.ads_share, true)) then
    update public.contacts
       set ads_share = false,
           ads_share_at = case when coalesce(v_s.ads_share, true) then now() else ads_share_at end,
           ads_share_by = case when coalesce(v_s.ads_share, true) then v_member else ads_share_by end
     where id = v_s.id and org_id = v_org;
    perform public._ads_cancel_outcomes(v_org, v_s.id);
  end if;

$a$ || v_anchor);
end;
$mig$;
revoke all on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) to authenticated;

revoke all on function public._ads_cancel_outcomes(uuid, uuid) from public, anon, authenticated;
revoke all on function public._ads_merge_share(uuid, jsonb, timestamptz) from public, anon, authenticated;
