-- ===== migrations/20261114100600_extend_audit_log_money.sql =====
-- audit_log learns the money entities and actions (specs/005 data-model §13). The insert policy gains
-- the permission each new entity needs; the server functions write the rest as security definer.

alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets',
  'visits', 'invoices', 'invoice_voids', 'payments', 'payment_methods', 'review_flags', 'roles'));

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded',
  'department_changed', 'item_changed', 'doctor_changed', 'period_changed', 'period_ended',
  'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed',
  'visit_changed', 'price_typed', 'price_edited', 'discount_given', 'invoice_voided',
  'payment_refunded', 'payment_method_changed', 'money_settings_changed', 'role_money_changed',
  'review_accepted', 'review_reversed', 'void_duplicate'));

drop policy audit_log_insert on public.audit_log;

create policy audit_log_insert on public.audit_log
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and actor_member_id = public.my_member_id(org_id)
    and updated_by = public.my_member_id(org_id)
    and (action <> 'sync_change_discarded' or public.has_permission(org_id, 'sync.discard'))
    and (entity not in ('departments', 'catalog_items') or public.has_permission(org_id, 'catalog.manage'))
    and (entity not in ('doctors', 'doctor_periods', 'doctor_schedules', 'doctor_booking_settings')
         or public.has_permission(org_id, 'doctors.manage'))
    and (entity <> 'appointments' or public.has_permission(org_id, 'appointments.manage'))
    and (entity <> 'queue_tickets' or public.has_permission(org_id, 'queue.manage'))
    and (entity <> 'visits' or public.has_permission(org_id, 'visits.record'))
    and (entity <> 'payment_methods' or public.has_permission(org_id, 'settings.clinic'))
    and (entity not in ('invoices', 'payments')
         or (case
               when action = 'invoice_voided' then public.has_permission(org_id, 'billing.void')
               when action = 'payment_refunded' then public.has_permission(org_id, 'billing.refund')
               when action in ('price_typed', 'price_edited', 'discount_given')
                 then public.has_permission(org_id, 'visits.record')
               else public.has_permission(org_id, 'billing.collect') end))
    and entity not in ('invoice_voids', 'review_flags', 'roles')
  );

-- ===== migrations/20261114100700_create_record_money.sql =====
-- record_money: the one door money rows come through (specs/005 contracts/server-contract.md, research R2).
-- It keeps every well-formed row from the caller's own member, even one turned off meanwhile, and
-- writes review_flags for every rule the row broke. It never refuses a row for a business rule
-- (constitution III); it refuses only a row that is malformed or not the caller's own.

create or replace function public.record_money(p_table text, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_id uuid;
  v_author uuid;
  v_user uuid;
  v_active boolean;
  v_perms jsonb;
  v_limits jsonb;
  v_currency text;
  v_cols text;
  v_inserted integer;
  v_flags text[] := '{}';
  v_con text;
  v_col text;
  v_need text;
  v_max numeric;
  v_inv public.invoices;
  v_pay public.payments;
  v_net bigint;
  v_at timestamptz;
  v_lic record;
  v_sums record;
  v_rule text;
begin
  if p_table is null or p_table not in ('invoices', 'invoice_lines', 'invoice_voids', 'payments') then
    raise exception 'bad_table' using errcode = 'P0001';
  end if;
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
  end if;

  begin
    v_org := (p_row ->> 'org_id')::uuid;
    v_id := (p_row ->> 'id')::uuid;
    v_author := (p_row ->> 'created_by')::uuid;
  exception when invalid_text_representation then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_org is null or v_id is null or v_author is null then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

  -- The author is the caller's own member of that clinic, active or not.
  select m.user_id, m.is_active, r.permissions, r.limits
    into v_user, v_active, v_perms, v_limits
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_author and m.org_id = v_org;
  if v_user is distinct from (select auth.uid()) then
    raise exception 'not_author' using errcode = 'P0001';
  end if;

  select o.currency into v_currency from public.organizations o where o.id = v_org;
  if p_table in ('invoices', 'payments') and (p_row ->> 'currency') is distinct from v_currency then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'currency';
  end if;

  select string_agg(format('%I', a.attname), ', ') into v_cols
  from jsonb_object_keys(p_row) as k
  join pg_attribute a on a.attname = k
  where a.attrelid = format('public.%I', p_table)::regclass
    and a.attnum > 0 and not a.attisdropped and a.attname <> 'server_received_at';

  begin
    execute format(
      'insert into public.%1$I (%2$s) select %2$s from jsonb_populate_record(null::public.%1$I, $1) '
      'on conflict do nothing', p_table, v_cols)
      using p_row;
    get diagnostics v_inserted = row_count;
  exception
    when check_violation or foreign_key_violation or not_null_violation
         or invalid_text_representation or numeric_value_out_of_range or datatype_mismatch then
      get stacked diagnostics v_con = constraint_name, v_col = column_name;
      raise exception 'bad_row' using errcode = 'P0001', detail = coalesce(v_col, v_con, 'row');
  end;

  if v_inserted = 0 then
    -- Same id uploaded twice, or a second void of the same invoice from another PC.
    if p_table = 'invoice_voids'
       and not exists (select 1 from public.invoice_voids where id = v_id) then
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                    created_by, updated_by)
      values (v_org, v_author, 'invoices', (p_row ->> 'invoice_id')::uuid, 'void_duplicate',
              p_row ->> 'reason_text', jsonb_build_object('void_id', v_id), v_author, v_author);
    end if;
    return jsonb_build_object('status', 'exists', 'flags', '[]'::jsonb);
  end if;

  -- Rules: each one broken writes a flag and the row stays.
  if not v_active then
    v_flags := v_flags || 'member_disabled';
  end if;

  v_need := case
    when p_table = 'invoices' then 'visits.record'
    when p_table = 'invoice_voids' then 'billing.void'
    when p_table = 'payments' then case p_row ->> 'kind'
      when 'refund' then 'billing.refund' else 'billing.collect' end
    else null end;
  if v_need is not null and coalesce(v_perms ->> v_need, 'false') <> 'true' then
    v_flags := v_flags || 'no_permission';
  end if;

  if p_table = 'invoices' then
    select * into v_inv from public.invoices where id = v_id;
    v_max := nullif(v_limits ->> 'max_discount_pct', '')::numeric;
    if v_max is not null and v_inv.subtotal_minor > 0
       and (v_inv.line_discount_minor + v_inv.invoice_discount_minor) * 100 > v_max * v_inv.subtotal_minor then
      v_flags := v_flags || 'over_discount_limit';
    end if;
    v_at := v_inv.issued_at;
  elsif p_table = 'payments' then
    select * into v_pay from public.payments where id = v_id;
    if v_pay.kind = 'refund' and (
         select -coalesce(sum(r.amount_minor), 0) from public.payments r
         where r.reverses_payment_id = v_pay.reverses_payment_id)
       > (select p.amount_minor from public.payments p where p.id = v_pay.reverses_payment_id) then
      v_flags := v_flags || 'over_refund';
    end if;
    v_at := v_pay.paid_at;
  elsif p_table = 'invoice_voids' then
    select coalesce(sum(p.amount_minor), 0) into v_net
    from public.payments p where p.invoice_id = (p_row ->> 'invoice_id')::uuid;
    if v_net <> 0 then
      v_flags := v_flags || 'void_with_payments';
    end if;
    v_at := (p_row ->> 'voided_at')::timestamptz;
  end if;

  if p_table = 'invoice_lines' then
    select * into v_inv from public.invoices where id = (p_row ->> 'invoice_id')::uuid;
    select count(*) as n, sum(qty * unit_price_minor) as sub, sum(discount_minor) as ld,
           sum(invoice_discount_share_minor) as idsc, sum(total_minor) as tot
      into v_sums from public.invoice_lines where invoice_id = v_inv.id;
    if v_sums.n = v_inv.line_count and (
         v_sums.sub <> v_inv.subtotal_minor or v_sums.ld <> v_inv.line_discount_minor
         or v_sums.idsc <> v_inv.invoice_discount_minor or v_sums.tot <> v_inv.total_minor) then
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (v_org, 'invoices', v_inv.id, 'totals_mismatch',
              jsonb_build_object('lines_total', v_sums.tot, 'invoice_total', v_inv.total_minor))
      on conflict do nothing;
      v_flags := v_flags || 'totals_mismatch';
    end if;
  else
    select s.ends_on, s.status into v_lic
    from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;
    if found and v_lic.status <> 'grace' and v_lic.ends_on < (v_at at time zone 'UTC')::date then
      v_flags := v_flags || 'licence_expired';
    end if;

    foreach v_rule in array v_flags loop
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (v_org, p_table, v_id, v_rule, jsonb_build_object(
        'member_id', v_author,
        'limit_pct', v_max,
        'at', v_at))
      on conflict do nothing;
    end loop;
  end if;

  return jsonb_build_object('status', 'inserted', 'flags', to_jsonb(v_flags));
end;
$$;

revoke all on function public.record_money(text, jsonb) from public, anon;
grant execute on function public.record_money(text, jsonb) to authenticated;

-- ===== migrations/20261114100800_create_decide_review_flag.sql =====
-- decide_review_flag: the owner accepts a "To review" item, or reverses it with a reason and the
-- reversing row already saved (a void or a refund). Both choices are logged.

create or replace function public.decide_review_flag(
  p_id uuid,
  p_decision text,
  p_reason text default null,
  p_reversing_entity text default null,
  p_reversing_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_flag public.review_flags;
  v_member uuid;
  v_ok boolean;
begin
  select * into v_flag from public.review_flags where id = p_id for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_flag.org_id);
  if v_member is null or not public.has_permission(v_flag.org_id, 'billing.review') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_flag.status <> 'open' then
    raise exception 'already_decided' using errcode = 'P0001';
  end if;
  if p_decision not in ('accepted', 'reversed') then
    raise exception 'bad_decision' using errcode = 'P0001';
  end if;

  if p_decision = 'reversed' then
    if coalesce(btrim(p_reason), '') = '' then
      raise exception 'reason_required' using errcode = 'P0001';
    end if;
    if p_reversing_entity = 'invoice_voids' then
      select exists (select 1 from public.invoice_voids v
        where v.id = p_reversing_id and v.org_id = v_flag.org_id
          and v.invoice_id = case v_flag.entity
            when 'invoices' then v_flag.entity_id
            else null end) into v_ok;
    elsif p_reversing_entity = 'payments' then
      select exists (select 1 from public.payments p
        where p.id = p_reversing_id and p.org_id = v_flag.org_id and p.kind = 'refund'
          and p.reverses_payment_id = v_flag.entity_id) into v_ok;
    else
      v_ok := false;
    end if;
    if not v_ok then
      raise exception 'reversing_row_missing' using errcode = 'P0001';
    end if;
  end if;

  update public.review_flags
  set status = p_decision, decided_by = v_member, decided_at = now(), reason = nullif(btrim(p_reason), ''),
      reversing_entity = case when p_decision = 'reversed' then p_reversing_entity end,
      reversing_id = case when p_decision = 'reversed' then p_reversing_id end,
      updated_at = now()
  where id = p_id;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                created_by, updated_by)
  values (v_flag.org_id, v_member, 'review_flags', p_id,
          case p_decision when 'accepted' then 'review_accepted' else 'review_reversed' end,
          nullif(btrim(p_reason), ''),
          jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id),
          v_member, v_member);

  return jsonb_build_object('status', p_decision);
end;
$$;

revoke all on function public.decide_review_flag(uuid, text, text, text, uuid) from public, anon;
grant execute on function public.decide_review_flag(uuid, text, text, text, uuid) to authenticated;

-- ===== migrations/20261114100900_extend_permissions_money.sql =====
-- Money permissions (specs/005 research R15, clarification 4). Owner: all five. Receptionist: record
-- visits, collect, and void unpaid invoices; refunds are the owner's until granted. The receptionist's
-- starting discount limit is 10% (roles.limits.max_discount_pct); the Owner has none.

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "devices.register": true, "staff.manage": true, "settings.clinic": true,
           "sync.discard": true, "catalog.manage": true, "doctors.manage": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true,
           "billing.refund": true, "billing.review": true}'::jsonb
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

update public.roles
set permissions = permissions || '{"visits.record": true, "billing.collect": true, "billing.void": true,
                                   "billing.refund": true, "billing.review": true}'::jsonb
where key = 'owner';

update public.roles
set permissions = permissions || '{"visits.record": true, "billing.collect": true, "billing.void": true}'::jsonb,
    limits = case when limits ? 'max_discount_pct' then limits
                  else limits || '{"max_discount_pct": 10}'::jsonb end
where key = 'receptionist';

-- New clinics: the receptionist starts with the 10% limit.
create or replace function public.create_clinic(
  p_name text,
  p_branches jsonb,
  p_owner_user_id uuid,
  p_owner_display_name text,
  p_owner_sign_in_name text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := gen_random_uuid();
  v_owner_role uuid;
  v_branch jsonb;
  v_claims_role text := coalesce(
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  if not (public.is_platform_admin() or v_claims_role = 'service_role') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_branches) is distinct from 'array' or jsonb_array_length(p_branches) < 1 then
    raise exception 'branches_required' using errcode = 'P0001';
  end if;

  insert into public.organizations (id, name) values (v_org, p_name);

  for v_branch in select * from jsonb_array_elements(p_branches) loop
    insert into public.branches (org_id, name, code)
    values (v_org, v_branch ->> 'name', upper(v_branch ->> 'code'));
  end loop;

  insert into public.roles (org_id, key, name, is_system, permissions, limits)
  select v_org, t.key, t.name, t.is_system, t.permissions,
         case when t.key = 'receptionist' then '{"max_discount_pct": 10}'::jsonb else '{}'::jsonb end
  from public.role_templates() t;

  select r.id into v_owner_role from public.roles r where r.org_id = v_org and r.key = 'owner';

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
  values (v_org, p_owner_user_id, v_owner_role, p_owner_display_name, p_owner_sign_in_name);

  perform public.seed_payment_methods(v_org);

  return v_org;
end;
$$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;

-- ===== migrations/20261114101000_create_set_role_money.sql =====
-- set_role_money: the owner changes a role's money permissions and discount limit from Settings
-- (specs/005 research R15). The full role editor is slice 007.

create or replace function public.set_role_money(p_role uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_key text;
  v_member uuid;
  v_role_key text;
  v_perms jsonb;
  v_limits jsonb;
  v_old jsonb;
begin
  select r.org_id, r.key, r.permissions, r.limits into v_org, v_role_key, v_perms, v_limits
  from public.roles r where r.id = p_role for update;
  if v_org is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public.has_permission(v_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_old := jsonb_build_object('permissions', v_perms, 'limits', v_limits);

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key in ('visits.record', 'billing.collect', 'billing.void', 'billing.refund', 'billing.review') then
      if jsonb_typeof(p_patch -> v_key) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if v_key = 'billing.review' and v_role_key = 'owner' and (p_patch ->> v_key) <> 'true' then
        raise exception 'owner_keeps_review' using errcode = 'P0001';
      end if;
      v_perms := v_perms || jsonb_build_object(v_key, (p_patch ->> v_key)::boolean);
    elsif v_key = 'max_discount_pct' then
      if jsonb_typeof(p_patch -> v_key) = 'null' then
        v_limits := v_limits - 'max_discount_pct';
      elsif jsonb_typeof(p_patch -> v_key) = 'number'
            and (p_patch ->> v_key) ~ '^[0-9]{1,3}$' and (p_patch ->> v_key)::int <= 100 then
        v_limits := v_limits || jsonb_build_object('max_discount_pct', (p_patch ->> v_key)::int);
      else
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    else
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;

  update public.roles set permissions = v_perms, limits = v_limits where id = p_role;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (v_org, v_member, 'roles', p_role, 'role_money_changed',
          jsonb_build_object('patch', p_patch, 'from', v_old));

  return jsonb_build_object('permissions', v_perms, 'limits', v_limits);
end;
$$;

revoke all on function public.set_role_money(uuid, jsonb) from public, anon;
grant execute on function public.set_role_money(uuid, jsonb) to authenticated;

-- ===== migrations/20261114101100_extend_set_clinic_rules_money.sql =====
alter table public.organizations add column if not exists brand jsonb not null default '{}'::jsonb;

-- set_clinic_rules, extended for money (specs/005 research R6, data-model §1): the `money` settings,
-- three more reason lists (discount, void, refund) and the clinic's brand (receipt logo, phone, address).
-- `money` and `reasons` merge one level deep, so changing one list keeps the others.

create or replace function public.set_clinic_rules(p_org uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid := public.my_member_id(p_org);
  v_key text;
  v_old jsonb;
  v_new jsonb;
  v_item jsonb;
  v_list text;
  v_current_currency text;
  v_tz text;
  v_cur text;
  v_bk text;
  v_mk text;
  v_settings jsonb;
  v_brand jsonb;
begin
  if v_member is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key not in ('country', 'week_start', 'clock', 'booking', 'reasons', 'timezone', 'currency', 'money', 'brand') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;

  if p_patch ? 'country' and (jsonb_typeof(p_patch -> 'country') <> 'string'
      or (p_patch ->> 'country') !~ '^[A-Z]{2}$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_patch ? 'week_start' and (jsonb_typeof(p_patch -> 'week_start') <> 'number'
      or (p_patch ->> 'week_start') !~ '^[1-7]$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_patch ? 'clock' and not coalesce((p_patch ->> 'clock') = any (array['12h', '24h']), false) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_patch ? 'booking' then
    if jsonb_typeof(p_patch -> 'booking') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_bk in select jsonb_object_keys(p_patch -> 'booking') loop
      if v_bk not in ('mode', 'queue_rule', 'default_minutes', 'max_per_period', 'allow_over',
                      'late_after_min', 'follow_up_days') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    v_item := p_patch -> 'booking';
    if v_item ? 'mode' and not coalesce((v_item ->> 'mode') = any (array['fixed_time', 'walk_in', 'mixed']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'queue_rule' and not coalesce((v_item ->> 'queue_rule') = any (array['first_due', 'booked_when_due', 'booked_always']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'default_minutes' and (jsonb_typeof(v_item -> 'default_minutes') <> 'number'
        or (v_item ->> 'default_minutes')::numeric not between 5 and 480
        or (v_item ->> 'default_minutes')::numeric % 5 <> 0) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'max_per_period' and jsonb_typeof(v_item -> 'max_per_period') <> 'null'
        and (jsonb_typeof(v_item -> 'max_per_period') <> 'number'
             or (v_item ->> 'max_per_period')::numeric not between 1 and 500) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'allow_over' and jsonb_typeof(v_item -> 'allow_over') <> 'boolean' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'late_after_min' and (jsonb_typeof(v_item -> 'late_after_min') <> 'number'
        or (v_item ->> 'late_after_min')::numeric not between 0 and 240) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'follow_up_days' and (jsonb_typeof(v_item -> 'follow_up_days') <> 'number'
        or (v_item ->> 'follow_up_days')::numeric not between 0 and 365) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'reasons' then
    if jsonb_typeof(p_patch -> 'reasons') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_list in select jsonb_object_keys(p_patch -> 'reasons') loop
      if v_list not in ('move', 'cancel', 'discount', 'void', 'refund') or jsonb_typeof(p_patch -> 'reasons' -> v_list) <> 'array' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      for v_item in select jsonb_array_elements(p_patch -> 'reasons' -> v_list) loop
        if jsonb_typeof(v_item) <> 'object'
            or jsonb_typeof(v_item -> 'code') is distinct from 'string'
            or (v_item ->> 'code') !~ '^[a-z0-9_]{1,40}$' then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
        -- An owner-added reason (code starts with c_) carries its own words in both languages.
        if (v_item ->> 'code') like 'c\_%' and (
            jsonb_typeof(v_item -> 'text') is distinct from 'object'
            or char_length(coalesce(v_item -> 'text' ->> 'ar', '')) not between 1 and 60
            or char_length(coalesce(v_item -> 'text' ->> 'en', '')) not between 1 and 60) then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
        if v_item ? 'hidden' and jsonb_typeof(v_item -> 'hidden') <> 'boolean' then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
      end loop;
    end loop;
  end if;

  if p_patch ? 'money' then
    if jsonb_typeof(p_patch -> 'money') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_item := p_patch -> 'money';
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('fee_due', 'ask_collect_on_arrival', 'print_slip_on_arrival', 'round_minor', 'paper',
                      'copies', 'receipt_header', 'receipt_footer', 'show_balance', 'show_list_price') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'fee_due' and not coalesce((v_item ->> 'fee_due') = any (array['on_visit', 'on_arrival']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'paper' and not coalesce((v_item ->> 'paper') = any (array['A5', 'A4']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'round_minor' and (jsonb_typeof(v_item -> 'round_minor') <> 'number'
        or (v_item ->> 'round_minor') not in ('1', '50', '100', '500')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'copies' and (jsonb_typeof(v_item -> 'copies') <> 'number'
        or (v_item ->> 'copies') not in ('1', '2')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    foreach v_mk in array array['ask_collect_on_arrival', 'print_slip_on_arrival', 'show_balance', 'show_list_price'] loop
      if v_item ? v_mk and jsonb_typeof(v_item -> v_mk) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    foreach v_mk in array array['receipt_header', 'receipt_footer'] loop
      if v_item ? v_mk and (jsonb_typeof(v_item -> v_mk) <> 'object'
          or char_length(coalesce(v_item -> v_mk ->> 'ar', '')) > 200
          or char_length(coalesce(v_item -> v_mk ->> 'en', '')) > 200) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  if p_patch ? 'brand' then
    v_item := p_patch -> 'brand';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('logo_path', 'phone', 'address') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'logo_path' and jsonb_typeof(v_item -> 'logo_path') <> 'null'
        and (jsonb_typeof(v_item -> 'logo_path') <> 'string'
             or (v_item ->> 'logo_path') !~ ('^' || p_org::text || '/logo\.(png|jpg|jpeg)$')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'phone' and (jsonb_typeof(v_item -> 'phone') <> 'string'
        or char_length(v_item ->> 'phone') > 40) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'address' and (jsonb_typeof(v_item -> 'address') <> 'object'
        or char_length(coalesce(v_item -> 'address' ->> 'ar', '')) > 200
        or char_length(coalesce(v_item -> 'address' ->> 'en', '')) > 200) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';
    if v_tz is null or not exists (select 1 from pg_catalog.pg_timezone_names where name = v_tz) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  select o.currency into v_current_currency from public.organizations o where o.id = p_org for update;
  if p_patch ? 'currency' then
    v_cur := p_patch ->> 'currency';
    if v_cur is null or v_cur !~ '^[A-Z]{3}$' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_cur <> coalesce(v_current_currency, '') and (
        exists (select 1 from public.catalog_items ci where ci.org_id = p_org and ci.default_price_minor is not null)
        or exists (select 1 from public.item_prices ip where ip.org_id = p_org)
        or exists (select 1 from public.price_changes pc where pc.org_id = p_org)) then
      raise exception 'currency_locked' using errcode = 'P0001';
    end if;
  end if;

  select o.settings, o.brand into v_old, v_brand from public.organizations o where o.id = p_org;
  v_settings := v_old || (p_patch - 'timezone' - 'currency' - 'reasons' - 'money' - 'brand');
  if p_patch ? 'reasons' then
    v_settings := jsonb_set(v_settings, '{reasons}',
      coalesce(v_old -> 'reasons', '{}'::jsonb) || (p_patch -> 'reasons'));
  end if;
  if p_patch ? 'money' then
    v_settings := jsonb_set(v_settings, '{money}',
      coalesce(v_old -> 'money', '{}'::jsonb) || (p_patch -> 'money'));
  end if;
  update public.organizations
  set settings = v_settings,
      brand = case when p_patch ? 'brand' then v_brand || (p_patch -> 'brand') else brand end,
      timezone = coalesce(v_tz, timezone),
      currency = coalesce(v_cur, currency)
  where id = p_org
  returning settings into v_new;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org, v_member, 'organizations', p_org,
          case when p_patch ? 'money' or p_patch ? 'brand' then 'money_settings_changed'
               else 'clinic_rules_changed' end,
          jsonb_build_object('patch', p_patch, 'from_settings', v_old));
  return v_new;
end;
$$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;

-- ===== migrations/20261114101200_extend_merge_row_money.sql =====
-- merge_row for money (specs/005 contracts/server-contract.md): whitelists payment_methods
-- (settings.clinic), visits and visit_items (visits.record). Turning off or renaming a payment method
-- must keep at least one active cash method and 1–40 characters per language name.

create or replace function public.merge_row(
  p_table text,
  p_id uuid,
  p_op text,
  p_data jsonb,
  p_device_ts timestamptz
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cols text[];
  v_perm text;
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_org uuid;
  v_member uuid;
  v_found boolean;
  v_key text;
  v_text text;
  v_i integer;
  v_inserted integer;
  v_present text[];
  v_times jsonb := '{}'::jsonb;
  v_applied jsonb := '{}'::jsonb;
  v_set text;
  v_insert_cols text;
  v_insert_vals text;
  v_fk_cols text[] := array['department_id', 'item_id', 'doctor_id', 'branch_id', 'schedule_id', 'device_id',
    'contact_id', 'appointment_id', 'visit_id'];
  v_fk_tables text[] := array['departments', 'catalog_items', 'doctors', 'branches', 'doctor_schedules', 'devices',
    'contacts', 'appointments', 'visits'];
  v_exists boolean;
  v_keys text[];
begin
  if p_op is null or p_op not in ('PUT', 'PATCH') then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;

  -- The whitelist: writable columns and the permission that writes them.
  v_cols := case p_table
    when 'departments' then array['name', 'name_i18n', 'color_index', 'preset_key', 'is_active',
      'deleted_at', 'updated_at', 'device_id']
    when 'catalog_items' then array['department_id', 'kind', 'service_type', 'name', 'name_i18n',
      'code', 'duration_min', 'default_price_minor', 'preset_key', 'is_active', 'deleted_at',
      'updated_at', 'device_id']
    when 'item_prices' then array['item_id', 'branch_id', 'doctor_id', 'price_minor', 'deleted_at',
      'updated_at', 'device_id']
    when 'doctors' then array['name', 'title', 'department_id', 'phone_e164', 'notes', 'branch_ids',
      'offers_all_of_specialty', 'is_active', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_services' then array['doctor_id', 'item_id', 'rule', 'deleted_at', 'updated_at',
      'device_id']
    when 'doctor_schedules' then array['doctor_id', 'kind', 'valid_from', 'valid_to', 'label',
      'deleted_at', 'updated_at', 'device_id']
    when 'doctor_periods' then array['schedule_id', 'doctor_id', 'branch_id', 'weekday', 'starts',
      'ends', 'room', 'label', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_booking_settings' then array['doctor_id', 'mode', 'queue_rule', 'default_minutes',
      'max_per_period', 'allow_over', 'late_after_min', 'follow_up_days', 'deleted_at', 'updated_at',
      'device_id']
    when 'appointments' then array['branch_id', 'doctor_id', 'contact_id', 'item_id', 'kind', 'source',
      'date', 'starts', 'ends', 'status', 'cancel_reason_code', 'cancel_reason_text', 'confirm_state',
      'confirm_at', 'confirm_by', 'notes', 'deleted_at', 'updated_at', 'device_id']
    when 'payment_methods' then array['code', 'kind', 'name_i18n', 'needs_reference', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id']
    when 'visits' then array['contact_id', 'branch_id', 'doctor_id', 'department_id', 'appointment_id',
      'visited_at', 'notes', 'deleted_at', 'updated_at', 'device_id']
    when 'visit_items' then array['visit_id', 'item_id', 'kind', 'qty', 'site', 'notes', 'deleted_at',
      'updated_at', 'device_id']
    when 'queue_tickets' then array['appointment_id', 'branch_id', 'doctor_id', 'contact_id', 'date',
      'ticket_no', 'due_key', 'urgent', 'booked_on_time', 'pinned', 'status', 'arrived_at', 'called_at',
      'in_room_at', 'done_at', 'deleted_at', 'updated_at', 'device_id']
    else null
  end;
  if v_cols is null then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  v_perm := case
    when p_table in ('departments', 'catalog_items', 'item_prices') then 'catalog.manage'
    when p_table = 'appointments' then 'appointments.manage'
    when p_table = 'queue_tickets' then 'queue.manage'
    when p_table = 'payment_methods' then 'settings.clinic'
    when p_table in ('visits', 'visit_items') then 'visits.record'
    else 'doctors.manage' end;

  -- The organization is the existing row's, or the one the app names for a new row.
  execute format('select org_id from public.%I where id = $1', p_table)
    into v_org using p_id;
  v_org := coalesce(v_org, nullif(p_data ->> 'org_id', '')::uuid);
  if v_org is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- The actor is the caller's own member in that clinic, never a value the app sends.
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;

  if not public.has_permission(v_org, v_perm) then
    -- Reception work at the queue (queue.manage) may move an appointment along its day without
    -- appointments.manage: change only its status (never to cancelled), or add a walk-in.
    if not (p_table = 'appointments' and public.has_permission(v_org, 'queue.manage')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    execute 'select exists (select 1 from public.appointments where id = $1)' into v_exists using p_id;
    select coalesce(array_agg(k), '{}'::text[]) into v_keys
      from jsonb_object_keys(p_data) as k where k not in ('id', 'org_id', 'updated_by');
    if v_exists then
      if not (v_keys <@ array['status', 'updated_at', 'device_id']
              and coalesce(p_data ->> 'status', 'booked') <> 'cancelled') then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    elsif coalesce(p_data ->> 'kind', '') <> 'walk_in' then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;

  -- Every row the data points at must belong to the same clinic.
  for v_i in 1 .. array_length(v_fk_cols, 1) loop
    if p_data ? v_fk_cols[v_i] and nullif(p_data ->> v_fk_cols[v_i], '') is not null then
      execute format(
        'select exists (select 1 from public.%I where id = $1 and org_id = $2)', v_fk_tables[v_i])
        into v_found using (p_data ->> v_fk_cols[v_i])::uuid, v_org;
      if not v_found then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end if;
  end loop;
  if p_data ? 'branch_ids' and jsonb_typeof(p_data -> 'branch_ids') = 'array' then
    for v_text in select jsonb_array_elements_text(p_data -> 'branch_ids') loop
      execute 'select exists (select 1 from public.branches where id = $1 and org_id = $2)'
        into v_found using v_text::uuid, v_org;
      if not v_found then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  select coalesce(array_agg(c order by array_position(v_cols, c)), '{}'::text[])
    into v_present from unnest(v_cols) as c where p_data ? c;

  execute format('select exists (select 1 from public.%I where id = $1)', p_table)
    into v_found using p_id;

  if not v_found then
    -- New row: every column the app sent gets the incoming time.
    select coalesce(jsonb_object_agg(c, to_jsonb(v_eff)), '{}'::jsonb)
      into v_times from unnest(v_present) as c;
    select string_agg(format('%I', c), ', '), string_agg(format('r.%I', c), ', ')
      into v_insert_cols, v_insert_vals from unnest(v_present) as c;
    execute format(
      'insert into public.%1$I (id, org_id, created_by, updated_by, field_times%2$s) '
      'select $1, $2, $3, $3, $4%3$s from jsonb_populate_record(null::public.%1$I, $5) as r '
      'on conflict (id) do nothing',
      p_table,
      case when v_insert_cols is null then '' else ', ' || v_insert_cols end,
      case when v_insert_vals is null then '' else ', ' || v_insert_vals end)
      using p_id, v_org, v_member, v_times, p_data;
    get diagnostics v_inserted = row_count;
    if v_inserted = 0 then
      -- Another upload created the same row a moment ago: merge into it below.
      v_found := true;
    end if;
  end if;

  if v_found then
    -- Existing row (or the one a concurrent upload just created): field-level merge.
    execute format('select field_times from public.%I where id = $1 for update', p_table)
      into v_times using p_id;

    foreach v_key in array v_present loop
      if v_times ->> v_key is null or v_eff >= (v_times ->> v_key)::timestamptz then
        v_applied := v_applied || jsonb_build_object(v_key, p_data -> v_key);
        v_times := v_times || jsonb_build_object(v_key, to_jsonb(v_eff));
      end if;
    end loop;

    if v_applied <> '{}'::jsonb then
      select string_agg(format('%1$I = r.%1$I', k), ', ') into v_set
        from jsonb_object_keys(v_applied) as k;
      execute format(
        'update public.%1$I t set %2$s, updated_by = $2, field_times = $3 '
        'from jsonb_populate_record(null::public.%1$I, $4) as r where t.id = $1',
        p_table, v_set)
        using p_id, v_member, v_times, v_applied;
    end if;
  end if;

  -- The searchable text is always rebuilt from the stored row.
  if p_table = 'catalog_items' then
    update public.catalog_items c
    set search_text = public.catalog_search_text(c.name, c.name_i18n, c.code)
    where c.id = p_id;
  elsif p_table = 'doctors' then
    update public.doctors d
    set search_text = btrim(public.search_normalize(d.name) || ' '
      || regexp_replace(coalesce(d.phone_e164, ''), '\D', '', 'g'))
    where d.id = p_id;
  end if;

  if p_table = 'payment_methods' then
    if exists (
      select 1 from public.payment_methods m
      where m.id = p_id and exists (
        select 1 from jsonb_each_text(m.name_i18n) e
        where char_length(e.value) not between 1 and 40)) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if not exists (select 1 from public.payment_methods m
                   where m.org_id = v_org and m.kind = 'cash' and m.is_active and m.deleted_at is null) then
      raise exception 'last_cash_method' using errcode = 'P0001';
    end if;
  end if;

  return now();
end;
$$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- ===== migrations/20261114101300_create_clinic_brand_bucket.sql =====
-- The clinic's logo for receipts (specs/005 data-model §1): a private bucket, one folder per clinic
-- (`<org_id>/logo.png|jpg`), at most 512 KB, png or jpeg. Members of the clinic read it; the owner
-- (settings.clinic) writes it.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('clinic-brand', 'clinic-brand', false, 524288, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;

create policy clinic_brand_read on storage.objects
  for select to authenticated
  using (bucket_id = 'clinic-brand'
         and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o));

create policy clinic_brand_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'clinic-brand'
              and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
              and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'));

create policy clinic_brand_update on storage.objects
  for update to authenticated
  using (bucket_id = 'clinic-brand'
         and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
         and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'))
  with check (bucket_id = 'clinic-brand'
              and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
              and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'));

-- ===== migrations/20261114101400_publication_money.sql =====
-- The money tables join the PowerSync publication (specs/005 contracts, sync stream).
-- field_times is kept out by the sync config, not here.

alter publication powersync add table
  public.payment_methods,
  public.visits,
  public.visit_items,
  public.invoices,
  public.invoice_lines,
  public.invoice_voids,
  public.payments,
  public.review_flags;

