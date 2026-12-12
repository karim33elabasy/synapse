-- QA2 F66 DATA FIX (test data only): the QA clinic's landing page "dental-offer" was set aside by re-applying its
-- design (2026-12-10 21:53). Bring it back, only if that exact page is still set aside and its address is free.
update public.site_pages p
   set deleted_at = null, rev = p.rev + 1
 where p.id = '6f9e666a-5ba6-4d0d-8d07-b36b4fdc35d3'
   and p.slug = 'dental-offer' and p.kind = 'landing' and p.deleted_at is not null and p.archived_at is null
   and not exists (select 1 from public.site_pages q
                    where q.site_id = p.site_id and q.slug = p.slug and q.deleted_at is null);
