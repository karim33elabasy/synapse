-- Growth engine (specs/017, Phase 9 / US7 T042), migration M7: the platform side of the engine.
--   * Who acts for Synapse: platform_actor(org) is the platform admin behind the caller, either the admin's own
--     console session or the hidden "Synapse team" member of that clinic (team-enter); _platform_need() refuses
--     everyone else with not_allowed. A server session (service role, or a direct database session such as the seed
--     script's) is trusted.
--   * Presets (FR-045): blueprints that use keys, never ids. preset_save(org, flow) makes one from a clinic flow with
--     what it uses (its templates, tags and the rules that enter it); preset_save_blueprint(json) loads one from a
--     file (supabase/seed/presets, tool/seed_presets.py); preset_apply(org, preset) writes new rows with new ids into
--     the clinic: tags reused by key, templates draft, flows paused, rules draft, departments matched by the preset's
--     department_hint, items by their preset key or name, roles by key. platform_preset_list / _get / _archive for
--     the console and the app's Presets tab.
--   * Spend (decision 2): platform_spend_list (per clinic: today against the cap, the month, the 80% / 100% alerts,
--     the last reconciliation difference) and spend_set_cap, the only way to change the daily cap (platform admins,
--     platform_audit). spend_reconcile_targets / spend_reconcile_save for platform-admin's nightly spend_reconcile
--     (Meta's pricing analytics; server only).
--   * Console: price table (platform_price_list / _set), AI settings (platform_ai_get / _set / _set_key to Vault,
--     platform_ai_usage) and platform_engine_status.
-- Nothing is dropped, deleted or truncated. Every function is security definer with an empty search_path, revoked
-- from public and anon; server-only ones also from authenticated.

-- 1. Who acts for Synapse.

create or replace function public._platform_trusted()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') in ('', 'service_role')
$$;
revoke all on function public._platform_trusted() from public, anon, authenticated;

-- The platform admin behind the caller: the admin's own session, or the hidden Synapse team member of p_org whose
-- sign-in name is synapse.<admin>.<clinic> (team-enter). Null for anyone else.
create or replace function public.platform_actor(p_org uuid default null)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select pa.user_id from public.platform_admins pa where pa.user_id = (select auth.uid())),
    (select pa.user_id
       from public.members m
       join public.roles r on r.id = m.role_id and r.org_id = m.org_id and r.key = 'synapse_team'
       join public.platform_admins pa
         on m.sign_in_name = 'synapse.' || left(pa.user_id::text, 8) || '.' || left(m.org_id::text, 8)
      where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active and m.is_system
      limit 1))
$$;
revoke all on function public.platform_actor(uuid) from public, anon;
grant execute on function public.platform_actor(uuid) to authenticated;

-- The actor, or not_allowed. p_team: the hidden Synapse team member of p_org may act too (presets in the app).
create or replace function public._platform_need(p_org uuid, p_team boolean)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v uuid;
begin
  if public._platform_trusted() then
    return null;
  end if;
  if public.is_platform_admin() then
    return (select auth.uid());
  end if;
  if p_team and p_org is not null then
    v := public.platform_actor(p_org);
    if v is not null then
      return v;
    end if;
  end if;
  raise exception 'not_allowed' using errcode = 'P0001';
end;
$$;
revoke all on function public._platform_need(uuid, boolean) from public, anon, authenticated;

-- 2. Presets: references by key.

-- A clinic's item by the preset's reference: its preset key, else its name in any language (case ignored).
create or replace function public._preset_item(p_org uuid, p_ref text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select ci.id from public.catalog_items ci
   where ci.org_id = p_org and ci.deleted_at is null and nullif(btrim(p_ref), '') is not null
     and (ci.preset_key = p_ref or lower(btrim(ci.name)) = lower(btrim(p_ref))
          or exists (select 1 from jsonb_each_text(coalesce(ci.name_i18n, '{}'::jsonb)) n
                      where lower(btrim(n.value)) = lower(btrim(p_ref))))
   order by (ci.preset_key = p_ref) desc nulls last, ci.is_active desc, ci.created_at
   limit 1
$$;
revoke all on function public._preset_item(uuid, text) from public, anon, authenticated;

-- A clinic's department for a hint of specialty words ("dental, أسنان"): a department whose preset key or name
-- holds one of the words.
create or replace function public._preset_department(p_org uuid, p_hint text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select d.id from public.departments d
   cross join lateral (select lower(btrim(w)) w from regexp_split_to_table(coalesce(p_hint, ''), '[,;|]+|\s+') w) x
   where d.org_id = p_org and d.deleted_at is null and d.is_active and char_length(x.w) >= 3
     and (lower(coalesce(d.preset_key, '')) = x.w or position(x.w in lower(d.name)) > 0
          or exists (select 1 from jsonb_each_text(coalesce(d.name_i18n, '{}'::jsonb)) n
                      where position(x.w in lower(n.value)) > 0))
   order by (lower(coalesce(d.preset_key, '')) = x.w) desc, d.created_at
   limit 1
$$;
revoke all on function public._preset_department(uuid, text) from public, anon, authenticated;

-- One reference turned from an id to a key ('out', saving) or from a key to an id ('in', applying). Groups: tags,
-- flows, items, departments, roles, templates. p_map holds the keys made by this apply ({"tags": {key: id}, ...}).
-- Null when nothing matches.
create or replace function public._preset_ref(p_org uuid, p_dir text, p_group text, p_val text, p_map jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if nullif(btrim(coalesce(p_val, '')), '') is null then
    return null;
  end if;
  if p_dir = 'out' then
    return case p_group
      when 'tags' then (select t.key from public.tags t where t.id::text = p_val and t.org_id = p_org)
      when 'flows' then (select f.key from public.flows f where f.id::text = p_val and f.org_id = p_org)
      when 'items' then (select coalesce(ci.preset_key, ci.name) from public.catalog_items ci
                          where ci.id::text = p_val and ci.org_id = p_org)
      when 'departments' then (select coalesce(d.preset_key, d.name) from public.departments d
                                where d.id::text = p_val and d.org_id = p_org)
      when 'roles' then (select r.key from public.roles r where r.id::text = p_val and r.org_id = p_org)
      when 'templates' then (select t.key from public.message_templates t where t.id::text = p_val and t.org_id = p_org)
    end;
  end if;
  if p_map -> p_group ? p_val then
    return p_map -> p_group ->> p_val;
  end if;
  return case p_group
    when 'tags' then (select t.id::text from public.tags t where t.org_id = p_org and t.key = p_val and t.deleted_at is null)
    when 'flows' then (select f.id::text from public.flows f where f.org_id = p_org and f.key = p_val
                         and f.deleted_at is null and f.state <> 'archived')
    when 'items' then public._preset_item(p_org, p_val)::text
    when 'departments' then public._preset_department(p_org, p_val)::text
    when 'roles' then (select r.id::text from public.roles r where r.org_id = p_org and r.key = p_val and r.deleted_at is null)
  end;
end;
$$;
revoke all on function public._preset_ref(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- A condition tree with its references turned (tags, event_tag → tags; in_flow → flows; event_item → items;
-- department → departments). A value that matches nothing becomes "missing:<value>": it never matches and shows.
create or replace function public._preset_tree(p_org uuid, p_dir text, p_tree jsonb, p_map jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_group text;
  v_field text;
  v_list jsonb := '[]'::jsonb;
  e jsonb;
  x text;
  v_to text;
begin
  if p_tree is null or jsonb_typeof(p_tree) <> 'object' then
    return p_tree;
  end if;
  if p_tree ? 'all' or p_tree ? 'any' then
    v_field := case when p_tree ? 'all' then 'all' else 'any' end;
    for e in select * from jsonb_array_elements(coalesce(p_tree -> v_field, '[]'::jsonb)) loop
      v_list := v_list || jsonb_build_array(public._preset_tree(p_org, p_dir, e, p_map));
    end loop;
    return p_tree || jsonb_build_object(v_field, v_list);
  end if;
  v_field := p_tree ->> 'field';
  v_group := case v_field when 'tags' then 'tags' when 'event_tag' then 'tags' when 'in_flow' then 'flows'
                          when 'event_item' then 'items' when 'department' then 'departments' end;
  if v_group is null or not (p_tree ? 'value') then
    return p_tree;
  end if;
  for x in select case when jsonb_typeof(p_tree -> 'value') = 'array' then v.value #>> '{}' else p_tree ->> 'value' end
             from jsonb_array_elements(case when jsonb_typeof(p_tree -> 'value') = 'array' then p_tree -> 'value'
                                             else jsonb_build_array(p_tree -> 'value') end) v loop
    if v_field = 'in_flow' and x in ('any', 'care', 'sales') or x like 'missing:%' then
      v_to := x;
    else
      v_to := coalesce(public._preset_ref(p_org, p_dir, v_group, x, p_map), 'missing:' || x);
    end if;
    v_list := v_list || to_jsonb(v_to);
  end loop;
  return p_tree || jsonb_build_object('value',
    case when jsonb_typeof(p_tree -> 'value') = 'array' then v_list else v_list -> 0 end);
end;
$$;
revoke all on function public._preset_tree(uuid, text, jsonb, jsonb) from public, anon, authenticated;

-- A free key in the clinic: the key itself, else key_2, key_3… (cut to the column's limit).
create or replace function public._preset_free_key(p_org uuid, p_table text, p_key text, p_max int)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text;
  v_taken boolean;
begin
  for n in 1 .. 99 loop
    v := case when n = 1 then left(p_key, p_max) else left(p_key, p_max - 3) || '_' || n end;
    execute format('select exists (select 1 from public.%I where org_id = $1 and key = $2 and deleted_at is null)',
                   p_table) into v_taken using p_org, v;
    if not v_taken then
      return v;
    end if;
  end loop;
  raise exception 'invalid_value' using errcode = 'P0001';
end;
$$;
revoke all on function public._preset_free_key(uuid, text, text, integer) from public, anon, authenticated;

-- The shape a blueprint must have before it is stored: problems as a list (empty when right).
create or replace function public._preset_problems(p_content jsonb)
returns text[]
language plpgsql
immutable
security definer
set search_path = ''
as $$
declare
  v text[] := '{}';
  e jsonb;
  s jsonb;
  v_keys text[];
begin
  if jsonb_typeof(p_content) <> 'object' then
    return array['content_not_object'];
  end if;
  for e in select * from jsonb_array_elements(coalesce(p_content -> 'tags', '[]'::jsonb)) loop
    if coalesce(e ->> 'key', '') !~ '^[a-z0-9_]{2,60}$' or nullif(btrim(coalesce(e ->> 'name_en', '')), '') is null then
      v := v || ('tag:' || coalesce(e ->> 'key', '?'));
    end if;
  end loop;
  for e in select * from jsonb_array_elements(coalesce(p_content -> 'templates', '[]'::jsonb)) loop
    if coalesce(e ->> 'key', '') !~ '^[a-z][a-z0-9_]{1,40}$' or coalesce(e ->> 'kind', 'template') not in ('template', 'session')
       or ((coalesce(e ->> 'kind', 'template') = 'template') <> (e ->> 'category' is not null))
       or nullif(btrim(coalesce(e ->> 'body', '')), '') is null then
      v := v || ('template:' || coalesce(e ->> 'key', '?'));
    end if;
  end loop;
  for e in select * from jsonb_array_elements(coalesce(p_content -> 'flows', '[]'::jsonb)) loop
    select coalesce(array_agg(x ->> 'step_key'), '{}') into v_keys from jsonb_array_elements(coalesce(e -> 'steps', '[]'::jsonb)) x;
    if coalesce(e ->> 'key', '') !~ '^[a-z][a-z0-9_]{1,40}$' or coalesce(e ->> 'kind', '') not in ('care', 'sales')
       or jsonb_typeof(e -> 'steps') <> 'array' or jsonb_array_length(e -> 'steps') not between 1 and 200
       or cardinality(v_keys) <> (select count(distinct k) from unnest(v_keys) k) then
      v := v || ('flow:' || coalesce(e ->> 'key', '?'));
      continue;
    end if;
    for s in select * from jsonb_array_elements(e -> 'steps') loop
      if coalesce(s ->> 'step_key', '') !~ '^[a-z0-9_]{1,40}$'
         or (s ->> 'next_key' is not null and not (s ->> 'next_key' = any (v_keys)))
         or (s ->> 'else_key' is not null and not (s ->> 'else_key' = any (v_keys))) then
        v := v || ('step:' || (e ->> 'key') || '.' || coalesce(s ->> 'step_key', '?'));
      end if;
    end loop;
  end loop;
  for e in select * from jsonb_array_elements(coalesce(p_content -> 'rules', '[]'::jsonb)) loop
    if coalesce(e ->> 'key', '') !~ '^[a-z][a-z0-9_]{1,40}$' or coalesce(e ->> 'event_key', '') !~ '^[a-z][a-z_]{1,40}$'
       or jsonb_array_length(coalesce(e -> 'actions', '[]'::jsonb)) > 5 then
      v := v || ('rule:' || coalesce(e ->> 'key', '?'));
    end if;
  end loop;
  return v;
end;
$$;
revoke all on function public._preset_problems(jsonb) from public, anon, authenticated;

-- Stores a blueprint by its key: a new key is version 1; a known key gets the new content and the next version
-- (the same content keeps its version). One platform_audit row says who and from what.
create or replace function public._preset_store(p_blueprint jsonb, p_actor uuid, p_org uuid, p_from jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := p_actor;
  v_content jsonb;
  v_problems text[];
  p public.presets;
  v_key text := p_blueprint ->> 'key';
begin
  if jsonb_typeof(p_blueprint) <> 'object' or coalesce(v_key, '') !~ '^[a-z][a-z0-9_]{1,60}$'
     or nullif(btrim(coalesce(p_blueprint ->> 'name_en', '')), '') is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_content := coalesce(p_blueprint -> 'content', p_blueprint - array['key', 'kind', 'name_en', 'name_ar',
    'description_en', 'description_ar', 'department_hint', 'country_hint', 'version']);
  v_problems := public._preset_problems(v_content);
  if cardinality(v_problems) > 0 then
    raise exception 'invalid_value' using errcode = 'P0001', detail = array_to_string(v_problems, ',');
  end if;
  select * into p from public.presets where key = v_key and archived_at is null for update;
  if p.id is null then
    insert into public.presets (key, kind, name_en, name_ar, description_en, description_ar, department_hint,
                                country_hint, version, content, updated_by)
    values (v_key, coalesce(p_blueprint ->> 'kind', 'bundle'), left(p_blueprint ->> 'name_en', 120),
            left(p_blueprint ->> 'name_ar', 120), left(p_blueprint ->> 'description_en', 1000),
            left(p_blueprint ->> 'description_ar', 1000), left(p_blueprint ->> 'department_hint', 200),
            nullif(upper(coalesce(p_blueprint ->> 'country_hint', '')), ''), 1, v_content, v_actor)
    returning * into p;
  else
    update public.presets set
      kind = coalesce(p_blueprint ->> 'kind', kind), name_en = left(p_blueprint ->> 'name_en', 120),
      name_ar = left(p_blueprint ->> 'name_ar', 120), description_en = left(p_blueprint ->> 'description_en', 1000),
      description_ar = left(p_blueprint ->> 'description_ar', 1000),
      department_hint = left(p_blueprint ->> 'department_hint', 200),
      country_hint = nullif(upper(coalesce(p_blueprint ->> 'country_hint', '')), ''),
      version = case when content = v_content then version else version + 1 end,
      content = v_content, updated_by = coalesce(v_actor, updated_by), updated_at = now()
     where id = p.id
    returning * into p;
  end if;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'preset_saved', p_org, jsonb_build_object('key', p.key, 'version', p.version)
                                          || coalesce(p_from, '{}'::jsonb));
  return jsonb_build_object('id', p.id, 'key', p.key, 'version', p.version);
end;
$$;
revoke all on function public._preset_store(jsonb, uuid, uuid, jsonb) from public, anon, authenticated;

-- A blueprint from a file (supabase/seed/presets through tool/seed_presets.py) or from the console: platform
-- admins and server sessions.
create or replace function public.preset_save_blueprint(p_blueprint jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  return public._preset_store(p_blueprint, public._platform_need(null, false), null,
                              '{"from": "blueprint"}'::jsonb);
end;
$$;
revoke all on function public.preset_save_blueprint(jsonb) from public, anon;
grant execute on function public.preset_save_blueprint(jsonb) to authenticated;

-- A blueprint from a clinic flow (its draft, else its live version) with what it uses: its templates, its tags,
-- and the rules that enter it. Stored by p_key (default the flow's key) as a "flow" preset.
create or replace function public.preset_save(p_org uuid, p_flow uuid, p_key text default null, p_name_en text default null,
  p_name_ar text default null, p_description_en text default null, p_description_ar text default null,
  p_department_hint text default null, p_country_hint text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(p_org, true);
  f public.flows;
  v_version uuid;
  v_steps jsonb := '[]'::jsonb;
  v_templates jsonb := '[]'::jsonb;
  v_rules jsonb := '[]'::jsonb;
  v_tags jsonb := '[]'::jsonb;
  v_blob text;
  v_out jsonb;
  st public.flow_steps;
  t public.message_templates;
  ru public.rules;
  a jsonb;
  v_actions jsonb;
  v_first uuid;
begin
  select * into f from public.flows where id = p_flow and org_id = p_org and deleted_at is null;
  if f.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_version := coalesce(f.draft_version_id, f.current_version_id);
  select first_step_id into v_first from public.flow_versions where id = v_version;
  if v_version is null or v_first is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  for st in select * from public.flow_steps s where s.version_id = v_version and s.deleted_at is null
             order by (s.id = v_first) desc, s.sort, s.step_key loop
    v_steps := v_steps || jsonb_build_array(jsonb_strip_nulls(
      (to_jsonb(st) - array['id', 'org_id', 'version_id', 'sort', 'next_step_id', 'else_step_id', 'template_id',
         'session_template_id', 'tag_id', 'task_role_id', 'notify_role_id', 'notify_member_id', 'target_flow_id',
         'subject_item_id', 'condition', 'created_at', 'updated_at', 'created_by', 'updated_by', 'device_id',
         'deleted_at', 'server_received_at', 'field_times'])
      || jsonb_build_object(
        'next_key', (select x.step_key from public.flow_steps x where x.id = st.next_step_id),
        'else_key', (select x.step_key from public.flow_steps x where x.id = st.else_step_id),
        'template_key', public._preset_ref(p_org, 'out', 'templates', st.template_id::text, null),
        'session_template_key', public._preset_ref(p_org, 'out', 'templates', st.session_template_id::text, null),
        'tag_key', public._preset_ref(p_org, 'out', 'tags', st.tag_id::text, null),
        'task_role_key', public._preset_ref(p_org, 'out', 'roles', st.task_role_id::text, null),
        'notify_role_key', public._preset_ref(p_org, 'out', 'roles', st.notify_role_id::text, null),
        'target_flow_key', public._preset_ref(p_org, 'out', 'flows', st.target_flow_id::text, null),
        'subject_item', public._preset_ref(p_org, 'out', 'items', st.subject_item_id::text, null),
        'condition', public._preset_tree(p_org, 'out', st.condition, null))));
  end loop;

  for t in select * from public.message_templates x
            where x.id in (select s.template_id from public.flow_steps s where s.version_id = v_version and s.deleted_at is null
                           union select s.session_template_id from public.flow_steps s where s.version_id = v_version
                                                                                          and s.deleted_at is null)
            order by x.key loop
    v_templates := v_templates || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'key', t.key, 'kind', t.kind, 'category', t.category, 'language', t.language, 'name_en', t.name_en,
      'name_ar', t.name_ar, 'description_en', t.description_en, 'description_ar', t.description_ar,
      'header_text', t.header_text, 'body', t.body, 'footer', t.footer, 'buttons', t.buttons,
      'variable_fallbacks', t.variable_fallbacks, 'sub_specialty', t.sub_specialty)));
  end loop;

  for ru in select * from public.rules r
             where r.org_id = p_org and r.deleted_at is null
               and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id))
             order by r.key loop
    v_actions := '[]'::jsonb;
    for a in select * from jsonb_array_elements(ru.actions) loop
      v_actions := v_actions || jsonb_build_array(jsonb_strip_nulls(
        (a - array['tag_id', 'flow_id', 'item_id', 'role_id', 'member_id'])
        || jsonb_build_object(
          'tag_key', public._preset_ref(p_org, 'out', 'tags', a ->> 'tag_id', null),
          'flow_key', public._preset_ref(p_org, 'out', 'flows', a ->> 'flow_id', null),
          'item', public._preset_ref(p_org, 'out', 'items', a ->> 'item_id', null),
          'role_key', public._preset_ref(p_org, 'out', 'roles', a ->> 'role_id', null))));
    end loop;
    v_rules := v_rules || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'key', ru.key, 'name_en', ru.name_en, 'name_ar', ru.name_ar, 'description_en', ru.description_en,
      'description_ar', ru.description_ar, 'sub_specialty', ru.sub_specialty, 'priority', ru.priority,
      'event_key', ru.event_key, 'event_item', public._preset_ref(p_org, 'out', 'items', ru.event_item_id::text, null),
      'conditions', public._preset_tree(p_org, 'out', ru.conditions, null), 'actions', v_actions)));
  end loop;

  -- Every tag the flow and its rules name (a tag id appears in their text).
  v_blob := v_steps::text || v_rules::text
         || coalesce((select string_agg(coalesce(s.tag_id::text, '') || s.condition::text, ' ')
                        from public.flow_steps s where s.version_id = v_version and s.deleted_at is null), '')
         || coalesce((select string_agg(r.actions::text || r.conditions::text, ' ') from public.rules r
                       where r.org_id = p_org and r.deleted_at is null
                         and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id))), '')
         || f.goal_conditions::text;
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('key', tg.key, 'name_en', tg.name_en, 'name_ar', tg.name_ar,
           'description_en', tg.description_en, 'description_ar', tg.description_ar, 'color_index', tg.color_index,
           'kind', case when tg.kind = 'temporary' then 'temporary' else 'normal' end, 'default_days', tg.default_days))
           order by tg.key), '[]'::jsonb)
    into v_tags
    from public.tags tg
   where tg.org_id = p_org and tg.deleted_at is null and tg.kind in ('normal', 'temporary')
     and position(tg.id::text in v_blob) > 0;

  v_out := jsonb_build_object(
    'key', coalesce(nullif(btrim(p_key), ''), f.key), 'kind', 'flow',
    'name_en', coalesce(nullif(btrim(p_name_en), ''), f.name_en, f.key), 'name_ar', coalesce(nullif(btrim(p_name_ar), ''), f.name_ar),
    'description_en', coalesce(nullif(btrim(p_description_en), ''), f.description_en),
    'description_ar', coalesce(nullif(btrim(p_description_ar), ''), f.description_ar),
    'department_hint', coalesce(nullif(btrim(p_department_hint), ''),
                                public._preset_ref(p_org, 'out', 'departments', f.department_id::text, null)),
    'country_hint', nullif(btrim(coalesce(p_country_hint, '')), ''),
    'content', jsonb_build_object('format', 1, 'source', 'clinic_flow',
      'tags', v_tags, 'templates', v_templates, 'rules', v_rules,
      'flows', jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'key', f.key, 'name_en', f.name_en, 'name_ar', f.name_ar, 'description_en', f.description_en,
        'description_ar', f.description_ar, 'sub_specialty', f.sub_specialty, 'kind', f.kind, 'priority', f.priority,
        'reentry', f.reentry, 'reentry_days', f.reentry_days, 'daily_entry_cap', f.daily_entry_cap,
        'reply_stops', f.reply_stops, 'goal_event', f.goal_event,
        'goal_conditions', public._preset_tree(p_org, 'out', f.goal_conditions, null), 'steps', v_steps)))));
  return public._preset_store(v_out, v_actor, p_org, jsonb_build_object('from', 'clinic_flow', 'flow_id', f.id));
end;
$$;
revoke all on function public.preset_save(uuid, uuid, text, text, text, text, text, text, text) from public, anon;
grant execute on function public.preset_save(uuid, uuid, text, text, text, text, text, text, text) to authenticated;

-- Writes a preset into a clinic, all new ids: tags reused by key (else made), templates draft, flows paused, rules
-- draft. The dialect of a template's text: p_dialect, else gulf for the Gulf countries, else egyptian (the
-- blueprint's own text); "en" picks the English text. What could not be matched (an item, a role, a flow outside
-- the preset) is listed in "unmatched"; a rule whose item is missing keeps the reason in activation_problem.
create or replace function public.preset_apply(p_org uuid, p_preset uuid, p_dialect text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(p_org, true);
  p public.presets;
  v_country text;
  v_dialect text;
  v_dept uuid;
  v_map jsonb := '{"tags": {}, "templates": {}, "flows": {}}'::jsonb;
  v_made jsonb := '{"tags": [], "tags_reused": [], "templates": [], "flows": [], "rules": []}'::jsonb;
  v_unmatched jsonb := '[]'::jsonb;
  e jsonb;
  s jsonb;
  a jsonb;
  d jsonb;
  v_id uuid;
  v_key text;
  v_version uuid;
  v_step_ids jsonb;
  v_i int;
  v_ref text;
  v_actions jsonb;
  v_item uuid;
  v_problem text;
  r public.flow_steps;
begin
  select * into p from public.presets where id = p_preset and archived_at is null;
  if p.id is null or not exists (select 1 from public.organizations o where o.id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select upper(coalesce(o.settings ->> 'country', '')) into v_country from public.organizations o where o.id = p_org;
  v_dialect := coalesce(nullif(p_dialect, ''),
                        case when v_country in ('SA', 'AE', 'KW', 'QA', 'BH', 'OM') then 'gulf' else 'egyptian' end);
  if v_dialect not in ('egyptian', 'gulf', 'en') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_dept := public._preset_department(p_org, p.department_hint);

  -- Tags: reused by key, else made.
  for e in select * from jsonb_array_elements(coalesce(p.content -> 'tags', '[]'::jsonb)) loop
    select t.id into v_id from public.tags t where t.org_id = p_org and t.key = e ->> 'key' and t.deleted_at is null;
    if v_id is not null then
      v_made := jsonb_set(v_made, '{tags_reused}', (v_made -> 'tags_reused') || to_jsonb(e ->> 'key'));
    else
      v_id := gen_random_uuid();
      insert into public.tags (id, org_id, key, name_en, name_ar, description_en, description_ar, color_index, kind,
                               default_days, department_id, owner)
      values (v_id, p_org, e ->> 'key', left(e ->> 'name_en', 60), left(e ->> 'name_ar', 60),
              left(e ->> 'description_en', 300), left(e ->> 'description_ar', 300),
              least(greatest(coalesce((e ->> 'color_index')::int, 0), 0), 7),
              case when e ->> 'kind' = 'temporary' and (e ->> 'default_days') is not null then 'temporary' else 'normal' end,
              case when e ->> 'kind' = 'temporary' then (e ->> 'default_days')::int end, v_dept, 'clinic');
      v_made := jsonb_set(v_made, '{tags}', (v_made -> 'tags') || to_jsonb(e ->> 'key'));
    end if;
    v_map := jsonb_set(v_map, array['tags', e ->> 'key'], to_jsonb(v_id::text));
  end loop;

  -- Templates: drafts, in the clinic's dialect.
  for e in select * from jsonb_array_elements(coalesce(p.content -> 'templates', '[]'::jsonb)) loop
    d := case when v_dialect = 'egyptian' then '{}'::jsonb else coalesce(e -> 'dialects' -> v_dialect, '{}'::jsonb) end;
    v_id := gen_random_uuid();
    v_key := public._preset_free_key(p_org, 'message_templates', e ->> 'key', 41);
    insert into public.message_templates (id, org_id, key, version, kind, category, language, name_en, name_ar,
      description_en, description_ar, header_text, body, footer, buttons, variable_fallbacks, department_id,
      sub_specialty, status, preset_id)
    values (v_id, p_org, v_key, 1, coalesce(e ->> 'kind', 'template'),
            case when coalesce(e ->> 'kind', 'template') = 'template' then e ->> 'category' end,
            coalesce(d ->> 'language', case when v_dialect = 'en' and d <> '{}'::jsonb then 'en' end, e ->> 'language', 'ar'),
            left(e ->> 'name_en', 120), left(e ->> 'name_ar', 120), left(e ->> 'description_en', 500),
            left(e ->> 'description_ar', 500), coalesce(d ->> 'header_text', e ->> 'header_text'),
            coalesce(d ->> 'body', e ->> 'body'), coalesce(d ->> 'footer', e ->> 'footer'),
            coalesce(d -> 'buttons', e -> 'buttons', '[]'::jsonb),
            coalesce(e -> 'variable_fallbacks', '{}'::jsonb) || coalesce(d -> 'variable_fallbacks', '{}'::jsonb),
            v_dept, left(e ->> 'sub_specialty', 60), 'draft', p.id);
    v_map := jsonb_set(v_map, array['templates', e ->> 'key'], to_jsonb(v_id::text));
    v_made := jsonb_set(v_made, '{templates}', (v_made -> 'templates') || jsonb_build_object('id', v_id, 'key', v_key));
  end loop;

  -- Flows: the rows first (a "go to flow" step may name another flow of the preset), paused.
  for e in select * from jsonb_array_elements(coalesce(p.content -> 'flows', '[]'::jsonb)) loop
    v_id := gen_random_uuid();
    v_key := public._preset_free_key(p_org, 'flows', e ->> 'key', 41);
    insert into public.flows (id, org_id, key, name_en, name_ar, description_en, description_ar, department_id,
      sub_specialty, kind, priority, state, reentry, reentry_days, daily_entry_cap, reply_stops, goal_event,
      goal_conditions, preset_id)
    values (v_id, p_org, v_key, left(e ->> 'name_en', 120), left(e ->> 'name_ar', 120), left(e ->> 'description_en', 1000),
            left(e ->> 'description_ar', 1000), v_dept, left(e ->> 'sub_specialty', 60), e ->> 'kind',
            coalesce((e ->> 'priority')::int, 5), 'paused', coalesce(e ->> 'reentry', 'never'),
            (e ->> 'reentry_days')::int, coalesce((e ->> 'daily_entry_cap')::int, 200),
            coalesce((e ->> 'reply_stops')::boolean, true), e ->> 'goal_event', '{}'::jsonb, p.id);
    v_map := jsonb_set(v_map, array['flows', e ->> 'key'], to_jsonb(v_id::text));
    v_made := jsonb_set(v_made, '{flows}', (v_made -> 'flows') || jsonb_build_object('id', v_id, 'key', v_key));
  end loop;

  -- Then each flow's version 1 and its steps, references turned into this clinic's ids.
  for e in select * from jsonb_array_elements(coalesce(p.content -> 'flows', '[]'::jsonb)) loop
    v_id := (v_map -> 'flows' ->> (e ->> 'key'))::uuid;
    update public.flows set goal_conditions = coalesce(public._preset_tree(p_org, 'in', e -> 'goal_conditions', v_map), '{}'::jsonb)
     where id = v_id;
    v_version := gen_random_uuid();
    insert into public.flow_versions (id, org_id, flow_id, version_no, note)
    values (v_version, p_org, v_id, 1, left('preset ' || p.key || ' v' || p.version, 300));
    v_step_ids := '{}'::jsonb;
    for s in select * from jsonb_array_elements(e -> 'steps') loop
      v_step_ids := v_step_ids || jsonb_build_object(s ->> 'step_key', gen_random_uuid());
    end loop;
    v_i := 0;
    for s in select * from jsonb_array_elements(e -> 'steps') loop
      r := jsonb_populate_record(null::public.flow_steps, s - array['id', 'org_id', 'version_id', 'condition']);
      foreach v_ref in array array['task_role_key', 'notify_role_key', 'target_flow_key', 'subject_item'] loop
        if s ->> v_ref is not null and public._preset_ref(p_org, 'in',
             case v_ref when 'target_flow_key' then 'flows' when 'subject_item' then 'items' else 'roles' end,
             s ->> v_ref, v_map) is null then
          v_unmatched := v_unmatched || jsonb_build_object('flow', e ->> 'key', 'step', s ->> 'step_key',
                                                          'what', v_ref, 'ref', s ->> v_ref);
        end if;
      end loop;
      insert into public.flow_steps (id, org_id, version_id, step_key, sort, kind, next_step_id, else_step_id, method,
        fallback1, fallback2, template_id, session_template_id, not_after_minutes, not_after_anchor, wait_kind,
        wait_minutes, wait_event, wait_max_minutes, wait_at_minute, condition, tag_id, tag_action, tag_days, stage,
        subject_item_id, task_title_en, task_title_ar, task_role_id, notify_role_id, notify_text_en, notify_text_ar,
        split_percent, target_flow_id)
      values ((v_step_ids ->> (s ->> 'step_key'))::uuid, p_org, v_version, s ->> 'step_key', v_i, r.kind,
        (v_step_ids ->> (s ->> 'next_key'))::uuid, (v_step_ids ->> (s ->> 'else_key'))::uuid, r.method, r.fallback1,
        r.fallback2, (v_map -> 'templates' ->> (s ->> 'template_key'))::uuid,
        (v_map -> 'templates' ->> (s ->> 'session_template_key'))::uuid, r.not_after_minutes, r.not_after_anchor,
        r.wait_kind, r.wait_minutes, r.wait_event, r.wait_max_minutes, r.wait_at_minute,
        public._preset_tree(p_org, 'in', s -> 'condition', v_map),
        public._preset_ref(p_org, 'in', 'tags', s ->> 'tag_key', v_map)::uuid, r.tag_action, r.tag_days, r.stage,
        public._preset_ref(p_org, 'in', 'items', s ->> 'subject_item', v_map)::uuid, r.task_title_en, r.task_title_ar,
        public._preset_ref(p_org, 'in', 'roles', s ->> 'task_role_key', v_map)::uuid,
        public._preset_ref(p_org, 'in', 'roles', s ->> 'notify_role_key', v_map)::uuid, r.notify_text_en,
        r.notify_text_ar, r.split_percent, public._preset_ref(p_org, 'in', 'flows', s ->> 'target_flow_key', v_map)::uuid);
      v_i := v_i + 1;
    end loop;
    update public.flow_versions set first_step_id = (v_step_ids ->> (e -> 'steps' -> 0 ->> 'step_key'))::uuid
     where id = v_version;
    update public.flows set draft_version_id = v_version, updated_at = now() where id = v_id;
  end loop;

  -- Rules: drafts; an action whose reference matches nothing is left out and listed.
  for e in select * from jsonb_array_elements(coalesce(p.content -> 'rules', '[]'::jsonb)) loop
    v_actions := '[]'::jsonb;
    for a in select * from jsonb_array_elements(coalesce(e -> 'actions', '[]'::jsonb)) loop
      v_problem := null;
      a := a - array['tag_id', 'flow_id', 'item_id', 'role_id', 'member_id'];
      if a ? 'tag_key' then
        v_ref := public._preset_ref(p_org, 'in', 'tags', a ->> 'tag_key', v_map);
        a := (a - 'tag_key') || jsonb_build_object('tag_id', v_ref);
        v_problem := case when v_ref is null then 'tag_key' end;
      end if;
      if a ? 'flow_key' then
        v_ref := public._preset_ref(p_org, 'in', 'flows', a ->> 'flow_key', v_map);
        a := (a - 'flow_key') || jsonb_build_object('flow_id', v_ref);
        v_problem := coalesce(v_problem, case when v_ref is null then 'flow_key' end);
      end if;
      if a ? 'item' then
        v_ref := public._preset_ref(p_org, 'in', 'items', a ->> 'item', v_map);
        a := (a - 'item') || jsonb_build_object('item_id', v_ref);
        v_problem := coalesce(v_problem, case when v_ref is null then 'item' end);
      end if;
      if a ? 'role_key' then
        v_ref := public._preset_ref(p_org, 'in', 'roles', a ->> 'role_key', v_map);
        a := (a - 'role_key') || jsonb_build_object('role_id', v_ref);
      end if;
      if v_problem is null then
        v_actions := v_actions || jsonb_build_array(jsonb_strip_nulls(a));
      else
        v_unmatched := v_unmatched || jsonb_build_object('rule', e ->> 'key', 'what', v_problem, 'action', a ->> 'type');
      end if;
    end loop;
    v_item := null;
    v_problem := null;
    if e ->> 'event_item' is not null then
      v_item := public._preset_item(p_org, e ->> 'event_item');
      if v_item is null then
        v_problem := left('preset_item_missing: ' || (e ->> 'event_item'), 300);
        v_unmatched := v_unmatched || jsonb_build_object('rule', e ->> 'key', 'what', 'event_item', 'ref', e ->> 'event_item');
      end if;
    end if;
    v_id := gen_random_uuid();
    v_key := public._preset_free_key(p_org, 'rules', e ->> 'key', 41);
    insert into public.rules (id, org_id, key, name_en, name_ar, description_en, description_ar, department_id,
      sub_specialty, priority, state, event_key, event_item_id, conditions, actions, activation_problem, preset_id)
    values (v_id, p_org, v_key, left(e ->> 'name_en', 120), left(e ->> 'name_ar', 120), left(e ->> 'description_en', 1000),
            left(e ->> 'description_ar', 1000), v_dept, left(e ->> 'sub_specialty', 60),
            coalesce((e ->> 'priority')::int, 5), 'draft', e ->> 'event_key', v_item,
            coalesce(public._preset_tree(p_org, 'in', e -> 'conditions', v_map), '{"all": []}'::jsonb), v_actions,
            v_problem, p.id);
    v_made := jsonb_set(v_made, '{rules}', (v_made -> 'rules') || jsonb_build_object('id', v_id, 'key', v_key));
  end loop;

  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'preset_applied', p_org, jsonb_build_object('key', p.key, 'version', p.version, 'dialect', v_dialect,
          'flows', jsonb_array_length(v_made -> 'flows'), 'rules', jsonb_array_length(v_made -> 'rules'),
          'templates', jsonb_array_length(v_made -> 'templates'), 'tags', jsonb_array_length(v_made -> 'tags'),
          'tags_reused', jsonb_array_length(v_made -> 'tags_reused'), 'unmatched', v_unmatched));
  return v_made || jsonb_build_object('preset_id', p.id, 'version', p.version, 'dialect', v_dialect,
                                      'department_id', v_dept, 'unmatched', v_unmatched);
end;
$$;
revoke all on function public.preset_apply(uuid, uuid, text) from public, anon;
grant execute on function public.preset_apply(uuid, uuid, text) to authenticated;

-- The catalogue with what each preset holds (the console lists archived ones too).
create or replace function public.platform_preset_list(p_org uuid default null, p_archived boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(p_org, true);
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', p.id, 'key', p.key, 'kind', p.kind, 'name_en', p.name_en, 'name_ar', p.name_ar,
      'description_en', p.description_en, 'description_ar', p.description_ar, 'department_hint', p.department_hint,
      'country_hint', p.country_hint, 'version', p.version, 'updated_at', p.updated_at, 'archived_at', p.archived_at,
      'wording_status', p.content ->> 'wording_status',
      'flows', jsonb_array_length(coalesce(p.content -> 'flows', '[]'::jsonb)),
      'rules', jsonb_array_length(coalesce(p.content -> 'rules', '[]'::jsonb)),
      'templates', jsonb_array_length(coalesce(p.content -> 'templates', '[]'::jsonb)),
      'tags', jsonb_array_length(coalesce(p.content -> 'tags', '[]'::jsonb)))
      order by p.department_hint nulls last, p.name_en)
    from public.presets p where p_archived or p.archived_at is null), '[]'::jsonb);
end;
$$;
revoke all on function public.platform_preset_list(uuid, boolean) from public, anon;
grant execute on function public.platform_preset_list(uuid, boolean) to authenticated;

-- One preset with its blueprint; with p_org, what applying it would create there: the tags that already exist
-- (reused), the keys already taken (a suffix is added), the department matched.
create or replace function public.platform_preset_get(p_preset uuid, p_org uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.presets;
begin
  perform public._platform_need(p_org, true);
  select * into p from public.presets where id = p_preset;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return to_jsonb(p) - 'updated_by' || case when p_org is null then '{}'::jsonb else jsonb_build_object(
    'department_id', public._preset_department(p_org, p.department_hint),
    'tags_existing', coalesce((select jsonb_agg(e ->> 'key') from jsonb_array_elements(coalesce(p.content -> 'tags', '[]'::jsonb)) e
                                where exists (select 1 from public.tags t where t.org_id = p_org and t.key = e ->> 'key'
                                                and t.deleted_at is null)), '[]'::jsonb),
    'keys_taken', coalesce((select jsonb_agg(x.k) from (
        select e ->> 'key' k from jsonb_array_elements(coalesce(p.content -> 'flows', '[]'::jsonb)) e
         where exists (select 1 from public.flows f where f.org_id = p_org and f.key = e ->> 'key' and f.deleted_at is null)
        union all
        select e ->> 'key' from jsonb_array_elements(coalesce(p.content -> 'rules', '[]'::jsonb)) e
         where exists (select 1 from public.rules r where r.org_id = p_org and r.key = e ->> 'key' and r.deleted_at is null)
        union all
        select e ->> 'key' from jsonb_array_elements(coalesce(p.content -> 'templates', '[]'::jsonb)) e
         where exists (select 1 from public.message_templates t where t.org_id = p_org and t.key = e ->> 'key'
                         and t.deleted_at is null)) x), '[]'::jsonb),
    'items_missing', coalesce((select jsonb_agg(distinct x.ref) from (
        select e ->> 'event_item' ref from jsonb_array_elements(coalesce(p.content -> 'rules', '[]'::jsonb)) e
        union all
        select a ->> 'item' from jsonb_array_elements(coalesce(p.content -> 'rules', '[]'::jsonb)) e,
                                 jsonb_array_elements(coalesce(e -> 'actions', '[]'::jsonb)) a) x
       where x.ref is not null and public._preset_item(p_org, x.ref) is null), '[]'::jsonb)) end;
end;
$$;
revoke all on function public.platform_preset_get(uuid, uuid) from public, anon;
grant execute on function public.platform_preset_get(uuid, uuid) to authenticated;

-- Archive (or bring back) a preset: it leaves the app's catalogue; what clinics already made stays.
create or replace function public.platform_preset_archive(p_preset uuid, p_archived boolean default true)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  p public.presets;
begin
  select * into p from public.presets where id = p_preset for update;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if not p_archived and p.archived_at is not null
     and exists (select 1 from public.presets x where x.key = p.key and x.archived_at is null) then
    raise exception 'key_taken' using errcode = 'P0001';
  end if;
  update public.presets set archived_at = case when p_archived then coalesce(archived_at, now()) end,
         updated_by = coalesce(v_actor, updated_by), updated_at = now()
   where id = p.id;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, case when p_archived then 'preset_archived' else 'preset_restored' end, null,
          jsonb_build_object('key', p.key, 'version', p.version));
end;
$$;
revoke all on function public.platform_preset_archive(uuid, boolean) from public, anon;
grant execute on function public.platform_preset_archive(uuid, boolean) to authenticated;

-- 3. Spend (decision 2): seen and changed by the Synapse team in the admin console only.

create or replace function public.platform_spend_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((select jsonb_agg(x.j order by x.pct desc, x.name) from (
    select o.name,
           coalesce(round(100.0 * t.total / nullif(ms.daily_spend_cap_usd_micro, 0)), 0) pct,
           jsonb_build_object(
             'org_id', o.id, 'name', o.name, 'country', o.settings ->> 'country', 'day', public._engine_day(o.id),
             'cap_usd_micro', ms.daily_spend_cap_usd_micro, 'today_usd_micro', coalesce(t.total, 0),
             'paid_sends', coalesce(sd.paid_sends, 0), 'free_sends', coalesce(sd.free_sends, 0),
             'held_sends', coalesce(sd.held_sends, 0), 'alert80_at', sd.alert80_at, 'alert100_at', sd.alert100_at,
             'month_usd_micro', coalesce((select sum(m.estimated_usd_micro - m.confirmed_est_usd_micro + m.confirmed_usd_micro)
                                            from public.spend_days m where m.org_id = o.id
                                             and m.day >= date_trunc('month', public._engine_day(o.id))::date), 0),
             'connected', exists (select 1 from public.channel_connections c where c.org_id = o.id and c.channel = 'whatsapp'
                                    and c.status = 'connected' and c.deleted_at is null),
             'engine_paused', coalesce(ms.engine_paused, false),
             'reconciled', (select jsonb_build_object('day', r.day, 'meta_usd_micro', r.meta_usd_micro,
                                                      'diff_usd_micro', r.diff_usd_micro, 'at', r.reconciled_at)
                              from public.spend_days r where r.org_id = o.id and r.reconciled_at is not null
                             order by r.day desc limit 1)) j
      from public.organizations o
      join public.messaging_settings ms on ms.org_id = o.id and ms.deleted_at is null
      left join public.spend_days sd on sd.org_id = o.id and sd.day = public._engine_day(o.id)
      cross join lateral (select sd.estimated_usd_micro - sd.confirmed_est_usd_micro + sd.confirmed_usd_micro total) t) x),
    '[]'::jsonb);
end;
$$;
revoke all on function public.platform_spend_list() from public, anon;
grant execute on function public.platform_spend_list() to authenticated;

-- The only way to change a clinic's daily cap (platform admins; the hidden Synapse team member cannot either).
create or replace function public.spend_set_cap(p_org uuid, p_usd numeric, p_reason text default null)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  v_old bigint;
  v_new bigint;
begin
  if p_usd is null or p_usd < 0 or p_usd > 1000 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_new := round(p_usd * 1000000)::bigint;
  select daily_spend_cap_usd_micro into v_old from public.messaging_settings where org_id = p_org and deleted_at is null
     for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  update public.messaging_settings set daily_spend_cap_usd_micro = v_new, updated_at = now() where org_id = p_org;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'spend_cap_set', p_org, jsonb_build_object('from_usd_micro', v_old, 'to_usd_micro', v_new,
          'reason', nullif(left(btrim(coalesce(p_reason, '')), 200), '')));
  return v_new;
end;
$$;
revoke all on function public.spend_set_cap(uuid, numeric, text) from public, anon;
grant execute on function public.spend_set_cap(uuid, numeric, text) to authenticated;

-- For the nightly spend_reconcile (server only): each connected clinic's previous day, as the clinic's local day
-- in UTC times, when it is not reconciled yet.
create or replace function public.spend_reconcile_targets()
returns table (org_id uuid, connection_id uuid, business_id text, day date, day_start timestamptz, day_end timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select c.org_id, c.id, c.business_id, x.day,
         (x.day::timestamp at time zone public._engine_tz(c.org_id)),
         ((x.day + 1)::timestamp at time zone public._engine_tz(c.org_id))
    from public.channel_connections c
   cross join lateral (select public._engine_day(c.org_id) - 1 as day) x
   where c.channel = 'whatsapp' and c.status = 'connected' and c.deleted_at is null and nullif(c.business_id, '') is not null
     and not exists (select 1 from public.spend_days s where s.org_id = c.org_id and s.day = x.day and s.reconciled_at is not null)
$$;
revoke all on function public.spend_reconcile_targets() from public, anon, authenticated;
grant execute on function public.spend_reconcile_targets() to service_role;

-- Meta's figure for a clinic's day (server only): stored with the difference against ours; a big difference
-- (20% of ours and at least USD 0.05) writes one platform_audit row for the Synapse team.
create or replace function public.spend_reconcile_save(p_org uuid, p_day date, p_meta_usd_micro bigint)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ours bigint;
  v_diff bigint;
begin
  if p_meta_usd_micro is null or p_meta_usd_micro < 0 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.spend_days (org_id, day) values (p_org, p_day) on conflict (org_id, day) do nothing;
  select estimated_usd_micro - confirmed_est_usd_micro + confirmed_usd_micro into v_ours
    from public.spend_days where org_id = p_org and day = p_day;
  v_diff := p_meta_usd_micro - v_ours;
  update public.spend_days set meta_usd_micro = p_meta_usd_micro, diff_usd_micro = v_diff, reconciled_at = now(),
         updated_at = now()
   where org_id = p_org and day = p_day;
  if abs(v_diff) >= greatest(50000, abs(v_ours) / 5) then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'spend_reconcile_diff', p_org, jsonb_build_object('day', p_day, 'ours_usd_micro', v_ours,
            'meta_usd_micro', p_meta_usd_micro, 'diff_usd_micro', v_diff));
  end if;
  return v_diff;
end;
$$;
revoke all on function public.spend_reconcile_save(uuid, date, bigint) from public, anon, authenticated;
grant execute on function public.spend_reconcile_save(uuid, date, bigint) to service_role;

-- 4. Prices, AI settings and the engine's state for the console.

create or replace function public.platform_price_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'country', p.country, 'category', p.category,
           'usd_micro', p.usd_micro, 'valid_from', p.valid_from, 'note', p.note, 'updated_at', p.updated_at,
           'current', p.valid_from = (select max(x.valid_from) from public.price_table x where x.country = p.country
                                        and x.category = p.category and x.valid_from <= current_date))
           order by p.country, p.category, p.valid_from desc)
    from public.price_table p), '[]'::jsonb);
end;
$$;
revoke all on function public.platform_price_list() from public, anon;
grant execute on function public.platform_price_list() to authenticated;

-- A price per country and category from a date (the same date replaces that row).
create or replace function public.platform_price_set(p_country text, p_category text, p_usd_micro integer,
  p_valid_from date, p_note text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  v_id uuid;
begin
  if coalesce(upper(p_country), '') !~ '^[A-Z]{2}$' or p_category not in ('marketing', 'utility', 'authentication', 'service')
     or p_usd_micro is null or p_usd_micro not between 0 and 10000000 or p_valid_from is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.price_table (country, category, usd_micro, valid_from, note)
  values (upper(p_country), p_category, p_usd_micro, p_valid_from, nullif(left(btrim(coalesce(p_note, '')), 300), ''))
  on conflict (country, category, valid_from) do update set usd_micro = excluded.usd_micro, note = excluded.note,
     updated_at = now()
  returning id into v_id;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'price_set', null, jsonb_build_object('country', upper(p_country), 'category', p_category,
          'usd_micro', p_usd_micro, 'valid_from', p_valid_from));
  return v_id;
end;
$$;
revoke all on function public.platform_price_set(text, text, integer, date, text) from public, anon;
grant execute on function public.platform_price_set(text, text, integer, date, text) to authenticated;

-- The AI settings without the key (only whether one is stored).
create or replace function public.platform_ai_get()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return (select to_jsonb(s) - 'key_secret_id' || jsonb_build_object('has_key',
            s.key_secret_id is not null and exists (select 1 from vault.secrets v where v.id = s.key_secret_id))
            from public.ai_settings s where s.id = 1);
end;
$$;
revoke all on function public.platform_ai_get() from public, anon;
grant execute on function public.platform_ai_get() to authenticated;

-- Changes the fields given (model, budgets, batch, pace, the switch; "clear_pause" ends a pause after a 429).
create or replace function public.platform_ai_set(p_settings jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  v jsonb := coalesce(p_settings, '{}'::jsonb);
begin
  if jsonb_typeof(v) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  begin
    update public.ai_settings set
      model = coalesce(nullif(btrim(v ->> 'model'), ''), model),
      daily_requests = coalesce((v ->> 'daily_requests')::int, daily_requests),
      daily_conversations = coalesce((v ->> 'daily_conversations')::int, daily_conversations),
      per_clinic_share = coalesce((v ->> 'per_clinic_share')::smallint, per_clinic_share),
      batch_size = coalesce((v ->> 'batch_size')::smallint, batch_size),
      batch_tokens = coalesce((v ->> 'batch_tokens')::int, batch_tokens),
      rpm = coalesce((v ->> 'rpm')::smallint, rpm),
      rate_now_daily = coalesce((v ->> 'rate_now_daily')::smallint, rate_now_daily),
      enabled = coalesce((v ->> 'enabled')::boolean, enabled),
      paused_until = case when (v ->> 'clear_pause')::boolean then null else paused_until end,
      updated_at = now()
     where id = 1;
  exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
    raise exception 'invalid_value' using errcode = 'P0001';
  end;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'ai_settings_set', null, v - 'key');
end;
$$;
revoke all on function public.platform_ai_set(jsonb) from public, anon;
grant execute on function public.platform_ai_set(jsonb) to authenticated;

-- Stores the Gemini key in Vault (write-only: it is never read back here); the audit row names no value.
create or replace function public.platform_ai_set_key(p_key text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  v_id uuid := (select key_secret_id from public.ai_settings where id = 1);
begin
  if coalesce(char_length(btrim(p_key)), 0) not between 20 and 200 or btrim(p_key) ~ '\s' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if v_id is null or not exists (select 1 from vault.secrets v where v.id = v_id) then
    v_id := (select v.id from vault.secrets v where v.name = 'gemini_api_key');
  end if;
  if v_id is null then
    v_id := vault.create_secret(btrim(p_key), 'gemini_api_key', 'Gemini key for AI rating (specs/017)');
  else
    perform vault.update_secret(v_id, btrim(p_key));
  end if;
  update public.ai_settings set key_secret_id = v_id, updated_at = now() where id = 1;
  insert into public.platform_audit (admin_id, action, org_id, detail) values (v_actor, 'ai_key_set', null, '{}'::jsonb);
end;
$$;
revoke all on function public.platform_ai_set_key(text) from public, anon;
grant execute on function public.platform_ai_set_key(text) to authenticated;

-- AI use per clinic per day for the last p_days days.
create or replace function public.platform_ai_usage(p_days integer default 14)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((select jsonb_agg(jsonb_build_object('org_id', u.org_id, 'name', o.name, 'day', u.day,
           'requests', u.requests, 'conversations', u.conversations, 'tokens_in', u.tokens_in, 'tokens_out', u.tokens_out,
           'errors', u.errors, 'rate_now', u.rate_now) order by u.day desc, o.name)
    from public.ai_usage u join public.organizations o on o.id = u.org_id
   where u.day >= current_date - least(greatest(coalesce(p_days, 14), 1), 90)), '[]'::jsonb);
end;
$$;
revoke all on function public.platform_ai_usage(integer) from public, anon;
grant execute on function public.platform_ai_usage(integer) to authenticated;

-- The engine at a glance: due sends, queue, last tick, the last calls of the jobs, failures today, the switches.
create or replace function public.platform_engine_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return jsonb_build_object(
    'due_sends', (select count(*) from public.flow_sends s where s.state = 'queued' and s.due_at <= now()),
    'queued_sends', (select count(*) from public.flow_sends s where s.state = 'queued'),
    'queue', (select count(*) from public.engine_queue q where q.processed_at is null),
    'oldest_queued_at', (select min(q.arrived_at) from public.engine_queue q where q.processed_at is null),
    'last_tick', (select max(d.end_time) from cron.job_run_details d join cron.job j on j.jobid = d.jobid
                   where j.jobname = 'growth-tick' and d.status = 'succeeded'),
    'last_tick_failed', (select max(d.end_time) from cron.job_run_details d join cron.job j on j.jobid = d.jobid
                          where j.jobname = 'growth-tick' and d.status = 'failed'
                            and d.end_time > now() - interval '1 day'),
    'calls', coalesce((select jsonb_object_agg(c.name, c.at) from public.engine_calls c), '{}'::jsonb),
    'failures_today', (select count(*) from public.flow_sends s where s.state = 'failed'
                         and s.updated_at >= date_trunc('day', now())),
    'held_today', (select coalesce(sum(sd.held_sends), 0) from public.spend_days sd where sd.day = current_date),
    'live_runs', (select count(*) from public.flow_runs r where r.status in ('active', 'waiting') and not r.is_test),
    'functions_url_set', exists (select 1 from public.platform_settings s where s.key = 'engine_functions_url'
                                   and nullif(s.value #>> '{}', '') is not null),
    'switches', coalesce((select a.switches from public.app_config a where a.org_id is null limit 1), '{}'::jsonb),
    'paused_clinics', (select count(*) from public.messaging_settings ms where ms.engine_paused));
end;
$$;
revoke all on function public.platform_engine_status() from public, anon;
grant execute on function public.platform_engine_status() to authenticated;
