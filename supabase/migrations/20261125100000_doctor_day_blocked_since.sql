-- Doctor absence, limits (specs/011): a booking made between "closed" and "absent" is no longer
-- accepted after the day turns absent.
--
-- The offline guard of _appointment_doctor_day_guard accepts a NEW appointment made on its PC before
-- the override was set. It compared with the field time of `status`, which moves on every status
-- change, so closed (10:00) -> absent (11:00) let in a booking made at 10:30, while the day was
-- already closed. doctor_day_status.blocked_since keeps when the day FIRST became blocking (closed or
-- absent) and is cleared when it is not blocking any more (available, limited, leaves_at) or
-- deleted. The trigger below owns it (the app also writes it for its own offline reads):
--   blocked now and blocked before -> least(old blocked_since, the value sent, the status time)
--   newly blocked                  -> least(the value sent, the status time), never after now()
--   not blocked                    -> null
-- The guard compares with blocked_since for closed/absent days, and with the status time as before
-- for limited/leaves_at.

alter table public.doctor_day_status add column if not exists blocked_since timestamptz;

update public.doctor_day_status s
   set blocked_since = coalesce(nullif(s.field_times ->> 'status', '')::timestamptz, s.updated_at)
 where s.status in ('closed', 'absent') and s.deleted_at is null and s.blocked_since is null;

create or replace function public._doctor_day_blocked_since()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_stamp timestamptz;
  v timestamptz;
begin
  if new.status in ('closed', 'absent') and new.deleted_at is null then
    v_stamp := least(coalesce(nullif(new.field_times ->> 'status', '')::timestamptz, now()), now());
    v := least(coalesce(new.blocked_since, v_stamp), v_stamp);
    if tg_op = 'UPDATE' and old.status in ('closed', 'absent') and old.deleted_at is null
       and old.blocked_since is not null then
      v := least(v, old.blocked_since);
    end if;
    new.blocked_since := v;
  else
    new.blocked_since := null;
  end if;
  return new;
end;
$$;

revoke all on function public._doctor_day_blocked_since() from public, anon, authenticated;

drop trigger if exists doctor_day_status_blocked_since on public.doctor_day_status;
create trigger doctor_day_status_blocked_since
  before insert or update on public.doctor_day_status
  for each row execute function public._doctor_day_blocked_since();

-- merge_row: whitelist blocked_since for doctor_day_status, patched on the live definition by its
-- exact anchor (raises if the anchor moved, so a changed function is never half-patched).
do $do$
declare
  v_def text;
  v_anchor text := E'''reason_text'', ''late_min'', ''deleted_at'', ''updated_at'', ''device_id'']';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('''blocked_since''' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'merge_row anchor not found (doctor_day_status blocked_since)';
  end if;
  execute replace(v_def, v_anchor,
    E'''reason_text'', ''late_min'', ''blocked_since'', ''deleted_at'', ''updated_at'', ''device_id'']');
end
$do$;

-- The guard: closed/absent days compare with blocked_since (the first blocking time).
do $do$
declare
  v_def text;
  v_anchor text := E'v_set := coalesce(nullif(v_s.field_times ->> ''status'', '''')::timestamptz, v_s.updated_at);';
begin
  select pg_get_functiondef('public._appointment_doctor_day_guard()'::regprocedure) into v_def;
  if position('blocked_since' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception '_appointment_doctor_day_guard anchor not found (blocked_since)';
  end if;
  execute replace(v_def, v_anchor,
    E'v_set := coalesce(nullif(v_s.field_times ->> ''status'', '''')::timestamptz, v_s.updated_at);\n'
    || E'  if v_s.status in (''closed'', ''absent'') and v_s.blocked_since is not null then\n'
    || E'    v_set := least(v_set, v_s.blocked_since);\n'
    || E'  end if;');
end
$do$;
