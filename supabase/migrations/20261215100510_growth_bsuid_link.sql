-- specs/016: link a WhatsApp user id to its phone whenever a notice carries both (statuses include them).
create or replace function public.wa_ingest(p_connection uuid, p_body jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  conn public.channel_connections;
  e jsonb;
  ch jsonb;
  v jsonb;
  m jsonb;
  st jsonb;
  v_profile text;
  v_user text;
  v_r text;
  v_stored int := 0;
  v_dup int := 0;
  v_dropped int := 0;
  v_result text;
begin
  select * into conn from public.channel_connections where id = p_connection and deleted_at is null;
  if conn.id is null then
    insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'dropped', 'no_connection');
    return jsonb_build_object('result', 'dropped');
  end if;
  for e in select * from jsonb_array_elements(coalesce(p_body -> 'entry', '[]'::jsonb)) loop
    for ch in select * from jsonb_array_elements(coalesce(e -> 'changes', '[]'::jsonb)) loop
      v := ch -> 'value';
      if ch ->> 'field' <> 'messages' or v -> 'metadata' ->> 'phone_number_id' is distinct from conn.phone_number_id then
        v_dropped := v_dropped + 1;
        continue;
      end if;
      -- WhatsApp usernames: a contact with both a phone (wa_id) and a user id links them on the identity.
      for m in select * from jsonb_array_elements(coalesce(v -> 'contacts', '[]'::jsonb)) loop
        if m ->> 'wa_id' is not null and m ->> 'user_id' is not null then
          perform public._wa_link_phone(x.id, m ->> 'wa_id') from public.channel_identities x
           where x.org_id = conn.org_id and x.channel = 'whatsapp' and x.deleted_at is null
             and (x.address = m ->> 'user_id' or x.platform_user_id = m ->> 'user_id') and x.address not like '+%';
        end if;
      end loop;
      for m in select * from jsonb_array_elements(coalesce(v -> 'messages', '[]'::jsonb)) loop
        select x ->> 'user_id', x -> 'profile' ->> 'name' into v_user, v_profile
        from jsonb_array_elements(coalesce(v -> 'contacts', '[]'::jsonb)) x
        where x ->> 'wa_id' = m ->> 'from' or (x ->> 'user_id') = (m ->> 'from_user_id') limit 1;
        v_r := public._wa_message(conn, m, v_profile, coalesce(v_user, m ->> 'from_user_id'));
        v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
      end loop;
      for st in select * from jsonb_array_elements(coalesce(v -> 'statuses', '[]'::jsonb)) loop
        v_r := public._wa_status(conn, st);
        v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
      end loop;
    end loop;
  end loop;
  v_result := case when v_stored > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end;
  insert into public.wa_raw_events (connection_id, body, result, detail)
  values (conn.id, p_body, v_result, format('stored %s, duplicate %s, dropped %s', v_stored, v_dup, v_dropped));
  if conn.status <> 'connected' and v_stored > 0 then
    update public.channel_connections set status = 'connected', broken_reason = null where id = conn.id;
  end if;
  return jsonb_build_object('result', v_result, 'stored', v_stored, 'duplicate', v_dup, 'dropped', v_dropped);
exception when others then
  insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'error', sqlerrm);
  return jsonb_build_object('result', 'error');
end;
$$;

revoke all on function public.wa_ingest(uuid, jsonb) from public, anon, authenticated;
