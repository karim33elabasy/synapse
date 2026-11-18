-- Call items (20261124200000), two follow-ups (beta feedback, 2026-11-18):
--  * was_date / was_starts_min: the booking as it was before the change (the day and the time), so
--    the call dialog can say "Was: Dr X, 5:00 pm" after the booking itself moved to the new time.
--    The original doctor is call_items.doctor_id (the doctor who is not available).
--  * A closed item is never opened again: "Back today" closes the open items of the absence; when
--    the absence is applied again the app opens NEW items (a new id per application round, computed on
--    the PC: uuid v5 of org || 'call_item|' || source || '|' || appointment || '|' || round), so the
--    earlier "no answer" tries do not count. A late write of status 'open' from a PC that had not yet
--    seen the closing keeps the row closed (trigger, silent: the upload is not refused).
alter table public.call_items add column was_date date;
alter table public.call_items add column was_starts_min smallint
  check (was_starts_min is null or was_starts_min between 0 and 1439);

create or replace function public._call_items_keep_closed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'closed' and new.status is distinct from 'closed' then
    new.status := 'closed';
  end if;
  return new;
end;
$$;

revoke all on function public._call_items_keep_closed() from public, anon, authenticated;

create trigger call_items_keep_closed before update on public.call_items
  for each row execute function public._call_items_keep_closed();

-- merge_row: call_items also writes was_date and was_starts_min. Exact-anchor patch of the live
-- definition; skips when applied, stops when the anchor moved.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor constant text := $a$'date', 'change', 'new_doctor_id', 'new_date', 'new_starts_min', 'status', 'deleted_at', 'updated_at',
      'device_id']$a$;
  v_new constant text := $a$'date', 'change', 'new_doctor_id', 'new_date', 'new_starts_min', 'status', 'deleted_at', 'updated_at',
      'device_id', 'was_date', 'was_starts_min']$a$;
begin
  if v_def like '%''was_starts_min''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (call_items was_*)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
