-- specs/031 (DESTRUCTIVE: drops and re-adds audit_log_action_check; no data is removed). Adds the audit actions of
-- W-06 (assistant_set) and W-12 (patient_file_added, patient_file_deleted). Same pattern as
-- 20270560011200_person_audit_actions_destructive.sql. Until applied, _audit_safe skips these lines.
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
    raise exception 'audit_log_action_check has an unexpected shape';
  end if;
  select array_agg(a) into v_add
    from unnest(array['assistant_set', 'patient_file_added', 'patient_file_deleted']) as a
   where not a = any (v_vals);
  if v_add is null then
    return;
  end if;
  execute 'alter table public.audit_log drop constraint audit_log_action_check';
  execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))',
                 v_vals || v_add);
end;
$mig$;
