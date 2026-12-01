-- Spec 024: a landing-page template's first page is the site root (`slug = ''`, `kind = 'landing'`, WP2's
-- landing_offer). The old check allowed `''` only for `home`. Holds DROP CONSTRAINT: applied by the main session.
-- supabase/tests/024_sites.test.sql applies it inside its rolled-back run when the database does not have it yet.
alter table public.site_pages drop constraint if exists site_pages_check;
alter table public.site_pages add constraint site_pages_check
  check ((kind <> 'home' or slug = '') and (slug <> '' or kind in ('home', 'landing')));
