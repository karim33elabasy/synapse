-- Growth engine part 3 (specs/018, M4, US2): the nightly spend pull, the hourly retries and the life rules of the
-- ad tables, added to 016/017's growth_nightly and growth_tick at exact anchors (marker "(ads) pull"; raises when
-- an anchor is not found exactly once, skips when already applied). Each addition runs in its own begin … exception
-- block, so an ads failure never stops the night or the minute: it writes one platform_audit `ads_error` an hour.
--
-- Deletes inside the patched growth_nightly (they run at night, not when this file is applied): the life rules of
-- data-model.md "Retention" — ad_spend_days older than 25 months, ad_pull_runs and ad_outcomes older than 12
-- months. No drop or truncate. Safe to run again.

-- growth_nightly: after 017's spend_reconcile call.
do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_nightly()'::regprocedure);
  v_anchor text := $a$  perform public._engine_call('spend_reconcile', 'platform-admin', jsonb_build_object('action', 'spend_reconcile'));
$a$;
begin
  if v_def like '%(ads) pull%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_nightly anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$
  -- (ads) pull: the PCs keep 13 months of spend; the server 25 months of spend and 12 months of runs and outcomes;
  -- Meta's raw answers 7 days (specs/018 data-model "Retention"); then the night's spend pull (meta-ads `pull`).
  begin
    for k in 1 .. 20 loop
      update public.ad_spend_days set is_recent = false
       where id in (select id from public.ad_spend_days
                     where is_recent and day < (current_date - interval '13 months')::date limit 5000);
      get diagnostics n = row_count;
      exit when n < 5000;
    end loop;
    delete from public.ad_spend_days where day < (current_date - interval '25 months')::date;
    delete from public.ad_pull_runs where started_at < now() - interval '12 months';
    delete from public.ad_outcomes where created_at < now() - interval '12 months';
    update public.ad_outcomes set meta_answer = null
     where meta_answer is not null and coalesce(answered_at, updated_at) < now() - interval '7 days';
    perform public._engine_call('ads_pull', 'meta-ads', jsonb_build_object('action', 'pull'));
  exception when others then
    if not exists (select 1 from public.platform_audit a where a.action = 'ads_error' and a.at > now() - interval '1 hour') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'ads_error', null, jsonb_build_object('where', 'growth_nightly', 'sqlstate', sqlstate,
                                                          'message', left(sqlerrm, 300)));
    end if;
  end;
$a$);
end;
$mig$;

-- growth_tick: after the engine's block, once an hour while a retry, a first pull or a gap is due (a nightly range
-- waits for growth_nightly, which runs after midnight in every pilot zone, research R3).
do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_tick()'::regprocedure);
  v_anchor text := E'\n  end;\nend;\n';
begin
  if v_def like '%(ads) pull%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_tick anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, E'\n  end;\n' || $a$
  -- (ads) pull: retries of throttled or failed pulls and the rest of a first pull, at most once an hour.
  begin
    if not exists (select 1 from public.engine_calls c where c.name = 'ads_pull' and c.at > now() - interval '1 hour') then
      if exists (select 1 from public.ads_pull_targets() t where t.kind in ('retry', 'first', 'gap')) then
        perform public._engine_call('ads_pull', 'meta-ads', jsonb_build_object('action', 'pull'));
      end if;
    end if;
  exception when others then
    if not exists (select 1 from public.platform_audit a where a.action = 'ads_error' and a.at > now() - interval '1 hour') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'ads_error', null, jsonb_build_object('where', 'growth_tick', 'sqlstate', sqlstate,
                                                          'message', left(sqlerrm, 300)));
    end if;
  end;
end;
$a$);
end;
$mig$;
