-- Growth engine (specs/017, Phase 8 / US6 T041): the coach's server parity.
--   * check_flow (anchor patch, marker "(engine_coach)"): a task step whose titles are both empty or only spaces is
--     malformed, as the coach on the device says (flow_checks.dart reads a blank title as no title). Before, only a
--     missing (null) title was malformed, so a flow saved with a blank task title passed the server's activation
--     check while the device refused it.
--   The other codes were compared case by case with lib/features/automation/domain/rules/flow_checks.dart; where they
--   differed the server was right and the device follows it now (a step on an archived template that a newer
--   approved version replaces is ready; only an "enter this flow" action of a service or diagnosis rule starts a care
--   flow from a treatment; the WhatsApp connection is any connected one; "go to flow" loops pass through archived
--   flows too). The shared cases are in supabase/tests/017_engine.test.sql group 3 (3.38-3.43).
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function that already carries the marker is skipped. Nothing is dropped, deleted or truncated;
-- create or replace keeps the function's grants.

do $mig$
declare
  f record;
  v_def text;
  v_new text;
  pairs text[];
begin
  for f in
    select * from (values
      ('public.check_flow(uuid)', array[
        array[$a$       or (st.kind = 'task' and coalesce(st.task_title_en, st.task_title_ar) is null) then$a$,
              $a$       -- (engine_coach) a blank title is no title, as on the device.
       or (st.kind = 'task' and not (coalesce(st.task_title_en, '') ~ '\S' or coalesce(st.task_title_ar, '') ~ '\S')) then$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_coach)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_coach)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
