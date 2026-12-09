-- specs/028 round 2: the AI agent run for real + the security review (meta-security-review.md).
--  * ai_rate_take: one shared request budget per minute for the provider key (sliding 60 s, 10 s steps), so live
--    traffic waits or falls back to "a person will answer" instead of erroring (Gemini key: 8 requests/minute).
--  * ai_kb_small: a small knowledge base goes into the prompt whole (no embedding call per message).
--  * H1: a phone or name typed in a chat never links or folds the conversation into an existing person. It is kept
--    on the conversation as "claimed" (conversations.claimed_phone) and reception gets a "confirm who this is" task;
--    bookings by an unverified claimant are always requests and count as a new person.
--  * ai_agent_book: booking for someone else on the same number (for_other / person_name / relation, specs/031 6),
--    at most 3 AI bookings a day per conversation counted from the bookings themselves, under a lock.
--  * M1/M2: ai_agent_gate (kill switch, monthly USD cap, message/comment quota) checked before every model call;
--    the generated reply is kept on the job so a send retry never runs the model again.
--  * M6: settings, knowledge and quota notes readable with settings.clinic only.
--  * M8: inbound opt-out words (stop, unsubscribe, إلغاء, وقف ...) withdraw permission and queue a confirmation.
--  * L9: platform_agent_set validates prices (numbers) and models (names).
--  * Widened checks (same guarded DO pattern as 20270560011200): appointments.source + messenger/instagram,
--    ai_agent_jobs.kind + optout, meta_connect_sessions.status + confirm/cancelled. No data is removed.

-- ---------------------------------------------------------------------------------------------------------------
-- Widen three check constraints (values only added).
-- ---------------------------------------------------------------------------------------------------------------
do $mig$
declare
  t record;
  v_def text;
  v_vals text[];
  v_add text[];
begin
  for t in select * from (values
      ('public.appointments', 'appointments_source_check', 'source', array['messenger', 'instagram']),
      ('public.ai_agent_jobs', 'ai_agent_jobs_kind_check', 'kind', array['optout']),
      ('public.meta_connect_sessions', 'meta_connect_sessions_status_check', 'status', array['confirm', 'cancelled'])
    ) as x(tbl, con, col, vals) loop
    select pg_get_constraintdef(oid) into v_def from pg_constraint
     where conrelid = t.tbl::regclass and conname = t.con;
    if v_def is null then
      continue;
    end if;
    select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    if v_vals is null or cardinality(v_vals) = 0 then
      raise exception '% has an unexpected shape', t.con;
    end if;
    select array_agg(a) into v_add from unnest(t.vals) as a where not a = any (v_vals);
    if v_add is null then
      continue;
    end if;
    execute format('alter table %s drop constraint %I', t.tbl, t.con);
    execute format('alter table %s add constraint %I check (%I = any (%L::text[]))', t.tbl, t.con, t.col, v_vals || v_add);
  end loop;
end;
$mig$;

-- ---------------------------------------------------------------------------------------------------------------
-- Columns
-- ---------------------------------------------------------------------------------------------------------------
alter table public.conversations add column if not exists claimed_phone text;
alter table public.conversations add column if not exists claimed_name text;
alter table public.conversations add column if not exists claimed_at timestamptz;
alter table public.ai_agent_jobs add column if not exists reply_text text;
alter table public.ai_agent_quotas add column if not exists usd_cap_micro bigint;

-- ---------------------------------------------------------------------------------------------------------------
-- Provider request budget
-- ---------------------------------------------------------------------------------------------------------------
create table if not exists public.ai_rate_ring (
  bucket text not null,
  idx smallint not null,
  epoch10 bigint not null,
  used integer not null default 0,
  primary key (bucket, idx)
);
alter table public.ai_rate_ring enable row level security;
revoke all on public.ai_rate_ring from anon, authenticated;

create or replace function public.ai_rate_take(p_bucket text, p_limit integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_b text := left(coalesce(nullif(p_bucket, ''), 'default'), 40);
  v_now bigint := floor(extract(epoch from clock_timestamp()) / 10)::bigint;
  v_used integer;
begin
  perform pg_advisory_xact_lock(hashtextextended('ai_rate:' || v_b, 0));
  insert into public.ai_rate_ring as r (bucket, idx, epoch10, used) values (v_b, (v_now % 6)::smallint, v_now, 0)
  on conflict (bucket, idx) do update set epoch10 = excluded.epoch10, used = 0 where r.epoch10 <> excluded.epoch10;
  select coalesce(sum(r.used), 0) into v_used from public.ai_rate_ring r where r.bucket = v_b and r.epoch10 > v_now - 6;
  if v_used >= greatest(1, coalesce(p_limit, 8)) then
    return false;
  end if;
  update public.ai_rate_ring set used = used + 1 where bucket = v_b and idx = (v_now % 6)::smallint;
  return true;
end;
$$;
revoke execute on function public.ai_rate_take(text, integer) from public, anon, authenticated;
grant execute on function public.ai_rate_take(text, integer) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- Small knowledge base: every live chunk when the total is small, else null (then the agent searches by vector).
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_kb_small(p_org uuid, p_max integer)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when coalesce(sum(char_length(c.content)), 0) between 1 and least(greatest(coalesce(p_max, 6000), 0), 12000)
              then jsonb_agg(jsonb_build_object('title', d.title, 'content', c.content) order by d.created_at, c.seq) end
    from public.ai_kb_chunks c join public.ai_kb_documents d on d.id = c.document_id and d.deleted_at is null
   where c.org_id = p_org and not c.stale
$$;
revoke execute on function public.ai_kb_small(uuid, integer) from public, anon, authenticated;
grant execute on function public.ai_kb_small(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- Gate before every model call: kill switch, monthly USD cap, quota.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_agent_gate(p_org uuid, p_kind text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._ai_agent_cfg();
  q jsonb;
  v_cap bigint;
  v_cost bigint;
begin
  if coalesce((cfg ->> 'enabled')::boolean, true) is false then
    return 'off';
  end if;
  select coalesce(x.usd_cap_micro, nullif(cfg -> 'quota' ->> 'usd_month', '')::numeric * 1000000)::bigint into v_cap
    from (select 1) o left join public.ai_agent_quotas x on x.org_id = p_org;
  v_cap := coalesce(v_cap, 25000000);
  select coalesce(u.cost_usd_micro, 0) into v_cost from public.ai_agent_usage u
   where u.org_id = p_org and u.period = public._ai_agent_period(p_org);
  if coalesce(v_cost, 0) >= v_cap then
    return 'usd_cap';
  end if;
  q := public.ai_agent_quota(p_org);
  if p_kind in ('message', 'followup') and q -> 'messages' ->> 'verdict' = 'stop' then
    return 'quota';
  end if;
  if p_kind = 'comments' and q -> 'comments' ->> 'verdict' = 'stop' then
    return 'quota';
  end if;
  -- comment classification: at most 300 model calls a day per clinic (public commenters cannot run up the bill)
  if p_kind = 'comments' and (select coalesce(sum(r.calls), 0) from public.ai_agent_runs r
                                where r.org_id = p_org and r.kind = 'comments' and r.at > now() - interval '1 day') >= 300 then
    return 'daily_cap';
  end if;
  -- document extraction (PDF): at most 20 a day per clinic
  if p_kind = 'kb_extract' and (select count(*) from public.ai_agent_runs r
                                  where r.org_id = p_org and r.kind = 'kb_extract' and r.at > now() - interval '1 day') >= 20 then
    return 'daily_cap';
  end if;
  return 'ok';
end;
$$;
revoke execute on function public.ai_agent_gate(uuid, text) from public, anon, authenticated;
grant execute on function public.ai_agent_gate(uuid, text) to service_role;

-- The generated reply, kept so a failed send is retried without running the model again.
create or replace function public.ai_job_reply_save(p_job uuid, p_text text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.ai_agent_jobs set reply_text = left(p_text, 1200) where id = p_job;
$$;
revoke execute on function public.ai_job_reply_save(uuid, text) from public, anon, authenticated;
grant execute on function public.ai_job_reply_save(uuid, text) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- H1: the person behind a conversation is the channel's own identity. A name / phone typed in the chat is a claim.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.meta_person(p_org uuid, p jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_phone text := public.phone_e164(left(p ->> 'phone', 40),
                    coalesce(nullif((select o.settings ->> 'country' from public.organizations o where o.id = p_org), ''), 'EG'));
  v_name text := nullif(regexp_replace(btrim(coalesce(p ->> 'name', '')), '\s+', ' ', 'g'), '');
  v_channel text := coalesce(nullif(p ->> 'channel', ''), 'whatsapp');
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
  r jsonb;
begin
  if v_name is not null and (char_length(v_name) not between 2 and 80 or v_name ~ '[<>]') then
    v_name := null;
  end if;
  if nullif(p ->> 'conversation_id', '') is null then
    r := public.person_touch(p_org, jsonb_strip_nulls(jsonb_build_object('channel', v_channel, 'phone', v_phone, 'name', v_name)));
    return (r ->> 'person_id')::uuid;
  end if;

  select * into cv from public.conversations where id = (p ->> 'conversation_id')::uuid and org_id = p_org;
  if cv.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  -- Only the channel's own identifier (PSID / IGSID / WhatsApp number from Meta) decides who this is. No phone.
  r := public.person_touch(p_org, jsonb_strip_nulls(jsonb_build_object(
         'channel', i.channel, 'platform_user_id', i.address, 'identity_channel', i.channel,
         'name', coalesce(i.profile_name, v_name),
         'idempotency_key', 'ai:' || cv.id::text,
         'event', jsonb_build_object('key', 'person_touched', 'data', jsonb_build_object('by', 'ai_agent')))));
  if cv.contact_id is null then
    cv.contact_id := (r ->> 'person_id')::uuid;
    update public.channel_identities set contact_id = cv.contact_id, updated_at = now() where id = i.id and contact_id is null;
    update public.conversations set contact_id = cv.contact_id, needs_person = false, updated_at = now() where id = cv.id;
  end if;
  select * into c from public.contacts where id = cv.contact_id;
  -- A lead made from this very chat may take the name it gives (it is nobody else).
  if v_name is not null and c.lifecycle = 'lead' and c.phone_e164 is null then
    update public.contacts set full_name = v_name, updated_at = now() where id = c.id and full_name is distinct from v_name;
  end if;
  -- A phone typed in the chat is only a claim: kept on the conversation, reception confirms it (one task per claim).
  if v_phone is not null and v_phone is distinct from c.phone_e164 and v_phone is distinct from cv.claimed_phone then
    update public.conversations set claimed_phone = v_phone, claimed_name = coalesce(v_name, claimed_name),
           claimed_at = now(), updated_at = now() where id = cv.id;
    if not exists (select 1 from public.flow_tasks t where t.org_id = p_org and t.kind = 'call' and t.status = 'open'
                     and t.data ->> 'source' = 'ai_claim' and t.data ->> 'conversation_id' = cv.id::text) then
      insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, due_at, status, data)
      values (gen_random_uuid(), p_org, c.id, 'call', 'Confirm who this is (number given in chat)',
              U&'\062A\0623\0643\064A\062F \0647\0648\064A\0629 \0627\0644\0639\0645\064A\0644 (\0631\0642\0645 \0645\0646 \0627\0644\0634\0627\062A)',
              now(), 'open', jsonb_build_object('source', 'ai_claim', 'conversation_id', cv.id, 'phone', v_phone,
                                                'name', v_name, 'channel', i.channel));
    else
      update public.flow_tasks t set data = t.data || jsonb_strip_nulls(jsonb_build_object('phone', v_phone, 'name', v_name)),
             updated_at = now()
       where t.org_id = p_org and t.kind = 'call' and t.status = 'open' and t.data ->> 'source' = 'ai_claim'
         and t.data ->> 'conversation_id' = cv.id::text;
    end if;
  end if;
  return public._contact_root(cv.contact_id);
end;
$$;
revoke execute on function public.meta_person(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.meta_person(uuid, jsonb) to service_role;

-- Reception confirms the claim: the conversation (and its channel identity) moves to the chosen person.
create or replace function public.inbox_claim_confirm(p_conversation uuid, p_contact uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  v_member uuid;
  v_target uuid := public._contact_root(p_contact);
begin
  select * into cv from public.conversations where id = p_conversation and deleted_at is null;
  if cv.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public._inbox_member(cv.org_id, 'inbox.reply');
  if not exists (select 1 from public.contacts x where x.id = v_target and x.org_id = cv.org_id and x.deleted_at is null) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.channel_identities set contact_id = v_target, updated_at = now(), updated_by = v_member
   where id = cv.identity_id;
  update public.conversations set contact_id = v_target, claimed_phone = null, claimed_name = null, claimed_at = null,
         needs_person = false, updated_at = now(), updated_by = v_member
   where id = cv.id;
  update public.flow_tasks t set status = 'done', outcome = 'reached', done_by = v_member, done_at = now(), updated_at = now()
   where t.org_id = cv.org_id and t.kind = 'call' and t.status = 'open' and t.data ->> 'source' = 'ai_claim'
     and t.data ->> 'conversation_id' = cv.id::text;
end;
$$;
revoke execute on function public.inbox_claim_confirm(uuid, uuid) from public, anon;
grant execute on function public.inbox_claim_confirm(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- Booking by the agent.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_agent_book(p_org uuid, p_conversation uuid, p jsonb, p_mode text, p_dry boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_doctor uuid; v_branch uuid; v_item uuid; v_period uuid;
  v_time integer; v_day date; v_len integer;
  v_tz text; v_now timestamp; v_today date;
  c jsonb;
  o record; v_chosen record; v_found boolean := false;
  v_contact uuid; v_holder uuid; v_patient boolean; v_phone text; v_claimed text; v_verified boolean;
  v_request boolean; v_hold boolean; v_n bigint; v_no integer;
  v_appt uuid; v_mode text; v_status text;
  v_channel text := 'whatsapp';
  v_note text := nullif(left(btrim(coalesce(p ->> 'note', '')), 300), '');
  v_name text;
  v_for_other boolean := coalesce(p ->> 'for_other', '') = 'true' and nullif(btrim(coalesce(p ->> 'person_name', '')), '') is not null;
  v_person_name text := left(regexp_replace(btrim(coalesce(p ->> 'person_name', '')), '\s+', ' ', 'g'), 80);
  v_relation text := case when p ->> 'relation' in ('son', 'daughter', 'husband', 'wife', 'father', 'mother', 'brother',
                                                     'sister', 'relative', 'companion', 'other') then p ->> 'relation' else 'other' end;
  r jsonb;
begin
  if coalesce(p ->> 'doctor_id', '') !~ v_uuid or coalesce(p ->> 'day', '') !~ '^\d{4}-\d{2}-\d{2}$'
     or (nullif(p ->> 'branch_id', '') is not null and p ->> 'branch_id' !~ v_uuid)
     or (nullif(p ->> 'item_id', '') is not null and p ->> 'item_id' !~ v_uuid)
     or (nullif(p ->> 'period_id', '') is not null and p ->> 'period_id' !~ v_uuid)
     or (nullif(p ->> 'time', '') is not null and p ->> 'time' !~ '^([01][0-9]|2[0-3]):[0-5][05]$') then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  begin
    v_day := (p ->> 'day')::date;
  exception when others then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end;
  v_doctor := (p ->> 'doctor_id')::uuid;
  v_branch := nullif(p ->> 'branch_id', '')::uuid;
  v_item := nullif(p ->> 'item_id', '')::uuid;
  v_period := nullif(p ->> 'period_id', '')::uuid;
  v_time := public._site_min(nullif(p ->> 'time', ''));
  if not exists (select 1 from public.doctors d where d.id = v_doctor and d.org_id = p_org and d.is_active
                   and d.deleted_at is null and d.shown_online) then
    return jsonb_build_object('ok', false, 'code', 'doctor_not_bookable');
  end if;
  if v_branch is null then
    select b into v_branch from public._site_doctor_branches(p_org, v_doctor) b limit 1;
  elsif not exists (select 1 from public._site_doctor_branches(p_org, v_doctor) b where b = v_branch) then
    v_branch := null;
  end if;
  if v_branch is null then
    return jsonb_build_object('ok', false, 'code', 'invalid_branch');
  end if;
  c := public._site_booking_cfg(p_org, v_doctor, v_branch);
  if c ->> 'mode' = 'off' then
    return jsonb_build_object('ok', false, 'code', 'booking_off');
  end if;
  if v_item is not null and not public._site_item_ok(p_org, v_doctor, v_item) then
    v_item := null;
  end if;
  v_len := case when v_item is not null then public._site_item_minutes(p_org, v_item, (c ->> 'slot')::int) end;
  select coalesce(nullif(o2.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o2 where o2.id = p_org;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  if v_day < v_today or v_day > v_today + (c ->> 'ahead')::int then
    return jsonb_build_object('ok', false, 'code', 'day_not_offered');
  end if;
  if (c ->> 'pick' = 'exact_time' and v_time is null and v_period is null)
     or (c ->> 'pick' in ('day_period', 'queue_number') and v_period is null) then
    return jsonb_build_object('ok', false, 'code', 'pick_a_time');
  end if;
  if coalesce(public.phone_e164(left(p ->> 'phone', 40), 'EG'), '') = '' and p_conversation is null then
    return jsonb_build_object('ok', false, 'code', 'phone_needed');
  end if;

  perform pg_advisory_xact_lock(hashtextextended('site_book:' || p_org::text || ':' || v_doctor::text || ':'
                                                 || v_branch::text || ':' || v_day::text, 0));
  for o in select * from public._site_day_offer(p_org, v_doctor, v_branch, v_day, v_len, c, v_now) loop
    if c ->> 'pick' = 'day' then
      v_found := true;
    elsif c ->> 'pick' = 'exact_time' and o.times is not null then
      v_found := v_time is not null and v_time = any (o.times);
    else
      v_found := v_period is not null and o.period_id = v_period;
    end if;
    if v_found then
      v_chosen := o;
      exit;
    end if;
  end loop;
  if not v_found then
    return jsonb_build_object('ok', false, 'code', 'taken');
  end if;
  if v_chosen.times is null then
    v_time := null;
  end if;
  if coalesce(p_dry, false) or p_conversation is null then
    return jsonb_build_object('ok', true, 'kind', case when p_mode = 'auto_confirm' and c ->> 'mode' <> 'request'
                                                       then 'booked' else 'requested' end, 'dry', true, 'day', v_day,
                              'time', case when v_time is not null then public._site_hhmm(v_time) end,
                              'for_other', v_for_other);
  end if;

  -- At most 3 AI bookings a day per conversation, counted from the bookings themselves (M4).
  perform pg_advisory_xact_lock(hashtextextended('ai_book:' || p_conversation::text, 0));
  if (select count(*) from public.flow_tasks t where t.org_id = p_org and t.kind = 'web_request'
        and t.data ->> 'source' = 'ai_agent' and t.data ->> 'conversation_id' = p_conversation::text
        and t.created_at > now() - interval '1 day') >= 3 then
    return jsonb_build_object('ok', false, 'code', 'too_many');
  end if;
  select i.channel into v_channel from public.conversations cv join public.channel_identities i on i.id = cv.identity_id
   where cv.id = p_conversation and cv.org_id = p_org;
  if v_channel is null then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  -- The writer: the conversation's own person (never found by a typed phone, H1).
  v_holder := public.meta_person(p_org, jsonb_build_object('conversation_id', p_conversation,
                'name', case when not v_for_other or lower(btrim(coalesce(p ->> 'name', ''))) <> lower(v_person_name)
                             then nullif(btrim(coalesce(p ->> 'name', '')), '') end,
                'phone', p ->> 'phone'));
  select x.phone_e164 into v_phone from public.contacts x where x.id = v_holder;
  select cv.claimed_phone into v_claimed from public.conversations cv where cv.id = p_conversation;
  v_verified := coalesce(v_phone, '') <> '';
  if not v_verified and coalesce(v_claimed, '') = '' then
    return jsonb_build_object('ok', false, 'code', 'phone_needed');
  end if;

  if v_for_other then
    if v_verified then
      -- Someone on the writer's own (verified) number: found or made on that number with the relation (specs/031 6).
      r := public.person_touch(p_org, jsonb_build_object('channel', v_channel, 'phone', v_phone,
             'name', (select x.full_name from public.contacts x where x.id = v_holder), 'for_other', true,
             'person_name', v_person_name, 'relation', v_relation,
             'idempotency_key', 'ai_for:' || p_conversation::text || ':' || lower(v_person_name)));
    else
      -- Unverified writer: a new lead with the name only; the claimed number stays on the booking task.
      r := public.person_touch(p_org, jsonb_build_object('channel', v_channel, 'name', v_person_name,
             'idempotency_key', 'ai_for:' || p_conversation::text || ':' || lower(v_person_name)));
    end if;
    v_contact := public._contact_root((r ->> 'person_id')::uuid);
  else
    v_contact := v_holder;
  end if;
  select x.lifecycle = 'active', x.full_name into v_patient, v_name from public.contacts x where x.id = v_contact;
  v_phone := coalesce(nullif(v_phone, ''), v_claimed);
  if not v_verified then
    v_patient := false; -- an unverified claimant counts as a new person (existing-patients-only rules do not open)
  end if;

  v_request := not v_verified or p_mode is distinct from 'auto_confirm' or c ->> 'mode' = 'request'
               or (c ->> 'who' = 'existing' and not coalesce(v_patient, false))
               or (c ->> 'who' = 'new' and coalesce(v_patient, false));
  if not v_request and (c ->> 'no_show')::int > 0 then
    select count(*) into v_n from public.appointments a
     where a.org_id = p_org and a.contact_id = v_contact and a.status = 'no_show' and a.deleted_at is null
       and a.date >= v_today - 90;
    v_request := v_n >= (c ->> 'no_show')::int;
  end if;
  if exists (select 1 from public.appointments a
              where a.org_id = p_org and a.contact_id = v_contact and a.date = v_day
                and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor and a.deleted_at is null
                and a.status not in ('cancelled', 'no_show')) then
    return jsonb_build_object('ok', false, 'code', 'already_booked');
  end if;
  v_hold := v_request and v_chosen.pol <> 'walk_in';
  if v_hold and jsonb_typeof(c -> 'hold_max') = 'number' then
    select count(*) into v_n from public.appointments a
     where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
       and a.branch_id = v_branch and a.date = v_day and a.status = 'requested' and a.deleted_at is null
       and (v_chosen.pol not in ('period', 'booking_order') or a.period_id = v_chosen.period_id);
    v_hold := v_n < (c ->> 'hold_max')::int;
  end if;
  if v_chosen.pol = 'walk_in' then
    v_request := true;
  end if;

  begin
    if not v_request or v_hold then
      v_appt := gen_random_uuid();
      v_status := case when v_request then 'requested' else 'booked' end;
      v_mode := case when v_time is not null then 'fixed_time'
                     when c ->> 'pick' = 'queue_number' or v_chosen.pol = 'booking_order' then 'booking_order'
                     else 'period' end;
      if v_mode = 'booking_order' then
        select coalesce(max(a.booking_no), 0) + 1 into v_no from public.appointments a
         where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
           and a.branch_id = v_branch and a.date = v_day and a.period_id = v_chosen.period_id;
        if v_no > 999 then
          raise exception 'doctor_day_full' using errcode = 'P0001';
        end if;
      end if;
      insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, item_id, kind, source, date,
                                       starts, ends, status, booking_mode, period_id, booking_no, notes,
                                       hold_counts, hold_expires_at)
      values (v_appt, p_org, v_branch, v_doctor, v_contact, v_item, 'new',
              case when v_channel = 'whatsapp' or exists (select 1 from pg_catalog.pg_constraint k
                     where k.conname = 'appointments_source_check' and pg_catalog.pg_get_constraintdef(k.oid) like '%messenger%')
                   then v_channel else 'website' end, v_day,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time) end,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time + greatest(coalesce(v_len, 0), (c ->> 'slot')::int)) end,
              v_status, v_mode, v_chosen.period_id, case when v_mode = 'booking_order' then v_no end, v_note,
              case when v_request then c ->> 'hold_counts' end,
              case when v_request then now() + make_interval(mins => (c ->> 'hold_expire')::int) end);
    end if;
  exception when sqlstate 'P0001' then
    return jsonb_build_object('ok', false, 'code', 'taken');
  end;

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (gen_random_uuid(), p_org, v_contact, 'web_request',
          case when v_status = 'booked' then 'AI agent booking' else 'AI agent request' end,
          case when v_status = 'booked' then U&'\062D\062C\0632 \0645\0646 \0627\0644\0645\0633\0627\0639\062F \0627\0644\0630\0643\064A'
               else U&'\0637\0644\0628 \062D\062C\0632 \0645\0646 \0627\0644\0645\0633\0627\0639\062F \0627\0644\0630\0643\064A' end,
          v_note, now(), 'open',
          jsonb_strip_nulls(jsonb_build_object('source', 'ai_agent', 'conversation_id', p_conversation, 'name', v_name,
                                               'phone', v_phone, 'phone_verified', v_verified,
                                               'holder_id', case when v_contact <> v_holder then v_holder end,
                                               'relation', case when v_for_other then v_relation end,
                                               'doctor_id', v_doctor, 'branch_id', v_branch,
                                               'item_id', v_item, 'day', v_day, 'time', public._site_hhmm(v_time),
                                               'period_id', v_chosen.period_id, 'appointment_id', v_appt,
                                               'booking', coalesce(v_status, 'none'))));
  return jsonb_strip_nulls(jsonb_build_object('ok', true,
    'kind', case when v_status = 'booked' then 'booked' else 'requested' end, 'appointment_id', v_appt, 'day', v_day,
    'time', case when v_time is not null then public._site_hhmm(v_time) end,
    'period', case when v_time is null and v_chosen.pol <> 'walk_in'
                   then jsonb_build_object('from', public._site_hhmm(v_chosen.starts_min), 'to', public._site_hhmm(v_chosen.ends_min)) end,
    'number', case when v_status = 'booked' and v_mode = 'booking_order' then v_no end,
    'for', case when v_for_other then v_person_name end));
end;
$$;
revoke execute on function public.ai_agent_book(uuid, uuid, jsonb, text, boolean) from public, anon, authenticated;
grant execute on function public.ai_agent_book(uuid, uuid, jsonb, text, boolean) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- M8: opt-out words on an inbound message withdraw permission and queue a confirmation; AI jobs as before.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public._is_opt_out(p_text text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select lower(regexp_replace(btrim(coalesce(p_text, '')), '[[:space:][:punct:]]+', ' ', 'g')) in (
    'stop', 'stop all', 'unsubscribe', 'opt out', 'optout', 'cancel messages',
    U&'\0627\0644\063A\0627\0621', U&'\0625\0644\063A\0627\0621', U&'\0648\0642\0641', U&'\0627\064A\0642\0627\0641',
    U&'\0625\064A\0642\0627\0641', U&'\0627\0644\063A\0627\0621 \0627\0644\0627\0634\062A\0631\0627\0643',
    U&'\0625\0644\063A\0627\0621 \0627\0644\0627\0634\062A\0631\0627\0643', U&'\0645\0634 \0639\0627\064A\0632 \0631\0633\0627\064A\0644',
    U&'\0645\062A\0628\0639\062A\0644\064A\0634 \0631\0633\0627\064A\0644', U&'\0627\0648\0642\0641 \0627\0644\0631\0633\0627\064A\0644')
$$;

create or replace function public._ai_agent_on_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ai_agent_settings;
  cv public.conversations;
  i public.channel_identities;
begin
  if new.direction = 'in' and new.kind = 'text' and public._is_opt_out(new.body) then
    select * into cv from public.conversations where id = new.conversation_id;
    select * into i from public.channel_identities where id = cv.identity_id;
    if i.id is not null and i.permission is distinct from 'withdrawn' then
      update public.channel_identities set permission = 'withdrawn', permission_at = now(), permission_source = 'stop',
             updated_at = now() where id = i.id;
      if i.channel = 'whatsapp' and i.address like '+%' then
        update public.channel_consents set status = 'refused', source = 'patient_request', changed_at = now(), updated_at = now()
         where org_id = new.org_id and channel = 'whatsapp' and address = i.address and deleted_at is null;
        if not found then
          insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
          values (gen_random_uuid(), new.org_id, 'whatsapp', i.address, 'refused', 'patient_request', now());
        end if;
      end if;
      perform public._ai_job_add(new.org_id, 'optout', new.conversation_id, null, interval '0');
    end if;
    return null;
  end if;
  select * into s from public.ai_agent_settings where org_id = new.org_id;
  if s.id is null then return null; end if;
  if new.direction = 'in' then
    update public.conversations set ai_followups = 0 where id = new.conversation_id and ai_followups <> 0;
    if not s.enabled then return null; end if;
    select * into cv from public.conversations where id = new.conversation_id;
    if cv.ai_state = 'handover' or (cv.ai_state = 'paused' and (cv.ai_paused_until is null or cv.ai_paused_until > now())) then
      return null;
    end if;
    if (select count(*) from public.messages m where m.conversation_id = new.conversation_id and m.by_ai
          and m.occurred_at > now() - interval '24 hours') >= 40 then
      perform public.ai_agent_handover(new.conversation_id, 'ai_limit', false);
      return null;
    end if;
    perform public._ai_job_add(new.org_id, 'reply', new.conversation_id, null, interval '4 seconds');
  elsif new.direction = 'out' and not new.by_ai and new.sender_member_id is not null and s.auto_pause then
    update public.conversations
       set ai_state = 'paused', ai_paused_until = now() + make_interval(mins => s.pause_minutes), updated_at = now()
     where id = new.conversation_id
       and (ai_state in ('auto', 'handover') or (ai_state = 'paused' and ai_paused_until is not null));
  end if;
  return null;
exception when others then
  return null;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- M6: settings, knowledge and quota notes for settings.clinic only (usage counts stay visible to the clinic).
-- ---------------------------------------------------------------------------------------------------------------
alter policy ai_agent_settings_select on public.ai_agent_settings
  using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'settings.clinic'));
alter policy ai_kb_documents_select on public.ai_kb_documents
  using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'settings.clinic'));
alter policy ai_agent_quotas_select on public.ai_agent_quotas
  using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'settings.clinic'));
revoke select on public.ai_agent_quotas from authenticated;
grant select (id, org_id, messages, comments, warn_pct, hard_stop, usd_cap_micro, updated_at) on public.ai_agent_quotas
  to authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- L9: the platform's AI settings: numeric prices, sane model names, request budget, USD cap.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.platform_agent_set(p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  k text;
  v jsonb;
begin
  perform public.admin_assert();
  if jsonb_typeof(p_value) is distinct from 'object' or octet_length(p_value::text) > 4000
     or (p_value ? 'models' and jsonb_typeof(p_value -> 'models') <> 'object')
     or (p_value ? 'prices' and jsonb_typeof(p_value -> 'prices') <> 'object')
     or (p_value ? 'quota' and jsonb_typeof(p_value -> 'quota') <> 'object')
     or (p_value ? 'rpm' and (jsonb_typeof(p_value -> 'rpm') <> 'number' or (p_value ->> 'rpm')::numeric not between 1 and 10000)) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  for k, v in select * from jsonb_each(coalesce(p_value -> 'models', '{}')) loop
    if jsonb_typeof(v) <> 'string' or v #>> '{}' !~ '^[a-z0-9][a-z0-9.\-]{2,79}$' then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
  end loop;
  for k, v in select * from jsonb_each(coalesce(p_value -> 'prices', '{}')) loop
    if jsonb_typeof(v) <> 'object' or k !~ '^[a-z0-9][a-z0-9.\-]{2,79}$'
       or exists (select 1 from jsonb_each(v) e where e.key not in ('in', 'cached', 'out')
                    or jsonb_typeof(e.value) <> 'number' or (e.value #>> '{}')::numeric < 0) then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
  end loop;
  if exists (select 1 from jsonb_each(coalesce(p_value -> 'quota', '{}')) e
              where e.key in ('messages', 'comments', 'warn_pct', 'usd_month')
                and e.value <> 'null'::jsonb and (jsonb_typeof(e.value) <> 'number' or (e.value #>> '{}')::numeric < 0)) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.platform_settings (key, value)
  values ('ai_agent', p_value - array(select k2 from jsonb_object_keys(p_value) k2
                                       where k2 not in ('models', 'prices', 'quota', 'test_daily', 'enabled', 'rpm')))
  on conflict (key) do update set value = excluded.value, updated_at = now();
  perform public.admin_log('ai_agent_set', null, '{}'::jsonb);
  return public._ai_agent_cfg();
end;
$$;
