-- Clinic expenses (specs/014, X1): the clinic's own categories, monthly templates and the expenses.
--
-- expense_categories and expense_templates are settings rows written through merge_row with
-- expenses.manage. expenses are money rows: insert-only, written only by record_expense (X2), a
-- mistake is a negative row that reverses it (reverses_expense_id, one per expense).
-- Preset categories have the same id on the server and every PC:
--   _uuid_v5(org || 'expense_cat|' || key)   (Dart: DeterministicId.global('${org}expense_cat|$key'))
-- and are created for every clinic, now and when a clinic is created (trigger on organizations).

create table if not exists public.expense_categories (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  name_i18n          jsonb not null
                     check (jsonb_typeof(name_i18n) = 'object'
                            and (coalesce(char_length(name_i18n ->> 'ar'), 0) between 1 and 40
                                 or coalesce(char_length(name_i18n ->> 'en'), 0) between 1 and 40)
                            and coalesce(char_length(name_i18n ->> 'ar'), 0) <= 40
                            and coalesce(char_length(name_i18n ->> 'en'), 0) <= 40),
  preset_key         text check (preset_key is null or preset_key ~ '^[a-z_]{2,30}$'),
  sort               smallint not null default 0,
  desk               boolean not null default false,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint expense_categories_id_org_key unique (id, org_id)
);
create unique index if not exists expense_categories_preset_key
  on public.expense_categories (org_id, preset_key) where preset_key is not null;
create index if not exists expense_categories_created_by_idx on public.expense_categories (created_by);
create index if not exists expense_categories_updated_by_idx on public.expense_categories (updated_by);
create index if not exists expense_categories_device_idx on public.expense_categories (device_id);

create table if not exists public.expense_templates (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  category_id        uuid not null,
  amount_minor       bigint not null check (amount_minor > 0),
  account_id         uuid not null,
  paid_to            text check (paid_to is null or char_length(paid_to) <= 80),
  note               text check (note is null or char_length(note) <= 300),
  day_of_month       smallint not null check (day_of_month between 0 and 28),
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint expense_templates_id_org_key unique (id, org_id),
  constraint expense_templates_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint expense_templates_category_fk foreign key (category_id, org_id)
    references public.expense_categories (id, org_id),
  constraint expense_templates_account_fk foreign key (account_id, org_id)
    references public.cash_accounts (id, org_id)
);
create index if not exists expense_templates_branch_fk_idx on public.expense_templates (branch_id, org_id);
create index if not exists expense_templates_category_fk_idx on public.expense_templates (category_id, org_id);
create index if not exists expense_templates_account_fk_idx on public.expense_templates (account_id, org_id);
create index if not exists expense_templates_created_by_idx on public.expense_templates (created_by);
create index if not exists expense_templates_updated_by_idx on public.expense_templates (updated_by);
create index if not exists expense_templates_device_idx on public.expense_templates (device_id);

create table if not exists public.expenses (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  branch_id           uuid not null,
  category_id         uuid not null,
  amount_minor        bigint not null check (amount_minor <> 0),
  currency            text not null check (currency ~ '^[A-Z]{3}$'),
  account_id          uuid not null,
  cash_day_id         uuid,
  paid_to             text check (paid_to is null or char_length(paid_to) <= 80),
  note                text check (note is null or char_length(note) <= 300),
  reference           text check (reference is null or char_length(reference) <= 40),
  doctor_id           uuid,
  vat_minor           bigint check (vat_minor is null or vat_minor >= 0),
  supplier_tax_no     text check (supplier_tax_no is null or char_length(supplier_tax_no) <= 30),
  template_id         uuid,
  approval_id         uuid,
  reverses_expense_id uuid,
  reason              text check (reason is null or char_length(reason) <= 200),
  photo_path          text check (photo_path is null or char_length(photo_path) <= 200),
  spent_at            date not null,
  recorded_by         uuid not null references public.members (id),
  created_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  server_received_at  timestamptz not null default now(),
  constraint expenses_id_org_key unique (id, org_id),
  constraint expenses_vat_within check (vat_minor is null or vat_minor <= abs(amount_minor)),
  constraint expenses_reversal_reason check (reverses_expense_id is null or (amount_minor < 0 and reason is not null)),
  constraint expenses_positive_unless_reversal
    check (amount_minor > 0 or reverses_expense_id is not null or reason is not null),
  constraint expenses_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint expenses_category_fk foreign key (category_id, org_id) references public.expense_categories (id, org_id),
  constraint expenses_account_fk foreign key (account_id, org_id) references public.cash_accounts (id, org_id),
  constraint expenses_cash_day_fk foreign key (cash_day_id, org_id) references public.cash_days (id, org_id),
  constraint expenses_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint expenses_template_fk foreign key (template_id, org_id) references public.expense_templates (id, org_id),
  constraint expenses_approval_fk foreign key (approval_id, org_id) references public.approvals (id, org_id),
  constraint expenses_reverses_fk foreign key (reverses_expense_id, org_id) references public.expenses (id, org_id)
);
create unique index if not exists expenses_reverses_key on public.expenses (reverses_expense_id)
  where reverses_expense_id is not null;
create index if not exists expenses_org_spent_idx on public.expenses (org_id, spent_at);
create index if not exists expenses_cash_day_idx on public.expenses (cash_day_id) where cash_day_id is not null;
create index if not exists expenses_branch_fk_idx on public.expenses (branch_id, org_id);
create index if not exists expenses_category_fk_idx on public.expenses (category_id, org_id);
create index if not exists expenses_account_fk_idx on public.expenses (account_id, org_id);
create index if not exists expenses_doctor_fk_idx on public.expenses (doctor_id, org_id) where doctor_id is not null;
create index if not exists expenses_template_fk_idx on public.expenses (template_id, org_id) where template_id is not null;
create index if not exists expenses_approval_fk_idx on public.expenses (approval_id, org_id) where approval_id is not null;
create index if not exists expenses_recorded_by_idx on public.expenses (recorded_by);
create index if not exists expenses_created_by_idx on public.expenses (created_by);
create index if not exists expenses_device_idx on public.expenses (device_id);

do $do$
declare
  t text;
begin
  foreach t in array array['expense_categories', 'expense_templates', 'expenses'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('create policy %I on public.%I for select to authenticated
                    using (org_id in (select public.my_org_ids()))', t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
end
$do$;
-- No insert/update/delete policies: categories and templates through merge_row, expenses through record_expense.

-- The preset categories (research R4): four for reception's quick sheet, the rest for the full form.
create or replace function public._expense_category_presets()
returns table (key text, ar text, en text, sort smallint, desk boolean)
language sql
immutable
set search_path = ''
as $$
  select * from (values
    ('cleaning',          'نظافة',            'Cleaning',             1::smallint,  true),
    ('hospitality',       'ضيافة',            'Hospitality',          2::smallint,  true),
    ('courier',           'مواصلات ومندوب',   'Transport and courier', 3::smallint, true),
    ('office',            'أدوات مكتبية',     'Office supplies',      4::smallint,  true),
    ('rent',              'إيجار',            'Rent',                 5::smallint,  false),
    ('salaries',          'مرتبات',           'Salaries',             6::smallint,  false),
    ('utilities',         'كهرباء ومياه',     'Electricity and water', 7::smallint, false),
    ('internet',          'نت وتليفون',       'Internet and phone',   8::smallint,  false),
    ('medical_materials', 'خامات طبية',       'Medical materials',    9::smallint,  false),
    ('lab',               'معامل',            'Lab',                  10::smallint, false),
    ('maintenance',       'صيانة',            'Maintenance',          11::smallint, false),
    ('marketing',         'دعاية',            'Marketing',            12::smallint, false),
    ('government',        'رسوم حكومية',      'Government fees',      13::smallint, false),
    ('other',             'أخرى',             'Other',                14::smallint, false)
  ) as t(key, ar, en, sort, desk)
$$;
revoke all on function public._expense_category_presets() from public, anon, authenticated;

create or replace function public._expense_categories_seed(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.expense_categories (id, org_id, name_i18n, preset_key, sort, desk)
  select public._uuid_v5(p_org::text || 'expense_cat|' || p.key), p_org,
         jsonb_build_object('ar', p.ar, 'en', p.en), p.key, p.sort, p.desk
  from public._expense_category_presets() p
  on conflict (id) do nothing;
$$;
revoke all on function public._expense_categories_seed(uuid) from public, anon, authenticated;

create or replace function public._organizations_seed_expenses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._expense_categories_seed(new.id);
  return null;
end;
$$;
revoke all on function public._organizations_seed_expenses() from public, anon, authenticated;

drop trigger if exists organizations_seed_expenses on public.organizations;
create trigger organizations_seed_expenses after insert on public.organizations
  for each row execute function public._organizations_seed_expenses();

select public._expense_categories_seed(o.id) from public.organizations o;

-- merge_row: the settings rows (expenses.manage).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'guide_marks' then array[$a$,
          $a$    when 'expense_categories' then array['name_i18n', 'sort', 'desk', 'is_active', 'deleted_at',
      'updated_at', 'device_id']
    when 'expense_templates' then array['branch_id', 'category_id', 'amount_minor', 'account_id', 'paid_to',
      'note', 'day_of_month', 'is_active', 'deleted_at', 'updated_at', 'device_id']
    when 'guide_marks' then array[$a$],
    array[$a$    when p_table = 'guide_marks' then null$a$,
          $a$    when p_table = 'guide_marks' then null
    when p_table in ('expense_categories', 'expense_templates') then 'expenses.manage'$a$]
  ];
  i int;
begin
  if v_def like '%''expense_categories''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (expenses)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
