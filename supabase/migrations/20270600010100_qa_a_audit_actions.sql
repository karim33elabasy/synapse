-- QA round A: audit actions for the new rules (adds to whatever list is live, so parallel work is kept).
do $mig$
declare
  v_def text := pg_get_constraintdef((select oid from pg_constraint where conname = 'audit_log_action_check' and conrelid = 'public.audit_log'::regclass));
  v_list text;
  v_new text[] := array['lead_unlinked', 'visit_cancelled', 'walk_in_off_day', 'appointment_off_day', 'walk_in_override'];
  v_a text;
begin
  v_list := substring(v_def from '''\{(.*)\}''''?::text\[\]');
  if v_list is null then
    v_list := substring(v_def from '\{(.*)\}');
  end if;
  foreach v_a in array v_new loop
    if (',' || v_list || ',') not like '%,' || v_a || ',%' then
      v_list := v_list || ',' || v_a;
    end if;
  end loop;
  alter table public.audit_log drop constraint audit_log_action_check;
  execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))',
                 '{' || v_list || '}');
end $mig$;
