-- Spec 030: the guardian link keeps its own relation words (contacts_guardian_relation_check); the visitor's words
-- (child / spouse / parent / other) stay on the timeline line and on the Desk line.
do $patch$
declare
  v_def text := pg_get_functiondef('public._site_touch(uuid,jsonb,boolean,text,text)'::regprocedure);
begin
  if v_def like '%v_rel_col%' then return; end if;
  if strpos(v_def, 'guardian_relation = coalesce(n.guardian_relation, v_rel)') = 0 then
    raise exception 'site touch relation patch: anchor not found';
  end if;
  v_def := replace(v_def, 'guardian_relation = coalesce(n.guardian_relation, v_rel)',
                   'guardian_relation = coalesce(n.guardian_relation, v_rel_col)');
  v_def := replace(v_def, E'  v_rel text := case', E'  v_rel_col text;\n  v_rel text := case');
  v_def := replace(v_def, E'  select c.full_name into v_owner_name from public.contacts c where c.id = v_owner;',
                   E'  v_rel_col := case v_rel when ''child'' then ''legal_guardian'' when null then null else ''other'' end;\n  select c.full_name into v_owner_name from public.contacts c where c.id = v_owner;');
  execute v_def;
end
$patch$;
