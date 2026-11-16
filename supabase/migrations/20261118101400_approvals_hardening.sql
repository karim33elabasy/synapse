-- Slice 007 review (Opus): approvals hardening.
-- 1. Clinic-local date helpers (timezone + day-change hour, default 4 like the client).
-- 2. approval_valid: the approval must have been requested by the author who cites it.
-- 3. record_money: a cited approval must be of the kind the table needs (discount for lines,
--    void for voids, refund for payments; late_change for any), and a refund must stay within
--    the approved amount. A line approval clears the invoice's over_discount_limit flag only
--    when its pct covers the invoice's overall discount. Days back counts clinic-local dates.
-- 4. Approvals: a remote approval of a request whose day is over is refused (`approval_expired`
--    maps to bad_transition on the client). PIN decisions were made on the PC, offline, earlier.
-- record_money is patched in place with checked text replacements so the 13k-character body is
-- not copied here; each replacement must match exactly once or the migration fails.

create or replace function public._clinic_date(p_org uuid, p_at timestamptz)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select ((p_at at time zone coalesce(o.timezone, 'UTC'))
          - make_interval(hours => coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 4)))::date
  from public.organizations o where o.id = p_org
$$;
revoke all on function public._clinic_date(uuid, timestamptz) from public, anon;

create or replace function public.approval_valid(p_approval uuid, p_org uuid, p_requester uuid, p_pct numeric)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select a.status = 'approved' and a.deleted_at is null and a.decided_by is not null
           and a.requested_by = p_requester
           and public.approver_ok(p_org, a.decided_by, p_requester, a.branch_id, p_pct, a.decided_device_id)
    from public.approvals a
    where a.id = p_approval and a.org_id = p_org), false)
$$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.record_money(text,jsonb)'::regprocedure);
  v_old text;
  v_new text;
  v_pairs text[][] := array[
    -- kind and refund amount must match the table
    array[
      $o$         and (v_pct is null or coalesce(v_appr_row.pct, 0) >= v_pct)
$o$,
      $n$         and (v_pct is null or coalesce(v_appr_row.pct, 0) >= v_pct)
         and (v_appr_row.kind = 'late_change'
              or v_appr_row.kind = case p_table when 'invoice_lines' then 'discount'
                                                when 'invoice_voids' then 'void' else 'refund' end)
         and (p_table <> 'payments' or v_appr_row.amount_minor is null
              or abs(coalesce((p_row ->> 'amount_minor')::bigint, 0)) <= v_appr_row.amount_minor)
$n$],
    -- days back in clinic-local dates
    array[
      $o$public.working_dates_between(v_org, (v_at at time zone 'UTC')::date,
                                           (now() at time zone 'UTC')::date)$o$,
      $n$public.working_dates_between(v_org, public._clinic_date(v_org, v_at),
                                           public._clinic_date(v_org, now()))$n$],
    -- a line approval clears the invoice flag only when it covers the invoice's overall pct
    array[
      $o$    if v_appr_ok and v_appr_kind = 'discount' then
      delete from public.review_flags$o$,
      $n$    if v_appr_ok and v_appr_kind = 'discount'
       and coalesce(v_appr_row.pct, 0) >= coalesce((
             select ceil((i.line_discount_minor + i.invoice_discount_minor) * 10000.0
                         / nullif(i.subtotal_minor, 0)) / 100
             from public.invoices i where i.id = v_inv_id), 0) then
      delete from public.review_flags$n$]
  ];
  i int;
begin
  for i in 1 .. array_length(v_pairs, 1) loop
    v_old := v_pairs[i][1];
    v_new := v_pairs[i][2];
    if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
      raise exception 'record_money patch % did not match exactly once', i;
    end if;
    v_def := replace(v_def, v_old, v_new);
  end loop;
  execute v_def;
end
$mig$;

create or replace function public._approval_not_expired()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'approved' and old.status = 'pending'
     and coalesce(new.decided_device_id, '') <> 'pin'
     and new.expires_on < public._clinic_date(new.org_id, now()) then
    raise exception 'bad_transition' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function public._approval_not_expired() from public, anon, authenticated;

drop trigger if exists approvals_not_expired on public.approvals;
create trigger approvals_not_expired
  before update of status on public.approvals
  for each row execute function public._approval_not_expired();
