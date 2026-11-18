-- Clinic rule: what a doctor whose bookings are closed for today still does (settings.when_closed).
--
--   keep_booked     (default) new bookings and walk-ins stop; booked patients still arrive and are seen.
--   finish_waiting  the patients already waiting are seen; no booked patient is marked Arrived.
--   stop            the doctor takes nobody in, like a doctor marked absent (Next in, Send in, Call next).
--
-- Clinic-wide only (no per-doctor override). set_clinic_rules accepts the new top-level key and checks
-- its value; it is stored as organizations.settings.when_closed by the existing top-level merge.
-- The app applies the rule (DayStatusRules.canTakeNext / canAddArrival); the server guard on new
-- appointments (_appointment_doctor_day_guard) is unchanged.
--
-- Patched on the live definition by exact anchors (raises if an anchor moved, so a changed function
-- is never half-patched).
do $do$
declare
  v_def text;
  v_keys text := E'''patients'', ''calling'', ''call_reminders'') then';
  v_tz text := E'  if p_patch ? ''timezone'' then\n';
begin
  select pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure) into v_def;
  if position('''when_closed''' in v_def) > 0 then
    return;
  end if;
  if position(v_keys in v_def) = 0 or position(v_tz in v_def) = 0 then
    raise exception 'set_clinic_rules anchor not found (when_closed)';
  end if;
  v_def := replace(v_def, v_keys,
    E'''patients'', ''calling'', ''call_reminders'', ''when_closed'') then');
  v_def := replace(v_def, v_tz,
    E'  if p_patch ? ''when_closed'' and (jsonb_typeof(p_patch -> ''when_closed'') <> ''string''\n'
    || E'      or not coalesce((p_patch ->> ''when_closed'') = any (array[''keep_booked'', ''finish_waiting'', ''stop'']), false)) then\n'
    || E'    raise exception ''invalid_value'' using errcode = ''P0001'';\n'
    || E'  end if;\n\n'
    || v_tz);
  execute v_def;
end
$do$;
