-- specs/031: the Person API audit actions (person_stage_set, person_assigned, phone_owner_set, phone_owner_changed)
-- were not in audit_log_action_check, so "set stage" and "assign" failed. The check is widened by
-- 20270560011200_person_audit_actions_destructive.sql (it drops and re-adds the check); until it is applied the
-- audit line is skipped instead of failing the action (the person's timeline still records it).
create or replace function public._audit_safe(p_org uuid, p_actor uuid, p_entity text, p_entity_id uuid,
                                              p_action text, p_diff jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (p_org, p_actor, p_entity, p_entity_id, p_action, p_diff, p_actor, p_actor);
exception when check_violation then
  null;
end;
$$;
revoke all on function public._audit_safe(uuid, uuid, text, uuid, text, jsonb) from public, anon, authenticated;

create or replace function public._phone_owner_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.contact_id is distinct from old.contact_id then
    perform public._audit_safe(new.org_id, new.set_by, 'phone_owners', new.id, 'phone_owner_changed',
                               jsonb_build_object('phone', new.phone_e164, 'from', old.contact_id,
                                                  'to', new.contact_id));
  end if;
  return null;
end;
$$;
revoke all on function public._phone_owner_audit() from public, anon, authenticated;

-- Rewrites the three functions' audit inserts to the safe helper (exact anchors; skipped when already done).
do $mig$
declare
  r record;
  v_def text;
  v_new text;
begin
  for r in select * from (values
      ('public.person_set_stage(uuid,text,text,text)',
       $a$  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', c.id, 'person_stage_set',
          jsonb_strip_nulls(jsonb_build_object('from', c.stage, 'to', v, 'manual', p_stage, 'reason', p_reason)),
          v_member, v_member);$a$,
       $a$  perform public._audit_safe(c.org_id, v_member, 'contacts', c.id, 'person_stage_set',
          jsonb_strip_nulls(jsonb_build_object('from', c.stage, 'to', v, 'manual', p_stage, 'reason', p_reason)));$a$),
      ('public.person_assign(uuid,uuid)',
       $a$  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', c.id, 'person_assigned',
          jsonb_build_object('from', c.owner_member_id, 'to', p_member), v_member, v_member);$a$,
       $a$  perform public._audit_safe(c.org_id, v_member, 'contacts', c.id, 'person_assigned',
          jsonb_build_object('from', c.owner_member_id, 'to', p_member));$a$),
      ('public.phone_set_owner(uuid,text,text,text)',
       $a$    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    select c.org_id, v_member, 'contacts', c.id, 'phone_owner_set',
           jsonb_build_object('phone', v_phone, 'from', v_old, 'mode', p_mode), v_member, v_member
     where v_member is not null;$a$,
       $a$    perform public._audit_safe(c.org_id, v_member, 'contacts', c.id, 'phone_owner_set',
           jsonb_build_object('phone', v_phone, 'from', v_old, 'mode', p_mode));$a$)
    ) as x(fn, old_text, new_text)
  loop
    v_def := pg_get_functiondef(r.fn::regprocedure);
    if v_def like '%_audit_safe%' then
      continue;
    end if;
    if (length(v_def) - length(replace(v_def, r.old_text, ''))) / length(r.old_text) <> 1 then
      raise exception 'audit anchor of % not found exactly once', r.fn;
    end if;
    v_new := replace(v_def, r.old_text, r.new_text);
    execute v_new;
  end loop;
end;
$mig$;

revoke all on function public.person_set_stage(uuid, text, text, text) from public, anon;
grant execute on function public.person_set_stage(uuid, text, text, text) to authenticated;
revoke all on function public.person_assign(uuid, uuid) from public, anon;
grant execute on function public.person_assign(uuid, uuid) to authenticated;
revoke all on function public.phone_set_owner(uuid, text, text, text) from public, anon;
grant execute on function public.phone_set_owner(uuid, text, text, text) to authenticated, service_role;
