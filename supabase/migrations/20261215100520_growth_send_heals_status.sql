-- specs/016: a message Meta accepted proves the connection works, so a "broken" or "not connected" status
-- (for example after a renewed key) turns back to "connected" at once.
create or replace function public._grow_connection_ok()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.direction = 'out' and new.sent_via = 'api' and new.provider_id is not null
     and (old.provider_id is null) then
    update public.channel_connections c set status = 'connected', broken_reason = null, updated_at = now()
      from public.conversations cv
     where cv.id = new.conversation_id and c.id = cv.connection_id and c.status <> 'connected';
  end if;
  return null;
end;
$$;
revoke all on function public._grow_connection_ok() from public, anon, authenticated;
drop trigger if exists messages_connection_ok on public.messages;
create trigger messages_connection_ok after update of provider_id on public.messages
  for each row execute function public._grow_connection_ok();
