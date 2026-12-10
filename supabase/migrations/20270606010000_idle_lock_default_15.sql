-- Owner decision: auto-lock is 15 minutes for everyone. New clinics start at 15 (the default keeps "country": "EG";
-- 20270600020000 once dropped it by replacing the whole value, so this one writes both keys), and every existing
-- clinic is moved to 15 as well. The per-PC choices live on each PC (never synced); the app resets the ones that
-- equal the old defaults (5, 10) so they follow the clinic again.
alter table public.organizations alter column settings set default '{"idle_lock_minutes": 15, "country": "EG"}'::jsonb;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"idle_lock_minutes": 15}'::jsonb;
