-- The app sends queue_moves.snapshot as JSON text (PowerSync keeps jsonb as text on the device), so
-- it arrived as a jsonb *string* and queue_moves_snapshot_check (must be an object) refused every
-- step row: they parked in "Needs attention". Parse a string holding JSON into the object before
-- the checks run (BEFORE triggers run before CHECK constraints).
create or replace function public._queue_moves_snapshot_parse()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.snapshot is not null and jsonb_typeof(new.snapshot) = 'string' then
    begin
      new.snapshot := (new.snapshot #>> '{}')::jsonb;
    exception when others then
      new.snapshot := null;
    end;
  end if;
  return new;
end;
$$;

drop trigger if exists queue_moves_snapshot_parse on public.queue_moves;
create trigger queue_moves_snapshot_parse before insert or update on public.queue_moves
  for each row execute function public._queue_moves_snapshot_parse();
