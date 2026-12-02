-- Spec 024 T070 F1, owner's decision of 2026-12-02 (option C): the no-show rule no longer makes the booking answer
-- neutral. With `online_who` = all, a visitor gets the real answer (instant confirmation with time / queue number /
-- estimate, or "request received, we will call you" for a phone over the no-show limit); the owner accepts that this
-- reveals no-show behaviour. The neutral answer (20270325010000) stays only where `online_who` is existing or new, which
-- still hides whether a phone belongs to a patient.
-- Non-destructive: site_book patched by one exact anchor (skipped when the new text is already there).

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
  array[$a$  v_neutral := c ->> 'who' in ('existing', 'new') or coalesce((c ->> 'no_show')::int, 0) > 0;$a$,
        $a$  v_neutral := c ->> 'who' in ('existing', 'new'); -- owner 2026-12-02: the no-show rule answers for real$a$]]);
