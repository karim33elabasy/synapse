-- QA round F27: new clinics start with a 10-minute auto-lock (was 5). Existing clinics keep what they chose;
-- each PC can set its own time on top (device setting, never synced).
alter table public.organizations alter column settings set default '{"idle_lock_minutes": 10}'::jsonb;
