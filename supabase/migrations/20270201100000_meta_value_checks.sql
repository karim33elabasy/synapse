-- specs/023 M0: two check lists widened. Needs the main session (it drops and re-adds two check constraints; no data
-- is touched). Until it is applied:
--   * engine_calls accepts only 'flow-send', 'ai-rate' and 'spend_reconcile', so every _engine_call('ads_pull'),
--     ('wa_health') and, from M3, ('nightly') fails its insert and is caught (platform_audit ads_error / growth_error
--     "engine_calls_name_check", seen live on 2026-11-26): the night's Edge work never starts. This was already true for
--     018's ads_pull and 019's wa_health before spec 023.
--   * ad_outcomes.reason refuses 'no_consent', so turning a patient's "Share with Meta" off cannot mark their waiting
--     outcomes (M1, M2) until it is applied.
-- Safe to run again.

do $mig$
begin
  if not exists (select 1 from pg_constraint where conname = 'engine_calls_name_check'
                   and conrelid = 'public.engine_calls'::regclass
                   and pg_get_constraintdef(oid) like '%nightly%') then
    alter table public.engine_calls drop constraint if exists engine_calls_name_check;
    alter table public.engine_calls add constraint engine_calls_name_check
      check (name in ('flow-send', 'ai-rate', 'spend_reconcile', 'ads_send', 'ads_pull', 'wa_health', 'nightly'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ad_outcomes_reason_check'
                   and conrelid = 'public.ad_outcomes'::regclass
                   and pg_get_constraintdef(oid) like '%no_consent%') then
    alter table public.ad_outcomes drop constraint if exists ad_outcomes_reason_check;
    alter table public.ad_outcomes add constraint ad_outcomes_reason_check
      check (reason is null
             or reason in ('do_not_message', 'stopped', 'not_from_ad', 'sending_off', 'gulf_off', 'no_meta_event',
                           'blocked_event', 'switched_off', 'licence', 'no_consent')
             or reason ~ '^meta_[0-9a-z_]{1,50}$');
  end if;
end
$mig$;
