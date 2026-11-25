-- Growth engine part 3 (specs/018, M7, US4): the sender of outcomes wakes from growth_tick (every minute) at most
-- once every 10 minutes while an outcome waits, so an outcome reaches Meta within the hour whether or not any PC is
-- on (FR-035, research R14). Added to growth_tick at an exact anchor (marker "(ads) send"; raises when the anchor is
-- not found exactly once, skips when already applied): just before M4's "(ads) pull" block, in its own
-- begin … exception block, so a failure never stops the minute (one platform_audit `ads_error` an hour).
-- Needs M4 (20261230100300_ads_pull_jobs) and M6 (20261230100500_ads_outcomes). No drop, delete or truncate.
-- Safe to run again.

do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_tick()'::regprocedure);
  v_anchor text := $a$  -- (ads) pull: retries of throttled or failed pulls$a$;
begin
  if v_def like '%(ads) send%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_tick anchor not found exactly once (ads send)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (ads) send: outcomes waiting for Meta, at most every 10 minutes (meta-ads `send`).
  begin
    if exists (select 1 from public.ad_outcomes o where o.state = 'waiting')
       and not exists (select 1 from public.engine_calls c where c.name = 'ads_send'
                         and c.at > now() - interval '10 minutes') then
      perform public._engine_call('ads_send', 'meta-ads', jsonb_build_object('action', 'send'));
    end if;
  exception when others then
    perform public._ads_error('growth_tick_send', sqlstate, sqlerrm);
  end;
$a$ || v_anchor);
end;
$mig$;
