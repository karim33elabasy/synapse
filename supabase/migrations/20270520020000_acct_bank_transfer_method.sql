-- Accounts round 2: a clinic starts with "Bank transfer" next to cash, card, InstaPay and wallet. It is an
-- ordinary owner-named method (code c_bank, kind transfer, needs a reference), so the owner can rename or turn
-- it off and point it at the bank account like any other method. Existing clinics get it too (once).
-- Additive: create or replace, insert where missing.

create or replace function public.seed_payment_methods(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.payment_methods (id, org_id, code, kind, name_i18n, needs_reference, sort)
  select gen_random_uuid(), p_org, v.code, v.kind, v.names, v.needs_reference, v.sort
  from (values
    ('cash', 'cash', '{}'::jsonb, false, 0),
    ('card', 'card', '{}'::jsonb, true, 1),
    ('instapay', 'transfer', '{}'::jsonb, true, 2),
    ('wallet', 'wallet', '{}'::jsonb, false, 3),
    ('c_bank', 'transfer', '{"ar": "تحويل بنكي", "en": "Bank transfer"}'::jsonb, true, 4)
  ) as v (code, kind, names, needs_reference, sort)
  where not exists (
    select 1 from public.payment_methods m where m.org_id = p_org and m.code = v.code);
$$;

revoke all on function public.seed_payment_methods(uuid) from public, anon, authenticated;

select public.seed_payment_methods(o.id) from public.organizations o;
