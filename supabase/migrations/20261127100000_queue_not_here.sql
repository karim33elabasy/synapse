-- "Not here ✗" (queue flow review, point 2): a called patient who does not come goes back in the
-- line after N patients (clinic rule settings.not_here_after, 1..10, default 2 in the app), and the
-- misses of the day are counted on the ticket (queue_tickets.miss_count). On the second miss the
-- app asks "put at the end of the line" or "mark as left".
--
-- 1. queue_tickets.miss_count (synced; merge_row accepts it).
-- 2. set_clinic_rules accepts the top-level key not_here_after (a whole number 1..10).
-- Both functions are patched on their live definitions by exact anchors (raises if an anchor moved).

alter table public.queue_tickets
  add column if not exists miss_count smallint not null default 0
  constraint queue_tickets_miss_count_check check (miss_count between 0 and 99);

do $do$
declare
  v_def text;
  v_anchor text := E'''in_room_at'', ''done_at'', ''deleted_at'', ''updated_at'', ''device_id'', ''late_reason'', ''booking_no'']';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)'::regprocedure) into v_def;
  if position('''miss_count''' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'merge_row anchor not found (miss_count)';
  end if;
  v_def := replace(v_def, v_anchor,
    E'''in_room_at'', ''done_at'', ''deleted_at'', ''updated_at'', ''device_id'', ''late_reason'', ''booking_no'', ''miss_count'']');
  execute v_def;
end
$do$;

do $do$
declare
  v_def text;
  v_keys text := E'''call_reminders'', ''when_closed'') then';
  v_tz text := E'  if p_patch ? ''timezone'' then\n';
begin
  select pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure) into v_def;
  if position('''not_here_after''' in v_def) > 0 then
    return;
  end if;
  if position(v_keys in v_def) = 0 or position(v_tz in v_def) = 0 then
    raise exception 'set_clinic_rules anchor not found (not_here_after)';
  end if;
  v_def := replace(v_def, v_keys, E'''call_reminders'', ''when_closed'', ''not_here_after'') then');
  v_def := replace(v_def, v_tz,
    E'  if p_patch ? ''not_here_after'' and (jsonb_typeof(p_patch -> ''not_here_after'') <> ''number''\n'
    || E'      or (p_patch ->> ''not_here_after'') !~ ''^([1-9]|10)$'') then\n'
    || E'    raise exception ''invalid_value'' using errcode = ''P0001'';\n'
    || E'  end if;\n\n'
    || v_tz);
  execute v_def;
end
$do$;
