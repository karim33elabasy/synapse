-- Accounts round (owner finding 2): the outside parties the clinic deals with (a dental lab, a materials
-- supplier, a service company) and what the clinic owes them.
--
--   vendors       the party's card (settings-like row, merged through merge_row with expenses.record).
--   vendor_bills  what the party billed the clinic ON ACCOUNT (not paid yet). Money rows: insert-only, written
--                 only by record_vendor_bill; a mistake is a negative row that reverses it. A lab bill can name
--                 the patient's service (invoice_line_id) and its doctor, so the doctor's share is corrected
--                 with the real lab cost on the day of the bill, exactly as a paid lab expense does.
--   expenses      gain vendor_id and pays_vendor: paying a vendor is an ordinary expense from a money account
--                 (cash day, limits, approvals, holds and reports all stay as they are). pays_vendor = true
--                 means "this pays down what we owe"; false with a vendor means "bought and paid on the spot".
--
-- What we owe a vendor = sum(vendor_bills) - sum(expenses that pay the vendor).
-- Visibility: the same roles that see expenses (PowerSync `money` stream, exp_org).
-- Non-destructive: new tables, new columns with defaults, functions added or patched in place.

create table if not exists public.vendors (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  name                text not null check (char_length(btrim(name)) between 1 and 80),
  kind                text not null default 'supplier' check (kind in ('lab', 'supplier', 'service', 'other')),
  phone               text check (phone is null or char_length(phone) <= 40),
  phone2              text check (phone2 is null or char_length(phone2) <= 40),
  address             text check (address is null or char_length(address) <= 200),
  tax_no              text check (tax_no is null or char_length(tax_no) <= 30),
  notes               text check (notes is null or char_length(notes) <= 500),
  default_category_id uuid,
  is_active           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint vendors_id_org_key unique (id, org_id),
  constraint vendors_category_fk foreign key (default_category_id, org_id)
    references public.expense_categories (id, org_id)
);
create index if not exists vendors_org_idx on public.vendors (org_id);
create index if not exists vendors_category_fk_idx on public.vendors (default_category_id, org_id)
  where default_category_id is not null;
create index if not exists vendors_created_by_idx on public.vendors (created_by);
create index if not exists vendors_updated_by_idx on public.vendors (updated_by);
create index if not exists vendors_device_idx on public.vendors (device_id);

create table if not exists public.vendor_bills (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  vendor_id          uuid not null,
  amount_minor       bigint not null check (amount_minor <> 0),
  currency           text not null check (currency ~ '^[A-Z]{3}$'),
  billed_on          date not null,
  due_on             date,
  reference          text check (reference is null or char_length(reference) <= 40),
  note               text check (note is null or char_length(note) <= 300),
  category_id        uuid,
  doctor_id          uuid,
  contact_id         uuid,
  invoice_line_id    uuid,
  photo_path         text check (photo_path is null or char_length(photo_path) <= 200),
  reverses_bill_id   uuid,
  reason             text check (reason is null or char_length(reason) <= 200),
  created_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint vendor_bills_id_org_key unique (id, org_id),
  constraint vendor_bills_reversal check (reverses_bill_id is null or (amount_minor < 0 and reason is not null)),
  constraint vendor_bills_positive check (amount_minor > 0 or reverses_bill_id is not null),
  constraint vendor_bills_vendor_fk foreign key (vendor_id, org_id) references public.vendors (id, org_id),
  constraint vendor_bills_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint vendor_bills_category_fk foreign key (category_id, org_id)
    references public.expense_categories (id, org_id),
  constraint vendor_bills_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint vendor_bills_reverses_fk foreign key (reverses_bill_id, org_id)
    references public.vendor_bills (id, org_id)
);
create unique index if not exists vendor_bills_reverses_key on public.vendor_bills (reverses_bill_id)
  where reverses_bill_id is not null;
create index if not exists vendor_bills_vendor_idx on public.vendor_bills (vendor_id, org_id, billed_on);
create index if not exists vendor_bills_org_idx on public.vendor_bills (org_id, billed_on);
create index if not exists vendor_bills_branch_fk_idx on public.vendor_bills (branch_id, org_id);
create index if not exists vendor_bills_category_fk_idx on public.vendor_bills (category_id, org_id)
  where category_id is not null;
create index if not exists vendor_bills_doctor_fk_idx on public.vendor_bills (doctor_id, org_id)
  where doctor_id is not null;
create index if not exists vendor_bills_line_idx on public.vendor_bills (invoice_line_id)
  where invoice_line_id is not null;
create index if not exists vendor_bills_created_by_idx on public.vendor_bills (created_by);
create index if not exists vendor_bills_device_idx on public.vendor_bills (device_id);

alter table public.expenses add column if not exists vendor_id uuid;
alter table public.expenses add column if not exists pays_vendor boolean not null default false;
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'expenses_vendor_fk') then
    alter table public.expenses
      add constraint expenses_vendor_fk foreign key (vendor_id, org_id) references public.vendors (id, org_id);
  end if;
end $$;
create index if not exists expenses_vendor_fk_idx on public.expenses (vendor_id, org_id) where vendor_id is not null;

-- Row security: read like expenses; no direct writes (merge_row and record_vendor_bill write).
alter table public.vendors enable row level security;
alter table public.vendor_bills enable row level security;
revoke all on public.vendors from public, anon, authenticated;
revoke all on public.vendor_bills from public, anon, authenticated;
grant select on public.vendors to authenticated;
grant select on public.vendor_bills to authenticated;
do $$
declare
  t text;
begin
  foreach t in array array['vendors', 'vendor_bills'] loop
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t
                   and policyname = t || '_select') then
      execute format(
        $p$create policy %I on public.%I for select to authenticated using (org_id in (select
           public.my_orgs_with_any(array['expenses.record', 'expenses.manage', 'cash.oversee',
                                         'cash.manage', 'reports.view'])))$p$, t || '_select', t);
    end if;
    if not exists (select 1 from pg_trigger where tgrelid = format('public.%I', t)::regclass
                   and tgname = t || '_stamp') then
      execute format('create trigger %I before insert or update on public.%I for each row '
                     'execute function public.stamp_server_received_at()', t || '_stamp', t);
    end if;
  end loop;
  if not exists (select 1 from pg_trigger where tgrelid = 'public.vendor_bills'::regclass
                 and tgname = 'vendor_bills_insert_only') then
    create trigger vendor_bills_insert_only before delete or update on public.vendor_bills
      for each row execute function public.forbid_change();
  end if;
end $$;

do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'powersync') then
    foreach t in array array['vendors', 'vendor_bills'] loop
      if not exists (select 1 from pg_publication_tables where pubname = 'powersync'
                     and schemaname = 'public' and tablename = t) then
        execute format('alter publication powersync add table public.%I', t);
      end if;
    end loop;
  end if;
end $$;

-- One bill a vendor sent on account. Insert-only and idempotent on id. A member without expenses.record (or
-- turned off) is refused: nothing is owed until someone allowed says so (no cash moves with a bill).
create or replace function public.record_vendor_bill(p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_org uuid;
  v_author uuid;
  v_user uuid;
  v_active boolean;
  v_perms jsonb;
  v_role_key text;
  v_amount bigint;
  v_vendor uuid;
  v_branch uuid;
  v_reverses uuid;
  v_target public.vendor_bills;
  v_currency text;
  v_device uuid;
  v_today date;
  v_cat uuid;
  v_cat_doctor boolean;
  v_billed date;
  v_due date;
begin
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
  end if;
  begin
    v_id := (p_row ->> 'id')::uuid;
    v_org := (p_row ->> 'org_id')::uuid;
    v_author := (p_row ->> 'created_by')::uuid;
    v_amount := (p_row ->> 'amount_minor')::bigint;
    v_vendor := (p_row ->> 'vendor_id')::uuid;
    v_branch := (p_row ->> 'branch_id')::uuid;
    v_reverses := nullif(p_row ->> 'reverses_bill_id', '')::uuid;
    v_device := nullif(p_row ->> 'device_id', '')::uuid;
    v_cat := nullif(p_row ->> 'category_id', '')::uuid;
    v_billed := coalesce(nullif(p_row ->> 'billed_on', '')::date, current_date);
    v_due := nullif(p_row ->> 'due_on', '')::date;
  exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format
                  or datetime_field_overflow then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_id is null or v_org is null or v_author is null or v_amount is null or v_amount = 0
     or v_vendor is null or v_branch is null then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;
  if exists (select 1 from public.vendor_bills b where b.id = v_id) then
    return jsonb_build_object('id', v_id, 'duplicate', true);
  end if;

  select m.user_id, m.is_active, r.permissions, r.key
    into v_user, v_active, v_perms, v_role_key
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_author and m.org_id = v_org;
  if v_user is distinct from (select auth.uid()) then
    raise exception 'not_author' using errcode = 'P0001';
  end if;
  if not coalesce(v_active, false) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_org, now());

  select o.currency into v_currency from public.organizations o where o.id = v_org;
  if not exists (select 1 from public.vendors v where v.id = v_vendor and v.org_id = v_org)
     or not exists (select 1 from public.branches b where b.id = v_branch and b.org_id = v_org) then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'reference';
  end if;

  if v_reverses is not null then
    select * into v_target from public.vendor_bills b where b.id = v_reverses and b.org_id = v_org;
    if v_target.id is null or v_target.vendor_id <> v_vendor or v_amount <> -v_target.amount_minor
       or v_target.reverses_bill_id is not null or coalesce(btrim(p_row ->> 'reason'), '') = ''
       or exists (select 1 from public.vendor_bills b where b.reverses_bill_id = v_reverses) then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reversal';
    end if;
  elsif v_amount < 0 then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'amount';
  end if;

  if v_role_key is distinct from 'owner' then
    if v_reverses is not null then
      v_today := (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = v_org),
                                              'Africa/Cairo'))::date;
      if coalesce(v_perms ->> 'expenses.manage', '') <> 'true'
         and not (v_target.created_by = v_author and v_target.created_at::date >= v_today - 1
                  and coalesce(v_perms ->> 'expenses.record', '') = 'true') then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    elsif coalesce(v_perms ->> 'expenses.record', '') <> 'true' then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;

  if v_cat is not null and not exists (select 1 from public.expense_categories c
                                       where c.id = v_cat and c.org_id = v_org) then
    v_cat := null;
  end if;
  -- A doctor or a patient's service only on a bill whose item is charged to doctors (or a lab's bill with no item).
  v_cat_doctor := case when v_cat is null
                       then exists (select 1 from public.vendors v where v.id = v_vendor and v.kind = 'lab')
                       else exists (select 1 from public.expense_categories c where c.id = v_cat and c.scope = 'doctor') end;

  insert into public.vendor_bills (id, org_id, branch_id, vendor_id, amount_minor, currency, billed_on, due_on,
                                   reference, note, category_id, doctor_id, contact_id, invoice_line_id, photo_path,
                                   reverses_bill_id, reason, created_at, created_by, device_id)
  values (v_id, v_org, v_branch, v_vendor, v_amount, v_currency, v_billed, v_due,
          nullif(left(btrim(p_row ->> 'reference'), 40), ''), nullif(left(btrim(p_row ->> 'note'), 300), ''), v_cat,
          case when v_cat_doctor and exists (select 1 from public.doctors d
                                             where d.id = nullif(p_row ->> 'doctor_id', '')::uuid and d.org_id = v_org)
               then nullif(p_row ->> 'doctor_id', '')::uuid end,
          case when exists (select 1 from public.contacts c
                            where c.id = nullif(p_row ->> 'contact_id', '')::uuid and c.org_id = v_org)
               then nullif(p_row ->> 'contact_id', '')::uuid end,
          case when v_cat_doctor and exists (select 1 from public.invoice_lines l
                                             where l.id = nullif(p_row ->> 'invoice_line_id', '')::uuid
                                               and l.org_id = v_org)
               then nullif(p_row ->> 'invoice_line_id', '')::uuid end,
          case when (p_row ->> 'photo_path') like v_org::text || '/expenses/%' then p_row ->> 'photo_path' end,
          v_reverses, case when v_reverses is not null then left(btrim(p_row ->> 'reason'), 200) end,
          coalesce(nullif(p_row ->> 'created_at', '')::timestamptz, now()), v_author,
          case when exists (select 1 from public.devices d where d.id = v_device and d.org_id = v_org)
               then v_device end);

  -- No audit_log row: the bill is insert-only and carries its author and time itself.
  return jsonb_build_object('id', v_id);
end;
$$;
revoke execute on function public.record_vendor_bill(jsonb) from public, anon;
grant execute on function public.record_vendor_bill(jsonb) to authenticated;

-- Patches in place (the long bodies stay as they are).
do $$
declare
  d text;
  n text;
begin
  -- merge_row: the vendor's card.
  d := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  if position($a$when 'vendors' then array$a$ in d) = 0 then
    n := replace(d, $a$    when 'expense_templates' then array[$a$,
      $a$    when 'vendors' then array['name', 'kind', 'phone', 'phone2', 'address', 'tax_no', 'notes',
      'default_category_id', 'is_active', 'deleted_at', 'updated_at', 'device_id']
    when 'expense_templates' then array[$a$);
    n := replace(n, $a$    when p_table = 'expense_templates' then 'expenses.manage'$a$,
      $a$    when p_table = 'vendors' then 'expenses.record'
    when p_table = 'expense_templates' then 'expenses.manage'$a$);
    if position($a$when 'vendors' then array$a$ in n) = 0
       or position($a$when p_table = 'vendors' then 'expenses.record'$a$ in n) = 0 then
      raise exception 'merge_row vendors patch did not apply';
    end if;
    execute n;
  end if;

  -- record_expense: the vendor an expense is for, and whether it pays down what we owe.
  d := pg_get_functiondef('public.record_expense(jsonb)'::regprocedure);
  if position('pays_vendor' in d) = 0 then
    n := replace(d, $a$created_at, created_by, device_id, invoice_line_id)$a$,
                    $a$created_at, created_by, device_id, invoice_line_id, vendor_id, pays_vendor)$a$);
    n := replace(n, $a$then nullif(p_row ->> 'invoice_line_id', '')::uuid end);$a$,
      $a$then nullif(p_row ->> 'invoice_line_id', '')::uuid end,
          case when exists (select 1 from public.vendors v where v.id = nullif(p_row ->> 'vendor_id', '')::uuid
                                                            and v.org_id = v_org)
               then nullif(p_row ->> 'vendor_id', '')::uuid end,
          coalesce(p_row ->> 'pays_vendor', '') in ('true', '1')
            and exists (select 1 from public.vendors v where v.id = nullif(p_row ->> 'vendor_id', '')::uuid
                                                         and v.org_id = v_org));$a$);
    if position('invoice_line_id, vendor_id, pays_vendor)' in n) = 0
       or position($a$coalesce(p_row ->> 'pays_vendor', '') in ('true', '1')$a$ in n) = 0 then
      raise exception 'record_expense vendor patch did not apply';
    end if;
    execute n;
  end if;

  -- record_doctor_earnings: a lab bill on account corrects the doctor's share like a paid lab expense.
  d := pg_get_functiondef('public.record_doctor_earnings(jsonb)'::regprocedure);
  if position('public.vendor_bills' in d) = 0 then
    n := replace(d, $a$when 'cost_link' then exists (select 1 from public.expenses x where x.id = v_source_id and x.org_id = v_org)$a$,
      $a$when 'cost_link' then exists (select 1 from public.expenses x where x.id = v_source_id and x.org_id = v_org)
                             or exists (select 1 from public.vendor_bills vb where vb.id = v_source_id and vb.org_id = v_org)$a$);
    if position('public.vendor_bills' in n) = 0 then
      raise exception 'record_doctor_earnings patch did not apply';
    end if;
    execute n;
  end if;
end $$;
