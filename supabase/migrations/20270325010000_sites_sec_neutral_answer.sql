-- Spec 024 T070 finding F1: the public booking answer must not tell whether a phone belongs to a patient.
--
-- With `online_who` = existing / new, or the no-show rule in force (`online_no_show_limit` > 0, the default is 2), the
-- outcome of site_book depends on who the person is: an eligible person is booked at once, anyone else becomes a
-- request (lead + desk task, maybe a hold). The answer used to say which ("booked" with a number / estimate, or
-- "requested"), so anyone who passes Turnstile could test a stranger's phone. In those configurations site_book now
-- answers every visitor with the same neutral confirmation: {ok, kind: "requested", confirm: "reception", neutral: true,
-- ref, doctor_id, branch_id, day, time | period, urgent?, fee?} — only what the visitor picked, never a queue number, an
-- estimated time or a code fallback. `ref` is a random reference (also stored in the desk task's data) and is the only
-- part that differs. The server side is unchanged (instant booking for the eligible person, request / lead / task for
-- the other); the person learns the real state from the clinic's call or WhatsApp. Both outcomes run the same path to
-- the end (no early return): the neutral answer is built where the instant one was.
-- With `online_who` = all and the no-show rule off, the instant answer is unchanged.
--
-- Non-destructive: site_book is patched by exact anchors (each found once; a pair whose new text is already there is
-- skipped, so the file can run again).

create or replace function pg_temp.sec_patch(p_fn regprocedure, p_pairs text[][])
returns void
language plpgsql
as $f$
declare
  v_def text := pg_get_functiondef(p_fn);
  v_n int;
  i int;
begin
  for i in 1 .. array_length(p_pairs, 1) loop
    if position(p_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    v_n := (length(v_def) - length(replace(v_def, p_pairs[i][1], ''))) / length(p_pairs[i][1]);
    if v_n <> 1 then
      raise exception '% anchor % found % times, expected 1 (sec)', p_fn, i, v_n;
    end if;
    v_def := replace(v_def, p_pairs[i][1], p_pairs[i][2]);
  end loop;
  execute v_def;
end;
$f$;

select pg_temp.sec_patch('public.site_book(text,jsonb,text,text)'::regprocedure, array[
  array[$a$  v_is_urgent boolean := false;
$a$,
        $a$  v_is_urgent boolean := false;
  v_neutral boolean := false;
  v_answer_ref text := upper(left(replace(gen_random_uuid()::text, '-', ''), 8));
$a$],
  array[$a$'code_fallback', case when v_fallback then true end)));$a$,
        $a$'code_fallback', case when v_fallback then true end, 'ref', v_answer_ref)));$a$],
  array[$a$  insert into public.site_booking_keys (site_id, key, org_id, result) values (s.id, v_idem, s.org_id, v_result);$a$,
        $a$  -- T070 F1: when the outcome depends on who the person is, every visitor gets the same neutral answer.
  v_neutral := c ->> 'who' in ('existing', 'new') or coalesce((c ->> 'no_show')::int, 0) > 0;
  if v_neutral then
    v_result := jsonb_strip_nulls(jsonb_build_object(
      'ok', true, 'kind', 'requested', 'confirm', 'reception', 'neutral', true, 'ref', v_answer_ref,
      'urgent', case when v_is_urgent then true end,
      'fee', case when v_is_urgent then v_urgent -> 'fee' end,
      'doctor_id', v_doctor, 'branch_id', v_branch, 'day', v_day,
      'time', case when v_time is not null then public._site_hhmm(v_time) end,
      'period', case when v_time is null and v_chosen.pol <> 'walk_in'
                     then jsonb_build_object('starts', public._site_hhmm(v_chosen.starts_min),
                                             'ends', public._site_hhmm(v_chosen.ends_min)) end));
  end if;
  insert into public.site_booking_keys (site_id, key, org_id, result) values (s.id, v_idem, s.org_id, v_result);$a$]]);
