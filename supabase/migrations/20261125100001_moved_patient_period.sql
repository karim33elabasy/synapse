-- Doctor absence, limits (specs/011): a waiting patient moved to another doctor takes that doctor's
-- period of today (the one covering now, else none), so the period counts stay right.
--
-- merge_row kept appointments.period_id immutable unless booking_no changed with it. It may now also
-- change together with doctor_id (the move), and the new period, when set, must be one of the new
-- doctor's live periods (else `immutable_field`, as before). Patched on the live definition by exact
-- anchors; raises if an anchor moved.

do $do$
declare
  v_def text;
  v_cond text := E'or (p_data ? ''period_id'' and (p_data -> ''period_id'') is distinct from (v_old -> ''period_id''))\n';
  v_guard text := E'    if v_old is not null then\n      if ((p_data ? ''booking_mode''';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('a moved patient takes the new doctor' in v_def) > 0 then
    return;
  end if;
  if position(v_cond in v_def) = 0 or position(v_guard in v_def) = 0 then
    raise exception 'merge_row anchor not found (moved patient period)';
  end if;
  v_def := replace(v_def, v_cond,
    E'or (p_data ? ''period_id'' and (p_data -> ''period_id'') is distinct from (v_old -> ''period_id'')\n'
    || E'              and not (p_data ? ''doctor_id'' and (p_data -> ''doctor_id'') is distinct from (v_old -> ''doctor_id'')))\n');
  v_def := replace(v_def, v_guard,
    E'    -- specs/011: a moved patient takes the new doctor''s period (or none), never another doctor''s.\n'
    || E'    if v_old is not null and nullif(p_data ->> ''period_id'', '''') is not null\n'
    || E'       and (p_data -> ''period_id'') is distinct from (v_old -> ''period_id'')\n'
    || E'       and p_data ? ''doctor_id'' and (p_data -> ''doctor_id'') is distinct from (v_old -> ''doctor_id'')\n'
    || E'       and not exists (select 1 from public.doctor_periods dp\n'
    || E'                       where dp.id = (p_data ->> ''period_id'')::uuid and dp.org_id = v_org\n'
    || E'                         and dp.doctor_id = (p_data ->> ''doctor_id'')::uuid and dp.deleted_at is null) then\n'
    || E'      raise exception ''immutable_field'' using errcode = ''P0001'';\n'
    || E'    end if;\n'
    || v_guard);
  execute v_def;
end
$do$;
