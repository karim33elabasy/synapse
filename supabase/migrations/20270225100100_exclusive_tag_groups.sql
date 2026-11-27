-- Phase 3 (review A item 14): tags that share `tags.exclusive_group` never sit on one person together, also when two
-- offline PCs add opposite tags. The PC already replaces the other tag when it adds one (the toast says which); this is
-- the server's copy of the rule, so every PC converges: the row added last wins, the other active row of the same group
-- is ended through `_untag` (history row 'removed', by the system).
--
-- NOT APPLIED by the Phase 3 session: `_untag` removes contact_tags rows (the table keeps only active tags by design;
-- tag_history keeps the fact). Apply it in the main session after review.

create or replace function public._tags_exclusive_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group text;
  v_other uuid;
begin
  select t.exclusive_group into v_group from public.tags t where t.id = new.tag_id;
  if v_group is null then
    return null;
  end if;
  for v_other in
    select ct.tag_id
      from public.contact_tags ct
      join public.tags t on t.id = ct.tag_id
     where ct.org_id = new.org_id and ct.contact_id = new.contact_id
       and ct.tag_id <> new.tag_id and t.exclusive_group = v_group
       and ct.added_at <= new.added_at
  loop
    perform public._untag(new.org_id, new.contact_id, v_other, 'removed', 'system', 'exclusive_group');
  end loop;
  return null;
end;
$$;
revoke all on function public._tags_exclusive_group() from public, anon, authenticated;

create or replace trigger contact_tags_exclusive_group after insert on public.contact_tags
  for each row execute function public._tags_exclusive_group();
