-- The interface language belongs to the person's ACCOUNT, not to a PC: it follows them to every
-- device they sign in on (a new PC included) and on a member switch on a shared PC.
--
-- members.locale (present since the first schema, never used) holds the choice:
--   null          never chosen: Egyptian Arabic in the forms of the member's gender
--   'ar-EG'       Egyptian Arabic, female forms
--   'ar-EG-male'  Egyptian Arabic, male forms
--   'ar-SA', 'ar', 'en'
-- A member sets their OWN language (all their clinics' member rows: one account, one language).

update public.members
   set locale = null
 where locale is not null and locale not in ('ar-EG', 'ar-EG-male', 'ar-SA', 'ar', 'en');

alter table public.members drop constraint if exists members_locale_check;
alter table public.members add constraint members_locale_check
  check (locale is null or locale in ('ar-EG', 'ar-EG-male', 'ar-SA', 'ar', 'en'));

create or replace function public.set_my_language(p_language text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_found boolean := false;
begin
  if p_language is not null and p_language not in ('ar-EG', 'ar-EG-male', 'ar-SA', 'ar', 'en') then
    raise exception 'invalid_language' using errcode = 'P0001';
  end if;

  select true into v_found
    from public.members m
   where m.user_id = (select auth.uid()) and m.is_active
   limit 1;
  if not coalesce(v_found, false) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  update public.members m
     set locale = p_language, updated_at = now()
   where m.user_id = (select auth.uid())
     and m.locale is distinct from p_language;
end;
$$;

revoke all on function public.set_my_language(text) from public, anon;
grant execute on function public.set_my_language(text) to authenticated;
