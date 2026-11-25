-- Growth reports (specs/019, M9, US7): the weekly report (FR-040 to FR-044, research R21).
--
--   growth_weekly_prepare(org, week_start date)
--       one growth_weekly_reports row per clinic and week (id _uuid_v5(org || 'weekly' || week_start), unique key);
--       a second call for the same week changes nothing and answers {skipped: 'exists'}. The row keeps, frozen:
--         figures      earned (the week and the week before: total, parts, people, still counting), earned since the
--                      start date to the week's end (total, parts, people), leads, bookings, arrivals, revenue, ad
--                      spend and ROAS (null with no ad account), message cost, unanswered (conversations, late, late
--                      share), no-show rate (no-shows ÷ appointments due, cancellations left out, permille) and the
--                      WhatsApp number's quality at the end of each week — each figure with `this` and `before`
--                      (growth_report's comparison, the week before);
--         alerts       the alerts open at some time during the week (kind, audience, subject, reason, numbers,
--                      opened day, closed);
--         suggestions  the top 3 of _growth_suggestions at preparation (rule, subject, label, count, money at stake,
--                      estimate, button, numbers; no people);
--         state        `clinic_off` (the clinic's `growth` switch off or its licence cannot write: nothing worked
--                      out), `no_activity` (no lead, booking, arrival, revenue or earned money in the week), else
--                      `ready`;
--       and opens the owner's notice: a `weekly_ready` growth_alerts row (audience money_ads, subject the week
--       start), closing the notice of an earlier week. Server only: growth_daily (M7) calls it on the week's first
--       day for the week before; the console (M10) and pgTAP call it directly.
--   growth_late_entries()   (replaces M7's stub; called by growth_nightly) for the reports of the last 8 weeks: the
--       money rows (payments, deposits, refunds, credit), appointments and queue tickets dated in the week (clinic
--       dates) that reached the server after the report was prepared; updates `late_entries` only when it changed
--       (the only column of a report that ever changes, FR-042). It also closes the `weekly_ready` notices opened 7
--       days ago or more (an update; nothing is removed).
--
-- Nothing about the weekly report leaves the app (FR-043): the notice is a synced alert row the PC turns into a bell
-- line and the Windows notice.
-- Additive only: functions (create or replace); nothing is removed. Safe to run again. Needs M1–M8.

create or replace function public.growth_weekly_prepare(p_org uuid, p_week_start date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_id uuid;
  v_we date;
  v_on boolean;
  v_state text;
  v_rep jsonb := '{}'::jsonb;
  v_d jsonb;
  v_e jsonb;
  v_eb jsonb;
  v_es jsonb;
  v_start date;
  v_fig jsonb := '{}'::jsonb;
  v_alerts jsonb := '[]'::jsonb;
  v_sugg jsonb := '[]'::jsonb;
  v_ns_this record;
  v_ns_before record;
  v_today date;
  v_n int;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_tz is null or p_week_start is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_id := public._uuid_v5(p_org::text || 'weekly' || p_week_start::text);
  if exists (select 1 from public.growth_weekly_reports r where r.org_id = p_org and r.week_start = p_week_start) then
    return jsonb_build_object('skipped', 'exists', 'id', v_id);
  end if;
  v_we := p_week_start + 6;
  v_today := (now() at time zone v_tz)::date;
  v_on := public._engine_switch_on(p_org, 'growth')
          and coalesce((public._licence_compute(p_org, now())).can_write, false);

  if not v_on then
    v_state := 'clinic_off';
  else
    v_rep := public._growth_report(p_org, p_week_start, v_we, null, array['dashboard'], true, now());
    v_d := v_rep -> 'dashboard';
    v_e := public._growth_earned(p_org, p_week_start, v_we, null, false);
    v_eb := public._growth_earned(p_org, p_week_start - 7, p_week_start - 1, null, false);
    select g.start_date into v_start from public.growth_settings g where g.org_id = p_org;
    if v_start is not null and v_start <= v_we then
      v_es := public._growth_earned(p_org, v_start, v_we, null, false);
    end if;

    select count(*) filter (where ap.date >= p_week_start) as due,
           count(*) filter (where ap.date >= p_week_start and ap.status = 'no_show') as ns
      into v_ns_this
      from public.appointments ap
     where ap.org_id = p_org and ap.deleted_at is null and ap.status <> 'cancelled'
       and ap.date between p_week_start and v_we;
    select count(*) as due, count(*) filter (where ap.status = 'no_show') as ns
      into v_ns_before
      from public.appointments ap
     where ap.org_id = p_org and ap.deleted_at is null and ap.status <> 'cancelled'
       and ap.date between p_week_start - 7 and p_week_start - 1;

    v_fig := jsonb_build_object(
      'earned', jsonb_build_object(
        'this', (v_e #>> '{total,amount_minor}')::bigint, 'before', (v_eb #>> '{total,amount_minor}')::bigint,
        'people_this', (v_e #>> '{total,people}')::int, 'people_before', (v_eb #>> '{total,people}')::int,
        'parts_this', (select jsonb_object_agg(k, (v_e #>> array['parts', k, 'amount_minor'])::bigint)
                         from unnest(array['ads', 'flows_new', 'brought_back']) k),
        'parts_before', (select jsonb_object_agg(k, (v_eb #>> array['parts', k, 'amount_minor'])::bigint)
                           from unnest(array['ads', 'flows_new', 'brought_back']) k),
        'still_counting', coalesce((v_e ->> 'still_counting')::boolean, false)),
      'earned_since_start', case when v_es is null then null else jsonb_build_object(
        'from', v_start, 'amount_minor', (v_es #>> '{total,amount_minor}')::bigint,
        'people', (v_es #>> '{total,people}')::int,
        'parts', (select jsonb_object_agg(k, (v_es #>> array['parts', k, 'amount_minor'])::bigint)
                    from unnest(array['ads', 'flows_new', 'brought_back']) k)) end,
      'leads', v_d -> 'leads',
      'bookings', v_d -> 'bookings',
      'arrivals', v_d -> 'arrivals',
      'revenue_minor', v_d -> 'revenue_minor',
      'ads_connected', coalesce((v_d ->> 'ads_connected')::boolean, false),
      'spend_minor', v_d -> 'spend_minor',
      'roas_x1000', v_d -> 'roas_x1000',
      'message_cost_minor', public._growth_cmp((v_e ->> 'message_cost_minor')::bigint,
                                               (v_eb ->> 'message_cost_minor')::bigint),
      'unanswered', jsonb_build_object(
        'conversations', public._growth_cmp(
          (public._growth_period_figures(p_org, p_week_start, v_we, null, false, now()) #>> '{replies,conversations}')::bigint,
          (public._growth_period_figures(p_org, p_week_start - 7, p_week_start - 1, null, false, now())
             #>> '{replies,conversations}')::bigint),
        'late_share_permille', public._growth_cmp((v_d #>> '{unanswered,late_share_permille}')::bigint,
                                                  (v_d #>> '{unanswered,late_share_before_permille}')::bigint),
        'median_first_reply_minutes', v_d #> '{unanswered,median_first_reply_minutes}'),
      'noshow_permille', public._growth_cmp(
          case when v_ns_this.due > 0 then (v_ns_this.ns * 1000 / v_ns_this.due)::bigint end,
          case when v_ns_before.due > 0 then (v_ns_before.ns * 1000 / v_ns_before.due)::bigint end)
        || jsonb_build_object('no_shows', v_ns_this.ns, 'due', v_ns_this.due),
      'wa_quality', (
        select jsonb_build_object(
          'this', (select r.quality from public.wa_quality_readings r where r.connection_id = c.id
                     and r.read_at < (v_we + 1)::timestamp at time zone v_tz order by r.read_at desc limit 1),
          'before', (select r.quality from public.wa_quality_readings r where r.connection_id = c.id
                       and r.read_at < p_week_start::timestamp at time zone v_tz order by r.read_at desc limit 1))
          from public.channel_connections c
         where c.org_id = p_org and c.channel = 'whatsapp' and c.deleted_at is null
         order by (c.status = 'connected') desc, c.created_at limit 1));

    v_alerts := coalesce((
      select jsonb_agg(jsonb_build_object('kind', a.kind, 'audience', a.audience, 'subject_key', a.subject_key,
                                          'subject_label', a.subject_label, 'reason', a.reason, 'numbers', a.numbers,
                                          'opened_day', a.opened_day, 'closed_at', a.closed_at)
                       order by a.opened_day, a.kind, a.subject_key)
        from public.growth_alerts a
       where a.org_id = p_org and a.kind <> 'weekly_ready' and a.opened_day <= v_we
         and (a.closed_at is null or a.closed_at >= p_week_start::timestamp at time zone v_tz)), '[]'::jsonb);

    v_sugg := coalesce((
      select jsonb_agg(s.e - 'people' - 'marked' order by s.n)
        from jsonb_array_elements(public._growth_suggestions(p_org, now(), true, false)) with ordinality s(e, n)
       where s.n <= 3), '[]'::jsonb);

    v_state := case when coalesce((v_fig #>> '{leads,this}')::bigint, 0) = 0
                     and coalesce((v_fig #>> '{bookings,this}')::bigint, 0) = 0
                     and coalesce((v_fig #>> '{arrivals,this}')::bigint, 0) = 0
                     and coalesce((v_fig #>> '{revenue_minor,this}')::bigint, 0) = 0
                     and coalesce((v_fig #>> '{earned,this}')::bigint, 0) = 0
                    then 'no_activity' else 'ready' end;
  end if;

  insert into public.growth_weekly_reports (id, org_id, week_start, week_end, state, figures, alerts, suggestions,
                                            prepared_at)
  values (v_id, p_org, p_week_start, v_we, v_state, v_fig, v_alerts, v_sugg, clock_timestamp())
  on conflict (org_id, week_start) do nothing;
  get diagnostics v_n = row_count;
  if v_n = 0 then
    return jsonb_build_object('skipped', 'exists', 'id', v_id);
  end if;

  -- The owner's notice (FR-043): one open weekly_ready row, the latest week's (an older week prepared later, e.g.
  -- from the console, opens none).
  if not exists (select 1 from public.growth_weekly_reports r where r.org_id = p_org and r.week_start > p_week_start) then
    update public.growth_alerts a set closed_at = now(), updated_at = now()
     where a.org_id = p_org and a.kind = 'weekly_ready' and a.closed_at is null and a.subject_key <> p_week_start::text;
    insert into public.growth_alerts (org_id, kind, audience, subject_key, subject_label, numbers, opened_at, opened_day,
                                      last_seen_day)
    values (p_org, 'weekly_ready', 'money_ads', p_week_start::text, null,
            jsonb_build_object('week_start', p_week_start, 'week_end', v_we, 'state', v_state,
                               'earned_minor', (v_fig #>> '{earned,this}')::bigint),
            now(), v_today, v_today)
    on conflict (org_id, kind, subject_key) where closed_at is null do nothing;
  end if;

  return jsonb_build_object('id', v_id, 'week_start', p_week_start, 'state', v_state);
end;
$$;
comment on function public.growth_weekly_prepare(uuid, date) is
  'specs/019 R21, FR-040 to FR-044: prepares and freezes the clinic''s weekly report once (a repeat does nothing) and opens the owner''s weekly_ready notice. Server only.';

create or replace function public.growth_late_entries()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer := 0;
  v_k integer;
begin
  with w as (
    select r.id, r.org_id, r.week_start, r.week_end, r.prepared_at, r.late_entries,
           coalesce(nullif(o.timezone, ''), 'Africa/Cairo') as tz
      from public.growth_weekly_reports r join public.organizations o on o.id = r.org_id
     where r.week_start >= current_date - 63),
  c as (
    select w.id, w.late_entries,
           (select count(*) from public.payments p
             where p.org_id = w.org_id and p.server_received_at > w.prepared_at
               and (p.paid_at at time zone w.tz)::date between w.week_start and w.week_end)
         + (select count(*) from public.appointments a
             where a.org_id = w.org_id and a.server_received_at > w.prepared_at
               and a.date between w.week_start and w.week_end)
         + (select count(*) from public.queue_tickets q
             where q.org_id = w.org_id and q.server_received_at > w.prepared_at
               and q.date between w.week_start and w.week_end) as n
      from w)
  update public.growth_weekly_reports r set late_entries = c.n, updated_at = now()
    from c where r.id = c.id and c.n is distinct from c.late_entries;
  get diagnostics v_n = row_count;

  update public.growth_alerts a set closed_at = now(), updated_at = now()
   where a.kind = 'weekly_ready' and a.closed_at is null and a.opened_at <= now() - interval '7 days';
  get diagnostics v_k = row_count;
  return v_n;
end;
$$;
comment on function public.growth_late_entries() is
  'specs/019 R21, FR-042: recounts the entries that reached the server after each recent weekly report was prepared (only late_entries changes) and closes week-old weekly notices. Server only (growth_nightly).';

revoke all on function public.growth_weekly_prepare(uuid, date) from public, anon, authenticated;
revoke all on function public.growth_late_entries() from public, anon, authenticated;
grant execute on function public.growth_weekly_prepare(uuid, date) to service_role;
grant execute on function public.growth_late_entries() to service_role;
