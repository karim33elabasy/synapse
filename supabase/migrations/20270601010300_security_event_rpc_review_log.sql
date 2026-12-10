-- QA fix B.
-- 1. Wrong-PIN notes (security_events). The PC writes them with `created_by` = the person whose PIN was tried on the
--    lock screen, but the upload runs under whoever has a session to the server; the insert policy needs
--    created_by = the session's member, so a note about ANOTHER member (a shared PC, one person at work, someone
--    else typing a wrong PIN) was refused with 42501 and stayed in "Needs attention". `record_security_event`
--    records the note as the SESSION member (actor, created_by) about the PIN's owner (subject, member_id).
--    Insert-only, the same kinds as the policy, the same id twice is one row. Never a PIN digit.
-- 2. decide_review_flag: the audit row says when the deciding member is the person who made the entry
--    (`same_person`, only the owner may), so the log can label it "decided by the same person".

create or replace function public.record_security_event(p_row jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_org uuid;
  v_actor uuid;
  v_subject uuid;
  v_kind text := p_row ->> 'kind';
  v_details jsonb := coalesce(p_row -> 'details', '{}'::jsonb);
  v_device uuid;
  v_time timestamptz;
begin
  begin
    v_id := (p_row ->> 'id')::uuid;
    v_org := (p_row ->> 'org_id')::uuid;
    v_subject := nullif(p_row ->> 'member_id', '')::uuid;
    v_device := nullif(p_row ->> 'device_id', '')::uuid;
    v_time := nullif(p_row ->> 'device_time', '')::timestamptz;
  exception when others then
    raise exception 'bad_row' using errcode = 'P0001';
  end;
  if v_id is null or v_org is null then
    raise exception 'bad_row' using errcode = 'P0001';
  end if;
  v_actor := public.my_member_id(v_org);
  if v_actor is null or v_org not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_kind is null or v_kind not in ('pin_wrong', 'pin_blocked', 'approver_pin_wrong', 'approver_pin_locked',
                                      'clock_wrong') then
    raise exception 'bad_row' using errcode = 'P0001';
  end if;
  -- A PC may send the details as JSON text (the local column is text): read it once.
  if jsonb_typeof(v_details) = 'string' then
    begin
      v_details := (v_details #>> '{}')::jsonb;
    exception when others then
      raise exception 'bad_row' using errcode = 'P0001';
    end;
  end if;
  if jsonb_typeof(v_details) is distinct from 'object' or length(v_details::text) > 1800 then
    raise exception 'bad_row' using errcode = 'P0001';
  end if;
  if v_subject is not null and not exists (select 1 from public.members m
                                           where m.id = v_subject and m.org_id = v_org) then
    raise exception 'bad_row' using errcode = 'P0001';
  end if;
  if v_subject is not null and v_subject <> v_actor then
    v_details := v_details || jsonb_build_object('noted_by', v_actor);
  end if;
  insert into public.security_events (id, org_id, member_id, device_id, kind, details, device_time, created_by,
                                      updated_by)
  values (v_id, v_org, v_subject, v_device, v_kind, v_details, v_time, v_actor, v_actor)
  on conflict (id) do nothing;
end;
$$;
revoke all on function public.record_security_event(jsonb) from public, anon;
grant execute on function public.record_security_event(jsonb) to authenticated;

do $mig$
declare
  v_def text := pg_get_functiondef('public.decide_review_flag(uuid,text,text,text,uuid)'::regprocedure);
  v_new text := v_def;
  v_a1 constant text := $a$jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id),
          v_member, v_member);

  return jsonb_build_object('status', p_decision);$a$;
  v_b1 constant text := $a$jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id,
                             'same_person', coalesce(v_author = v_member, false)),
          v_member, v_member);

  return jsonb_build_object('status', p_decision, 'same_person', coalesce(v_author = v_member, false));$a$;
  v_a2 constant text := $a$jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id,
                               'held', true),$a$;
  v_b2 constant text := $a$jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id,
                               'held', true, 'same_person', coalesce(v_author = v_member, false)),$a$;
begin
  if v_def like '%same_person%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a1, ''))) / length(v_a1) <> 1
     or (length(v_def) - length(replace(v_def, v_a2, ''))) / length(v_a2) <> 1 then
    raise exception 'decide_review_flag anchors not found exactly once';
  end if;
  v_new := replace(replace(v_new, v_a1, v_b1), v_a2, v_b2);
  execute v_new;
end;
$mig$;
