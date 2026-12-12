-- specs/031 section 7: the person's 360 card lets staff add a call task about the person ("call her back
-- Thursday"). The PC writes a flow_tasks row (kind call, status open) with suggestion_key 'person'; merge_row
-- already sends a new task carrying a suggestion_key to _growth_merge_task. Here that function learns the key
-- 'person': allowed to who may edit patients or book, stored WITHOUT a suggestion key (the column's check is
-- unchanged), so it shows on the Desk's calls like any flow call. Additive: create or replace only.

create or replace function public._growth_merge_task(p_id uuid, p_op text, p_data jsonb, p_device_ts timestamp with time zone)
 returns timestamp with time zone
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_org uuid := nullif(p_data ->> 'org_id', '')::uuid;
  v_key text := p_data ->> 'suggestion_key';
  v_contact uuid := nullif(p_data ->> 'contact_id', '')::uuid;
  v_role uuid := nullif(p_data ->> 'role_id', '')::uuid;
  v_member uuid;
  v_keys text[];
  v_n int;
begin
  select coalesce(array_agg(k), '{}'::text[]) into v_keys
    from jsonb_object_keys(p_data) k where k not in ('id', 'org_id');
  if p_op is distinct from 'PUT' or v_org is null or v_contact is null
     or not (v_keys <@ array['suggestion_key', 'contact_id', 'kind', 'title_en', 'title_ar', 'note', 'role_id', 'due_at',
                             'status', 'created_at', 'created_by', 'updated_at', 'updated_by', 'device_id', 'is_recent'])
     or coalesce(p_data ->> 'kind', 'call') <> 'call' or coalesce(p_data ->> 'status', 'open') <> 'open' then
    raise exception 'server_only' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_org, v_eff);
  if (p_data ? 'created_by' and nullif(p_data ->> 'created_by', '')::uuid is distinct from v_member)
     or (p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member) then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.contacts c where c.id = v_contact and c.org_id = v_org
                 and c.deleted_at is null and c.merged_into_id is null)
     or (v_role is not null and not exists (select 1 from public.roles r where r.id = v_role and r.org_id = v_org))
     or (nullif(p_data ->> 'device_id', '') is not null
         and not exists (select 1 from public.devices d where d.id = (p_data ->> 'device_id')::uuid and d.org_id = v_org)) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- A task typed by staff on the person's card (specs/031).
  if v_key = 'person' then
    if not (public.has_permission(v_org, 'patients.edit') or public.has_permission(v_org, 'appointments.manage')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if coalesce(btrim(p_data ->> 'title_ar'), '') = '' and coalesce(btrim(p_data ->> 'title_en'), '') = '' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, role_id, due_at, status,
                                   created_by, updated_by, device_id, created_at)
    values (p_id, v_org, v_contact, 'call', left(p_data ->> 'title_en', 120), left(p_data ->> 'title_ar', 120),
            left(p_data ->> 'note', 500), v_role, coalesce(nullif(p_data ->> 'due_at', '')::timestamptz, v_eff), 'open',
            v_member, v_member, nullif(p_data ->> 'device_id', '')::uuid, v_eff)
    on conflict do nothing;
    return now();
  end if;

  if not public.has_permission(v_org, 'reports.growth')
     or (v_key = 'weak_ad' and not public.has_permission(v_org, 'reports.money_ads')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_key not in ('answer_faster', 'turn_on_race', 'turn_on_reminders', 'call_ready', 'recall_not_booked',
                   'plan_not_done', 'service_no_next_step', 'weak_ad', 'change_message', 'old_balances') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, role_id, due_at, status,
                                 suggestion_key, created_by, updated_by, device_id, created_at)
  values (p_id, v_org, v_contact, 'call', left(p_data ->> 'title_en', 120), left(p_data ->> 'title_ar', 120),
          left(p_data ->> 'note', 500), v_role, coalesce(nullif(p_data ->> 'due_at', '')::timestamptz, v_eff), 'open',
          v_key, v_member, v_member, nullif(p_data ->> 'device_id', '')::uuid, v_eff)
  on conflict do nothing;
  get diagnostics v_n = row_count;
  -- One audit row per press: the first task a member makes for a suggestion within 10 minutes.
  if v_n > 0 and not exists (select 1 from public.audit_log l
                              where l.org_id = v_org and l.actor_member_id = v_member and l.action = 'growth_tasks_made'
                                and l.diff ->> 'rule' = v_key and l.at > now() - interval '10 minutes') then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, 'flow_tasks', p_id, 'growth_tasks_made', jsonb_build_object('rule', v_key), v_member, v_member);
  end if;
  return now();
end;
$function$;
