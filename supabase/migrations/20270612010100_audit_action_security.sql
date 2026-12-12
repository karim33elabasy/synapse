-- QA2 F42 (part 2): the audit_log action check did not know the security_* actions, so _audit_safe dropped the
-- rows written by the security_events trigger. Adds the five actions (idempotent: skipped when present).
do $mig$
declare
  d text;
begin
  select pg_get_constraintdef(c.oid) into d
    from pg_constraint c
   where c.conname = 'audit_log_action_check' and c.conrelid = 'public.audit_log'::regclass;
  if d is null or d like '%security_pin_wrong%' then
    return;
  end if;
  if position($q$}'::text[]$q$ in d) = 0 then
    raise exception 'audit_log_action_check shape not as expected';
  end if;
  d := replace(d, $q$}'::text[]$q$,
    $q$,security_pin_wrong,security_pin_blocked,security_approver_pin_wrong,security_approver_pin_locked,security_clock_wrong}'::text[]$q$);
  execute 'alter table public.audit_log drop constraint audit_log_action_check';
  execute 'alter table public.audit_log add constraint audit_log_action_check ' || d;
end;
$mig$;

-- The entity check also needs `security_events` (idempotent).
do $mig$
declare
  d text;
begin
  select pg_get_constraintdef(c.oid) into d
    from pg_constraint c
   where c.conname = 'audit_log_entity_check' and c.conrelid = 'public.audit_log'::regclass;
  if d is null or d like '%security_events%' then
    return;
  end if;
  if position($q$}'::text[]$q$ in d) = 0 then
    raise exception 'audit_log_entity_check shape not as expected';
  end if;
  d := replace(d, $q$}'::text[]$q$, $q$,security_events}'::text[]$q$);
  execute 'alter table public.audit_log drop constraint audit_log_entity_check';
  execute 'alter table public.audit_log add constraint audit_log_entity_check ' || d;
end;
$mig$;
