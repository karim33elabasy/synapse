-- Growth reports (specs/019, M7b, US5): growth_nightly's Growth part (research R6, R18, R21, data model
-- "Retention"). Its own file because it removes old rows (life rules) and re-creates growth_nightly, whose body holds
-- 016–018's own removals: apply it after review, as 018's audit-actions file.
--
-- Anchor patch of growth_nightly, marker `(growth) nightly`, before the cron history clean-up:
--   flags      flow_runs.in_reports cleared 200 days after entry (devices keep 200 days of runs for the reports);
--              growth_alerts.is_recent cleared 90 days after closing; growth_weekly_reports.is_recent cleared after
--              52 weeks;
--   life       wa_quality_readings 90 days; closed growth_alerts and growth_suggestion_marks 12 months;
--              growth_weekly_reports 25 months (FR-048);
--   late       growth_late_entries() (M7's stub until M9);
--   reading    one engine call `wa_health` to platform-admin (the number's daily reading, R18).
-- Each part in its own block (one platform_audit `growth_error` an hour on failure). Raises when the anchor is not
-- found exactly once; skips when already applied. Needs M1–M7.

do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_nightly()'::regprocedure);
  v_anchor text := E'  delete from cron.job_run_details';
begin
  if v_def like '%(growth) nightly%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_nightly anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (growth) nightly: specs/019 flags, life rules, late entries and the WhatsApp number's daily reading.
  begin
    for k in 1 .. 20 loop
      update public.flow_runs set in_reports = false
       where id in (select id from public.flow_runs
                     where in_reports and entered_at < now() - interval '200 days' limit 5000);
      get diagnostics n = row_count;
      exit when n < 5000;
    end loop;
    update public.growth_alerts set is_recent = false, updated_at = now()
     where is_recent and closed_at is not null and closed_at < now() - interval '90 days';
    update public.growth_weekly_reports set is_recent = false, updated_at = now()
     where is_recent and week_start < (now() - interval '52 weeks')::date;
    delete from public.wa_quality_readings where read_at < now() - interval '90 days';
    delete from public.growth_alerts where closed_at is not null and closed_at < now() - interval '12 months';
    delete from public.growth_suggestion_marks where created_at < now() - interval '12 months';
    delete from public.growth_weekly_reports where week_start < (now() - interval '25 months')::date;
  exception when others then
    perform public._growth_error(null, 'growth_nightly_life', sqlstate, sqlerrm);
  end;
  begin
    perform public.growth_late_entries();
  exception when others then
    perform public._growth_error(null, 'growth_nightly_late', sqlstate, sqlerrm);
  end;
  begin
    perform public._engine_call('wa_health', 'platform-admin', jsonb_build_object('action', 'wa_health'));
  exception when others then
    perform public._growth_error(null, 'growth_nightly_wa_health', sqlstate, sqlerrm);
  end;

$a$ || v_anchor);
end;
$mig$;
