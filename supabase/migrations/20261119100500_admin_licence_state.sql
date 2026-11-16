-- Slice 008: the admin console reads the worked-out licence state (not the stored status).
-- admin_list_clinics gains per-clinic state fields; admin_clinic_detail gains `licence_state`;
-- admin_overview gains per-state counts. The old `licence` / `licences` keys stay for one
-- release so an older admin build keeps working. Checked exact-replace patches, as before.

do $mig$
declare
  v_pairs text[][] := array[
    array['public.admin_list_clinics(text)',
      $o$public.admin_current_licence(o.id) as licence,$o$,
      $n$public.admin_current_licence(o.id) as licence,
             (public._licence_compute(o.id, now())).state as licence_state,
             (public._licence_compute(o.id, now())).days_left as licence_days_left,
             (public._licence_compute(o.id, now())).ends_on as licence_ends_on,
             (public._licence_compute(o.id, now())).grace_until as grace_until,
             (public._licence_compute(o.id, now())).pending_status as pending_status,
             (public._licence_compute(o.id, now())).has_row as has_licence,$n$],
    array['public.admin_clinic_detail(uuid)',
      $o$'licences', coalesce($o$,
      $n$'licence_state', to_jsonb(public._licence_compute(p_org, now())),
    'licences', coalesce($n$],
    array['public.admin_overview()',
      $o$'money_issues_open', 0$o$,
      $n$'money_issues_open', 0,
    'licence_counts', coalesce((
      select jsonb_object_agg(s.state, s.n)
      from (select (public._licence_compute(o.id, now())).state as state, count(*) as n
            from public.organizations o group by 1) s), '{}'::jsonb),
    'no_licence', (select count(*) from public.organizations o
                   where not (public._licence_compute(o.id, now())).has_row),
    'in_grace', (select count(*) from public.organizations o
                 where (public._licence_compute(o.id, now())).state = 'grace'),
    'ending_14d', (select count(*) from public.organizations o
                   where (public._licence_compute(o.id, now())).state in ('trial', 'active')
                     and (public._licence_compute(o.id, now())).days_left <= 14)$n$]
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
      raise exception 'admin licence patch % (%) did not match exactly once', i, v_pairs[i][1];
    end if;
    execute replace(v_def, v_old, v_new);
  end loop;
end
$mig$;
