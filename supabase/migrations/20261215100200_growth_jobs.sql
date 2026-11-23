-- Growth engine part 1 (specs/016, M3): the nightly job and the one-minute tick, one pg_cron job each for all clinics.
-- Work is done in batches of 5,000 rows (at most 20 batches per step) so one night never holds long locks.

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
  r record;
begin
  -- 1. "Last 30 days" flags (sync rules cannot use time functions).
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

  -- 2. Raw webhook bodies are kept 7 days.
  for k in 1 .. 20 loop
    delete from public.wa_raw_events
     where id in (select id from public.wa_raw_events where received_at < now() - interval '7 days' limit 5000);
    get diagnostics n = row_count; v_raw := v_raw + n;
    exit when n < 5000;
  end loop;

  -- 3. Temporary tags that ran out, and lead-stage tags on people who are no longer leads.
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

  -- 4. Tag history older than 12 months becomes monthly counts.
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

  -- 5. 90-day counters, recounted from the messages themselves.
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

  -- 6. Engagement and temperature depend on time passing ("engaged" lasts 14 days; hot/warm/cold by days).
  for r in select id from public.channel_identities where deleted_at is null loop
    perform public.set_engagement(r.id);
  end loop;
  for r in select distinct i.contact_id from public.channel_identities i
            where i.contact_id is not null and i.deleted_at is null loop
    perform public.set_temperature(r.contact_id);
    v_temps := v_temps + 1;
  end loop;

  -- 7. pg_cron's own history.
  delete from cron.job_run_details where end_time < now() - interval '7 days';

  return jsonb_build_object('recent_cleared', v_recent, 'raw_deleted', v_raw, 'tags_ended', v_ended,
                            'history_summed', v_summed, 'temperatures_checked', v_temps);
end;
$$;

-- Every minute: connections whose token runs out within 14 days get a warning; an expired token breaks them.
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
end;
$$;

revoke all on function public.growth_nightly() from public, anon, authenticated;
revoke all on function public.growth_tick() from public, anon, authenticated;

do $do$
begin
  perform cron.unschedule(jobid) from cron.job where jobname in ('growth-nightly', 'growth-tick');
  perform cron.schedule('growth-nightly', '15 1 * * *', 'select public.growth_nightly()');
  perform cron.schedule('growth-tick', '* * * * *', 'select public.growth_tick()');
end
$do$;
