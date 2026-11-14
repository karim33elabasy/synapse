-- decide_review_flag, extended for a reversed cash transfer (specs/006 T043): the owner accepts a "To review" item, or reverses it with a reason and the
-- reversing row already saved (a void or a refund). Both choices are logged.

create or replace function public.decide_review_flag(
  p_id uuid,
  p_decision text,
  p_reason text default null,
  p_reversing_entity text default null,
  p_reversing_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_flag public.review_flags;
  v_member uuid;
  v_ok boolean;
begin
  select * into v_flag from public.review_flags where id = p_id for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_flag.org_id);
  if v_member is null or not public.has_permission(v_flag.org_id, 'billing.review') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_flag.status <> 'open' then
    raise exception 'already_decided' using errcode = 'P0001';
  end if;
  if p_decision not in ('accepted', 'reversed') then
    raise exception 'bad_decision' using errcode = 'P0001';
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

revoke all on function public.decide_review_flag(uuid, text, text, text, uuid) from public, anon;
grant execute on function public.decide_review_flag(uuid, text, text, text, uuid) to authenticated;
