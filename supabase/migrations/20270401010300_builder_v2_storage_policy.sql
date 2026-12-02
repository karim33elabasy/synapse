-- Spec 025: the clinic storage limit (100 MB by default, `org_storage_usage`) on the Supabase Storage buckets
-- `clinic-files` (bill photos, attachments) and `clinic-brand` (logo) until they move to R2. A RESTRICTIVE insert
-- policy (added, nothing replaced): an upload into a clinic's folder is refused once the clinic has reached its
-- limit. The policy cannot see the new file's size (Storage writes it after the row), so the last upload may pass
-- the limit by at most one file (bucket limits: 2 MB / 512 KB). Non-destructive.
do $p$
begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects'
                  and policyname = 'clinic_storage_quota') then
    create policy clinic_storage_quota on storage.objects as restrictive for insert to authenticated
      with check (bucket_id not in ('clinic-files', 'clinic-brand') or public.org_storage_ok((storage.foldername(name))[1]));
  end if;
end
$p$;
