-- Clinic files moved to Cloudflare R2 (20270570010000; owner rule): the Supabase Storage buckets `clinic-files` and
-- `clinic-brand` become read-only for members. Reads stay as they were, so a file saved before the move still opens
-- (the app copies it to R2 the first time it is opened). Policies are altered in place, nothing is dropped; the
-- buckets can be emptied later (one QA bill photo, 147 KB, at the time of the move).
alter policy clinic_files_insert on storage.objects with check (false);
alter policy clinic_brand_write on storage.objects with check (false);
alter policy clinic_brand_update on storage.objects using (false) with check (false);
