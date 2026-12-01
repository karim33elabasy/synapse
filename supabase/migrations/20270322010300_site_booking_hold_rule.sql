-- Spec 024 US9: the public booking flow follows the one `requested` rule of 20270321010000 (FR-034a).
--
-- * Places, the doctor's day maximum, free times and the queue's estimated place count only rows that take a place:
--   `_appt_takes_place(status, hold_counts)` (bookings, and holds counting as `capacity`).
-- * The online share counts confirmed website bookings (`_appt_is_booking`) and website holds counting as `capacity`
--   or `online_share`; `outside` holds count against nothing.
-- Anchor patches of the live bodies of `_site_day_offer` and `site_book` (20270322010000): each anchor must be found
-- exactly once; a patch already there is skipped, so the file can run again. Non-destructive.

do $mig$
declare
  v_def text;
  v_pairs text[][];
  i int;
begin
  v_def := pg_get_functiondef('public._site_day_offer(uuid,uuid,uuid,date,integer,jsonb,timestamp)'::regprocedure);
  v_pairs := array[
    -- the day maximum (`limited`)
    array[$a$       and a.deleted_at is null and a.status not in ('cancelled', 'no_show');
    if v_n >= ds.max_bookings then$a$,
          $a$       and a.deleted_at is null and public._appt_takes_place(a.status, a.hold_counts);
    if v_n >= ds.max_bookings then$a$],
    -- places taken and the online share
    array[$a$    select count(*) filter (where not (a.status = 'requested' and a.hold_counts in ('online_share', 'outside'))),
           count(*) filter (where a.source = 'website' and not (a.status = 'requested' and a.hold_counts = 'outside'))$a$,
          $a$    select count(*) filter (where public._appt_takes_place(a.status, a.hold_counts)),
           count(*) filter (where a.source = 'website'
                              and (public._appt_is_booking(a.status, a.cancel_reason_code)
                                   or (a.status = 'requested'
                                       and coalesce(a.hold_counts, 'capacity') in ('capacity', 'online_share'))))$a$],
    -- free times
    array[$a$                and a.status not in ('cancelled', 'no_show') and a.starts is not null and a.ends is not null$a$,
          $a$                and public._appt_takes_place(a.status, a.hold_counts) and a.starts is not null and a.ends is not null$a$]
  ];
  for i in 1 .. array_length(v_pairs, 1) loop
    continue when position(v_pairs[i][2] in v_def) > 0;
    if (length(v_def) - length(replace(v_def, v_pairs[i][1], ''))) / length(v_pairs[i][1]) <> 1 then
      raise exception '_site_day_offer anchor % not found exactly once', i;
    end if;
    v_def := replace(v_def, v_pairs[i][1], v_pairs[i][2]);
  end loop;
  execute v_def;

  v_def := pg_get_functiondef('public.site_book(text,jsonb,text,text)'::regprocedure);
  v_pairs := array[
    -- the place in the queue (estimated time)
    array[$a$           and a.deleted_at is null and a.status not in ('cancelled', 'no_show');
        v_est :=$a$,
          $a$           and a.deleted_at is null and public._appt_takes_place(a.status, a.hold_counts);
        v_est :=$a$]
  ];
  for i in 1 .. array_length(v_pairs, 1) loop
    continue when position(v_pairs[i][2] in v_def) > 0;
    if (length(v_def) - length(replace(v_def, v_pairs[i][1], ''))) / length(v_pairs[i][1]) <> 1 then
      raise exception 'site_book anchor % not found exactly once', i;
    end if;
    v_def := replace(v_def, v_pairs[i][1], v_pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;
