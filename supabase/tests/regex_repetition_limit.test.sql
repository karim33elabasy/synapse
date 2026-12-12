-- Postgres regular expressions allow at most 255 repetitions ({n,m} with m > 255 raises "invalid repetition count(s)"
-- when the expression runs). _ads_event shipped {1,300} and no Meta event could be built. No function in public may
-- carry a repetition count above 255.
begin;
select plan(1);

select is(
  (select coalesce(string_agg(p.oid::regprocedure::text || ' {' || m[1] || '}', ', '), 'none')
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
     cross join lateral regexp_matches(pg_get_functiondef(p.oid), '\{[0-9]*,?(25[6-9]|2[6-9][0-9]|[3-9][0-9]{2}|[0-9]{4,})\}', 'g') m
    where p.prokind = 'f'),
  'none', 'no function holds a regular-expression repetition above 255');

select * from finish();
rollback;
