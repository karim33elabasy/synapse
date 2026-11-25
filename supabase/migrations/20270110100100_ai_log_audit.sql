-- AI call log, part 2 (owner's decision 2026-11-25, specs/017 decision 13): the audit row of the clinic's own AI
-- rating switch (engagement_settings.ai_rating, Settings › Temperature). Split from 20270110100000_ai_log because
-- extending audit_log's checks rebuilds the constraints (drop and add from the live list, as 019's
-- 20270105100110_growth_audit_actions does): apply after review. Until then the switch works and writes no audit row.
-- Safe to run again: a value already in the live list is not added twice; the trigger is create or replace.
do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
  c record;
begin
  for c in select * from (values
      ('audit_log_action_check', 'action', array['ai_rating_set']),
      ('audit_log_entity_check', 'entity', array['engagement_settings'])) as x(conname, col, adds)
  loop
    select pg_get_constraintdef(oid) into v_def from pg_constraint
     where conrelid = 'public.audit_log'::regclass and conname = c.conname;
    if v_def is null then
      continue;
    end if;
    if v_def ~ '''\{' then
      v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    else
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or cardinality(v_vals) = 0 then
      raise exception '% has an unexpected shape (ai_log)', c.conname;
    end if;
    select array_agg(a) into v_add from unnest(c.adds) as a where not a = any (v_vals);
    if v_add is null then
      continue;
    end if;
    execute format('alter table public.audit_log drop constraint %I', c.conname);
    execute format('alter table public.audit_log add constraint %I check (%I = any (%L::text[]))',
                   c.conname, c.col, v_vals || v_add);
  end loop;
end;
$mig$;

-- Who turned the clinic's AI rating on or off, and when (the member who wrote the row through merge_row).
create or replace function public._ai_rating_audit_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.ai_rating is distinct from old.ai_rating then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (new.org_id, new.updated_by, 'engagement_settings', new.id, 'ai_rating_set',
            jsonb_build_object('ai_rating', new.ai_rating), new.updated_by, new.updated_by);
  end if;
  return null;
end;
$$;
revoke all on function public._ai_rating_audit_trigger() from public, anon, authenticated;
create or replace trigger engagement_settings_ai_rating_audit after update of ai_rating on public.engagement_settings
  for each row execute function public._ai_rating_audit_trigger();
