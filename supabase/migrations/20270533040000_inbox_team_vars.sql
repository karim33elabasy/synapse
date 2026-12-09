-- specs/028 round 2: inbox_team also returns the variables of saved replies ({clinic}, {clinic_phone}, {next_appointment}).

create or replace function public.inbox_team(p_conversation uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  c public.contacts;
  v_member uuid;
  s public.ai_agent_settings;
begin
  select * into cv from public.conversations where id = p_conversation and deleted_at is null;
  if cv.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public._inbox_member(cv.org_id, 'inbox.view');
  select * into c from public.contacts where id = public._contact_root(cv.contact_id);
  select * into s from public.ai_agent_settings where org_id = cv.org_id;
  return jsonb_build_object(
    'me', v_member,
    'assignee', cv.assignee_member_id,
    'members', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.display_name) order by m.display_name), '[]')
                  from public.members m where m.org_id = cv.org_id and m.is_active and not coalesce(m.is_system, false)),
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'body', n.body, 'at', n.created_at,
                     'by', (select m.display_name from public.members m where m.id = n.member_id), 'mine', n.member_id = v_member)
                     order by n.created_at desc), '[]')
                from (select * from public.conversation_notes x where x.conversation_id = cv.id and x.deleted_at is null
                       order by x.created_at desc limit 30) n),
    'ai', case when coalesce(s.enabled, false) then jsonb_build_object('state', cv.ai_state, 'paused_until', cv.ai_paused_until,
                                                                       'reason', cv.ai_handover_reason) end,
    'window_ends_at', cv.window_ends_at,
    'vars', jsonb_build_object(
      'clinic', (select o.name from public.organizations o where o.id = cv.org_id),
      'clinic_phone', (select b.phone from public.branches b where b.org_id = cv.org_id and b.phone is not null
                        and b.is_active order by b.created_at limit 1),
      'next_appointment', (select to_char(a.date, 'YYYY-MM-DD') || coalesce(' ' || a.starts, '')
                             from public.appointments a
                            where a.org_id = cv.org_id and a.contact_id = c.id and a.deleted_at is null
                              and a.status in ('booked', 'confirmed') and a.date >= current_date
                            order by a.date, a.starts limit 1)),
    'contact', case when c.id is null then null else jsonb_build_object('id', c.id, 'name', c.full_name, 'phone', c.phone_e164,
                                                                         'relation', c.phone_relation) end,
    -- people reached through the same number (specs/031 6): the chat opens on the owner, staff picks who it is about
    'people', case when coalesce(c.phone_e164, '') = '' then '[]'::jsonb else
                (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from public.phone_people(cv.org_id, c.phone_e164) p) end,
    -- H1: a phone typed in the chat, never linked automatically; staff confirms who it is with one tap
    'claim', case when cv.claimed_phone is null then null else jsonb_build_object('phone', cv.claimed_phone, 'name', cv.claimed_name,
               'at', cv.claimed_at,
               'people', (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from public.phone_people(cv.org_id, cv.claimed_phone) p)) end);
end;
$$;
revoke execute on function public.inbox_team(uuid) from public, anon;
grant execute on function public.inbox_team(uuid) to authenticated;
