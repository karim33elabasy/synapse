-- specs/028: the steps of the Meta platform work that remove something. NOT applied by the agent (a DROP can wait
-- for a confirmation nobody answers); the owner applies it once. Everything works without it.
-- 1. appointments.source also allows messenger / instagram (until then an AI booking from those channels is stored
--    as 'website'; ai_agent_book switches by itself once this constraint is in place).
alter table public.appointments drop constraint if exists appointments_source_check;
alter table public.appointments add constraint appointments_source_check
  check (source in ('desk', 'phone', 'landing_page', 'whatsapp', 'website', 'messenger', 'instagram'));
-- 2. Housekeeping: knowledge chunks replaced by a newer version, and finished AI jobs older than 14 days.
delete from public.ai_kb_chunks where stale;
delete from public.ai_agent_jobs where state in ('done', 'dead') and created_at < now() - interval '14 days';
