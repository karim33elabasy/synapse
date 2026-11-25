-- Growth reports (specs/019, M5, US5): the WhatsApp number's daily reading (research R16, R18, FR-032).
--
--   wa_health_targets()                      the connections platform-admin's engine action `wa_health` reads:
--                                            WhatsApp, a phone number id, connected, not deleted, the clinic's
--                                            `growth` switch on, its licence able to write, and no reading in the
--                                            last 20 hours. Service role only.
--   wa_health_save(connection, reading jsonb) one reading from _shared/wa_health.ts (`readHealth`):
--                                            { quality_raw, limit_tier, throughput, status, name_status,
--                                              display_phone, source } or { code }.
--                                            Quality maps GREEN/HIGH → high, YELLOW/MEDIUM → medium, RED/LOW → low,
--                                            anything else → unknown; a wa_quality_readings row (source poll or
--                                            team); quality, messaging_limit (when read), checked_at (and the shown
--                                            number when read) copied to channel_connections. A code:
--                                            token_expired (Meta 190 / 102) → the connection broken as 016 does;
--                                            any other code → one platform_audit `wa_health_failed` a day per clinic.
--                                            Returns { quality, messaging_limit, status, name_status } or
--                                            { code, broken }. Service role only.
-- Readings live 90 days (growth_nightly's life rules, M7b).
--
-- Additive only: functions (create or replace). No drop, delete or truncate. Safe to run again. Needs M1.

create or replace function public.wa_health_targets()
returns table (connection_id uuid, org_id uuid, phone_number_id text)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.org_id, c.phone_number_id
    from public.channel_connections c
   where c.channel = 'whatsapp' and c.deleted_at is null and c.status = 'connected'
     and c.phone_number_id is not null and c.phone_number_id <> ''
     and public._engine_switch_on(c.org_id, 'growth')
     and coalesce((public._licence_compute(c.org_id, now())).can_write, false)
     and not exists (select 1 from public.wa_quality_readings r
                      where r.connection_id = c.id and r.read_at > now() - interval '20 hours')
   order by c.checked_at nulls first, c.id
   limit 500
$$;
comment on function public.wa_health_targets() is
  'specs/019 R18: the WhatsApp connections platform-admin wa_health reads tonight. Service role only.';

create or replace function public.wa_health_save(p_connection uuid, p_reading jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_conn record;
  v_code text := left(nullif(p_reading ->> 'code', ''), 60);
  v_raw text := upper(left(nullif(p_reading ->> 'quality_raw', ''), 20));
  v_quality text;
  v_limit text := left(nullif(p_reading ->> 'limit_tier', ''), 30);
  v_source text := case when p_reading ->> 'source' = 'team' then 'team' else 'poll' end;
begin
  if p_connection is null or p_reading is null or jsonb_typeof(p_reading) <> 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select c.id, c.org_id into v_conn from public.channel_connections c
   where c.id = p_connection and c.deleted_at is null;
  if v_conn.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;

  if v_code is not null then
    if v_code = 'token_expired' then
      update public.channel_connections set status = 'broken', broken_reason = 'token_expired', checked_at = now(),
                                            updated_at = now()
       where id = p_connection and (status <> 'broken' or broken_reason is distinct from 'token_expired');
      return jsonb_build_object('code', v_code, 'broken', true);
    end if;
    if not exists (select 1 from public.platform_audit a
                    where a.action = 'wa_health_failed' and a.org_id = v_conn.org_id
                      and a.at > now() - interval '1 day') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'wa_health_failed', v_conn.org_id,
              jsonb_build_object('connection_id', p_connection, 'code', v_code));
    end if;
    return jsonb_build_object('code', v_code, 'broken', false);
  end if;

  v_quality := case when v_raw in ('GREEN', 'HIGH') then 'high'
                    when v_raw in ('YELLOW', 'MEDIUM') then 'medium'
                    when v_raw in ('RED', 'LOW') then 'low'
                    else 'unknown' end;
  insert into public.wa_quality_readings (org_id, connection_id, read_at, quality, quality_raw, limit_tier, throughput,
                                          status, name_status, source)
  values (v_conn.org_id, p_connection, now(), v_quality, v_raw, v_limit,
          left(nullif(p_reading ->> 'throughput', ''), 30), left(nullif(p_reading ->> 'status', ''), 30),
          left(nullif(p_reading ->> 'name_status', ''), 30), v_source);
  update public.channel_connections set
    quality = v_quality,
    messaging_limit = coalesce(v_limit, messaging_limit),
    display_phone = coalesce(left(nullif(p_reading ->> 'display_phone', ''), 40), display_phone),
    checked_at = now(),
    updated_at = now()
   where id = p_connection;
  return jsonb_build_object('quality', v_quality, 'messaging_limit', v_limit,
                            'status', left(nullif(p_reading ->> 'status', ''), 30),
                            'name_status', left(nullif(p_reading ->> 'name_status', ''), 30));
end;
$$;
comment on function public.wa_health_save(uuid, jsonb) is
  'specs/019 R16: saves one reading of a WhatsApp number (or its failure) and copies it to the connection. Service role only.';

revoke all on function public.wa_health_targets() from public, anon, authenticated;
revoke all on function public.wa_health_save(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.wa_health_targets() to service_role;
grant execute on function public.wa_health_save(uuid, jsonb) to service_role;
