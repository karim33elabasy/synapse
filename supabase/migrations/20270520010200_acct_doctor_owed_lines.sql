-- Accounts round: a doctor's "still to come" from the server.
--
-- The statement's "still to come" is what patients still owe on the doctor's lines, at the plan's rate.
-- On a doctor's own PC the payments do not sync (they are not the doctor's to see), so a client-side
-- figure would call every invoice unpaid. This returns the doctor's own unpaid lines with the unpaid part
-- already worked out on the server: the same shape the app builds locally for roles that see payments.
-- Only the doctor themself, or a member who manages doctor pay, may ask. Read-only; non-destructive.

create or replace function public.doctor_owed_lines(p_org uuid, p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_ok boolean;
begin
  select exists (
    select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active
      and (m.doctor_id = p_doctor or r.key = 'owner'
           or coalesce(r.permissions ->> 'doctors.pay', '') = 'true'
           or coalesce(r.permissions ->> 'doctors.manage', '') = 'true')
  ) into v_ok;
  if not v_ok then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id, 'invoice_id', i.id, 'doctor_id', l.doctor_id, 'assistant_id', l.assistant_id,
      'item_id', l.item_id, 'category_id', ci.department_id, 'qty', l.qty,
      'unit_price_minor', l.unit_price_minor, 'discount_minor', l.discount_minor,
      'invoice_discount_share_minor', l.invoice_discount_share_minor, 'total_minor', l.total_minor,
      'external_cost_minor', l.external_cost_minor, 'inv_branch', i.branch_id,
      'inv_issued', i.issued_at, 'inv_total', i.total_minor, 'inv_paid', paid.amount))
    from public.invoice_lines l
    join public.invoices i on i.id = l.invoice_id and i.org_id = l.org_id
    left join public.catalog_items ci on ci.id = l.item_id
    cross join lateral (select coalesce(sum(p.amount_minor), 0) as amount
                        from public.payments p where p.invoice_id = i.id and p.org_id = i.org_id) paid
    where l.org_id = p_org and (l.doctor_id = p_doctor or l.assistant_id = p_doctor)
      and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)
      and i.total_minor > 0 and i.total_minor - paid.amount > 0 and l.total_minor > 0
  ), '[]'::jsonb);
end;
$$;
revoke execute on function public.doctor_owed_lines(uuid, uuid) from public, anon;
grant execute on function public.doctor_owed_lines(uuid, uuid) to authenticated;
