-- tasks.manage: write tasks and daily routines for the staff (owner and branch manager presets).
-- Anyone may mark a task assigned to them (or their role, or everyone) done or a problem.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor constant text := E'    (\'staff.manage\',';
  v_new constant text := E'    (\'tasks.manage\',            \'staff\',        array[]::text[],                  false),\n'
                      || E'    (\'staff.manage\',';
begin
  if v_def not like '%tasks.manage%' then
    if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'permission_catalogue anchor not found exactly once';
    end if;
    execute replace(v_def, v_anchor, v_new);
  end if;
end;
$mig$;

-- role_templates: the branch manager's preset gains tasks.manage (the owner has every key).
do $mig$
declare
  v_def text := pg_get_functiondef('public.role_templates()'::regprocedure);
  v_anchor constant text := '"booking.settings": true}''::jsonb';
  v_new constant text := '"booking.settings": true, "tasks.manage": true}''::jsonb';
begin
  if v_def not like '%tasks.manage%' then
    if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'role_templates anchor not found exactly once';
    end if;
    execute replace(v_def, v_anchor, v_new);
  end if;
end;
$mig$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Existing clinics.
update public.roles
set permissions = permissions || '{"tasks.manage": true}'::jsonb
where key in ('owner', 'branch_manager') and deleted_at is null;
