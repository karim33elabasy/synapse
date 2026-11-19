-- Setup wizard (specs/012, US8, M3): two more role presets, so a clinic with a doctor's assistant or a
-- separate cashier does not have to build the role by hand (research R11, data-model §6).
--
-- | key              | permissions                                                        | limits                  |
-- | `room_assistant` | patients.view, patients.create, queue.manage, visits.record        | no money permission     |
-- | `cashier`        | patients.view, billing.collect, cash.manage                        | max_discount_pct 10     |
--
-- Both are `is_system = false`: the owner can rename them, change their permissions or delete them.
-- Their stored `name` is the key itself (as for the system presets); the app shows the translated name
-- ("مساعد/ة غرفة الكشف" / "Room assistant", "خزنة" / "Cashier") while the name still equals the key,
-- and the owner's own name once renamed.
--
-- 1. `roles_key_check` accepts the two keys; `roles_system_key_check` lets a keyed role be non-system
--    (a custom role still has no key, a system role still has one).
-- 2. `role_templates()` (the preset list `create_clinic` copies into every new clinic; the
--    `staff-admin` and `platform-admin` functions both create clinics through `create_clinic`, there is
--    no separate `admin_create_clinic`) gains both rows, patched at an exact anchor.
-- 3. `role_template_limits()` gives `cashier` the receptionist's discount (10 %), patched at an anchor.
-- 4. `create_clinic` copies `is_system` from the preset list (false for both) and gives the receptionist
--    an explicit 10 % discount: patched so the cashier gets it too.
-- 5. Every clinic lacking the key (also a soft-deleted one: the key stays unique) gets both presets.
--
-- The migration stops when an anchor moved and skips a patch that is already there.

-- 1. Constraints.
alter table public.roles drop constraint if exists roles_key_check;
alter table public.roles add constraint roles_key_check
  check (key is null or key in ('owner', 'receptionist', 'accountant', 'branch_manager', 'doctor',
                                'room_assistant', 'cashier'));
alter table public.roles drop constraint if exists roles_system_key_check;
alter table public.roles add constraint roles_system_key_check
  check (key is not null or not is_system);

-- 2. The preset list.
do $mig$
declare
  v_def text := pg_get_functiondef('public.role_templates()'::regprocedure);
  v_anchor constant text :=
    $a$'{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb$a$;
  v_new constant text :=
    $a$'{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "queue.manage": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true}'::jsonb$a$;
begin
  if v_def like '%room_assistant%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'role_templates anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- 3. The cashier's limits: the receptionist's discount, nothing to approve, today only.
do $mig$
declare
  v_def text := pg_get_functiondef('public.role_template_limits(text)'::regprocedure);
  v_anchor constant text :=
    $a$    when 'accountant' then '{"max_discount_pct":0,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb$a$;
  v_new constant text :=
    $a$    when 'accountant' then '{"max_discount_pct":0,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
    when 'cashier' then '{"max_discount_pct":10,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb$a$;
begin
  if v_def like '%''cashier''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'role_template_limits anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.role_template_limits(text) from public, anon, authenticated;

-- 4. create_clinic: the cashier gets the receptionist's explicit 10 % too.
do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text, jsonb, uuid, text, text)'::regprocedure);
  v_anchor constant text :=
    $a$case when t.key = 'receptionist' then '{"max_discount_pct": 10}'::jsonb else '{}'::jsonb end$a$;
  v_new constant text :=
    $a$case when t.key in ('receptionist', 'cashier') then '{"max_discount_pct": 10}'::jsonb else '{}'::jsonb end$a$;
begin
  if v_def like '%''cashier''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'create_clinic anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;

-- 5. Existing clinics. The cashier copies the clinic's receptionist discount (10 % unless changed).
-- A custom role that already uses the name gets " (2)" on the preset instead, so the unique name holds.
insert into public.roles (org_id, key, name, is_system, permissions, limits)
select o.id, t.key,
       case when exists (select 1 from public.roles n
                         where n.org_id = o.id and n.deleted_at is null
                           and lower(btrim(n.name)) = t.key)
            then t.key || ' (2)' else t.key end,
       false, t.permissions,
       public.role_template_limits(t.key)
         || case when t.key = 'cashier' then jsonb_build_object('max_discount_pct', coalesce(
              (select (r.limits ->> 'max_discount_pct')::numeric from public.roles r
               where r.org_id = o.id and r.key = 'receptionist' and r.deleted_at is null), 10))
            else '{}'::jsonb end
from public.organizations o
cross join public.role_templates() t
where t.key in ('room_assistant', 'cashier')
  and not exists (select 1 from public.roles r where r.org_id = o.id and r.key = t.key);
