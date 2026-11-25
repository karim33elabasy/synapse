-- Growth engine part 4 (specs/019, M1): the tables of station 7 (growth reports), the milestone and report-group
-- columns on existing tables, the permission reports.growth (needs inbox.view and automation.view), the per-clinic
-- growth settings, the platform-wide default thresholds and the six presets' report groups.
--
-- Writers:
--   * merge_row (devices): growth_alerts.hidden_until/by, growth_suggestion_marks (insert), flow_tasks (insert with
--     a suggestion_key), opportunities.lost_reason_code, flows.report_group. The routes are in M2.
--   * server triggers (M2): contacts.talked_at / ready_at, flow_runs.report_group / reached_at / stopped_at /
--     in_reports, flow_step_stats.stopped.
--   * the server functions of M3–M10: everything else.
-- Synced: growth_settings (every member, `clinic` stream); growth_months, growth_alerts, growth_suggestion_marks
--   (`growth` stream for reports.growth, `ads` stream for reports.money_ads, row by row); growth_weekly_reports
--   (`ads` stream). RLS requires the same permissions row by row.
-- Server only (RLS on, no policy, grants revoked): wa_quality_readings.
-- Safe to run again and purely additive: policies are created only when missing, stamp triggers with
-- `create or replace trigger`. The audit_log check extension (a constraint rebuild) is its own file,
-- 20270105100110_growth_audit_actions.sql, so this file can be applied on its own.

-- 1. Settings: one row per clinic.
create table if not exists public.growth_settings (
  id                  uuid primary key,
  org_id              uuid not null unique references public.organizations (id),
  start_date          date,
  start_set_by        uuid references auth.users (id),
  start_set_at        timestamptz,
  week_start          smallint not null default 6 check (week_start between 1 and 7),
  thresholds          jsonb not null default '{}'::jsonb check (jsonb_typeof(thresholds) = 'object'),
  last_daily_at       timestamptz,
  last_daily_day      date,
  months_prepared_at  timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now()
);
create index if not exists growth_settings_start_set_by_idx on public.growth_settings (start_set_by);

-- 2. Closed months prepared nightly (research R6): "earned" parts for reports.money_ads, "counts" for reports.growth.
create table if not exists public.growth_months (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  month               date not null check (extract(day from month) = 1),
  kind                text not null check (kind in ('earned', 'counts')),
  part                text not null check (part in ('ads', 'flows_new', 'brought_back', 'spend_ads', 'spend_messages',
                                                     'brought_back_people', 'leads', 'bookings', 'arrivals', 'funnel')),
  amount_minor        bigint,
  people              integer check (people is null or people >= 0),
  details             jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object'),
  still_counting      boolean not null default false,
  prepared_at         timestamptz not null default now(),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint growth_months_key unique (org_id, month, kind, part),
  constraint growth_months_part_kind check (
    (kind = 'earned' and part in ('ads', 'flows_new', 'brought_back', 'spend_ads', 'spend_messages'))
    or (kind = 'counts' and part in ('brought_back_people', 'leads', 'bookings', 'arrivals', 'funnel') and amount_minor is null))
);

-- 3. Alerts (FR-028 to FR-033): one open row per clinic, kind and subject.
create table if not exists public.growth_alerts (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  kind                text not null check (kind in ('ad_no_result', 'late_messages', 'noshow_rising', 'tracking',
                                                     'wa_quality', 'weekly_ready')),
  audience            text not null check (audience in ('money_ads', 'growth')),
  subject_key         text not null check (char_length(subject_key) between 1 and 80),
  subject_label       text check (subject_label is null or char_length(subject_label) <= 200),
  reason              text check (reason is null or reason in ('ad_ids_missing', 'spend_stale', 'ads_broken',
                                                                 'whatsapp_broken', 'medium', 'low', 'dropped', 'limit_down',
                                                                 'no_lead', 'cost_no_booking')),
  numbers             jsonb not null default '{}'::jsonb check (jsonb_typeof(numbers) = 'object'),
  opened_at           timestamptz not null default now(),
  opened_day          date not null,
  last_seen_day       date not null,
  closed_at           timestamptz,
  hidden_until        timestamptz,
  hidden_by           uuid references public.members (id),
  is_recent           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  -- Ad alerts and the weekly notice are for reports.money_ads; late messages, no-shows and the number for
  -- reports.growth; tracking either (about ads or spend → money_ads, WhatsApp → growth).
  constraint growth_alerts_audience_kind check (
    (kind in ('ad_no_result', 'weekly_ready') and audience = 'money_ads')
    or (kind in ('late_messages', 'noshow_rising', 'wa_quality') and audience = 'growth')
    or kind = 'tracking')
);
create unique index if not exists growth_alerts_open_once
  on public.growth_alerts (org_id, kind, subject_key) where closed_at is null;
create index if not exists growth_alerts_org_opened_idx on public.growth_alerts (org_id, opened_at desc);
create index if not exists growth_alerts_hidden_by_idx on public.growth_alerts (hidden_by);
create index if not exists growth_alerts_created_by_idx on public.growth_alerts (created_by);
create index if not exists growth_alerts_updated_by_idx on public.growth_alerts (updated_by);
create index if not exists growth_alerts_device_idx on public.growth_alerts (device_id);

-- 4. Suggestion marks (insert only): "Done" / "Not now" hides a rule for 14 days (FR-039).
create table if not exists public.growth_suggestion_marks (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  rule_key            text not null check (rule_key in ('answer_faster', 'turn_on_race', 'turn_on_reminders', 'call_ready',
                                                         'recall_not_booked', 'plan_not_done', 'service_no_next_step',
                                                         'weak_ad', 'change_message', 'old_balances')),
  subject_key         text not null default '' check (char_length(subject_key) <= 80),
  mark                text not null check (mark in ('done', 'not_now')),
  until               timestamptz not null,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid not null references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb
);
create index if not exists growth_suggestion_marks_rule_idx
  on public.growth_suggestion_marks (org_id, rule_key, created_at desc);
create index if not exists growth_suggestion_marks_created_by_idx on public.growth_suggestion_marks (created_by);
create index if not exists growth_suggestion_marks_updated_by_idx on public.growth_suggestion_marks (updated_by);
create index if not exists growth_suggestion_marks_device_idx on public.growth_suggestion_marks (device_id);

-- 5. Weekly reports, frozen once prepared (FR-040 to FR-044); only late_entries and is_recent change.
create table if not exists public.growth_weekly_reports (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  week_start          date not null,
  week_end            date not null,
  state               text not null check (state in ('ready', 'no_activity', 'clinic_off')),
  figures             jsonb not null default '{}'::jsonb check (jsonb_typeof(figures) = 'object'),
  alerts              jsonb not null default '[]'::jsonb check (jsonb_typeof(alerts) = 'array'),
  suggestions         jsonb not null default '[]'::jsonb
                      check (jsonb_typeof(suggestions) = 'array' and jsonb_array_length(suggestions) <= 3),
  prepared_at         timestamptz not null default now(),
  late_entries        integer not null default 0 check (late_entries >= 0),
  is_recent           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint growth_weekly_reports_week_key unique (org_id, week_start),
  constraint growth_weekly_reports_seven_days check (week_end = week_start + 6)
);

-- 6. The WhatsApp number's daily readings (FR-032, research R16); server only, 90 days.
create table if not exists public.wa_quality_readings (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  connection_id       uuid not null references public.channel_connections (id),
  read_at             timestamptz not null default now(),
  quality             text not null check (quality in ('high', 'medium', 'low', 'unknown')),
  quality_raw         text check (quality_raw is null or char_length(quality_raw) <= 20),
  limit_tier          text check (limit_tier is null or char_length(limit_tier) <= 30),
  throughput          text check (throughput is null or char_length(throughput) <= 30),
  status              text check (status is null or char_length(status) <= 30),
  name_status         text check (name_status is null or char_length(name_status) <= 30),
  source              text not null default 'poll' check (source in ('poll', 'team', 'sample')),
  created_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now()
);
create index if not exists wa_quality_readings_connection_idx on public.wa_quality_readings (connection_id, read_at desc);
create index if not exists wa_quality_readings_org_idx on public.wa_quality_readings (org_id, read_at desc);

-- 7. New columns on existing tables.
alter table public.contacts
  add column if not exists talked_at timestamptz,
  add column if not exists ready_at timestamptz;

alter table public.opportunities
  add column if not exists lost_reason_code text
    constraint opportunities_lost_reason_code_check check (lost_reason_code is null or lost_reason_code in
      ('price', 'other_clinic', 'far_or_timing', 'fear', 'later', 'no_answer', 'wrong_number', 'not_interested', 'other'));

alter table public.flows
  add column if not exists report_group text not null default 'care'
    constraint flows_report_group_check check (report_group in ('new_leads', 'bring_back', 'next_treatment', 'care')),
  add column if not exists report_group_by uuid references public.members (id),
  add column if not exists report_group_at timestamptz;
create index if not exists flows_report_group_by_idx on public.flows (report_group_by);

alter table public.flow_runs
  add column if not exists report_group text
    constraint flow_runs_report_group_check check (report_group is null or report_group in
      ('new_leads', 'bring_back', 'next_treatment', 'care')),
  add column if not exists reached_at timestamptz,
  add column if not exists stopped_at timestamptz,
  add column if not exists in_reports boolean not null default false;
create index if not exists flow_runs_in_reports_idx on public.flow_runs (org_id) where in_reports;
create index if not exists flow_runs_contact_entered_idx on public.flow_runs (contact_id, entered_at);

alter table public.flow_step_stats
  add column if not exists stopped integer not null default 0
    constraint flow_step_stats_stopped_check check (stopped >= 0);

alter table public.flow_tasks
  add column if not exists suggestion_key text
    constraint flow_tasks_suggestion_key_check check (suggestion_key is null or suggestion_key in
      ('answer_faster', 'turn_on_race', 'turn_on_reminders', 'call_ready', 'recall_not_booked', 'plan_not_done',
       'service_no_next_step', 'weak_ad', 'change_message', 'old_balances'));
create unique index if not exists flow_tasks_suggestion_open_once
  on public.flow_tasks (org_id, contact_id, suggestion_key) where status = 'open' and suggestion_key is not null;

-- 8. Stamps, RLS, publication. Policies are created when missing.
do $do$
declare
  t text;
  v_policy text;
begin
  foreach t in array array['growth_settings', 'growth_months', 'growth_alerts', 'growth_suggestion_marks',
                           'growth_weekly_reports', 'wa_quality_readings'] loop
    execute format('create or replace trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
  end loop;

  foreach t in array array['growth_settings', 'growth_months', 'growth_alerts', 'growth_suggestion_marks',
                           'growth_weekly_reports'] loop
    v_policy := case t
      -- Every member of the clinic (start date, week start, thresholds; no money).
      when 'growth_settings' then 'org_id in (select public.my_org_ids())'
      -- Row by row: "earned" for reports.money_ads, "counts" for reports.growth.
      when 'growth_months' then 'org_id in (select public.my_org_ids()) and case kind when ''earned''
             then public.has_permission(org_id, ''reports.money_ads'') else public.has_permission(org_id, ''reports.growth'') end'
      when 'growth_alerts' then 'org_id in (select public.my_org_ids()) and case audience when ''money_ads''
             then public.has_permission(org_id, ''reports.money_ads'') else public.has_permission(org_id, ''reports.growth'') end'
      when 'growth_suggestion_marks' then 'org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''reports.growth'')'
      else 'org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''reports.money_ads'')' end;
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = t || '_select') then
      execute format('create policy %I on public.%I for select to authenticated using (%s)', t || '_select', t, v_policy);
    end if;
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
end
$do$;
revoke all on public.wa_quality_readings from anon, authenticated;

-- 9. Settings seed: the start date (decision 5) is the earliest of the clinic's first WhatsApp connection and its
--    first activated flow, as a clinic date; null until one exists (growth_daily fills it later, M7).
create or replace function public._growth_start_date(p_org uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select (least(
            (select min(c.created_at) from public.channel_connections c
              where c.org_id = p_org and c.phone_number_id is not null),
            (select min(f.activated_at) from public.flows f where f.org_id = p_org and f.activated_at is not null))
          at time zone coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org),
                                'Africa/Cairo'))::date
$$;
revoke all on function public._growth_start_date(uuid) from public, anon, authenticated;

insert into public.growth_settings (id, org_id, start_date)
select public._uuid_v5(o.id::text || 'growth_settings'), o.id, public._growth_start_date(o.id)
  from public.organizations o
on conflict (org_id) do nothing;

do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text,jsonb,uuid,text,text)'::regprocedure);
  v_anchor text := $a$
  return v_org;
end;$a$;
begin
  if v_def like '%(growth)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'create_clinic anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, $a$
  -- (growth) the growth settings row, with the id every device computes (specs/019 M1).
  insert into public.growth_settings (id, org_id)
  values (public._uuid_v5(v_org::text || 'growth_settings'), v_org)
  on conflict (org_id) do nothing;
$a$ || v_anchor);
end;
$mig$;

-- 10. Default thresholds of FR-031 / FR-036 (decision 11). A clinic overrides keys in growth_settings.thresholds
--     (console only, M10).
insert into public.platform_settings (key, value)
values ('growth_thresholds', '{
  "ad_no_result_days": 3, "ad_cost_multiple": 3, "ad_cost_window_days": 14,
  "late_min_conversations": 5, "late_share_pct": 20, "late_single_hours": 4,
  "noshow_window_days": 14, "noshow_min": 5, "noshow_points": 10, "noshow_base_weeks": 8, "noshow_min_weeks": 4,
  "tracking_share_pct": 50, "spend_stale_hours": 48,
  "msg_min_sent": 40, "msg_stop_pct": 5, "msg_read_pct": 60, "msg_reply_pct": 5,
  "sugg_race_min_leads": 5, "sugg_race_days": 14, "sugg_reminder_noshow_pct": 10, "sugg_reminder_days": 30,
  "sugg_ready_hours": 48, "sugg_recall_min": 5, "sugg_recall_days": 14, "sugg_plan_days": 30,
  "sugg_service_min": 10, "sugg_service_days": 30, "sugg_weak_ad_multiple": 2, "sugg_weak_ad_days": 14,
  "sugg_debt_days": 30, "hide_alert_days": 7, "hide_suggestion_days": 14, "went_quiet_days": 30,
  "flow_window_days": 120, "ad_window_days": 90}'::jsonb)
on conflict (key) do nothing;

-- The clinic's effective thresholds: the platform defaults with the clinic's overrides (numbers only).
create or replace function public.growth_thresholds(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select s.value from public.platform_settings s where s.key = 'growth_thresholds'), '{}'::jsonb)
         || coalesce((select jsonb_object_agg(e.key, e.value) from public.growth_settings g,
                             jsonb_each(g.thresholds) e
                       where g.org_id = p_org and jsonb_typeof(e.value) = 'number'), '{}'::jsonb)
$$;
revoke all on function public.growth_thresholds(uuid) from public, anon, authenticated;

-- 11. Permission reports.growth (group reports). It requires inbox.view and automation.view (decision 17): the
--     Growth screens read those streams' rows, so no row reaches a device that did not get it already. The owner
--     template is every catalogue key; platform_team_member gives the Synapse team every key; existing roles are
--     backfilled below.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor text := $a$('reports.money_ads', 'reports', array[]::text[], true)$a$;
begin
  if v_def like '%reports.growth%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'permission_catalogue anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$,
    ('reports.growth', 'reports', array['inbox.view', 'automation.view'], true)$a$);
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public._check_role_input(uuid,text,text[],jsonb,uuid)'::regprocedure);
  v_anchor text := $a$  v_reason := public.role_permissions_valid(p_perms);$a$;
begin
  if v_def like '%(growth)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_check_role_input anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (growth) the Growth screens read the Inbox and Automation rows (specs/019 R13).
  if 'reports.growth' = any (coalesce(p_perms, array[]::text[]))
     and not (array['inbox.view', 'automation.view'] <@ coalesce(p_perms, array[]::text[])) then
    raise exception 'growth_needs_inbox_automation' using errcode = 'P0001';
  end if;
$a$ || v_anchor);
end;
$mig$;

-- A copy keeps reports.growth only together with the two permissions it needs.
do $mig$
declare
  v_def text := pg_get_functiondef('public.copy_role(uuid,uuid,text)'::regprocedure);
  v_anchor1 text := $a$where v = 'true' and k <> 'reports.money_ads'),$a$;
  v_anchor2 text := $a$v_src.permissions - 'reports.money_ads',$a$;
  v_keep text := $a$(v_src.permissions ->> 'inbox.view' = 'true' and v_src.permissions ->> 'automation.view' = 'true')$a$;
begin
  if v_def like '%reports.growth%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor1, ''))) / length(v_anchor1) <> 1
     or (length(v_def) - length(replace(v_def, v_anchor2, ''))) / length(v_anchor2) <> 1 then
    raise exception 'copy_role anchor not found exactly once (growth)';
  end if;
  v_def := replace(v_def, v_anchor1,
    $a$where v = 'true' and k <> 'reports.money_ads' and (k <> 'reports.growth' or $a$ || v_keep || $a$)),$a$);
  v_def := replace(v_def, v_anchor2,
    $a$v_src.permissions - 'reports.money_ads' - (case when $a$ || v_keep || $a$ then '' else 'reports.growth' end),$a$);
  execute v_def;
end;
$mig$;

update public.roles r set permissions = r.permissions || '{"reports.growth": true}'::jsonb
 where r.key in ('owner', 'synapse_team') and not (r.permissions ? 'reports.growth');

-- 12. Report groups (FR-024, research R14). Suggested from the preset the flow came from (its content names the
--     flow's group), else from the first rule that enters it, else 'care' (never counted: the safe side).
create or replace function public._growth_group_of_event(p_event text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_event = 'lead_created' then 'new_leads'
    when p_event in ('service_recorded', 'diagnosis_recorded') then 'next_treatment'
    when p_event = 'every_night' then 'bring_back'
    else 'care' end
$$;
revoke all on function public._growth_group_of_event(text) from public, anon, authenticated;

create or replace function public._growth_preset_group(p_preset uuid, p_flow_key text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  -- The preset's flow of the same key (a clinic copy may carry a suffix: <key>_2), else its only flow.
  select g from (
    select e ->> 'report_group' as g,
           case when e ->> 'key' = p_flow_key then 0
                when p_flow_key like (e ->> 'key') || '\_%' then 1
                when jsonb_array_length(p.content -> 'flows') = 1 then 2 end as rank
      from public.presets p, jsonb_array_elements(coalesce(p.content -> 'flows', '[]'::jsonb)) e
     where p.id = p_preset) x
   where rank is not null and g in ('new_leads', 'bring_back', 'next_treatment', 'care')
   order by rank
   limit 1
$$;
revoke all on function public._growth_preset_group(uuid, text) from public, anon, authenticated;

create or replace function public._growth_suggest_group(p_flow uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select public._growth_preset_group(f.preset_id, f.key) from public.flows f where f.id = p_flow and f.preset_id is not null),
    (select public._growth_group_of_event(r.event_key)
       from public.flows f
       join public.rules r on r.org_id = f.org_id and r.deleted_at is null
        and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id))
      where f.id = p_flow
      order by r.created_at, r.id
      limit 1),
    'care')
$$;
revoke all on function public._growth_suggest_group(uuid) from public, anon, authenticated;

-- Each preset's flows carry their group (Sherif checks them, owner action B3).
update public.presets p
   set content = jsonb_set(p.content, '{flows}', (
         select jsonb_agg(case when m.grp is null or f ? 'report_group' then f
                               else f || jsonb_build_object('report_group', m.grp) end order by e.ord)
           from jsonb_array_elements(p.content -> 'flows') with ordinality e(f, ord)
           left join (values ('race_72h', 'new_leads'), ('appointment_reminders', 'care'),
                             ('recall_6_months', 'bring_back'), ('crown_after_root_canal', 'next_treatment'),
                             ('post_procedure', 'care'), ('no_show_follow_up', 'bring_back')) as m(key, grp)
             on m.key = e.f ->> 'key')),
       updated_at = now()
 where jsonb_typeof(p.content -> 'flows') = 'array' and jsonb_array_length(p.content -> 'flows') > 0
   and exists (select 1 from jsonb_array_elements(p.content -> 'flows') x
                where not (x ? 'report_group')
                  and x ->> 'key' in ('race_72h', 'appointment_reminders', 'recall_6_months', 'crown_after_root_canal',
                                      'post_procedure', 'no_show_follow_up'));

-- Existing flows: the suggestion, unless someone already chose (report_group_by).
update public.flows f
   set report_group = public._growth_suggest_group(f.id)
 where f.report_group_by is null and f.report_group is distinct from public._growth_suggest_group(f.id);

-- A preset applied to a clinic copies each flow's group; a preset saved from a clinic flow keeps it.
do $mig$
declare
  v_def text := pg_get_functiondef('public.preset_apply(uuid,uuid,text)'::regprocedure);
  v_anchor1 text := $a$goal_conditions, preset_id)$a$;
  v_anchor2 text := $a$'{}'::jsonb, p.id);$a$;
begin
  if v_def like '%(growth)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor1, ''))) / length(v_anchor1) <> 1
     or (length(v_def) - length(replace(v_def, v_anchor2, ''))) / length(v_anchor2) <> 1 then
    raise exception 'preset_apply anchor not found exactly once (growth)';
  end if;
  v_def := replace(v_def, v_anchor1, $a$goal_conditions, preset_id, report_group)$a$);
  v_def := replace(v_def, v_anchor2, $a$'{}'::jsonb, p.id,
            -- (growth) the flow's report group from the preset (specs/019 R14), else the safe side.
            case when e ->> 'report_group' in ('new_leads', 'bring_back', 'next_treatment', 'care')
                 then e ->> 'report_group' else 'care' end);$a$);
  execute v_def;
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.preset_save(uuid,uuid,text,text,text,text,text,text,text)'::regprocedure);
  v_anchor text := $a$'reply_stops', f.reply_stops, 'goal_event', f.goal_event,$a$;
begin
  if v_def like '%report_group%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'preset_save anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$ 'report_group', f.report_group,$a$);
end;
$mig$;
