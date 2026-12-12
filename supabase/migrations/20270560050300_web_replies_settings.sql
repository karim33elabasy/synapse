-- specs/031 decision C: after reception confirms or declines a website booking request, the Desk offers a ready
-- WhatsApp message (never sent by itself). The owner edits the two messages (Arabic and English) and the two links
-- they may carry in Settings > Clinic rules; they live in organizations.settings.web_replies:
--   {"confirm": {"ar": text, "en": text}, "decline": {"ar": text, "en": text},
--    "booking_link": "https://..." | null, "map_link": "https://..." | null}
-- set_clinic_rules accepts the key (settings.clinic, audited as clinic_rules_changed like every rule). The patch
-- is applied to the live function at two exact anchors (skipped when already done).
do $mig$
declare
  v_def text;
  v_new text;
  v_wl text := $a$'setup', 'name', 'guide', 'expenses') then$a$;
  v_anchor text := $a$  select o.currency into v_current_currency from public.organizations o where o.id = p_org for update;$a$;
begin
  v_def := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  if v_def like '%web_replies%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_wl, ''))) / length(v_wl) <> 1
     or (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'set_clinic_rules anchors for web_replies not found once';
  end if;
  v_new := replace(v_def, v_wl, $a$'setup', 'name', 'guide', 'expenses', 'web_replies') then$a$);
  v_new := replace(v_new, v_anchor, $a$  -- specs/031 C: the website-request reply messages.
  if p_patch ? 'web_replies' and jsonb_typeof(p_patch -> 'web_replies') <> 'null' then
    v_item := p_patch -> 'web_replies';
    if jsonb_typeof(v_item) <> 'object'
       or exists (select 1 from jsonb_object_keys(v_item) k
                  where k not in ('confirm', 'decline', 'booking_link', 'map_link'))
       or exists (select 1 from jsonb_each(v_item) e
                  where e.key in ('confirm', 'decline') and (jsonb_typeof(e.value) <> 'object'
                    or exists (select 1 from jsonb_each(e.value) t
                               where t.key not in ('ar', 'en') or jsonb_typeof(t.value) <> 'string'
                                  or char_length(t.value #>> '{}') > 700)))
       or exists (select 1 from jsonb_each(v_item) e
                  where e.key in ('booking_link', 'map_link') and jsonb_typeof(e.value) <> 'null'
                    and (jsonb_typeof(e.value) <> 'string' or char_length(e.value #>> '{}') > 300
                         or (e.value #>> '{}') !~ '^https://[^\s]+$')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

$a$ || v_anchor);
  execute v_new;
end
$mig$;
