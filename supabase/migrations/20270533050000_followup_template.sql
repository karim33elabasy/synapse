-- specs/028 round 2: the AI's follow-up AFTER the 24 h window, through the clinic's approved WhatsApp template
-- (ai_agent_settings.followup_template_id). One template per silence (the stamp is compared with the last inbound),
-- only on WhatsApp, never for people who opted out or asked not to be messaged, never in quiet hours; the quota gate
-- and the real send are in the ai-agent function. Additive.

alter table public.conversations add column if not exists ai_template_followup_at timestamptz;

create or replace function public.ai_template_followup_enqueue()
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  r record;
  v_n int := 0;
begin
  for r in
    select cv.id, cv.org_id
      from public.conversations cv
      join public.ai_agent_settings s on s.org_id = cv.org_id and s.enabled and s.ch_whatsapp
           and s.followup_template_id is not null
      join public.channel_identities i on i.id = cv.identity_id and i.channel = 'whatsapp'
      join public.organizations o on o.id = cv.org_id
      left join public.contacts c on c.id = cv.contact_id
      left join public.messaging_settings ms on ms.org_id = cv.org_id and ms.deleted_at is null
     where cv.ai_state = 'auto' and cv.last_direction = 'out' and cv.deleted_at is null
       and cv.window_ends_at is not null
       and cv.window_ends_at <= now() and cv.window_ends_at > now() - interval '48 hours'
       and (cv.ai_template_followup_at is null or cv.ai_template_followup_at < cv.window_ends_at - interval '24 hours')
       and coalesce(i.permission, '') <> 'withdrawn' and coalesce(i.wa_state, '') <> 'none'
       and not coalesce(c.do_not_message, false)
       and (select m.by_ai from public.messages m where m.conversation_id = cv.id and m.state <> 'failed'
             order by m.occurred_at desc limit 1)
       and not (case when coalesce(ms.quiet_from, 1320) > coalesce(ms.quiet_to, 540) then
                  (extract(hour from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')) * 60
                   + extract(minute from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')))
                  not between coalesce(ms.quiet_to, 540) and coalesce(ms.quiet_from, 1320)
                else
                  (extract(hour from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')) * 60
                   + extract(minute from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')))
                  between coalesce(ms.quiet_from, 1320) and coalesce(ms.quiet_to, 540) end)
     limit 100
  loop
    insert into public.ai_agent_jobs (org_id, kind, conversation_id) values (r.org_id, 'followup', r.id)
    on conflict do nothing;
    v_n := v_n + 1;
  end loop;
  return v_n;
end;
$$;
revoke execute on function public.ai_template_followup_enqueue() from public, anon, authenticated;

-- The template send itself: the ai-agent function (service role) calls this to claim the silence (stamp) and learn
-- who to send as; null when something changed since the scan (answered, opted out, window reopened).
create or replace function public.ai_template_followup_begin(p_conversation uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  cv public.conversations;
  s public.ai_agent_settings;
  i public.channel_identities;
  c public.contacts;
  v_member uuid;
begin
  select * into cv from public.conversations where id = p_conversation and deleted_at is null for update;
  if cv.id is null or cv.ai_state <> 'auto' or cv.last_direction <> 'out' or cv.window_ends_at is null
     or cv.window_ends_at > now() then
    return null;
  end if;
  select * into s from public.ai_agent_settings where org_id = cv.org_id;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  if not coalesce(s.enabled, false) or s.followup_template_id is null or i.channel <> 'whatsapp'
     or coalesce(i.permission, '') = 'withdrawn' or coalesce(c.do_not_message, false)
     or (cv.ai_template_followup_at is not null and cv.ai_template_followup_at >= cv.window_ends_at - interval '24 hours') then
    return null;
  end if;
  select m.id into v_member from public.members m
   where m.org_id = cv.org_id and m.is_active and not coalesce(m.is_system, false) order by m.created_at limit 1;
  if v_member is null then
    return null;
  end if;
  update public.conversations set ai_template_followup_at = now() where id = cv.id;
  return jsonb_build_object('member', v_member, 'template_id', s.followup_template_id, 'org_id', cv.org_id,
                            'name', c.full_name);
end;
$$;
revoke execute on function public.ai_template_followup_begin(uuid) from public, anon, authenticated;


-- The template message was written as a member's (wa_template_outbound needs one), which would pause the AI like a
-- human reply: mark it as the AI's and give the conversation back at once.
create or replace function public.ai_template_followup_done(p_conversation uuid, p_message uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
begin
  update public.messages set by_ai = true where id = p_message and conversation_id = p_conversation and direction = 'out';
  update public.conversations set ai_state = 'auto', ai_paused_until = null
   where id = p_conversation and ai_state = 'paused' and updated_at > now() - interval '2 minutes';
end;
$$;
revoke execute on function public.ai_template_followup_done(uuid, uuid) from public, anon, authenticated;

create or replace function public.meta_platform_tick()
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_url text := (select s.value #>> '{}' from public.platform_settings s where s.key = 'engine_functions_url');
  v_secret text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = 'engine_secret');
begin
  update public.conversations set ai_state = 'auto', ai_paused_until = null, updated_at = now()
   where ai_state = 'paused' and ai_paused_until is not null and ai_paused_until <= now();
  perform public.ai_followup_enqueue();
  perform public.ai_template_followup_enqueue();
  if exists (select 1 from public.ai_agent_jobs j where (j.state = 'queued' and j.run_after <= now())
                                                     or (j.state = 'running' and j.locked_at < now() - interval '5 minutes'))
     or exists (select 1 from public.wa_raw_events e where e.next_try_at is not null and e.next_try_at <= now()) then
    perform public._ai_job_wake(null);
  end if;
  if nullif(v_url, '') is not null and v_secret is not null
     and extract(hour from now()) = 3 and extract(minute from now()) = 10 then
    perform net.http_post(url := rtrim(v_url, '/') || '/meta-connect', body := jsonb_build_object('action', 'health_all'),
                          headers := jsonb_build_object('Content-Type', 'application/json', 'x-engine-secret', v_secret),
                          timeout_milliseconds := 2000);
  end if;
exception when others then
  null;
end;
$$;
