-- Review D item 9: sign-in and PIN brute force.
--
-- Password sign-in goes through the `staff-sign-in` Edge Function (this project is on the Free plan: the Auth
-- "password verification" hook and leaked-password protection are not available). The function asks
-- `sign_in_lookup` (service role only) for the account and its throttle, checks the password itself, records
-- the attempt with `sign_in_record`, and only then asks Auth for a session. Per account (sign-in name, known or
-- not, so the answer never tells whether a name exists):
--   failures 1–3 free; 4th → wait 30 s; 5th 1 min; 6th 2 min; 7th 4 min; 8th and 9th 8 min;
--   10th → soft lock for 30 minutes (each later failure locks 30 minutes again), an owner task and a
--   `security_events` row. Never permanent; a day without failures starts the count again; a right password
--   resets it; `unlock_member_sign_in` (staff.manage, reason required) lifts it at once.
-- Once the Edge secret STAFF_PASSWORD_PEPPER is set, the function stores HMAC(pepper, password) in Auth as each
-- person signs in (`auth_password_state`), so calling Auth directly with the typed password stops working: the
-- function becomes the only door. Set the secret only once every PC runs this build (older builds sign in
-- against Auth directly).
--
-- PIN (offline unlock) attempts and approver-PIN attempts are written on the PC to `security_events` (uploaded
-- later, insert-only; no PIN digit ever). Ten wrong PINs for one person across the clinic's PCs within 24 hours
-- clear their PIN on the server (`members.pin_hash = null`, so every PC asks for the password and a new PIN)
-- and leave an owner task.
-- Readers: `admin.view_audit_log`. No sync change (the table is upload-only).

-- 1. Security events (insert-only).
create table if not exists public.security_events (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  member_id uuid references public.members(id),
  device_id uuid,
  kind text not null check (kind in ('pin_wrong', 'pin_blocked', 'approver_pin_wrong', 'approver_pin_locked',
    'password_throttled', 'password_locked', 'password_unlocked', 'pin_cleared', 'clock_wrong')),
  details jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object' and length(details::text) <= 2000),
  device_time timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  created_by uuid references public.members(id),
  updated_by uuid references public.members(id),
  server_received_at timestamptz not null default now()
);

create index if not exists security_events_org_idx on public.security_events (org_id, created_at desc);
create index if not exists security_events_member_idx on public.security_events (member_id, kind, server_received_at);
create index if not exists security_events_created_by_idx on public.security_events (created_by);
create index if not exists security_events_updated_by_idx on public.security_events (updated_by);

create or replace trigger security_events_stamp before insert on public.security_events
  for each row execute function public.stamp_server_received_at();

alter table public.security_events enable row level security;
revoke all on public.security_events from anon, authenticated;
grant select, insert on public.security_events to authenticated;

create policy security_events_insert on public.security_events for insert to authenticated
with check (
  org_id in (select public.my_org_ids())
  and created_by = public.my_member_id(org_id)
  and updated_by = created_by
  and kind in ('pin_wrong', 'pin_blocked', 'approver_pin_wrong', 'approver_pin_locked', 'clock_wrong')
  and (member_id is null or exists (select 1 from public.members m
                                    where m.id = security_events.member_id and m.org_id = security_events.org_id))
);

create policy security_events_select on public.security_events for select to authenticated
using (public.has_permission(org_id, 'admin.view_audit_log'));

-- 2. Throttle and pepper state (server only).
create table if not exists public.auth_throttle (
  sign_in_name text primary key,
  failures integer not null default 0,
  next_allowed_at timestamptz,
  locked_until timestamptz,
  last_failure_at timestamptz,
  last_ip text,
  updated_at timestamptz not null default now()
);
alter table public.auth_throttle enable row level security;
revoke all on public.auth_throttle from anon, authenticated;

create table if not exists public.auth_password_state (
  user_id uuid primary key,
  peppered_at timestamptz not null default now()
);
alter table public.auth_password_state enable row level security;
revoke all on public.auth_password_state from anon, authenticated;

-- 3. The owner's task when something needs a look (shows in Tasks for the owner role).
create or replace function public._security_owner_task(p_org uuid, p_title text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.staff_tasks (id, org_id, title, assign_to, assignee_role_id, due_date, urgent, status)
  select gen_random_uuid(), p_org, left(btrim(p_title), 120), 'role', r.id, public._clinic_date(p_org, now()), true, 'open'
  from public.roles r
  where r.org_id = p_org and r.key = 'owner'
  limit 1;
end;
$$;
revoke all on function public._security_owner_task(uuid, text) from public, anon, authenticated;

-- 4. The wait after [p_failures] failures, in seconds (the 10th and later lock instead).
create or replace function public._sign_in_wait(p_failures integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when p_failures < 4 then 0
    when p_failures = 4 then 30
    when p_failures = 5 then 60
    when p_failures = 6 then 120
    when p_failures = 7 then 240
    else 480 end
$$;

-- 5. What the sign-in function needs about a name (service role only).
create or replace function public.sign_in_lookup(p_name text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_name text := lower(btrim(coalesce(p_name, '')));
  v_m record;
  v_t public.auth_throttle;
  v_until timestamptz;
begin
  select m.id, m.org_id, m.user_id, m.is_active, u.encrypted_password,
         exists (select 1 from public.auth_password_state s where s.user_id = m.user_id) as peppered
    into v_m
  from public.members m join auth.users u on u.id = m.user_id
  where m.sign_in_name = v_name and not m.is_system;
  select * into v_t from public.auth_throttle t where t.sign_in_name = v_name;
  v_until := greatest(v_t.next_allowed_at, v_t.locked_until);
  return jsonb_build_object(
    'found', v_m.id is not null,
    'member_id', v_m.id,
    'org_id', v_m.org_id,
    'user_id', v_m.user_id,
    'active', coalesce(v_m.is_active, false),
    'hash', v_m.encrypted_password,
    'peppered', coalesce(v_m.peppered, false),
    'wait_s', greatest(0, ceil(extract(epoch from (coalesce(v_until, now()) - now())))::integer),
    'locked', coalesce(v_t.locked_until > now(), false));
end;
$$;
revoke all on function public.sign_in_lookup(text) from public, anon, authenticated;

-- 6. One attempt's outcome (service role only). Returns the wait now in force.
create or replace function public.sign_in_record(p_name text, p_ok boolean, p_ip text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := lower(btrim(coalesce(p_name, '')));
  v_t public.auth_throttle;
  v_f integer;
  v_wait integer;
  v_locked boolean;
  v_member public.members;
begin
  if v_name = '' then
    return jsonb_build_object('wait_s', 0, 'locked', false, 'failures', 0);
  end if;
  if p_ok then
    update public.auth_throttle
       set failures = 0, next_allowed_at = null, locked_until = null, updated_at = now()
     where sign_in_name = v_name;
    return jsonb_build_object('wait_s', 0, 'locked', false, 'failures', 0);
  end if;
  insert into public.auth_throttle (sign_in_name) values (v_name) on conflict (sign_in_name) do nothing;
  select * into v_t from public.auth_throttle where sign_in_name = v_name for update;
  v_f := case when v_t.last_failure_at is null or v_t.last_failure_at < now() - interval '24 hours'
              then 0 else v_t.failures end + 1;
  v_locked := v_f >= 10;
  v_wait := case when v_locked then 1800 else public._sign_in_wait(v_f) end;
  update public.auth_throttle
     set failures = v_f,
         next_allowed_at = case when v_wait > 0 then now() + make_interval(secs => v_wait) end,
         locked_until = case when v_locked then now() + interval '30 minutes' else locked_until end,
         last_failure_at = now(),
         last_ip = left(p_ip, 64),
         updated_at = now()
   where sign_in_name = v_name;
  select * into v_member from public.members m where m.sign_in_name = v_name and not m.is_system;
  if v_member.id is not null and v_wait > 0 then
    insert into public.security_events (org_id, member_id, kind, details)
    values (v_member.org_id, v_member.id, case when v_locked then 'password_locked' else 'password_throttled' end,
            jsonb_build_object('failures', v_f, 'wait_s', v_wait, 'ip', left(p_ip, 64)));
    -- The owner hears once per lock, not at every later failure.
    if v_locked and v_f = 10 then
      perform public._security_owner_task(v_member.org_id,
        'تنبيه أمان: حساب ' || v_member.display_name || ' اتقفل نص ساعة بعد ١٠ محاولات دخول غلط');
    end if;
  end if;
  return jsonb_build_object('wait_s', v_wait, 'locked', v_locked, 'failures', v_f);
end;
$$;
revoke all on function public.sign_in_record(text, boolean, text) from public, anon, authenticated;

-- 7. The function stored a peppered password for this account (service role only).
create or replace function public.sign_in_peppered(p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.auth_password_state (user_id, peppered_at) values (p_user, now())
  on conflict (user_id) do update set peppered_at = excluded.peppered_at;
$$;
revoke all on function public.sign_in_peppered(uuid) from public, anon, authenticated;

-- 8. The owner lifts a sign-in lock (staff.manage, a reason).
create or replace function public.unlock_member_sign_in(p_member uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_m public.members;
  v_actor uuid;
begin
  select * into v_m from public.members where id = p_member;
  if v_m.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_actor := public.my_member_id(v_m.org_id);
  if v_actor is null or not public.has_permission(v_m.org_id, 'staff.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) not between 1 and 200 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  update public.auth_throttle
     set failures = 0, next_allowed_at = null, locked_until = null, updated_at = now()
   where sign_in_name = v_m.sign_in_name;
  insert into public.security_events (org_id, member_id, kind, details, created_by, updated_by)
  values (v_m.org_id, v_m.id, 'password_unlocked', jsonb_build_object('reason', btrim(p_reason)), v_actor, v_actor);
end;
$$;
revoke all on function public.unlock_member_sign_in(uuid, text) from public, anon;
grant execute on function public.unlock_member_sign_in(uuid, text) to authenticated;

-- 9. Who is waiting or locked now, for the Users screen (staff.manage).
create or replace function public.member_sign_in_locks(p_org uuid)
returns table (member_id uuid, failures integer, wait_until timestamptz, locked_until timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, t.failures, t.next_allowed_at, t.locked_until
  from public.members m join public.auth_throttle t on t.sign_in_name = m.sign_in_name
  where m.org_id = p_org and not m.is_system
    and public.has_permission(p_org, 'staff.manage')
    and greatest(t.next_allowed_at, t.locked_until) > now();
$$;
revoke all on function public.member_sign_in_locks(uuid) from public, anon;
grant execute on function public.member_sign_in_locks(uuid) to authenticated;

-- 10. Ten wrong PINs for one person within 24 hours, across the clinic's PCs: their PIN is cleared.
create or replace function public._security_events_pin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer;
  v_m public.members;
begin
  if new.kind <> 'pin_wrong' or new.member_id is null then
    return null;
  end if;
  select count(*) into v_n from public.security_events e
  where e.member_id = new.member_id and e.kind = 'pin_wrong'
    and e.server_received_at > now() - interval '24 hours'
    and e.server_received_at > coalesce((select max(c.server_received_at) from public.security_events c
                                         where c.member_id = new.member_id and c.kind = 'pin_cleared'), '-infinity');
  if v_n < 10 then
    return null;
  end if;
  update public.members set pin_hash = null where id = new.member_id and pin_hash is not null
  returning * into v_m;
  if v_m.id is not null then
    insert into public.security_events (org_id, member_id, kind, details)
    values (v_m.org_id, v_m.id, 'pin_cleared', jsonb_build_object('wrong_pins_24h', v_n));
    perform public._security_owner_task(v_m.org_id,
      'تنبيه أمان: ' || v_n || ' أرقام سرية غلط لـ ' || v_m.display_name || '، والرقم السري اتلغى');
  end if;
  return null;
end;
$$;
revoke all on function public._security_events_pin() from public, anon, authenticated;

create or replace trigger security_events_pin after insert on public.security_events
  for each row execute function public._security_events_pin();
