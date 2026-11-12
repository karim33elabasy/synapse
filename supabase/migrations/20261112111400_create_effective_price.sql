-- What the patient pays for a service at a branch and with a doctor (specs/003 T115, mirrors PriceResolver).
-- Order: the doctor's own price, then the branch price, then the clinic price; null when none is set.
-- A doctor's price applies in every branch. security invoker: the caller's row security applies.

create or replace function public.effective_price(p_item uuid, p_branch uuid, p_doctor uuid)
returns bigint
language sql
stable
security invoker
set search_path = public
as $$
  select coalesce(
    (select ip.price_minor from public.item_prices ip
      where ip.item_id = p_item and ip.doctor_id = p_doctor and ip.deleted_at is null
      limit 1),
    (select ip.price_minor from public.item_prices ip
      where ip.item_id = p_item and ip.branch_id = p_branch and ip.doctor_id is null and ip.deleted_at is null
      limit 1),
    (select ci.default_price_minor from public.catalog_items ci
      where ci.id = p_item and ci.deleted_at is null)
  );
$$;

comment on function public.effective_price(uuid, uuid, uuid) is
  'Effective price of a service: doctor, then branch, then clinic price (specs/003 T115).';

-- The services each doctor offers (specs/003 T083, OfferedServices.resolve): the active services of the
-- doctor's specialty when the doctor offers all of it, minus the excluded ones, plus the included ones.
create or replace view public.v_doctor_offered_services with (security_invoker = true) as
  select d.id as doctor_id, d.org_id, ci.id as item_id
  from public.doctors d
  join public.catalog_items ci
    on ci.org_id = d.org_id and ci.department_id = d.department_id
  where d.deleted_at is null and d.is_active and d.offers_all_of_specialty
    and ci.deleted_at is null and ci.is_active and ci.kind = 'service'
    and not exists (
      select 1 from public.doctor_services x
      where x.org_id = d.org_id and x.doctor_id = d.id and x.item_id = ci.id
        and x.rule = 'exclude' and x.deleted_at is null
    )
  union
  select ds.doctor_id, ds.org_id, ds.item_id
  from public.doctor_services ds
  join public.doctors d on d.id = ds.doctor_id and d.org_id = ds.org_id
  join public.catalog_items ci on ci.id = ds.item_id and ci.org_id = ds.org_id
  where ds.rule = 'include' and ds.deleted_at is null
    and d.deleted_at is null and d.is_active
    and ci.deleted_at is null and ci.is_active;

grant select on public.v_doctor_offered_services to authenticated;
