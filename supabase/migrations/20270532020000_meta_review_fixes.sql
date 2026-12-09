-- specs/028 review fixes (specs/028-meta-platform/review.md). Additive: functions replaced.
-- R1 cost: no AI job for a conversation the AI must not answer now (handed over, taken over, paused), and at most
--    40 AI replies in 24 hours in one conversation (a flood or a loop goes to the team instead of the model).
-- R2 one person: a Facebook comment carries an app-scoped id that never matches Messenger, so the person is made
--    when they answer the private reply in Messenger; only Instagram comments (same id as Instagram messages) touch
--    the Person API from the comment itself.

create or replace function public._ai_agent_on_message()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.ai_agent_settings;
  cv public.conversations;
begin
  select * into s from public.ai_agent_settings where org_id = new.org_id;
  if s.id is null then return null; end if;
  if new.direction = 'in' then
    update public.conversations set ai_followups = 0 where id = new.conversation_id and ai_followups <> 0;
    if not s.enabled then return null; end if;
    select * into cv from public.conversations where id = new.conversation_id;
    if cv.ai_state = 'handover' or (cv.ai_state = 'paused' and (cv.ai_paused_until is null or cv.ai_paused_until > now())) then
      return null;
    end if;
    if (select count(*) from public.messages m where m.conversation_id = new.conversation_id and m.by_ai
          and m.occurred_at > now() - interval '24 hours') >= 40 then
      perform public.ai_agent_handover(new.conversation_id, 'ai_limit', false);
      return null;
    end if;
    perform public._ai_job_add(new.org_id, 'reply', new.conversation_id, null, interval '4 seconds');
  elsif new.direction = 'out' and not new.by_ai and new.sender_member_id is not null and s.auto_pause then
    update public.conversations
       set ai_state = 'paused', ai_paused_until = now() + make_interval(mins => s.pause_minutes), updated_at = now()
     where id = new.conversation_id
       and (ai_state in ('auto', 'handover') or (ai_state = 'paused' and ai_paused_until is not null));
  end if;
  return null;
exception when others then
  return null;
end;
$$;

create or replace function public.comment_done(p_comment uuid, p jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  c public.social_comments;
  v_ok boolean := coalesce((p ->> 'ok')::boolean, false);
  v_kind text := p ->> 'kind';
  r jsonb;
begin
  select * into c from public.social_comments where id = p_comment for update;
  if c.id is null then return; end if;
  if not v_ok then
    update public.social_comments set claim_kind = null, claimed_at = null, error = left(p ->> 'error', 120),
           state = case when state = 'new' then 'queued' else state end, updated_at = now() where id = c.id;
    perform public.channel_error_add(c.org_id, c.connection_id, 'comment', 'comment_failed', left(p ->> 'error', 120));
    return;
  end if;
  update public.social_comments set
    claim_kind = null, claimed_at = null, error = null, updated_at = now(),
    category = coalesce(nullif(p ->> 'category', ''), category),
    reply_text = case when v_kind = 'reply' then left(p ->> 'text', 2000) else reply_text end,
    reply_id = case when v_kind = 'reply' then left(p ->> 'reply_id', 80) else reply_id end,
    replied_by = case when v_kind = 'reply' then p ->> 'by' else replied_by end,
    replied_member_id = case when v_kind = 'reply' then nullif(p ->> 'member_id', '')::uuid else replied_member_id end,
    replied_at = case when v_kind = 'reply' then now() else replied_at end,
    dm_text = case when v_kind = 'dm' then left(p ->> 'text', 2000) else dm_text end,
    dm_at = case when v_kind = 'dm' then now() else dm_at end,
    dm_by = case when v_kind = 'dm' then p ->> 'by' else dm_by end,
    hidden = case when v_kind = 'hide' then true when v_kind = 'unhide' then false else hidden end,
    state = case when v_kind = 'delete' then 'deleted' when v_kind = 'hide' then 'hidden'
                 when v_kind = 'unhide' then case when replied_at is not null then 'replied' else 'queued' end
                 when v_kind in ('reply', 'dm') then 'replied' else state end,
    deleted_at = case when v_kind = 'delete' then now() else deleted_at end
  where id = c.id;
  if c.contact_id is null and c.platform = 'instagram' and coalesce(c.from_id, '') <> ''
     and (v_kind = 'dm' or coalesce(p ->> 'category', c.category) in ('price', 'booking', 'question')) then
    r := public.person_touch(c.org_id, jsonb_strip_nulls(jsonb_build_object(
      'channel', 'comment', 'name', c.from_name, 'platform_user_id', c.from_id, 'identity_channel', 'instagram',
      'source', jsonb_strip_nulls(jsonb_build_object('ad_id', c.ad_id, 'type', case when c.ad_id is not null then 'ad' else 'post' end)),
      'idempotency_key', 'comment:' || c.comment_id,
      'event', jsonb_build_object('key', 'comment_received', 'data', jsonb_build_object('platform', c.platform, 'text', left(c.body, 300))))));
    update public.social_comments set contact_id = (r ->> 'person_id')::uuid where id = c.id;
  end if;
  if v_kind in ('reply', 'dm') then
    perform public.channel_error_clear(c.org_id, c.connection_id, 'comment', 'comment_failed');
  end if;
end;
$$;

revoke all on function public._ai_agent_on_message() from public, anon, authenticated;
revoke all on function public.comment_done(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.comment_done(uuid, jsonb) to service_role;
