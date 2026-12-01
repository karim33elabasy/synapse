-- Spec 024 phase 3 (T051, holds of FR-034a), MAIN SESSION: it drops and re-adds CHECK constraints.
--
-- * booking_policy_settings.key accepts the fourteen `online_*` keys of 20270320100000_online_booking_keys.
-- * appointments.status accepts `requested`: a website request that holds a place until reception confirms it
--   (→ booked) or declines it, or it expires (→ cancelled, cancel_reason_code request_declined / request_expired).
-- * audit_log.action accepts web_request_confirmed, web_request_declined, web_request_expired.
-- Until this runs: online values are refused by the old key CHECK (the app says so, nothing changes) and no hold can
-- exist. Safe to run again.

alter table public.booking_policy_settings drop constraint if exists booking_policy_settings_key_check;
alter table public.booking_policy_settings add constraint booking_policy_settings_key_check check (key in (
  'policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min', 'follow_up_days', 'queue_rule',
  'walk_ins_between', 'work_mode', 'wait_limit_min', 'estimate_times', 'walk_in_cutoff_min', 'confirm_bookings',
  'attendance_check',
  'online_mode', 'online_pick', 'online_cap', 'online_share_pct', 'online_confirm', 'online_ahead_days',
  'online_min_notice_min', 'online_who', 'online_show_prices', 'online_request_hold', 'online_hold_counts',
  'online_hold_max', 'online_hold_expire_min', 'online_no_show_limit'));

alter table public.appointments drop constraint if exists appointments_status_check;
alter table public.appointments add constraint appointments_status_check check (status = any (array[
  'requested', 'booked', 'confirmed', 'arrived', 'in_room', 'done', 'no_show', 'cancelled']));

do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
begin
  select pg_get_constraintdef(oid) into v_def from pg_constraint
   where conrelid = 'public.audit_log'::regclass and conname = 'audit_log_action_check';
  if v_def is null then
    return;
  end if;
  if v_def ~ '''\{' then
    v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
  else
    select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
  end if;
  if v_vals is null or cardinality(v_vals) = 0 then
    raise exception 'audit_log_action_check has an unexpected shape (online booking)';
  end if;
  select array_agg(a) into v_add
    from unnest(array['web_request_confirmed', 'web_request_declined', 'web_request_expired']) as a
   where not a = any (v_vals);
  if v_add is null then
    return;
  end if;
  alter table public.audit_log drop constraint audit_log_action_check;
  execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))',
                 v_vals || v_add);
end;
$mig$;
