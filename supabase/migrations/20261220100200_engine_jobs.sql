-- Growth engine part 2 (specs/017, M3): the one-minute tick and the nightly job run the engine for every clinic.
-- Both functions are replaced whole, copied from their live definitions (specs/016 M3, unchanged since) with the
-- engine's parts added after 016's. The Edge Functions are called through pg_net only when there is work:
--   * flow-send when an automatic WhatsApp send is due (at most once a minute),
--   * ai-rate when a clinic is past its end of day with conversations waiting and AI budget left (once a minute),
--   * platform-admin spend_reconcile once a night (decision 2).
-- Each call carries the header x-engine-secret with the Vault secret `engine_secret` (made here once); the functions
-- check it with engine_secret_ok(). The functions' base URL is the platform setting `engine_functions_url`
-- (https://<project>.supabase.co/functions/v1), set by the owner; while it is missing nothing is called.
-- Shape of the call (pg_net from cron) is trial T3 of specs/017 quickstart.md.

create extension if not exists pg_net with schema extensions;

do $do$
begin
  if not exists (select 1 from vault.secrets where name = 'engine_secret') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'engine_secret',
                                'specs/017: the secret growth_tick sends to flow-send, ai-rate and platform-admin');
  end if;
end
$do$;

-- One Edge Function call, at most once a minute per function; false when it was not made.
create or replace function public._engine_call(p_name text, p_path text, p_body jsonb)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text := (select s.value #>> '{}' from public.platform_settings s where s.key = 'engine_functions_url');
  v_secret text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = 'engine_secret');
begin
  if nullif(v_url, '') is null or v_secret is null then
    return false;
  end if;
  if exists (select 1 from public.engine_calls c where c.name = p_name and c.at > now() - interval '55 seconds') then
    return false;
  end if;
  insert into public.engine_calls (name, at) values (p_name, now())
  on conflict (name) do update set at = excluded.at;
  perform net.http_post(url := rtrim(v_url, '/') || '/' || p_path, body := coalesce(p_body, '{}'::jsonb),
                        headers := jsonb_build_object('Content-Type', 'application/json', 'x-engine-secret', v_secret),
                        timeout_milliseconds := 2000);
  return true;
end;
$$;
revoke all on function public._engine_call(text, text, jsonb) from public, anon, authenticated;

-- Is any clinic waiting for AI ratings now (past its end of day, budget left)? Research R27.
create or replace function public._engine_ai_due()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.ai_settings a where a.id = 1 and a.enabled and a.key_secret_id is not null
                   and (a.paused_until is null or a.paused_until < now())
                   and coalesce((select sum(u.requests) from public.ai_usage u where u.day = current_date), 0) < a.daily_requests)
     and exists (
       select 1 from public.conversations cv join public.organizations o on o.id = cv.org_id
        where cv.needs_rating and (cv.rating_claim_at is null or cv.rating_claim_at < now() - interval '5 minutes')
          and public._engine_switch_on(cv.org_id, 'ai')
          and (cv.rating_priority = 3
               or cv.last_message_at < ((date_trunc('day', now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))
                                        + make_interval(hours => coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 0)))
                                        at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))
                  and now() >= ((date_trunc('day', now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))
                                 + make_interval(hours => coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 0)))
                                at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))))
$$;
revoke all on function public._engine_ai_due() from public, anon, authenticated;

create or replace function public.growth_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.channel_connections set status = 'broken', broken_reason = 'token_expired', updated_at = now()
   where deleted_at is null and token_expires_at is not null and token_expires_at <= now()
     and (status <> 'broken' or broken_reason is distinct from 'token_expired');
  update public.channel_connections set broken_reason = 'token_expiring', updated_at = now()
   where deleted_at is null and status = 'connected' and broken_reason is null
     and token_expires_at is not null and token_expires_at > now() and token_expires_at <= now() + interval '14 days';
  update public.channel_connections set broken_reason = null, updated_at = now()
   where deleted_at is null and status = 'connected' and broken_reason = 'token_expiring'
     and (token_expires_at is null or token_expires_at > now() + interval '14 days');

  -- specs/017: the engine. A failure here never undoes the token checks above; it is written once an hour.
  begin
    perform public.engine_process_queue(500, null);
    perform public.engine_advance(1000, null);
    if exists (select 1 from public.flow_sends s where s.state = 'queued' and s.method = 'wa_auto' and s.due_at <= now()) then
      perform public._engine_call('flow-send', 'flow-send', '{}'::jsonb);
    end if;
    if public._engine_ai_due() then
      perform public._engine_call('ai-rate', 'ai-rate', '{}'::jsonb);
    end if;
  exception when others then
    if not exists (select 1 from public.platform_audit a where a.action = 'engine_error' and a.at > now() - interval '1 hour') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'engine_error', null, jsonb_build_object('sqlstate', sqlstate, 'message', left(sqlerrm, 300)));
    end if;
  end;
end;
$$;

create or replace function public.growth_nightly()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  n int;
  k int;
  v_recent int := 0;
  v_raw int := 0;
  v_ended int := 0;
  v_summed int := 0;
  v_temps int := 0;
  v_engine int := 0;
  v_kept int := 0;
  r record;
begin
  for k in 1 .. 20 loop
    update public.messages set is_recent = false
     where id in (select id from public.messages where is_recent and occurred_at < now() - interval '30 days' limit 5000);
    get diagnostics n = row_count; v_recent := v_recent + n;
    exit when n < 5000;
  end loop;
  for k in 1 .. 20 loop
    update public.conversations set is_recent = false
     where id in (select id from public.conversations
                  where is_recent and coalesce(last_message_at, created_at) < now() - interval '30 days' limit 5000);
    get diagnostics n = row_count; v_recent := v_recent + n;
    exit when n < 5000;
  end loop;

  for k in 1 .. 20 loop
    delete from public.wa_raw_events
     where id in (select id from public.wa_raw_events where received_at < now() - interval '7 days' limit 5000);
    get diagnostics n = row_count; v_raw := v_raw + n;
    exit when n < 5000;
  end loop;

  for r in
    select ct.org_id, ct.contact_id, ct.tag_id from public.contact_tags ct
     where ct.expires_at is not null and ct.expires_at < now()
    union
    select ct.org_id, ct.contact_id, ct.tag_id from public.contact_tags ct
      join public.tags t on t.id = ct.tag_id and t.kind = 'stage' and t.stage = 'lead'
      join public.contacts c on c.id = ct.contact_id and c.lifecycle <> 'lead'
    limit 100000
  loop
    perform public._untag(r.org_id, r.contact_id, r.tag_id, 'ended', 'system', 'growth_nightly');
    v_ended := v_ended + 1;
  end loop;

  with old as (
    delete from public.tag_history
     where id in (select id from public.tag_history where at < date_trunc('month', now()) - interval '12 months' limit 50000)
    returning org_id, tag_id, date_trunc('month', at)::date as month, action
  ), agg as (
    select org_id, tag_id, month, count(*) filter (where action = 'added') a,
           count(*) filter (where action = 'removed') rm, count(*) filter (where action = 'ended') e
      from old group by 1, 2, 3
  )
  insert into public.tag_history_monthly (org_id, tag_id, month, added, removed, ended)
  select org_id, tag_id, month, a, rm, e from agg
  on conflict (org_id, tag_id, month) do update set added = tag_history_monthly.added + excluded.added,
    removed = tag_history_monthly.removed + excluded.removed, ended = tag_history_monthly.ended + excluded.ended;
  get diagnostics v_summed = row_count;

  with m as (
    select c.identity_id, m.direction, m.state, m.delivered_at, m.read_at,
           lag(m.direction) over (partition by m.conversation_id order by m.occurred_at) as prev_dir
      from public.messages m join public.conversations c on c.id = m.conversation_id
     where m.occurred_at > now() - interval '90 days' and m.deleted_at is null
  ), s as (
    select identity_id,
           count(*) filter (where direction = 'out' and state not in ('queued', 'failed', 'manual_pending')) sent,
           count(*) filter (where direction = 'out' and delivered_at is not null) delivered,
           count(*) filter (where direction = 'out' and read_at is not null) read,
           count(*) filter (where direction = 'in' and prev_dir = 'out') replied
      from m group by identity_id
  )
  update public.channel_identities i set
    sent_90 = coalesce(s.sent, 0), delivered_90 = coalesce(s.delivered, 0),
    read_90 = coalesce(s.read, 0), replied_90 = coalesce(s.replied, 0)
  from (select i2.id, s.sent, s.delivered, s.read, s.replied
          from public.channel_identities i2 left join s on s.identity_id = i2.id) s
  where i.id = s.id and (i.sent_90, i.delivered_90, i.read_90, i.replied_90)
        is distinct from (coalesce(s.sent, 0), coalesce(s.delivered, 0), coalesce(s.read, 0), coalesce(s.replied, 0));

  for r in select id from public.channel_identities where deleted_at is null loop
    perform public.set_engagement(r.id);
  end loop;
  for r in select distinct i.contact_id from public.channel_identities i
            where i.contact_id is not null and i.deleted_at is null loop
    perform public.set_temperature(r.contact_id);
    v_temps := v_temps + 1;
  end loop;

  -- specs/017: the engine's night.
  -- "Every night" and "birthday" events, only for clinics with a listener (a rule or a flow waiting for them).
  for r in select l.org_id from public.engine_listeners l where l.event_key = 'every_night' loop
    insert into public.engine_queue (org_id, contact_id, event_key, data, occurred_at)
    select r.org_id, c.id, 'every_night', '{}'::jsonb, now() from public.contacts c
     where c.org_id = r.org_id and c.deleted_at is null and c.lifecycle not in ('merged', 'archived')
     limit 50000;
    get diagnostics n = row_count; v_engine := v_engine + n;
  end loop;
  for r in select l.org_id from public.engine_listeners l where l.event_key = 'birthday' loop
    insert into public.engine_queue (org_id, contact_id, event_key, data, occurred_at)
    select r.org_id, c.id, 'birthday', jsonb_build_object('birth_date', c.birth_date), now() from public.contacts c
     where c.org_id = r.org_id and c.deleted_at is null and c.lifecycle not in ('merged', 'archived')
       and c.birth_date is not null and not coalesce(c.birth_date_is_estimate, false)
       and to_char(c.birth_date, 'MM-DD') = to_char(public._engine_day(r.org_id), 'MM-DD');
    get diagnostics n = row_count; v_engine := v_engine + n;
  end loop;

  -- What devices keep: runs live or ended in the last 90 days; tasks open or done in the last 90 days.
  for k in 1 .. 20 loop
    update public.flow_runs set is_recent = false
     where id in (select id from public.flow_runs where is_recent and ended_at < now() - interval '90 days' limit 5000);
    get diagnostics n = row_count;
    exit when n < 5000;
  end loop;
  update public.flow_tasks set is_recent = false
   where is_recent and status <> 'open' and coalesce(done_at, updated_at) < now() - interval '90 days';

  -- Life rules of the new tables (data-model.md "Retention").
  for k in 1 .. 20 loop
    delete from public.engine_queue
     where id in (select id from public.engine_queue where processed_at < now() - interval '7 days' limit 5000);
    get diagnostics n = row_count; v_kept := v_kept + n;
    exit when n < 5000;
  end loop;
  delete from public.engine_seen where at < now() - interval '12 months';
  update public.rules ru set fired_30d = x.n
    from (select r2.id, (select count(*) from public.rule_fires f where f.rule_id = r2.id and f.skipped_reason is null
                           and f.at > now() - interval '30 days')::int as n
            from public.rules r2) x
   where ru.id = x.id and ru.fired_30d is distinct from x.n;
  delete from public.rule_fires where at < now() - interval '90 days';
  update public.flow_sends set variables = null
   where variables is not null and created_at < now() - interval '30 days';
  update public.flow_tasks t set send_id = null
   where t.send_id in (select s.id from public.flow_sends s where s.created_at < now() - interval '12 months');
  delete from public.flow_sends where created_at < now() - interval '12 months';
  update public.flow_tasks t set run_id = null
   where t.run_id in (select x.id from public.flow_runs x where x.ended_at < now() - interval '12 months');
  delete from public.flow_runs x where x.ended_at < now() - interval '12 months'
     and not exists (select 1 from public.flow_sends s where s.run_id = x.id);
  delete from public.flow_step_stats where day < (now() - interval '24 months')::date;
  delete from public.spend_days where day < (now() - interval '24 months')::date;
  delete from public.ai_usage where day < (now() - interval '24 months')::date;
  with old as (
    delete from public.conversation_ratings where at < date_trunc('month', now()) - interval '12 months'
    returning org_id, date_trunc('month', at)::date as month, source, grade
  )
  insert into public.conversation_ratings_monthly (org_id, month, source, grade, n)
  select org_id, month, source, grade, count(*) from old group by 1, 2, 3, 4
  on conflict (org_id, month, source, grade) do update set n = conversation_ratings_monthly.n + excluded.n;

  -- contacts.live_flows repair, and the owner's spend line rolled to the new day and month.
  update public.contacts c set live_flows = coalesce(x.n, 0)
    from (select c2.id, (select count(*) from public.flow_runs r2 where r2.contact_id = c2.id
                           and r2.status in ('active', 'waiting') and not r2.is_test)::smallint as n
            from public.contacts c2
           where c2.live_flows > 0
              or exists (select 1 from public.flow_runs r3 where r3.contact_id = c2.id and r3.status in ('active', 'waiting'))) x
   where c.id = x.id and c.live_flows is distinct from x.n;
  update public.messaging_settings ms set
    spend_today_usd_micro = case when ms.spend_day is distinct from public._engine_day(ms.org_id) then 0
                                 else ms.spend_today_usd_micro end,
    spend_month_usd_micro = case when date_trunc('month', coalesce(ms.spend_day, date '2000-01-01'))
                                      is distinct from date_trunc('month', public._engine_day(ms.org_id)) then 0
                                 else ms.spend_month_usd_micro end,
    spend_day = public._engine_day(ms.org_id), updated_at = now()
   where ms.spend_day is distinct from public._engine_day(ms.org_id);

  -- The nightly reconciliation with Meta's pricing analytics (platform-admin spend_reconcile).
  perform public._engine_call('spend_reconcile', 'platform-admin', jsonb_build_object('action', 'spend_reconcile'));

  delete from cron.job_run_details where end_time < now() - interval '7 days';

  return jsonb_build_object('recent_cleared', v_recent, 'raw_deleted', v_raw, 'tags_ended', v_ended,
                            'history_summed', v_summed, 'temperatures_checked', v_temps,
                            'engine_events', v_engine, 'queue_deleted', v_kept);
end;
$$;

revoke all on function public.growth_nightly() from public, anon, authenticated;
revoke all on function public.growth_tick() from public, anon, authenticated;
