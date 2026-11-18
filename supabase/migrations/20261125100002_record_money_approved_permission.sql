-- Approvals (specs/007 T043, used by specs/011's money of moved / sent-home patients): a refund or a
-- void made WITH a valid manager's approval of the same kind no longer gets the `no_permission`
-- review flag. The approval stands in for billing.refund / billing.void, as the app already treats
-- it; the approval itself is checked as before (approved, this clinic, this payment / invoice / the
-- payment it reverses, unused, allowed approver). Patched on the live record_money by exact anchor.

do $do$
declare
  v_def text;
  v_anchor text := E'if v_need is not null and coalesce(v_perms ->> v_need, ''false'') <> ''true'' then';
begin
  select pg_get_functiondef('public.record_money(text,jsonb)'::regprocedure) into v_def;
  if position('An approval stands in for the permission' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'record_money anchor not found (approved permission)';
  end if;
  execute replace(v_def, v_anchor,
    E'-- An approval stands in for the permission of a refund or a void (specs/007 T043).\n'
    || E'  if v_need is not null and coalesce(v_perms ->> v_need, ''false'') <> ''true''\n'
    || E'     and not (v_appr_ok and ((p_table = ''payments'' and p_row ->> ''kind'' = ''refund'' and v_appr_kind = ''refund'')\n'
    || E'                             or (p_table = ''invoice_voids'' and v_appr_kind = ''void''))) then');
end
$do$;
