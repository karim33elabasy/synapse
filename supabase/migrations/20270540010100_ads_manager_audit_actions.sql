-- specs/029 Ads Manager: the audit_log actions of changes made to Meta ads from inside the app.
-- HOLDS DROP CONSTRAINT (audit_log_action_check is dropped and added again with the same list plus the new actions).
-- The list is read from the live constraint, so actions added by other work stay; safe to run again.
do $mig$
declare
  v_def text := (select pg_get_constraintdef(c.oid) from pg_constraint c
                  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check');
  v_list text;
  v_new text[] := array['ads_object_paused', 'ads_object_resumed', 'ads_budget_changed', 'ads_accounts_connected',
                        'ads_account_disconnected'];
  v_add text := '';
  a text;
begin
  if v_def is null then
    raise exception 'audit_log_action_check not found';
  end if;
  v_list := substring(v_def from '''\{([^}]*)\}''');
  if v_list is null then
    raise exception 'audit_log_action_check has an unexpected shape';
  end if;
  foreach a in array v_new loop
    if not (a = any (string_to_array(v_list, ','))) then
      v_add := v_add || ',' || a;
    end if;
  end loop;
  if v_add = '' then
    return;
  end if;
  alter table public.audit_log drop constraint audit_log_action_check;
  execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))',
                 '{' || v_list || v_add || '}');
end;
$mig$;
