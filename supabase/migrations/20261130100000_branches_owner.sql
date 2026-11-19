-- Setup wizard (specs/012, US3, M1): the owner adds, renames and turns off branches within the
-- licence, and a branch's code locks once a numbered row exists in it.
--
-- New columns:
-- - `branches.address` (up to 200 characters), `branches.phone` (`+` optional, 8–15 digits) and
--   `branches.code_locked_at` (set by trigger on the first numbered row in the branch, never cleared);
-- - `subscriptions.max_branches` (null = no limit, else >= 1): the active branches a clinic may have,
--   read from its latest subscription row.
--
-- `manage_branch(p_action, p_branch, p_name, p_code, p_address, p_phone, p_active) returns uuid`:
-- - `add`: name 2–60, code `^[A-Z]{2,4}$` unique in the clinic, within `max_branches`;
-- - `edit`: a null name or code keeps the stored one; address and phone are set as given (null or
--   blank clears them); the code changes only while `code_locked_at` is null;
-- - `set_active`: turning off the only active branch is refused; turning one back on rechecks the
--   licence. Doctors, bookings and PCs of a turned-off branch stay as they are.
-- Permission `settings.clinic` in the branch's clinic (for `add`, the caller's clinic). Errors
-- (P0001): `not_permitted`, `invalid_input`, `branch_code_taken`, `branch_code_locked`,
-- `branch_limit` (DETAIL = the licence's number of branches), `last_active_branch`.
-- Audit rows (entity `branches`): `branch_added`, `branch_changed` (old and new of the changed fields
-- only), `branch_turned_off`. Turning a branch back on is a `branch_changed` with `is_active`.
-- No `events` row: `events` is the patient timeline (`contact_id` is required) and a branch change
-- has no patient; the audit row is the history of the change.
--
-- Triggers `branches_lock_code` after insert on `queue_tickets`, `invoices`, `payments` (branch_id)
-- and `contacts` (first_branch_id); existing branches with such rows are backfilled with the time
-- of their first one.
--
-- `admin_set_licence` (the admin console's subscription form) accepts `p_max_branches`. It is patched
-- at exact anchors on its live definition; the migration stops when an anchor moved and skips the
-- patch when it is already there. The old 9-argument signature is dropped so calls stay unambiguous.

alter table public.branches add column if not exists address text;
alter table public.branches add column if not exists phone text;
alter table public.branches add column if not exists code_locked_at timestamptz;
alter table public.subscriptions add column if not exists max_branches integer;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'branches_address_check') then
    alter table public.branches add constraint branches_address_check
      check (address is null or char_length(address) <= 200);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'branches_phone_check') then
    alter table public.branches add constraint branches_phone_check
      check (phone is null or phone ~ '^\+?[0-9]{8,15}$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscriptions_max_branches_check') then
    alter table public.subscriptions add constraint subscriptions_max_branches_check
      check (max_branches is null or max_branches >= 1);
  end if;
end
$do$;

-- audit_log: the entity `branches` and the three actions, added to the live checks.
do $do$
declare
  v_name text;
  v_vals text[];
  v_add text[];
begin
  foreach v_name in array array['audit_log_entity_check', 'audit_log_action_check'] loop
    select array_agg(m[1]) into v_vals
    from pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
    where c.conrelid = 'public.audit_log'::regclass and c.conname = v_name;
    if v_vals is null or array_length(v_vals, 1) < 10 then
      -- The check is written as one array literal ('{a,b}'::text[]).
      select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
      from pg_constraint c
      where c.conrelid = 'public.audit_log'::regclass and c.conname = v_name;
    end if;
    if v_vals is null or array_length(v_vals, 1) < 10 then
      raise exception '% not readable', v_name;
    end if;
    v_add := case v_name
      when 'audit_log_entity_check' then array['branches']
      else array['branch_added', 'branch_changed', 'branch_turned_off']
    end;
    select array_agg(a) into v_add from unnest(v_add) a where not (a = any (v_vals));
    if v_add is not null then
      v_vals := v_vals || v_add;
      execute format('alter table public.audit_log drop constraint %I', v_name);
      execute format('alter table public.audit_log add constraint %I check (%s = any (%L::text[]))',
        v_name, case v_name when 'audit_log_entity_check' then 'entity' else 'action' end, v_vals);
    end if;
  end loop;
end
$do$;

-- The code locks with the first numbered row of the branch. Cheap: one indexed update that finds
-- nothing once the code is locked.
create or replace function public._branches_lock_code()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.branches set code_locked_at = now()
  where id = new.branch_id and code_locked_at is null;
  return null;
end;
$$;

create or replace function public._branches_lock_code_contact()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.first_branch_id is not null then
    update public.branches set code_locked_at = now()
    where id = new.first_branch_id and code_locked_at is null;
  end if;
  return null;
end;
$$;

revoke all on function public._branches_lock_code() from public, anon, authenticated;
revoke all on function public._branches_lock_code_contact() from public, anon, authenticated;

drop trigger if exists branches_lock_code on public.queue_tickets;
create trigger branches_lock_code after insert on public.queue_tickets
  for each row execute function public._branches_lock_code();
drop trigger if exists branches_lock_code on public.invoices;
create trigger branches_lock_code after insert on public.invoices
  for each row execute function public._branches_lock_code();
drop trigger if exists branches_lock_code on public.payments;
create trigger branches_lock_code after insert on public.payments
  for each row execute function public._branches_lock_code();
drop trigger if exists branches_lock_code on public.contacts;
create trigger branches_lock_code after insert on public.contacts
  for each row execute function public._branches_lock_code_contact();

-- Backfill: the time of the branch's first numbered row.
update public.branches b set code_locked_at = f.first_at
from (
  select x.branch_id, min(x.at) as first_at
  from (
    select branch_id, created_at as at from public.queue_tickets
    union all select branch_id, created_at from public.invoices
    union all select branch_id, created_at from public.payments
    union all select first_branch_id, created_at from public.contacts where first_branch_id is not null
  ) x
  group by x.branch_id
) f
where b.id = f.branch_id and b.code_locked_at is null;

create or replace function public.manage_branch(
  p_action text,
  p_branch uuid default null,
  p_name text default null,
  p_code text default null,
  p_address text default null,
  p_phone text default null,
  p_active boolean default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  v_b public.branches;
  v_id uuid;
  v_name text := nullif(btrim(coalesce(p_name, '')), '');
  v_code text := nullif(upper(btrim(coalesce(p_code, ''))), '');
  v_address text := nullif(btrim(coalesce(p_address, '')), '');
  v_phone text := nullif(regexp_replace(coalesce(p_phone, ''), '[\s-]', '', 'g'), '');
  v_max integer;
  v_active_others integer;
  v_clinics integer;
  v_diff jsonb := '{}'::jsonb;
begin
  if p_action not in ('add', 'edit', 'set_active') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;

  -- The clinic: the branch's own, or for `add` the caller's (a member session belongs to one clinic).
  if p_action = 'add' then
    if p_branch is not null then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    select min(o::text)::uuid, count(*) into v_org, v_clinics from public.my_org_ids() o;
    if v_clinics <> 1 then
      raise exception 'not_permitted' using errcode = 'P0001';
    end if;
  else
    if p_branch is null then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    select b.org_id into v_org from public.branches b where b.id = p_branch;
  end if;
  v_member := public.my_member_id(v_org);
  if v_org is null or v_member is null or not public.has_permission(v_org, 'settings.clinic') then
    raise exception 'not_permitted' using errcode = 'P0001';
  end if;

  -- One branch change at a time per clinic, so the licence count stays true.
  perform 1 from public.organizations where id = v_org for update;
  select s.max_branches into v_max
  from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;

  if p_action in ('add', 'edit') then
    if (v_address is not null and char_length(v_address) > 200)
       or (v_phone is not null and v_phone !~ '^\+?[0-9]{8,15}$') then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
  end if;

  if p_action = 'add' then
    if v_name is null or char_length(v_name) not between 2 and 60
       or v_code is null or v_code !~ '^[A-Z]{2,4}$' then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.branches where org_id = v_org and code = v_code) then
      raise exception 'branch_code_taken' using errcode = 'P0001';
    end if;
    if v_max is not null
       and (select count(*) from public.branches where org_id = v_org and is_active) >= v_max then
      raise exception 'branch_limit' using errcode = 'P0001', detail = v_max::text;
    end if;
    begin
      insert into public.branches (org_id, name, code, address, phone)
      values (v_org, v_name, v_code, v_address, v_phone)
      returning id into v_id;
    exception when unique_violation then
      raise exception 'branch_code_taken' using errcode = 'P0001';
    end;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, 'branches', v_id, 'branch_added',
            jsonb_build_object('name', v_name, 'code', v_code, 'address', v_address, 'phone', v_phone),
            v_member, v_member);
    return v_id;
  end if;

  select * into v_b from public.branches where id = p_branch for update;

  if p_action = 'edit' then
    v_name := coalesce(v_name, v_b.name);
    v_code := coalesce(v_code, v_b.code);
    if char_length(v_name) not between 2 and 60 or v_code !~ '^[A-Z]{2,4}$' then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    if v_code <> v_b.code then
      if v_b.code_locked_at is not null then
        raise exception 'branch_code_locked' using errcode = 'P0001';
      end if;
      if exists (select 1 from public.branches where org_id = v_org and code = v_code and id <> v_b.id) then
        raise exception 'branch_code_taken' using errcode = 'P0001';
      end if;
      v_diff := v_diff || jsonb_build_object('code', jsonb_build_object('old', v_b.code, 'new', v_code));
    end if;
    if v_name <> v_b.name then
      v_diff := v_diff || jsonb_build_object('name', jsonb_build_object('old', v_b.name, 'new', v_name));
    end if;
    if v_address is distinct from v_b.address then
      v_diff := v_diff || jsonb_build_object('address', jsonb_build_object('old', v_b.address, 'new', v_address));
    end if;
    if v_phone is distinct from v_b.phone then
      v_diff := v_diff || jsonb_build_object('phone', jsonb_build_object('old', v_b.phone, 'new', v_phone));
    end if;
    if v_diff = '{}'::jsonb then
      return v_b.id;
    end if;
    begin
      update public.branches
         set name = v_name, code = v_code, address = v_address, phone = v_phone, updated_at = now()
       where id = v_b.id;
    exception when unique_violation then
      raise exception 'branch_code_taken' using errcode = 'P0001';
    end;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, 'branches', v_b.id, 'branch_changed', v_diff, v_member, v_member);
    return v_b.id;
  end if;

  -- set_active
  if p_active is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_active = v_b.is_active then
    return v_b.id;
  end if;
  select count(*) into v_active_others
  from public.branches where org_id = v_org and is_active and id <> v_b.id;
  if not p_active and v_active_others = 0 then
    raise exception 'last_active_branch' using errcode = 'P0001';
  end if;
  if p_active and v_max is not null and v_active_others >= v_max then
    raise exception 'branch_limit' using errcode = 'P0001', detail = v_max::text;
  end if;
  update public.branches set is_active = p_active, updated_at = now() where id = v_b.id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (v_org, v_member, 'branches', v_b.id,
          case when p_active then 'branch_changed' else 'branch_turned_off' end,
          jsonb_build_object('is_active', jsonb_build_object('old', v_b.is_active, 'new', p_active),
                             'name', v_b.name, 'code', v_b.code),
          v_member, v_member);
  return v_b.id;
end;
$$;

revoke all on function public.manage_branch(text, uuid, text, text, text, text, boolean) from public, anon;
grant execute on function public.manage_branch(text, uuid, text, text, text, text, boolean) to authenticated;

-- admin_set_licence: `p_max_branches` (null = no limit, else >= 1).
do $mig$
declare
  v_def text;
  v_new text;
  pairs text[][] := array[
    array[$a$p_notes text DEFAULT NULL::text)$a$,
          $a$p_notes text DEFAULT NULL::text, p_max_branches integer DEFAULT NULL::integer)$a$],
    array[$a$  if p_status = 'suspended' and coalesce(trim(p_notes), '') = '' then$a$,
          $a$  if p_max_branches is not null and p_max_branches < 1 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_status = 'suspended' and coalesce(trim(p_notes), '') = '' then$a$],
    array[$a$currency, notes, created_by)$a$,
          $a$currency, notes, created_by, max_branches)$a$],
    array[$a$p_ends_on, p_amount_minor, p_currency, nullif(trim(p_notes), ''), v_admin)$a$,
          $a$p_ends_on, p_amount_minor, p_currency, nullif(trim(p_notes), ''), v_admin, p_max_branches)$a$]
  ];
  i int;
begin
  if to_regprocedure('public.admin_set_licence(uuid,text,date,date,text,text,bigint,text,text,integer)') is not null then
    return;
  end if;
  v_def := pg_get_functiondef(
    'public.admin_set_licence(uuid,text,date,date,text,text,bigint,text,text)'::regprocedure);
  v_new := v_def;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'admin_set_licence anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
  drop function public.admin_set_licence(uuid, text, date, date, text, text, bigint, text, text);
end;
$mig$;

revoke all on function public.admin_set_licence(uuid, text, date, date, text, text, bigint, text, text, integer)
  from public, anon;
grant execute on function public.admin_set_licence(uuid, text, date, date, text, text, bigint, text, text, integer)
  to authenticated;
