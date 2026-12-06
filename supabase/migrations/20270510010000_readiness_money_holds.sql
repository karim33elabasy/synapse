-- Readiness fix (owner decision D2, 2026-12-06): a money row written by a member whose role lacks the permission for
-- it, or by a member who is turned off (e.g. a PC that was offline when they were disabled), is neither refused nor
-- lost: it is HELD. A BEFORE INSERT trigger keeps the row in `money_holds` instead of its table, so it is outside
-- every total, balance, cash day, report and patient balance (server views, server reports and every app version,
-- old ones included: the row never reaches the synced table, so the author's PC drops its local copy at the next
-- sync). Rows that point at a held row (its lines, its payments, a payment in a held cash day, the doctor's share of
-- it, ...) are held with it. The review queue shows the hold as a `no_permission` / `member_disabled` flag
-- (details.held = true). Accepting the flag puts the row (and the rows held only because of it) into its table;
-- rejecting it ("reversed" with a reason) keeps it out for good.
--
-- Who decides (D2): nobody decides a flag on an operation they made themselves, except the owner (nobody is above
-- the owner, and the owner role never needs an approval: it holds every permission, so its rows are never held
-- for a missing permission). A held row is decided by a member with billing.review who also holds the permission
-- the row needed (the owner always may), so a reviewer cannot let through money they could not move themselves.
-- Non-destructive: new table, functions (create or replace), triggers with new names, publication add.

create table if not exists public.money_holds (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  entity text not null,
  entity_id uuid not null unique,
  row_data jsonb not null,
  reasons text[] not null default '{}',
  need text,
  author_member_id uuid,
  depends_on uuid[] not null default '{}',
  status text not null default 'held' check (status in ('held', 'released', 'rejected')),
  decided_by uuid references public.members (id),
  decided_at timestamptz,
  reason text check (char_length(reason) <= 200),
  carried_by uuid references public.members (id),
  amount_minor bigint,
  label text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  server_received_at timestamptz not null default now()
);
create index if not exists money_holds_org_status on public.money_holds (org_id, status);
create index if not exists money_holds_depends_on on public.money_holds using gin (depends_on);

alter table public.money_holds enable row level security;
revoke all on public.money_holds from public, anon, authenticated;
grant select on public.money_holds to authenticated;
create policy money_holds_select on public.money_holds for select to authenticated
  using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'billing.review'));

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'powersync')
     and not exists (select 1 from pg_publication_tables where pubname = 'powersync'
                     and schemaname = 'public' and tablename = 'money_holds') then
    execute 'alter publication powersync add table public.money_holds';
  end if;
end $$;

-- The permission a money row needs and whether the author's role grants it. Mirrors the no_permission rules of
-- record_money, record_expense and record_doctor_money (an approval that stands in for a permission counts).
create or replace function public._money_hold_check(p_table text, p_row jsonb, p_perms jsonb, p_org uuid,
                                                    p_author uuid, out need text, out ok boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_appr public.approvals;
  v_today date;
  v_amount bigint;
  v_kind text := p_row ->> 'kind';
  v_reversal boolean;
begin
  ok := true;
  need := null;
  begin
    v_amount := nullif(p_row ->> 'amount_minor', '')::bigint;
    if nullif(p_row ->> 'approval_id', '') is not null then
      select * into v_appr from public.approvals a
      where a.id = (p_row ->> 'approval_id')::uuid and a.org_id = p_org and a.status = 'approved';
    end if;
  exception when invalid_text_representation or numeric_value_out_of_range then
    v_amount := null;
  end;
  v_today := (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = p_org),
                                          'Africa/Cairo'))::date;

  if p_table = 'invoices' then
    need := 'visits.record';
    ok := p_perms ->> 'visits.record' = 'true' or p_perms ->> 'billing.issue' = 'true';
  elsif p_table = 'invoice_voids' then
    need := 'billing.void';
    ok := p_perms ->> need = 'true' or v_appr.kind = 'void';
  elsif p_table = 'payments' then
    if v_kind = 'refund' then
      need := 'billing.refund';
      ok := p_perms ->> need = 'true' or v_appr.kind = 'refund';
    else
      need := 'billing.collect';
      ok := p_perms ->> need = 'true' or (v_kind in ('payment', 'deposit') and v_appr.kind = 'collect');
    end if;
  elsif p_table = 'cash_days' then
    need := 'cash.manage';
    ok := p_perms ->> need = 'true';
  elsif p_table = 'cash_day_closings' then
    need := case when coalesce(p_row ->> 'closed_elsewhere', 'false') = 'true' then 'cash.oversee'
                 else 'cash.manage' end;
    ok := p_perms ->> need = 'true';
  elsif p_table = 'cash_transfers' then
    need := case when nullif(p_row ->> 'reverses_transfer_id', '') is not null then 'cash.oversee'
                 else 'cash.manage' end;
    ok := p_perms ->> need = 'true';
  elsif p_table = 'expenses' then
    if nullif(p_row ->> 'reverses_expense_id', '') is not null or coalesce(v_amount, 0) < 0 then
      need := 'expenses.manage';
      ok := p_perms ->> need = 'true'
            or exists (select 1 from public.expenses e
                       where e.id::text = p_row ->> 'reverses_expense_id' and e.org_id = p_org
                         and e.recorded_by = p_author and e.spent_at = v_today);
    else
      need := 'expenses.record';
      ok := p_perms ->> need = 'true';
    end if;
  elsif p_table = 'doctor_money' then
    v_reversal := nullif(p_row ->> 'reverses_id', '') is not null
                  or (v_kind is distinct from 'adjustment' and coalesce(v_amount, 0) < 0);
    if v_reversal then
      need := 'doctors.manage';
      ok := p_perms ->> need = 'true'
            or (p_perms ->> 'doctors.pay' = 'true'
                and exists (select 1 from public.doctor_money m
                            where m.id::text = p_row ->> 'reverses_id' and m.org_id = p_org and m.kind = 'payout'
                              and m.created_by = p_author and m.paid_at = v_today));
    elsif v_kind = 'payout' then
      need := 'doctors.pay';
      ok := p_perms ->> need = 'true';
    else
      need := 'doctors.manage';
      ok := p_perms ->> need = 'true'
            or (v_kind = 'advance' and v_appr.kind = 'doctor_advance'
                and v_appr.entity_id::text = p_row ->> 'id'
                and coalesce(v_appr.amount_minor, 0) >= coalesce(v_amount, 0)
                and exists (select 1 from public.members m join public.roles r on r.id = m.role_id
                            where m.id = v_appr.decided_by and m.org_id = p_org
                              and (r.key = 'owner' or r.permissions ->> 'doctors.manage' = 'true')));
    end if;
  end if;
  ok := coalesce(ok, false);
end;
$$;
revoke execute on function public._money_hold_check(text, jsonb, jsonb, uuid, uuid) from public, anon, authenticated;

-- BEFORE INSERT on the money tables (fires after the *_stamp triggers: names sort after them).
-- tg_argv[0] = 'own' (the row itself is checked) or 'dep' (held only with a held row it points at);
-- tg_argv[1..] = the columns that point at other money rows.
create or replace function public._money_hold()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row jsonb := to_jsonb(new);
  v_uid uuid := auth.uid();
  v_deps uuid[] := '{}';
  v_rejected boolean := false;
  v_reasons text[] := '{}';
  v_need text;
  v_ok boolean;
  v_author uuid;
  v_user uuid;
  v_active boolean;
  v_perms jsonb;
  v_key text;
  v_ref uuid;
  v_status text;
  v_amount bigint;
  v_label text;
  i integer;
  f text;
begin
  if coalesce(current_setting('synapse.money_release', true), '') = 'on' then
    return new;
  end if;

  for i in 1 .. tg_nargs - 1 loop
    begin
      v_ref := nullif(v_row ->> tg_argv[i], '')::uuid;
    exception when invalid_text_representation then
      v_ref := null;
    end;
    if v_ref is not null then
      select h.status into v_status from public.money_holds h where h.entity_id = v_ref and h.status <> 'released';
      if found then
        v_deps := v_deps || v_ref;
        v_rejected := v_rejected or v_status = 'rejected';
      end if;
    end if;
  end loop;

  begin
    v_author := nullif(v_row ->> 'created_by', '')::uuid;
  exception when invalid_text_representation then
    v_author := null;
  end;
  if tg_argv[0] = 'own' and v_uid is not null and v_author is not null then
    select m.user_id, m.is_active, r.permissions, r.key
      into v_user, v_active, v_perms, v_key
    from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.id = v_author and m.org_id = new.org_id;
    if v_user = v_uid then
      select c.need, c.ok into v_need, v_ok
      from public._money_hold_check(tg_table_name, v_row, coalesce(v_perms, '{}'::jsonb), new.org_id, v_author) c;
      if not coalesce(v_active, false) then
        v_reasons := v_reasons || 'member_disabled'::text;
      end if;
      if v_key is distinct from 'owner' and not v_ok then
        v_reasons := v_reasons || 'no_permission'::text;
      end if;
    end if;
  end if;

  if cardinality(v_reasons) = 0 and cardinality(v_deps) = 0 then
    return new;
  end if;

  begin
    v_amount := case tg_table_name
      when 'invoices' then nullif(v_row ->> 'total_minor', '')::bigint
      when 'cash_days' then nullif(v_row ->> 'opening_minor', '')::bigint
      when 'cash_day_closings' then nullif(v_row ->> 'difference_minor', '')::bigint
      when 'doctor_earnings' then nullif(v_row ->> 'share_minor', '')::bigint
      else nullif(v_row ->> 'amount_minor', '')::bigint end;
  exception when invalid_text_representation or numeric_value_out_of_range then
    v_amount := null;
  end;
  v_label := case tg_table_name
    when 'invoices' then v_row ->> 'number'
    when 'payments' then v_row ->> 'receipt_no'
    when 'cash_days' then v_row ->> 'business_date'
    else null end;

  insert into public.money_holds (org_id, entity, entity_id, row_data, reasons, need, author_member_id, depends_on,
                                  status, reason, amount_minor, label)
  values (new.org_id, tg_table_name, new.id, v_row, v_reasons, v_need, v_author, v_deps,
          case when v_rejected then 'rejected' else 'held' end,
          case when v_rejected then 'parent_rejected' end, v_amount, v_label)
  on conflict (entity_id) do nothing;

  if not v_rejected and tg_table_name in ('invoices', 'invoice_voids', 'payments', 'cash_days', 'cash_day_closings',
                                          'cash_transfers', 'expenses', 'doctor_money') then
    foreach f in array v_reasons loop
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (new.org_id, tg_table_name, new.id, f, jsonb_build_object(
        'member_id', v_author, 'held', true, 'need', v_need, 'amount_minor', v_amount, 'label', v_label,
        'at', now()))
      on conflict do nothing;
    end loop;
  end if;
  return null;
end;
$$;
revoke execute on function public._money_hold() from public, anon, authenticated;

create trigger zz_money_hold before insert on public.invoices
  for each row execute function public._money_hold('own', 'replaces_invoice_id');
create trigger zz_money_hold before insert on public.invoice_lines
  for each row execute function public._money_hold('dep', 'invoice_id');
create trigger zz_money_hold before insert on public.invoice_voids
  for each row execute function public._money_hold('own', 'invoice_id');
create trigger zz_money_hold before insert on public.payments
  for each row execute function public._money_hold('own', 'invoice_id', 'reverses_payment_id', 'cash_day_id');
create trigger zz_money_hold before insert on public.cash_days
  for each row execute function public._money_hold('own');
create trigger zz_money_hold before insert on public.cash_day_closings
  for each row execute function public._money_hold('own', 'cash_day_id');
create trigger zz_money_hold before insert on public.cash_transfers
  for each row execute function public._money_hold('own', 'cash_day_id', 'reverses_transfer_id');
create trigger zz_money_hold before insert on public.expenses
  for each row execute function public._money_hold('own', 'cash_day_id', 'reverses_expense_id', 'invoice_line_id');
create trigger zz_money_hold before insert on public.doctor_money
  for each row execute function public._money_hold('own', 'cash_day_id', 'reverses_id');
create trigger zz_money_hold before insert on public.doctor_earnings
  for each row execute function public._money_hold('dep', 'source_id', 'invoice_line_id');
create trigger zz_money_hold before insert on public.cash_ins
  for each row execute function public._money_hold('dep', 'cash_day_id');
create trigger zz_money_hold before insert on public.cash_in_confirms
  for each row execute function public._money_hold('dep', 'cash_in_id');
create trigger zz_money_hold before insert on public.expense_attachments
  for each row execute function public._money_hold('dep', 'expense_id');

-- D2, a PC that was offline when its member was turned off: that member can no longer sign in, so another member
-- working on the same PC hands the waiting money row over. It is never booked: it goes straight into
-- money_holds (member_disabled) for the review queue. Only for an author who is turned off; anyone else uploads
-- their own rows.
create or replace function public.carry_money_row(p_table text, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_id uuid;
  v_author uuid;
  v_member uuid;
  v_active boolean;
  v_row jsonb;
  v_cols text[];
  v_deps uuid[] := '{}';
  v_ref uuid;
  v_status text;
  v_rejected boolean := false;
  v_reasons text[];
  v_amount bigint;
  v_label text;
  v_exists boolean;
  c text;
begin
  v_cols := case p_table
    when 'invoices' then array['replaces_invoice_id']
    when 'invoice_lines' then array['invoice_id']
    when 'invoice_voids' then array['invoice_id']
    when 'payments' then array['invoice_id', 'reverses_payment_id', 'cash_day_id']
    when 'cash_days' then array[]::text[]
    when 'cash_day_closings' then array['cash_day_id']
    when 'cash_transfers' then array['cash_day_id', 'reverses_transfer_id']
    when 'expenses' then array['cash_day_id', 'reverses_expense_id', 'invoice_line_id']
    when 'doctor_money' then array['cash_day_id', 'reverses_id']
    when 'doctor_earnings' then array['source_id', 'invoice_line_id']
    when 'cash_ins' then array['cash_day_id']
    else null end;
  if v_cols is null then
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
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_org, now());
  select m.is_active into v_active from public.members m where m.id = v_author and m.org_id = v_org;
  if not found then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'author';
  end if;
  if v_active then
    raise exception 'author_active' using errcode = 'P0001';
  end if;

  execute format('select exists (select 1 from public.%I where id = $1)', p_table) into v_exists using v_id;
  if v_exists or exists (select 1 from public.money_holds h where h.entity_id = v_id) then
    return jsonb_build_object('status', 'exists');
  end if;

  -- Only the table's own columns are kept (the release inserts them as they are).
  select jsonb_object_agg(e.key, e.value) into v_row
  from jsonb_each(p_row) e
  join pg_attribute a on a.attname = e.key
  where a.attrelid = format('public.%I', p_table)::regclass and a.attnum > 0 and not a.attisdropped;
  v_row := v_row || jsonb_build_object('org_id', v_org, 'id', v_id, 'created_by', v_author);

  foreach c in array v_cols loop
    begin
      v_ref := nullif(v_row ->> c, '')::uuid;
    exception when invalid_text_representation then
      v_ref := null;
    end;
    if v_ref is not null then
      select h.status into v_status from public.money_holds h where h.entity_id = v_ref and h.status <> 'released';
      if found then
        v_deps := v_deps || v_ref;
        v_rejected := v_rejected or v_status = 'rejected';
      end if;
    end if;
  end loop;
  -- A row of a row that is held already goes with it; anything else waits for its own decision.
  v_reasons := case when cardinality(v_deps) > 0 then '{}'::text[] else array['member_disabled'] end;

  begin
    v_amount := case p_table
      when 'invoices' then nullif(v_row ->> 'total_minor', '')::bigint
      when 'cash_days' then nullif(v_row ->> 'opening_minor', '')::bigint
      when 'cash_day_closings' then nullif(v_row ->> 'difference_minor', '')::bigint
      when 'doctor_earnings' then nullif(v_row ->> 'share_minor', '')::bigint
      else nullif(v_row ->> 'amount_minor', '')::bigint end;
  exception when invalid_text_representation or numeric_value_out_of_range then
    v_amount := null;
  end;
  v_label := case p_table when 'invoices' then v_row ->> 'number' when 'payments' then v_row ->> 'receipt_no'
                          when 'cash_days' then v_row ->> 'business_date' else null end;

  insert into public.money_holds (org_id, entity, entity_id, row_data, reasons, need, author_member_id, depends_on,
                                  status, reason, carried_by, amount_minor, label)
  values (v_org, p_table, v_id, v_row, v_reasons,
          (select c2.need from public._money_hold_check(p_table, v_row, '{}'::jsonb, v_org, v_author) c2),
          v_author, v_deps, case when v_rejected then 'rejected' else 'held' end,
          case when v_rejected then 'parent_rejected' end, v_member, v_amount, v_label)
  on conflict (entity_id) do nothing;

  if not v_rejected and cardinality(v_reasons) > 0
     and p_table in ('invoices', 'invoice_voids', 'payments', 'cash_days', 'cash_day_closings', 'cash_transfers',
                     'expenses', 'doctor_money') then
    insert into public.review_flags (org_id, entity, entity_id, rule, details)
    values (v_org, p_table, v_id, 'member_disabled', jsonb_build_object(
      'member_id', v_author, 'held', true, 'carried_by', v_member, 'amount_minor', v_amount, 'label', v_label,
      'at', now()))
    on conflict do nothing;
  end if;
  return jsonb_build_object('status', 'held');
end;
$$;
revoke execute on function public.carry_money_row(text, jsonb) from public, anon;
grant execute on function public.carry_money_row(text, jsonb) to authenticated;

-- Puts a held row into its table (and then the rows held only because of it). Internal.
create or replace function public._money_hold_release(p_hold uuid, p_member uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  h public.money_holds;
  v_claims text := current_setting('request.jwt.claims', true);
  d uuid;
begin
  select * into h from public.money_holds where id = p_hold for update;
  if not found or h.status <> 'held' then
    return;
  end if;
  if exists (select 1 from public.money_holds p where p.entity_id = any (h.depends_on) and p.status <> 'released') then
    raise exception 'depends_on_held' using errcode = 'P0001';
  end if;
  -- The row goes in as it came: no hold check, and no device / session check of the approver's claims
  -- (stamp_server_received_at), nor a clock flag for its old created_at (_clock_mark).
  perform set_config('synapse.money_release', 'on', true);
  perform set_config('request.jwt.claims', '', true);
  begin
    execute format('insert into public.%1$I select * from jsonb_populate_record(null::public.%1$I, $1) '
                   'on conflict do nothing', h.entity)
      using h.row_data;
  exception when check_violation or foreign_key_violation or not_null_violation or unique_violation
                 or invalid_text_representation then
    perform set_config('synapse.money_release', '', true);
    perform set_config('request.jwt.claims', coalesce(v_claims, ''), true);
    raise exception 'release_failed' using errcode = 'P0001', detail = sqlerrm;
  end;
  perform set_config('synapse.money_release', '', true);
  perform set_config('request.jwt.claims', coalesce(v_claims, ''), true);

  update public.money_holds
     set status = 'released', decided_by = p_member, decided_at = now(), updated_at = now()
   where id = h.id;

  for d in
    select x.id from public.money_holds x
    where x.status = 'held' and h.entity_id = any (x.depends_on) and cardinality(x.reasons) = 0
      and not exists (select 1 from public.money_holds p
                      where p.entity_id = any (x.depends_on) and p.status <> 'released')
    order by x.created_at, x.id
  loop
    perform public._money_hold_release(d, p_member);
  end loop;
end;
$$;
revoke execute on function public._money_hold_release(uuid, uuid) from public, anon, authenticated;

-- Keeps a held row out for good, with the reason; rows held with it are rejected too. Internal.
create or replace function public._money_hold_reject(p_hold uuid, p_member uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  h public.money_holds;
  d uuid;
begin
  select * into h from public.money_holds where id = p_hold for update;
  if not found or h.status <> 'held' then
    return;
  end if;
  update public.money_holds
     set status = 'rejected', decided_by = p_member, decided_at = now(), reason = left(p_reason, 200),
         updated_at = now()
   where id = h.id;
  update public.review_flags
     set status = 'reversed', decided_by = p_member, decided_at = now(), reason = left(p_reason, 200),
         updated_at = now()
   where entity_id = h.entity_id and status = 'open';
  for d in
    select x.id from public.money_holds x where x.status = 'held' and h.entity_id = any (x.depends_on)
  loop
    perform public._money_hold_reject(d, p_member, 'parent_rejected');
  end loop;
end;
$$;
revoke execute on function public._money_hold_reject(uuid, uuid, text) from public, anon, authenticated;

-- A released row does not raise a clock flag for its old created_at.
create or replace function public._clock_mark()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mark timestamptz;
  v_rule text;
  v_arrived timestamptz := coalesce(new.server_received_at, now());
  v_row jsonb := to_jsonb(new);
begin
  if new.device_id is null or new.created_at is null
     or coalesce(current_setting('synapse.money_release', true), '') = 'on' then
    return null;
  end if;
  select m.last_client_at into v_mark from public.device_clock_marks m where m.device_id = new.device_id for update;
  if new.created_at > v_arrived + interval '5 minutes' then
    v_rule := 'clock_future';
  elsif v_mark is not null and new.created_at < v_mark - interval '2 minutes' then
    v_rule := 'clock_backdated';
  end if;
  -- A row from the future does not move the mark (else every right row after it would look back-dated).
  if v_rule is distinct from 'clock_future' then
    insert into public.device_clock_marks as m (device_id, org_id, last_client_at, updated_at)
    values (new.device_id, new.org_id, new.created_at, now())
    on conflict (device_id) do update
      set last_client_at = greatest(m.last_client_at, excluded.last_client_at), updated_at = now();
  end if;
  if v_rule is not null then
    begin
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (new.org_id, tg_table_name, new.id, v_rule, jsonb_build_object(
        'member_id', v_row ->> 'created_by',
        'device_id', new.device_id,
        'at', new.created_at,
        'server_at', v_arrived,
        'previous_at', v_mark))
      on conflict do nothing;
    exception when check_violation then
      null;  -- rule list not widened yet (20270215100100)
    end;
  end if;
  return null;
end;
$$;

-- The owner's decision on a "To review" flag (specs/005), now also for held rows (D2), and never on one's own
-- operation unless one is the owner.
create or replace function public.decide_review_flag(p_id uuid, p_decision text, p_reason text default null,
                                                     p_reversing_entity text default null,
                                                     p_reversing_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_flag public.review_flags;
  v_member uuid;
  v_ok boolean;
  v_role_key text;
  v_hold public.money_holds;
  v_author uuid;
begin
  select * into v_flag from public.review_flags where id = p_id for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_flag.org_id);
  perform public._licence_assert_write(v_flag.org_id, now());
  if v_member is null or not public.has_permission(v_flag.org_id, 'billing.review') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_flag.status <> 'open' then
    raise exception 'already_decided' using errcode = 'P0001';
  end if;
  if p_decision = 'rejected' then
    p_decision := 'reversed';
  end if;
  if p_decision not in ('accepted', 'reversed') then
    raise exception 'bad_decision' using errcode = 'P0001';
  end if;

  select r.key into v_role_key
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_member;
  select * into v_hold from public.money_holds h where h.entity_id = v_flag.entity_id and h.org_id = v_flag.org_id;

  -- Who made the flagged operation: the held row's author, the flag's member, or the row's created_by.
  v_author := v_hold.author_member_id;
  if v_author is null then
    begin
      v_author := nullif(v_flag.details ->> 'member_id', '')::uuid;
    exception when invalid_text_representation then
      v_author := null;
    end;
  end if;
  if v_author is null then
    execute format('select created_by from public.%I where id = $1', v_flag.entity) into v_author
      using v_flag.entity_id;
  end if;
  if v_author = v_member and v_role_key is distinct from 'owner' then
    raise exception 'own_operation' using errcode = 'P0001';
  end if;

  if v_hold.id is not null and v_hold.status = 'held'
     and v_flag.rule not in ('no_permission', 'member_disabled') and p_decision = 'reversed' then
    -- Another note on a held row (e.g. over a limit): the hold is decided first.
    raise exception 'hold_pending' using errcode = 'P0001';
  end if;
  if v_hold.id is not null and v_hold.status = 'held' and v_flag.rule in ('no_permission', 'member_disabled') then
    if v_role_key is distinct from 'owner' and v_hold.need is not null
       and not public.has_permission(v_flag.org_id, v_hold.need) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if p_decision = 'accepted' then
      perform public._money_hold_release(v_hold.id, v_member);
      update public.review_flags
         set status = 'accepted', decided_by = v_member, decided_at = now(), reason = nullif(btrim(p_reason), ''),
             updated_at = now()
       where entity_id = v_flag.entity_id and status = 'open' and rule in ('no_permission', 'member_disabled');
    else
      if coalesce(btrim(p_reason), '') = '' then
        raise exception 'reason_required' using errcode = 'P0001';
      end if;
      perform public._money_hold_reject(v_hold.id, v_member, btrim(p_reason));
    end if;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                  created_by, updated_by)
    values (v_flag.org_id, v_member, 'review_flags', p_id,
            case p_decision when 'accepted' then 'review_accepted' else 'review_reversed' end,
            nullif(btrim(p_reason), ''),
            jsonb_build_object('rule', v_flag.rule, 'entity', v_flag.entity, 'entity_id', v_flag.entity_id,
                               'held', true),
            v_member, v_member);
    return jsonb_build_object('status', p_decision, 'held', true);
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
    elsif p_reversing_entity = 'expenses' then
      select exists (select 1 from public.expenses e
        where e.id = p_reversing_id and e.org_id = v_flag.org_id and e.amount_minor < 0
          and e.reverses_expense_id = v_flag.entity_id) into v_ok;
    elsif p_reversing_entity = 'doctor_money' then
      select exists (select 1 from public.doctor_money m
        where m.id = p_reversing_id and m.org_id = v_flag.org_id
          and m.reverses_id = v_flag.entity_id) into v_ok;
    elsif p_reversing_entity = 'cash_transfers' then
      select exists (select 1 from public.cash_transfers t
        where t.id = p_reversing_id and t.org_id = v_flag.org_id and t.amount_minor < 0
          and t.reverses_transfer_id = v_flag.entity_id) into v_ok;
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

-- The RPCs that check a referenced row before inserting accept a held one (the hold trigger then holds the new
-- row with it instead of refusing the upload). Patched in place so the long bodies stay as they are.
do $$
declare
  d text;
  n text;
begin
  d := pg_get_functiondef('public.record_doctor_earnings(jsonb)'::regprocedure);
  n := replace(d, E'    if not v_ok\n',
    E'    v_ok := v_ok or exists (select 1 from public.money_holds h where h.entity_id = v_source_id and h.org_id = v_org);\n    if not v_ok\n');
  n := replace(n, E'and not exists (select 1 from public.invoice_lines l where l.id = v_line and l.org_id = v_org))',
    E'and not exists (select 1 from public.invoice_lines l where l.id = v_line and l.org_id = v_org)\n           and not exists (select 1 from public.money_holds h where h.entity_id = v_line and h.org_id = v_org))');
  if n = d or (length(n) - length(d)) < 200 then
    raise exception 'record_doctor_earnings patch did not apply';
  end if;
  execute n;

  foreach d in array array[pg_get_functiondef('public.record_expense(jsonb)'::regprocedure),
                           pg_get_functiondef('public.record_doctor_money(jsonb)'::regprocedure)] loop
    n := replace(d, 'if v_day.id is null then',
      'if v_day.id is null and exists (select 1 from public.money_holds h where h.org_id = v_org '
      || 'and h.entity_id::text = p_row ->> ''cash_day_id'') then v_day.id := (p_row ->> ''cash_day_id'')::uuid; '
      || 'end if; if v_day.id is null then');
    if n = d then
      raise exception 'cash day patch did not apply';
    end if;
    execute n;
  end loop;
end $$;
