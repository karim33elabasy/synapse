-- Spec 024 "sites more" (item 2): hints for the app and the editor ("add the Online booking section").
-- Non-destructive: one new helper; `site_get` and `site_editor_load` gain keys by exact anchors (each found once; a
-- pair whose new text is already there is skipped, so the file can run again). Nothing is removed.
--
--   site_get(p_org).pages[]       + has_booking (the draft holds a `booking` section), has_form (a `form` section)
--   site_get(p_org)               + online_booking {doctors, instant, request}: doctors shown online whose effective
--                                   online mode is not `off` (at their first branch), of which instant / request
--   site_editor_load(p_org)       + online_booking (same object)

create or replace function public._site_online_summary(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'doctors', count(*) filter (where x.c ->> 'mode' in ('instant', 'request')),
    'instant', count(*) filter (where x.c ->> 'mode' = 'instant'),
    'request', count(*) filter (where x.c ->> 'mode' = 'request'))
  from (
    select public._site_booking_cfg(p_org, d.id, b.id) as c
      from public.doctors d
      cross join lateral (select bb as id from public._site_doctor_branches(p_org, d.id) bb limit 1) b
     where d.org_id = p_org and d.is_active and d.deleted_at is null and d.shown_online
       and exists (select 1 from public.doctor_periods p where p.org_id = p_org and p.doctor_id = d.id
                     and p.branch_id = b.id and p.deleted_at is null)
  ) x
$$;
revoke all on function public._site_online_summary(uuid) from public, anon, authenticated;

create or replace function pg_temp.hint_patch(p_fn regprocedure, p_old text, p_new text)
returns void
language plpgsql
as $f$
declare
  v_def text := pg_get_functiondef(p_fn);
  v_n int;
begin
  if position(p_new in v_def) > 0 then
    return;
  end if;
  v_n := (length(v_def) - length(replace(v_def, p_old, ''))) / length(p_old);
  if v_n <> 1 then
    raise exception '% anchor found % times, expected 1 (hints)', p_fn, v_n;
  end if;
  execute replace(v_def, p_old, p_new);
end;
$f$;

select pg_temp.hint_patch('public.site_get(uuid)'::regprocedure,
$a$               'draft_at', p.draft_at,$a$,
$a$               'draft_at', p.draft_at,
               'has_booking', coalesce(jsonb_path_exists(p.draft, '$.sections[*] ? (@.type == "booking")'), false),
               'has_form', coalesce(jsonb_path_exists(p.draft, '$.sections[*] ? (@.type == "form")'), false),$a$);

select pg_temp.hint_patch('public.site_get(uuid)'::regprocedure,
$a$    'can_publish', public.has_permission(p_org, 'sites.publish'));
end;$a$,
$a$    'can_publish', public.has_permission(p_org, 'sites.publish'),
    'online_booking', public._site_online_summary(p_org));
end;$a$);

select pg_temp.hint_patch('public.site_editor_load(uuid)'::regprocedure,
$a$    'limits', public._site_editor_limits());$a$,
$a$    'limits', public._site_editor_limits(),
    'online_booking', public._site_online_summary(p_org));$a$);
