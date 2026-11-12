-- The clinic's country and optional week start (specs/003 research R4). The country sets the
-- default week and the default currency; week_start overrides the week when a clinic needs it.

alter table public.organizations
  alter column settings set default '{"idle_lock_minutes": 5, "country": "EG"}'::jsonb;

update public.organizations
set settings = settings || '{"country": "EG"}'::jsonb
where not (settings ? 'country');

alter table public.organizations
  add constraint organizations_week_start_check
  check (not (settings ? 'week_start') or (settings ->> 'week_start')::int between 1 and 7);
