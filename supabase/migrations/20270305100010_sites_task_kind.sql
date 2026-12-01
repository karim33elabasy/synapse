-- Spec 024, T005 (part held back): flow_tasks accepts the kind `web_request` and the outcome `declined` (FR-024).
-- Holds DROP CONSTRAINT (a CHECK cannot be widened in place), so it is applied by the main session, not the agent.
-- Nothing else changes; existing rows all pass the wider checks. supabase/tests/024_sites.test.sql applies the same
-- change inside its rolled-back run when the database does not have it yet.
alter table public.flow_tasks drop constraint if exists flow_tasks_kind_check;
alter table public.flow_tasks add constraint flow_tasks_kind_check check (kind in ('call', 'web_request'));
alter table public.flow_tasks drop constraint if exists flow_tasks_outcome_check;
alter table public.flow_tasks add constraint flow_tasks_outcome_check
  check (outcome is null or outcome in ('booked', 'reached', 'no_answer', 'not_interested', 'wrong_number', 'declined'));
