-- QA fix B, F12: a non-cash payment method with no destination account put the money "nowhere" (per-account
-- totals missed it). A clinic now starts with sensible destinations, and live clinics get them where missing:
--   Card machine (bank)  <- card            (kind bank)
--   Bank account         <- bank transfer / other transfers (kind bank)
--   InstaPay / wallet    <- InstaPay, wallet (kind wallet)
-- Only a method whose destination is still empty is set; one the owner chose is never changed. Accounts are
-- found by their English name before making one, so running this again changes nothing. The owner renames or
-- re-points them in Settings > Money like any account.
-- New clinics: create_clinic calls this after the payment methods and the owner account exist.

create or replace function public.seed_payment_destinations(p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_branch uuid;
  v_card uuid;
  v_bank uuid;
  v_wallet uuid;
begin
  select b.id into v_branch from public.branches b where b.org_id = p_org order by b.created_at, b.id limit 1;
  if v_branch is null then
    return;
  end if;
  -- Nothing to do when every non-cash method already has a destination.
  if not exists (select 1 from public.payment_methods m
                 where m.org_id = p_org and m.kind <> 'cash' and m.dest_account_id is null
                   and m.deleted_at is null and m.is_active) then
    return;
  end if;

  select a.id into v_card from public.cash_accounts a
   where a.org_id = p_org and a.deleted_at is null and a.name_i18n ->> 'en' = 'Card machine (bank)' limit 1;
  if v_card is null then
    v_card := gen_random_uuid();
    insert into public.cash_accounts (id, org_id, branch_id, kind, name_i18n)
    values (v_card, p_org, v_branch, 'bank', '{"ar": "ماكينة الكارت (البنك)", "en": "Card machine (bank)"}'::jsonb);
  end if;
  select a.id into v_bank from public.cash_accounts a
   where a.org_id = p_org and a.deleted_at is null and a.name_i18n ->> 'en' = 'Bank account' limit 1;
  if v_bank is null then
    v_bank := gen_random_uuid();
    insert into public.cash_accounts (id, org_id, branch_id, kind, name_i18n)
    values (v_bank, p_org, v_branch, 'bank', '{"ar": "الحساب البنكي", "en": "Bank account"}'::jsonb);
  end if;
  select a.id into v_wallet from public.cash_accounts a
   where a.org_id = p_org and a.deleted_at is null and a.name_i18n ->> 'en' = 'InstaPay / wallet' limit 1;
  if v_wallet is null then
    v_wallet := gen_random_uuid();
    insert into public.cash_accounts (id, org_id, branch_id, kind, name_i18n)
    values (v_wallet, p_org, v_branch, 'wallet', '{"ar": "إنستاباي / المحفظة", "en": "InstaPay / wallet"}'::jsonb);
  end if;

  update public.payment_methods m
     set dest_account_id = case
           when m.kind = 'card' then v_card
           when m.kind = 'wallet' or m.code = 'instapay' then v_wallet
           else v_bank end,
         updated_at = now()
   where m.org_id = p_org and m.kind <> 'cash' and m.dest_account_id is null and m.deleted_at is null;
end;
$$;
revoke all on function public.seed_payment_destinations(uuid) from public, anon, authenticated;

-- New clinics.
do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text, jsonb, uuid, text, text)'::regprocedure);
  v_old constant text := E'  perform public.seed_cash_accounts(v_org);\n';
  v_new constant text := E'  perform public.seed_cash_accounts(v_org);\n  perform public.seed_payment_destinations(v_org);\n';
begin
  if v_def like '%seed_payment_destinations%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'create_clinic: seed_cash_accounts anchor not found exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

-- Live clinics.
select public.seed_payment_destinations(o.id) from public.organizations o;
