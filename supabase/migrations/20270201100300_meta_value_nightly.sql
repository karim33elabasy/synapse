-- specs/023 M3 (US3): the night's Edge work in one call, and outcomes sent once a night.
--   * growth_tick no longer wakes meta-ads `send` every 10 minutes: the block "(ads) send" (018 M7) is replaced by a
--     comment. flow-send and ai-rate keep their minute and were already called only when work waits (decided in SQL:
--     a queued wa_auto send that is due; _engine_ai_due()). The hourly "(ads) pull" retry stays (it calls only when a
--     pull is throttled, failed, or a first pull is not finished).
--   * growth_nightly makes ONE engine call: _engine_call('nightly', 'meta-ads', {action: nightly}), where 019's
--     wa_health call was (the last step of the night, after the retention work). meta-ads `nightly` runs pull →
--     send → spend_reconcile → wa_health, each step on its own (one failure never stops the others). The separate
--     calls _engine_call('spend_reconcile', 'platform-admin'), ('ads_pull', 'meta-ads') and ('wa_health',
--     'platform-admin') are replaced by comments. platform-admin keeps its spend_reconcile and wa_health actions.
-- Anchor patches (raise when an anchor is not found exactly once; skip when the marker "(meta-value)" is present).
-- Needs 20270201100000_meta_value_checks (M0): engine_calls accepts 'nightly' only from it. No drop, delete or
-- truncate in this file. Safe to run again.

do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_tick()'::regprocedure);
  v_anchor text := $a$  -- (ads) send: outcomes waiting for Meta, at most every 10 minutes (meta-ads `send`).
  begin
    if exists (select 1 from public.ad_outcomes o where o.state = 'waiting')
       and not exists (select 1 from public.engine_calls c where c.name = 'ads_send'
                         and c.at > now() - interval '10 minutes') then
      perform public._engine_call('ads_send', 'meta-ads', jsonb_build_object('action', 'send'));
    end if;
  exception when others then
    perform public._ads_error('growth_tick_send', sqlstate, sqlerrm);
  end;
$a$;
begin
  if v_def like '%(meta-value)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_tick anchor not found exactly once (meta-value)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (meta-value) outcomes go to Meta once a night, inside growth_nightly's one call (specs/023 M3).
$a$);
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_nightly()'::regprocedure);
  v_a1 text := $a$  perform public._engine_call('spend_reconcile', 'platform-admin', jsonb_build_object('action', 'spend_reconcile'));
$a$;
  v_a2 text := $a$    perform public._engine_call('ads_pull', 'meta-ads', jsonb_build_object('action', 'pull'));
$a$;
  v_a3 text := $a$    perform public._engine_call('wa_health', 'platform-admin', jsonb_build_object('action', 'wa_health'));
$a$;
begin
  if v_def like '%(meta-value)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a1, ''))) / length(v_a1) <> 1
     or (length(v_def) - length(replace(v_def, v_a2, ''))) / length(v_a2) <> 1
     or (length(v_def) - length(replace(v_def, v_a3, ''))) / length(v_a3) <> 1 then
    raise exception 'growth_nightly anchors not found exactly once (meta-value)';
  end if;
  v_def := replace(v_def, v_a1, $a$  -- (meta-value) spend_reconcile runs in the night's one call below (meta-ads `nightly`, specs/023 M3).
$a$);
  v_def := replace(v_def, v_a2, $a$    -- (meta-value) the spend pull runs in the night's one call (meta-ads `nightly`).
$a$);
  v_def := replace(v_def, v_a3, $a$    -- (meta-value) the night's ONE Edge call: meta-ads `nightly` runs pull, send (the day's outcomes),
    -- spend_reconcile and wa_health, each on its own (specs/023 M3).
    perform public._engine_call('nightly', 'meta-ads', jsonb_build_object('action', 'nightly'));
$a$);
  execute v_def;
end;
$mig$;
