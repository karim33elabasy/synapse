-- Slice 008 (licence states): server-side write guards.
-- A clinic whose licence has ended (expired, or past the grace days) cannot write through the
-- server: merge_row, merge_contact, the two direct-insert tables and the clinic RPCs all refuse
-- with `licence_ended` (hint = state). Always allowed: events, audit_log, PIN and device
-- RPCs, server_now, and every select. Existing functions are patched in place with checked
-- text replacements; each must match exactly once or the migration fails.

do $mig$
declare
  v_pairs text[][] := array[
    array['public.merge_row(text,uuid,text,jsonb,timestamptz)',
      $o$if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then$o$,
      $n$if p_table not in ('events', 'audit_log') then
    perform public._licence_assert_write(v_org, v_eff);
  end if;
  if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then$n$],
    array['public.merge_contact(uuid,text,jsonb,timestamptz)',
      $o$if p_data ? 'updated_by' and (p_data ->> 'updated_by')::uuid is distinct from v_member then$o$,
      $n$perform public._licence_assert_write(v_org, v_eff);
  if p_data ? 'updated_by' and (p_data ->> 'updated_by')::uuid is distinct from v_member then$n$],
    array['public.save_role(uuid,text,text[],jsonb)',
      $o$v_member := public._roles_caller(v_org);$o$,
      $n$v_member := public._roles_caller(v_org);
  perform public._licence_assert_write(v_org, now());$n$],
    array['public.copy_role(uuid,uuid,text)',
      $o$v_member := public._roles_caller(v_src.org_id);$o$,
      $n$v_member := public._roles_caller(v_src.org_id);
  perform public._licence_assert_write(v_src.org_id, now());$n$],
    array['public.delete_role_reassign(uuid,uuid)',
      $o$v_member := public._roles_caller(v_role.org_id);$o$,
      $n$v_member := public._roles_caller(v_role.org_id);
  perform public._licence_assert_write(v_role.org_id, now());$n$],
    array['public.set_member_role(uuid,uuid)',
      $o$v_actor := public._roles_caller(v_target.org_id);$o$,
      $n$v_actor := public._roles_caller(v_target.org_id);
  perform public._licence_assert_write(v_target.org_id, now());$n$],
    array['public.set_role_money(uuid,jsonb)',
      $o$if p_patch is null or jsonb_typeof(p_patch) <> 'object' then$o$,
      $n$perform public._licence_assert_write(v_role.org_id, now());
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then$n$],
    array['public.set_clinic_rules(uuid,jsonb)',
      $o$if p_patch is null or jsonb_typeof(p_patch) <> 'object' then$o$,
      $n$perform public._licence_assert_write(p_org, now());
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then$n$],
    array['public.decide_review_flag(uuid,text,text,text,uuid)',
      $o$v_member := public.my_member_id(v_flag.org_id);$o$,
      $n$v_member := public.my_member_id(v_flag.org_id);
  perform public._licence_assert_write(v_flag.org_id, now());$n$],
    array['public.staff_create_member(uuid,uuid,uuid,text,text,text)',
      $o$perform public.staff_assert_manager(p_org_id, p_caller_member_id);$o$,
      $n$perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());$n$],
    array['public.staff_set_role(uuid,uuid,uuid,text)',
      $o$perform public.staff_assert_manager(p_org_id, p_caller_member_id);$o$,
      $n$perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());$n$],
    array['public.staff_set_active(uuid,uuid,uuid,boolean,text)',
      $o$perform public.staff_assert_manager(p_org_id, p_caller_member_id);$o$,
      $n$perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());$n$],
    array['public.staff_set_gender(uuid,uuid,uuid,text)',
      $o$perform public.staff_assert_manager(p_org_id, p_caller_member_id);$o$,
      $n$perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());$n$]
  ];
  v_def text;
  v_old text;
  v_new text;
  i int;
begin
  for i in 1 .. array_length(v_pairs, 1) loop
    v_def := pg_get_functiondef(v_pairs[i][1]::regprocedure);
    v_old := v_pairs[i][2];
    v_new := v_pairs[i][3];
    if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
      raise exception 'licence guard patch % (%) did not match exactly once', i, v_pairs[i][1];
    end if;
    execute replace(v_def, v_old, v_new);
  end loop;
end
$mig$;

-- seed_cash_accounts was a plain SQL function; the guard needs plpgsql. Same body otherwise.
create or replace function public.seed_cash_accounts(p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._licence_assert_write(p_org, now());
  insert into public.cash_accounts (id, org_id, branch_id, kind)
  select gen_random_uuid(), p_org, b.id, 'owner'
  from public.branches b
  where b.org_id = p_org
    and not exists (
      select 1 from public.cash_accounts a
      where a.org_id = p_org and a.branch_id = b.id and a.kind = 'owner' and a.deleted_at is null);
end;
$$;

-- Direct-insert tables: the policy now also needs a working licence at the row's own time.
drop policy if exists price_changes_insert on public.price_changes;
create policy price_changes_insert on public.price_changes
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
    and public.has_permission(org_id, 'catalog.manage')
    and public._licence_can_write(org_id, changed_at));

drop policy if exists queue_moves_insert on public.queue_moves;
create policy queue_moves_insert on public.queue_moves
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and moved_by = public.my_member_id(org_id)
    and public.has_permission(org_id, 'queue.manage')
    and public._licence_can_write(org_id, at));
