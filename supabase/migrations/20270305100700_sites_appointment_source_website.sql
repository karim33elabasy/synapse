-- Spec 024 (decision 2): a booking that comes from the clinic's website carries source `website`.
-- Holds DROP CONSTRAINT (a CHECK cannot be widened in place); applied by the main session.
alter table public.appointments drop constraint if exists appointments_source_check;
alter table public.appointments add constraint appointments_source_check
  check (source = any (array['desk', 'phone', 'landing_page', 'whatsapp', 'website']));
