-- Payment destinations (specs/012 US7, M2, research R9): where each payment method's money goes.
--
-- - `payment_methods.dest_account_id`: the money account (bank, owner, wallet, safe) a non-cash method
--   pays into. Null for cash: cash goes to the drawer of the PC that takes it. Written through
--   merge_row with `settings.clinic`; it must be an active, non-drawer account of the same clinic and
--   null when the method is cash, otherwise `invalid_value` (the existing key the app already explains;
--   the server contract calls it "invalid input"). A change writes the audit row
--   `payment_destination_changed` with `{from, to}`.
-- - `payments.account_id`: a snapshot the PC writes at collection (the method's account, null for cash).
--   Insert-only like the rest of the row, so a later change of the method's account never moves old
--   money. In `record_money`:
--     * a row from a PC on an older app (no `account_id` key) gets the method's account now;
--     * an account that is not the clinic's is kept off the row, the row is kept and flagged;
--     * an account that is neither the method's account now, nor one it had in the 24 hours before the
--       payment (from `audit_log`), nor (for a refund) the account of the payment it reverses, keeps the
--       row and writes the review flag `payment_account_mismatch` (Constitution III: never refuse).
-- - View `account_money(org_id, account_id, day, total_minor)`: non-cash money per account and clinic
--   day (the clinic's time zone and day-change hour, like the cash day), `security_invoker`, so the
--   caller's row security on payments applies.
--
-- Live functions are patched at exact anchors; the migration stops when an anchor moved and skips a
-- patch that is already there.

alter table public.payment_methods add column if not exists dest_account_id uuid;
alter table public.payments add column if not exists account_id uuid;

do $do$
declare
  v_vals text[];
begin
  if not exists (select 1 from pg_constraint where conname = 'payment_methods_dest_fk') then
    alter table public.payment_methods add constraint payment_methods_dest_fk
      foreign key (dest_account_id, org_id) references public.cash_accounts (id, org_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'payment_methods_dest_not_cash') then
    alter table public.payment_methods add constraint payment_methods_dest_not_cash
      check (kind <> 'cash' or dest_account_id is null);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'payments_account_fk') then
    alter table public.payments add constraint payments_account_fk
      foreign key (account_id, org_id) references public.cash_accounts (id, org_id);
  end if;

  -- review_flags.rule gains `payment_account_mismatch` (read from the live check, then extended).
  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.review_flags'::regclass and c.conname = 'review_flags_rule_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'review_flags_rule_check not readable';
  end if;
  if not ('payment_account_mismatch' = any (v_vals)) then
    v_vals := v_vals || array['payment_account_mismatch'];
    alter table public.review_flags drop constraint review_flags_rule_check;
    execute format('alter table public.review_flags add constraint review_flags_rule_check check (rule = any (%L::text[]))', v_vals);
  end if;

  -- audit_log.action gains `payment_destination_changed`.
  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    -- Written as one array literal ('{a,b}'::text[]).
    select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
    from pg_constraint c
    where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  end if;
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_action_check not readable';
  end if;
  if not ('payment_destination_changed' = any (v_vals)) then
    v_vals := v_vals || array['payment_destination_changed'];
    alter table public.audit_log drop constraint audit_log_action_check;
    execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))', v_vals);
  end if;
end
$do$;

create index if not exists payment_methods_dest_fk_idx on public.payment_methods (dest_account_id, org_id)
  where dest_account_id is not null;
create index if not exists payments_account_fk_idx on public.payments (account_id, org_id)
  where account_id is not null;
create index if not exists audit_log_payment_dest_idx on public.audit_log (entity_id, created_at)
  where action = 'payment_destination_changed';

-- merge_row: the destination column, its rule, and the audit row.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'payment_methods' then array['code', 'kind', 'name_i18n', 'needs_reference', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id']$a$,
          $a$    when 'payment_methods' then array['code', 'kind', 'name_i18n', 'needs_reference', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id', 'dest_account_id']$a$],
    array[$a$  if p_table = 'doctor_absences' then
    perform public._doctor_absence_guard($a$,
          $a$  -- specs/012 R9: a non-cash method pays into an active, non-drawer account of the clinic.
  if p_table = 'payment_methods' then
    select to_jsonb(m) into v_old from public.payment_methods m where m.id = p_id;
    if nullif(p_data ->> 'dest_account_id', '') is not null then
      if (p_data ->> 'dest_account_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if coalesce(nullif(p_data ->> 'kind', ''), v_old ->> 'kind') = 'cash'
         or not exists (select 1 from public.cash_accounts a
                        where a.id = (p_data ->> 'dest_account_id')::uuid and a.org_id = v_org
                          and a.kind <> 'drawer' and a.is_active and a.deleted_at is null) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    elsif p_data ->> 'kind' = 'cash' and nullif(v_old ->> 'dest_account_id', '') is not null then
      -- A method that becomes cash pays into the drawer: its account goes.
      p_data := p_data || jsonb_build_object('dest_account_id', null);
    end if;
  end if;

  if p_table = 'doctor_absences' then
    perform public._doctor_absence_guard($a$],
    array[$a$      raise exception 'last_cash_method' using errcode = 'P0001';
    end if;
  end if;$a$,
          $a$      raise exception 'last_cash_method' using errcode = 'P0001';
    end if;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    select v_org, v_member, 'payment_methods', p_id, 'payment_destination_changed',
           jsonb_build_object('from', v_old -> 'dest_account_id', 'to', to_jsonb(m.dest_account_id),
                              'code', m.code),
           v_member, v_member
    from public.payment_methods m
    where m.id = p_id and m.dest_account_id is distinct from nullif(v_old ->> 'dest_account_id', '')::uuid;
  end if;$a$]
  ];
  i int;
begin
  if v_def like '%payment_destination_changed%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (payment destinations)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- record_money: the account snapshot on a payment, and the mismatch flag.
do $mig$
declare
  v_def text := pg_get_functiondef('public.record_money(text,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$  v_inv_id uuid;
begin$a$,
          $a$  v_inv_id uuid;
  v_acct uuid;
  v_acct_raw text;
  v_acct_given boolean := false;
  v_acct_bad boolean := false;
  v_m_kind text;
  v_m_dest uuid;
begin$a$],
    array[$a$  select string_agg(format('%I', a.attname), ', ') into v_cols$a$,
          $a$  -- specs/012 R9: the account the money went to. A PC on an older app does not send it: the
  -- method's account now is written (none for cash). An account that is not the clinic's is kept off
  -- the row; the row is kept and flagged below.
  if p_table = 'payments' then
    v_acct_given := p_row ? 'account_id';
    v_acct_raw := nullif(p_row ->> 'account_id', '');
    if not v_acct_given then
      select case when m.kind = 'cash' then null else m.dest_account_id end into v_acct
      from public.payment_methods m
      where m.id::text = p_row ->> 'payment_method_id' and m.org_id = v_org;
      p_row := p_row || jsonb_build_object('account_id', v_acct);
    elsif v_acct_raw is not null and not exists (
        select 1 from public.cash_accounts a where a.org_id = v_org and a.id::text = lower(v_acct_raw)) then
      v_acct_bad := true;
      p_row := p_row || jsonb_build_object('account_id', null);
    end if;
  end if;

  select string_agg(format('%I', a.attname), ', ') into v_cols$a$],
    array[$a$    select * into v_pay from public.payments where id = v_id;
$a$,
          $a$    select * into v_pay from public.payments where id = v_id;
    -- specs/012 R9: money kept where the PC said, flagged when that is not where its method pays.
    if v_acct_given then
      select m.kind, m.dest_account_id into v_m_kind, v_m_dest
      from public.payment_methods m where m.id = v_pay.payment_method_id and m.org_id = v_org;
      if v_acct_bad
         or (v_m_kind = 'cash' and v_pay.account_id is not null)
         or (v_m_kind is distinct from 'cash'
             and v_pay.account_id is distinct from v_m_dest
             and not exists (
               select 1 from public.audit_log l
               where l.entity_id = v_pay.payment_method_id
                 and l.action = 'payment_destination_changed'
                 and l.org_id = v_org and l.entity = 'payment_methods'
                 and l.created_at >= least(v_pay.paid_at, now()) - interval '24 hours'
                 and coalesce(to_jsonb(v_pay.account_id::text), 'null'::jsonb) in (l.diff -> 'from', l.diff -> 'to'))
             and not (v_pay.reverses_payment_id is not null
                      and v_pay.account_id is not distinct from (
                        select r.account_id from public.payments r where r.id = v_pay.reverses_payment_id))) then
        insert into public.review_flags (org_id, entity, entity_id, rule, details)
        values (v_org, 'payments', v_id, 'payment_account_mismatch', jsonb_build_object(
          'member_id', v_author,
          'at', v_pay.paid_at,
          'method_id', v_pay.payment_method_id,
          'account_id', case when v_acct_bad then to_jsonb(v_acct_raw) else to_jsonb(v_pay.account_id) end,
          'expected_account_id', v_m_dest))
        on conflict do nothing;
        v_flags := array_append(v_flags, 'payment_account_mismatch');
      end if;
    end if;
$a$]
  ];
  i int;
begin
  if v_def like '%payment_account_mismatch%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'record_money anchor % not found exactly once (payment destinations)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.record_money(text, jsonb) from public, anon;
grant execute on function public.record_money(text, jsonb) to authenticated;

-- Non-cash money per account and clinic day. Cash stays in the cash day (by cash_day_id).
create or replace view public.account_money
with (security_invoker = true) as
select p.org_id,
       p.account_id,
       ((p.paid_at at time zone coalesce(o.timezone, 'UTC'))
        - make_interval(hours => coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 4)))::date as day,
       sum(p.amount_minor)::bigint as total_minor
from public.payments p
join public.organizations o on o.id = p.org_id
left join public.payment_methods m on m.id = p.payment_method_id and m.org_id = p.org_id
where p.account_id is not null
  and m.kind is distinct from 'cash'
group by p.org_id, p.account_id, 3;

revoke all on public.account_money from public, anon;
grant select on public.account_money to authenticated;
