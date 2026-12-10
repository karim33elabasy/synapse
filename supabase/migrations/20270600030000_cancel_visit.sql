-- QA round F11: a visit recorded in error can be cancelled (reason, permission `billing.void`, audit row).
-- The visit and its items are soft-deleted, so every count that already reads "deleted_at is null" (Reports,
-- patients seen, new patients, doctor figures, growth, tags) leaves it out. A visit with a live (not voided)
-- invoice cannot be cancelled: void the invoice first.
create or replace function public.cancel_visit(p_visit uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.visits;
  v_member uuid;
  v_reason text := left(btrim(coalesce(p_reason, '')), 200);
begin
  select * into v from public.visits where id = p_visit;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v.org_id);
  if v_member is null or not public.has_permission(v.org_id, 'billing.void') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if char_length(v_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if v.deleted_at is not null then
    return jsonb_build_object('visit_id', v.id, 'already', true);
  end if;
  if exists (select 1 from public.invoices i
              where i.org_id = v.org_id and i.visit_id = v.id
                and not exists (select 1 from public.invoice_voids x where x.invoice_id = i.id)) then
    raise exception 'visit_has_invoice' using errcode = 'P0001';
  end if;

  update public.visit_items set deleted_at = now(), updated_at = now(), updated_by = v_member
   where visit_id = v.id and org_id = v.org_id and deleted_at is null;
  update public.visits set deleted_at = now(), updated_at = now(), updated_by = v_member
   where id = v.id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, reason, created_by, updated_by)
  values (v.org_id, v_member, 'visits', v.id, 'visit_cancelled',
          jsonb_build_object('contact_id', v.contact_id, 'doctor_id', v.doctor_id, 'visited_at', v.visited_at,
                             'appointment_id', v.appointment_id, 'reason', v_reason),
          v_reason, v_member, v_member);
  return jsonb_build_object('visit_id', v.id, 'already', false);
end;
$$;
revoke all on function public.cancel_visit(uuid, text) from public, anon;
grant execute on function public.cancel_visit(uuid, text) to authenticated;
