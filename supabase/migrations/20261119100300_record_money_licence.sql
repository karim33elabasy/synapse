-- Slice 008, migration 4: record_money flags through the worked-out licence.
-- It never refuses (Principle III): the row is kept and flagged licence_expired when the licence
-- does not allow writing (Expired or Suspended). Grace never flags. Patched in place with a checked
-- replacement: it must match exactly once or the migration fails.
do $mig$
declare
  v_def text := pg_get_functiondef('public.record_money(text,jsonb)'::regprocedure);
  v_old text := $o$    select s.ends_on, s.status into v_lic
    from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;
    if found and v_lic.status <> 'grace' and v_lic.ends_on < (v_at at time zone 'UTC')::date then
      v_flags := array_append(v_flags, 'licence_expired');
    end if;
$o$;
  v_new text := $n$    v_lic := public._licence_compute(v_org, public._licence_judged_at(v_at));
    if not v_lic.can_write then
      v_flags := array_append(v_flags, 'licence_expired');
    end if;
$n$;
begin
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'record_money licence block did not match exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end
$mig$;
