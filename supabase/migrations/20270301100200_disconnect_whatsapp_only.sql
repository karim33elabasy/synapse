-- The console's "Disconnect WhatsApp" touches only the WhatsApp connection: the clinic's Messenger and Instagram
-- connections (20270301100000_meta_inbox) and their Page token stay. Its body deletes Vault secrets and
-- channel_secrets rows (as before), so it is applied by hand after review.
create or replace function public.platform_disconnect_whatsapp(p_org uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.channel_secrets;
begin
  for s in select cs.* from public.channel_secrets cs
             join public.channel_connections c on c.id = cs.connection_id and c.channel = 'whatsapp'
            where cs.org_id = p_org loop
    delete from vault.secrets where id in (s.token_secret_id, s.app_secret_id, s.verify_token_secret_id);
    delete from public.channel_secrets where connection_id = s.connection_id;
  end loop;
  update public.channel_connections set status = 'not_connected', broken_reason = null, deleted_at = now(), updated_at = now()
   where org_id = p_org and channel = 'whatsapp' and deleted_at is null;
end;
$$;
