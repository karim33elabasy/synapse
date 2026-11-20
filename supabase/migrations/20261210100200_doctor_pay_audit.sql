-- specs/015: doctor-pay adjustments, reversals and pay-plan changes write audit_log (T042). Extends the live
-- checks (read in both the '{...}' and ARRAY[...] forms); a value already present is left alone.
do $do$
declare
  r record;
  v_def text;
  v_vals text[];
  v_add text[];
begin
  for r in
    select * from (values
      ('audit_log_entity_check', 'entity', array['doctor_money', 'doctor_pay_plans']),
      ('audit_log_action_check', 'action', array['doctor_adjusted', 'doctor_money_reversed', 'doctor_pay_changed'])
    ) as t(cname, col, additions)
  loop
    select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
    where c.conrelid = 'public.audit_log'::regclass and c.conname = r.cname;
    if v_def is null then
      raise exception '% not found', r.cname;
    end if;
    v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    if v_vals is null then
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or array_length(v_vals, 1) < 2 then
      raise exception '% not readable', r.cname;
    end if;
    select array_agg(a) into v_add from unnest(r.additions) a where not (a = any (v_vals));
    if v_add is not null then
      execute format('alter table public.audit_log drop constraint %I', r.cname);
      execute format('alter table public.audit_log add constraint %I check (%I = any (%L::text[]))',
                     r.cname, r.col, v_vals || v_add);
    end if;
  end loop;
end
$do$;
