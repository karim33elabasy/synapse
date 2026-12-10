-- QA round F10: two conversations of one person (a WhatsApp lead and a Messenger lead with the same name) can be
-- linked with the same person-link flow. link_lead no longer turns the surviving LEAD into a patient when the lead
-- folded into it was a lead too: two leads joined are still one lead. (A lead linked to a patient is unchanged.)
do $mig$
declare
  v_def text := pg_get_functiondef('public.link_lead(uuid,uuid)'::regprocedure);
  v_old text := 'set lifecycle = case when lifecycle = ''lead'' then ''active'' else lifecycle end,';
  v_new text := 'set lifecycle = case when lifecycle = ''lead'' and l.lifecycle <> ''lead'' then ''active'' else lifecycle end,';
begin
  if position(v_new in v_def) > 0 then
    return;
  end if;
  if position(v_old in v_def) = 0 then
    raise exception 'link_lead has an unexpected shape';
  end if;
  execute replace(v_def, v_old, v_new);
end $mig$;
