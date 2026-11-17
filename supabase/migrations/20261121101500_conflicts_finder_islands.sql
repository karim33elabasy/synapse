-- Slice 010 T100: the time-clash grouping in _booking_conflicts_found built the overlap graph with a self-join and
-- took its transitive closure recursively. On 500 bookings for one doctor/day that was 51 ms (mostly pairs) and
-- 1.2 s (one long chain), over the 20 ms budget. For intervals, the connected components of the overlap graph are
-- the islands of a sweep ordered by start: a new island starts when a booking starts at or after every earlier end.
-- Same groups, same sorted ids, so the same deterministic conflict ids.
do $mig$
declare
  v_def text := pg_get_functiondef('public._booking_conflicts_found(uuid,uuid,uuid,date)'::regprocedure);
  v_old text := $a$  edges as (
    select a.id as x, b.id as y from timed a join timed b on a.starts < b.ends and b.starts < a.ends
  ),
  reach(x, y) as (
    select x, y from edges
    union
    select r.x, e.y from reach r join edges e on e.x = r.y
  ),
  comps as (
    select min(y::text)::uuid as root, array_agg(distinct x order by x) as ids from reach group by x
  ),
  clash as (
    select c.root, (array_agg(distinct i order by i)) as ids
    from comps c, unnest(c.ids) i group by c.root having count(distinct i) >= 2
  ),$a$;
  v_new text := $a$  swept as (
    select t.id, t.starts,
           max(t.ends) over (order by t.starts, t.id rows between unbounded preceding and 1 preceding) as prev_end
    from timed t
  ),
  islands as (
    select s.id, sum(case when s.prev_end is null or s.starts >= s.prev_end then 1 else 0 end)
                   over (order by s.starts, s.id) as g
    from swept s
  ),
  clash as (
    select i.g, array_agg(i.id order by i.id) as ids from islands i group by i.g having count(*) >= 2
  ),$a$;
begin
  if v_def like '%swept as (%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception '_booking_conflicts_found clash anchor not found exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

revoke all on function public._booking_conflicts_found(uuid, uuid, uuid, date) from public, anon, authenticated;
