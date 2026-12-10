-- 20270600020000 (new clinics lock after 10 minutes) rewrote the whole column default and dropped the country that
-- 20261112111200 had put there: a clinic created since then had no settings.country, so the phone field's default
-- country, the country sent with Meta events and the regional defaults fell back to nothing. The default now carries
-- both again, and clinics created in between get the country back (only when the key is missing; nothing is overwritten).
alter table public.organizations alter column settings set default '{"idle_lock_minutes": 10, "country": "EG"}'::jsonb;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country": "EG"}'::jsonb
 where coalesce(settings ->> 'country', '') = '';
