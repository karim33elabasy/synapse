-- Accounts round (owner finding 1): an expense item says WHO it is charged to.
--   clinic  = the whole clinic's overhead (salaries, marketing, fees, ...)
--   branch  = one branch's running cost (rent, electricity, internet, cleaning, maintenance)
--   doctor  = may be charged to one doctor (lab work, a doctor's own materials)
-- Only a `doctor` item keeps a doctor or a patient's service on its expenses; the server drops them from
-- any other item (an older PC that still shows the field cannot put the electricity bill on a doctor).
-- Non-destructive: one new column with a default, functions replaced or patched in place.

alter table public.expense_categories
  add column if not exists scope text not null default 'clinic';
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'expense_categories_scope_check') then
    alter table public.expense_categories
      add constraint expense_categories_scope_check check (scope in ('clinic', 'branch', 'doctor'));
  end if;
end $$;

-- Who a preset item is charged to (new clinics and the ones that exist).
create or replace function public._expense_category_scope(p_key text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_key in ('lab', 'medical_materials') then 'doctor'
    when p_key in ('rent', 'utilities', 'internet', 'maintenance', 'cleaning') then 'branch'
    else 'clinic' end
$$;
revoke all on function public._expense_category_scope(text) from public, anon, authenticated;

update public.expense_categories c
   set scope = public._expense_category_scope(c.preset_key)
 where c.preset_key is not null and c.scope = 'clinic'
   and public._expense_category_scope(c.preset_key) <> 'clinic';

create or replace function public._expense_categories_seed(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.expense_categories (id, org_id, name_i18n, preset_key, sort, desk, scope)
  select public._uuid_v5(p_org::text || 'expense_cat|' || p.key), p_org,
         jsonb_build_object('ar', p.ar, 'en', p.en), p.key, p.sort, p.desk,
         public._expense_category_scope(p.key)
  from public._expense_category_presets() p
  on conflict (id) do nothing;
$$;
revoke all on function public._expense_categories_seed(uuid) from public, anon, authenticated;

-- merge_row: the owner's choice travels with the item; record_expense: the server rule.
do $$
declare
  d text;
  n text;
begin
  d := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  if position($a$array['name_i18n', 'sort', 'desk', 'scope', 'is_active'$a$ in d) = 0 then
    n := replace(d, $a$when 'expense_categories' then array['name_i18n', 'sort', 'desk', 'is_active'$a$,
                    $a$when 'expense_categories' then array['name_i18n', 'sort', 'desk', 'scope', 'is_active'$a$);
    if n = d then
      raise exception 'merge_row expense_categories patch did not apply';
    end if;
    execute n;
  end if;

  d := pg_get_functiondef('public.record_expense(jsonb)'::regprocedure);
  if position('_acct_cat_doctor' in d) = 0 then
    n := replace(d, $a$  v_today date;$a$, $a$  v_today date;
  v_acct_cat_doctor boolean;$a$);
    n := replace(n, $a$  if v_account.kind = 'drawer' then
    select * into v_day$a$, $a$  v_acct_cat_doctor := exists (select 1 from public.expense_categories c
                               where c.id = (p_row ->> 'category_id')::uuid and c.org_id = v_org and c.scope = 'doctor');
  if v_account.kind = 'drawer' then
    select * into v_day$a$);
    n := replace(n, $a$case when exists (select 1 from public.doctors d where$a$,
                    $a$case when v_acct_cat_doctor and exists (select 1 from public.doctors d where$a$);
    n := replace(n, $a$case when exists (select 1 from public.invoice_lines l$a$,
                    $a$case when v_acct_cat_doctor and exists (select 1 from public.invoice_lines l$a$);
    if n = d or position('v_acct_cat_doctor := exists' in n) = 0
       or position('case when v_acct_cat_doctor and exists (select 1 from public.doctors' in n) = 0
       or position('case when v_acct_cat_doctor and exists (select 1 from public.invoice_lines' in n) = 0 then
      raise exception 'record_expense scope patch did not apply';
    end if;
    execute n;
  end if;
end $$;
