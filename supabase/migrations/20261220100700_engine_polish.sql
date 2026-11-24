-- Growth engine (specs/017, Phase 11 / T054), migration M8: polish.
--   1. create_clinic seeds the clinic's engagement_settings row (spec 016 seeded it only for the clinics that existed
--      then), so a clinic made after 016 can save its temperature settings (intent_weight, hot_min, warm_min) instead
--      of _grow_settings falling back to the defaults. Same id as 016's backfill and the device
--      (_uuid_v5(org || 'engagement_settings')); any clinic still without a row gets one.
--   2. A call task the server makes (a flow's task step in engine_advance / _engine_dispatch, a rule's task action in
--      _engine_rule_actions) takes the other language's title when one is blank, so a step with only an Arabic title
--      no longer makes a task with an empty English title. Open tasks already made that way are repaired.
--   3. Advisors (T054): a covering index for every foreign key of the 017 tables that had none (and messages.flow_id,
--      the column 017 added to messages).
-- Live functions are patched at exact anchors: an anchor must be found exactly once, a function already carrying
-- the marker (engine_polish) is skipped. Nothing is dropped, deleted or truncated.

-- 1 and 2. Anchor patches.
do $mig$
declare
  f record;
  v_def text;
  v_new text;
  pairs text[];
begin
  for f in
    select * from (values
      ('public.create_clinic(text,jsonb,uuid,text,text)', array[
        array[$a$  insert into public.messaging_settings (id, org_id)
  values (public._uuid_v5(v_org::text || 'messaging_settings'), v_org)
  on conflict (org_id) do nothing;$a$,
              $a$  insert into public.messaging_settings (id, org_id)
  values (public._uuid_v5(v_org::text || 'messaging_settings'), v_org)
  on conflict (org_id) do nothing;
  -- (engine_polish) the temperature settings row, with the id the device and 016's backfill use.
  insert into public.engagement_settings (id, org_id)
  values (public._uuid_v5(v_org::text || 'engagement_settings'), v_org)
  on conflict (org_id) do nothing;$a$]]),
      ('public.engine_advance(integer,uuid)', array[
        array[$a$'call', st.task_title_en, st.task_title_ar, st.task_role_id$a$,
              $a$'call', /* (engine_polish) a blank title takes the other language's */
                coalesce(nullif(btrim(st.task_title_en), ''), st.task_title_ar),
                coalesce(nullif(btrim(st.task_title_ar), ''), st.task_title_en), st.task_role_id$a$]]),
      ('public._engine_dispatch(uuid,text)', array[
        array[$a$'call', st.task_title_en, st.task_title_ar, st.task_role_id$a$,
              $a$'call', /* (engine_polish) a blank title takes the other language's */
                coalesce(nullif(btrim(st.task_title_en), ''), st.task_title_ar),
                coalesce(nullif(btrim(st.task_title_ar), ''), st.task_title_en), st.task_role_id$a$]]),
      ('public._engine_rule_actions(public.rules,uuid,bigint,jsonb)', array[
        array[$a$left(a ->> 'title_en', 120)$a$,
              $a$left(coalesce(nullif(btrim(a ->> 'title_en'), ''), a ->> 'title_ar'), 120) /* (engine_polish) */$a$],
        array[$a$left(a ->> 'title_ar', 120)$a$,
              $a$left(coalesce(nullif(btrim(a ->> 'title_ar'), ''), a ->> 'title_en'), 120)$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_polish)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_polish)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;

-- 1. Every clinic has its engagement_settings row.
insert into public.engagement_settings (id, org_id)
select public._uuid_v5(o.id::text || 'engagement_settings'), o.id
from public.organizations o
where not exists (select 1 from public.engagement_settings e where e.org_id = o.id)
on conflict do nothing;

-- 2. Open call tasks already made with a blank title in one language.
update public.flow_tasks t
set title_en = case when nullif(btrim(t.title_en), '') is null then t.title_ar else t.title_en end,
    title_ar = case when nullif(btrim(t.title_ar), '') is null then t.title_en else t.title_ar end
where t.status = 'open'
  and t.deleted_at is null
  and (nullif(btrim(t.title_en), '') is null and nullif(btrim(t.title_ar), '') is not null
       or nullif(btrim(t.title_ar), '') is null and nullif(btrim(t.title_en), '') is not null);

-- 3. Covering indexes for the foreign keys the performance advisor listed on the 017 tables.
create index if not exists flow_sends_org_fk_idx on public.flow_sends (org_id);
create index if not exists flow_step_stats_org_fk_idx on public.flow_step_stats (org_id);
create index if not exists flow_steps_created_by_fk_idx on public.flow_steps (created_by);
create index if not exists flow_steps_updated_by_fk_idx on public.flow_steps (updated_by);
create index if not exists flow_steps_device_fk_idx on public.flow_steps (device_id);
create index if not exists flow_tasks_flow_fk_idx on public.flow_tasks (flow_id);
create index if not exists flow_versions_org_fk_idx on public.flow_versions (org_id);
create index if not exists flow_versions_created_by_fk_idx on public.flow_versions (created_by);
create index if not exists flow_versions_updated_by_fk_idx on public.flow_versions (updated_by);
create index if not exists flow_versions_device_fk_idx on public.flow_versions (device_id);
create index if not exists flows_created_by_fk_idx on public.flows (created_by);
create index if not exists flows_updated_by_fk_idx on public.flows (updated_by);
create index if not exists flows_device_fk_idx on public.flows (device_id);
create index if not exists message_templates_created_by_fk_idx on public.message_templates (created_by);
create index if not exists message_templates_updated_by_fk_idx on public.message_templates (updated_by);
create index if not exists message_templates_device_fk_idx on public.message_templates (device_id);
create index if not exists message_templates_submitted_by_fk_idx on public.message_templates (submitted_by);
create index if not exists messaging_settings_created_by_fk_idx on public.messaging_settings (created_by);
create index if not exists messaging_settings_updated_by_fk_idx on public.messaging_settings (updated_by);
create index if not exists messaging_settings_device_fk_idx on public.messaging_settings (device_id);
create index if not exists rules_created_by_fk_idx on public.rules (created_by);
create index if not exists rules_updated_by_fk_idx on public.rules (updated_by);
create index if not exists rules_device_fk_idx on public.rules (device_id);
create index if not exists messages_flow_fk_idx on public.messages (flow_id);
