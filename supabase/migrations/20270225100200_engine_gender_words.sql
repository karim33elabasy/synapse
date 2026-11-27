-- Phase 3 (review A item 12): message variables that follow the person's gender. `{{salutation}}` is «أستاذ أحمد» /
-- «أستاذة منى» (en: Mr / Ms + first name) and `{{please}}` «اتفضل» / «اتفضلي»; an unknown gender keeps the neutral
-- «حضرتك» / «اتفضل حضرتك». Same words as the app (GenderedWords). Anchor patch of `_engine_values`.
do $mig$
declare
  v_def text := pg_get_functiondef('public._engine_values(uuid)'::regprocedure);
  v_anchor text := $a$    'booking_code', case when a.booking_no is not null then a.booking_no::text end));$a$;
  v_new text := $a$    'booking_code', case when a.booking_no is not null then a.booking_no::text end,
    'salutation', case
      when v_lang = 'en' then case c.gender
        when 'male' then coalesce('Mr ' || nullif(split_part(btrim(c.full_name), ' ', 1), ''), 'Sir')
        when 'female' then coalesce('Ms ' || nullif(split_part(btrim(c.full_name), ' ', 1), ''), 'Madam')
        else nullif(split_part(btrim(c.full_name), ' ', 1), '') end
      else case c.gender
        when 'male' then coalesce('أستاذ ' || nullif(split_part(btrim(c.full_name), ' ', 1), ''), 'حضرتك')
        when 'female' then coalesce('أستاذة ' || nullif(split_part(btrim(c.full_name), ' ', 1), ''), 'حضرتك')
        else 'حضرتك' end
      end,
    'please', case
      when v_lang = 'en' then 'please'
      when c.gender = 'male' then 'اتفضل'
      when c.gender = 'female' then 'اتفضلي'
      else 'اتفضل حضرتك' end));$a$;
begin
  if position('''salutation''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_engine_values anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;
