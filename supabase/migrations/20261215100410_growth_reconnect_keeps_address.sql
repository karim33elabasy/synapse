-- specs/016: connecting a clinic again replaces only the token and app secret; the receiving address and the
-- verify token stay, so the Meta webhook does not have to be set up again. The bad-signature count is reset.
create or replace function public.platform_connect_whatsapp(p_org uuid, p_phone_number_id text, p_business_id text,
  p_display_phone text, p_token text, p_app_secret text, p_token_expires_at timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_conn uuid;
  v_key text := encode(extensions.gen_random_bytes(18), 'hex');
  v_verify text := encode(extensions.gen_random_bytes(16), 'hex');
  s public.channel_secrets;
begin
  if p_phone_number_id !~ '^[0-9]{5,30}$' or coalesce(p_business_id, '') !~ '^[0-9]{0,30}$'
     or char_length(coalesce(p_token, '')) < 20 or char_length(coalesce(p_app_secret, '')) < 16 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.channel_connections c where c.phone_number_id = p_phone_number_id
             and c.org_id <> p_org and c.deleted_at is null) then
    raise exception 'number_in_use' using errcode = 'P0001';
  end if;
  select id into v_conn from public.channel_connections
   where org_id = p_org and channel = 'whatsapp' and deleted_at is null;
  if v_conn is null then
    v_conn := gen_random_uuid();
    insert into public.channel_connections (id, org_id, channel, phone_number_id, business_id, display_phone,
                                            status, token_expires_at)
    values (v_conn, p_org, 'whatsapp', p_phone_number_id, nullif(p_business_id, ''), left(p_display_phone, 32),
            'not_connected', p_token_expires_at);
  else
    update public.channel_connections set phone_number_id = p_phone_number_id, business_id = nullif(p_business_id, ''),
           display_phone = left(p_display_phone, 32), broken_reason = null,
           status = case when status = 'broken' then 'not_connected' else status end,
           token_expires_at = p_token_expires_at, updated_at = now()
     where id = v_conn;
  end if;
  select * into s from public.channel_secrets where connection_id = v_conn;
  if s.connection_id is not null then
    perform vault.update_secret(s.token_secret_id, p_token);
    perform vault.update_secret(s.app_secret_id, p_app_secret);
    update public.channel_secrets set signature_failures = 0, updated_at = now() where connection_id = v_conn;
    return jsonb_build_object('connection_id', v_conn, 'clinic_key', s.clinic_key,
      'verify_token', (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.verify_token_secret_id),
      'kept_address', true);
  end if;
  insert into public.channel_secrets (connection_id, org_id, clinic_key, token_secret_id, app_secret_id, verify_token_secret_id)
  values (v_conn, p_org, v_key,
          vault.create_secret(p_token, 'wa_token_' || v_conn, 'WhatsApp token'),
          vault.create_secret(p_app_secret, 'wa_app_secret_' || v_conn, 'WhatsApp app secret'),
          vault.create_secret(v_verify, 'wa_verify_' || v_conn, 'WhatsApp webhook verify token'));
  return jsonb_build_object('connection_id', v_conn, 'clinic_key', v_key, 'verify_token', v_verify, 'kept_address', false);
end;
$$;
revoke all on function public.platform_connect_whatsapp(uuid,text,text,text,text,text,timestamptz) from public, anon, authenticated;
grant execute on function public.platform_connect_whatsapp(uuid,text,text,text,text,text,timestamptz) to service_role;
