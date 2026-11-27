-- Review A item 14: «كتب على واتساب» and «مفيهوش واتساب» on the same person.
--
-- 1. mark_manual_message: a third answer, 'not_sent' ("Couldn't send"): the message is closed and the
--    number's WhatsApp state is not touched. 'no_whatsapp' (a click) never overrides evidence of real
--    WhatsApp: an inbound message or a delivered one in the last 90 days keeps the state; the message is
--    still closed as "no WhatsApp". The identity's updated_at moves when its state changes.
-- 2. The computed tags are mutually exclusive: "wrote on WhatsApp" is not shown while the number is
--    confirmed to have none (the app's ComputedTagSql mirrors it).
-- 3. Data fix: identities set to "none" by a click although the person wrote to us (one live row,
--    «عفاف رضا») go back to "confirmed" (by inbound).
-- Safe to run again.

create or replace function public.mark_manual_message(p_id uuid, p_outcome text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  msg public.messages;
  v_member uuid;
  v_identity uuid;
begin
  select * into msg from public.messages where id = p_id and sent_via = 'manual';
  v_member := public.my_member_id(msg.org_id);
  if msg.id is null or v_member is null or not public.has_permission(msg.org_id, 'inbox.reply') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_outcome = 'sent' then
    update public.messages set state = 'manual_sent', sent_at = now(), updated_at = now(), updated_by = v_member
    where id = p_id and state = 'manual_pending';
    update public.conversations set last_message_at = now(), last_message_preview = left(msg.body, 120),
           last_direction = 'out', message_count = message_count + 1, is_recent = true, updated_at = now()
    where id = msg.conversation_id;
  elsif p_outcome = 'not_sent' then
    update public.messages set state = 'failed', failed_at = now(), failure_code = 'manual_not_sent',
           updated_at = now(), updated_by = v_member
    where id = p_id and state = 'manual_pending';
  elsif p_outcome = 'no_whatsapp' then
    update public.messages set state = 'failed', failed_at = now(), failure_code = 'manual_no_whatsapp',
           updated_at = now(), updated_by = v_member
    where id = p_id;
    select identity_id into v_identity from public.conversations where id = msg.conversation_id;
    -- The weakest evidence (a click) never beats the strongest (the person wrote, or a message arrived).
    update public.channel_identities set wa_state = 'none', wa_state_by = 'manual', updated_at = now()
    where id = v_identity
      and wa_state is distinct from 'none'
      and not (coalesce(last_inbound_at, '-infinity'::timestamptz) > now() - interval '90 days'
               or coalesce(last_delivered_at, '-infinity'::timestamptz) > now() - interval '90 days');
    perform public.set_temperature((select contact_id from public.conversations where id = msg.conversation_id));
  else
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public.mark_manual_message(uuid, text) from public, anon;
grant execute on function public.mark_manual_message(uuid, text) to authenticated;

-- "Wrote on WhatsApp" yields to a number confirmed to have none.
do $mig$
declare
  v_def text;
  v_anchor text := E'and i.last_inbound_at is not null)\n    when ''direct_message'' then';
  v_n int;
begin
  select pg_get_functiondef('public._engine_computed_tag(uuid,text)'::regprocedure) into v_def;
  if position('review-A14-exclusive' in v_def) > 0 then
    return;
  end if;
  v_n := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_n <> 1 then
    raise exception '_engine_computed_tag: anchor found % times (review A14)', v_n;
  end if;
  execute replace(v_def, v_anchor,
    E'and i.last_inbound_at is not null)\n'
    || E'                                 -- review-A14-exclusive: never beside "no WhatsApp"\n'
    || E'                                 and not (exists (select 1 from public.channel_identities i where i.contact_id = p_contact\n'
    || E'                                                    and i.deleted_at is null and i.wa_state = ''none'')\n'
    || E'                                          and not exists (select 1 from public.channel_identities i where i.contact_id = p_contact\n'
    || E'                                                    and i.deleted_at is null and i.wa_state = ''confirmed''))\n'
    || E'    when ''direct_message'' then');
end;
$mig$;

-- Data fix: a click said "no WhatsApp" although the person wrote to us.
with fixed as (
  update public.channel_identities i
     set wa_state = 'confirmed', wa_state_by = 'inbound', updated_at = now()
   where i.wa_state = 'none' and i.wa_state_by = 'manual' and i.last_inbound_at is not null
     and i.deleted_at is null
  returning i.contact_id
)
select public.set_temperature(f.contact_id) from fixed f where f.contact_id is not null;
