-- A never-expiring Page access token the team stored in Vault as `messenger_page_token:<org>:<page id>` (the
-- system-user token has no Page scopes). wa-send reads it for "Connect Facebook & Instagram" and as the fallback
-- Page token for the Send API. Service role only; the token never leaves the server.
create or replace function public.meta_stored_page_token(p_org uuid, p_page text)
returns text
language sql
stable
security definer
set search_path to ''
as $$
  select d.decrypted_secret from vault.decrypted_secrets d
   where d.name = 'messenger_page_token:' || p_org::text || ':' || p_page
   limit 1
$$;
revoke all on function public.meta_stored_page_token(uuid, text) from public, anon, authenticated;
grant execute on function public.meta_stored_page_token(uuid, text) to service_role;
