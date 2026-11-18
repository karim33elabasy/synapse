-- Approvals (specs/007 T043, beta feedback): a new kind 'collect'. A member without billing.collect
-- (a receptionist moving a patient to a dearer doctor, "Take the difference now") asks a manager the
-- same way as a refund: the request names the payment row the app will write (its id is chosen
-- ahead) and the amount. record_money then:
--   * matches a 'collect' approval to a payment or deposit row (a refund row still needs 'refund'),
--     with the same checks as before (approved, this clinic, this row, unused, amount within it,
--     allowed approver);
--   * no longer flags `no_permission` on that row: the approval stands in for billing.collect.
-- Patched on the live record_money by exact anchors (raises when one moved); the approvals checks are
-- rebuilt from their live lists.

do $do$
declare
  v_def text;
begin
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.approvals'::regclass and c.conname = 'approvals_kind_check';
  if v_def is not null and v_def not like '%''collect''%' then
    alter table public.approvals drop constraint approvals_kind_check;
    alter table public.approvals add constraint approvals_kind_check
      check (kind = any (array['discount', 'refund', 'void', 'late_change', 'overbook', 'collect']));
  end if;
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.approvals'::regclass and c.conname = 'approvals_amount_kind';
  if v_def is not null and v_def not like '%''collect''%' then
    alter table public.approvals drop constraint approvals_amount_kind;
    alter table public.approvals add constraint approvals_amount_kind
      check (kind <> all (array['refund', 'void', 'collect']) or amount_minor is not null);
  end if;
end
$do$;

do $do$
declare
  v_def text;
  v_kind text := E'when ''invoice_voids'' then ''void'' else ''refund'' end)';
  v_stand text := E'or (p_table = ''invoice_voids'' and v_appr_kind = ''void''))) then';
begin
  select pg_get_functiondef('public.record_money(text,jsonb)'::regprocedure) into v_def;
  if position('v_appr_kind = ''collect''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_kind, ''))) / length(v_kind) <> 1
     or (length(v_def) - length(replace(v_def, v_stand, ''))) / length(v_stand) <> 1 then
    raise exception 'record_money anchor not found exactly once (collect approval)';
  end if;
  v_def := replace(v_def, v_kind,
    E'when ''invoice_voids'' then ''void''\n'
    || E'                                                else case when p_row ->> ''kind'' in (''payment'', ''deposit'')\n'
    || E'                                                          then ''collect'' else ''refund'' end end)');
  v_def := replace(v_def, v_stand,
    E'or (p_table = ''invoice_voids'' and v_appr_kind = ''void'')\n'
    || E'                             or (p_table = ''payments'' and p_row ->> ''kind'' in (''payment'', ''deposit'')\n'
    || E'                                 and v_appr_kind = ''collect''))) then');
  execute v_def;
end
$do$;
