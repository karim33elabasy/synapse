-- Clinic files (specs/014, X3): bill photos now, every attachment later (slice 018). A private
-- bucket, one folder per clinic (`<org>/expenses/<id>.jpg`). Members of the clinic read and add;
-- nothing is replaced or deleted from the app (money evidence).

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('clinic-files', 'clinic-files', false, 2097152, array['image/jpeg', 'image/png'])
on conflict (id) do update
  set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists clinic_files_select on storage.objects;
create policy clinic_files_select on storage.objects
  for select to authenticated
  using (bucket_id = 'clinic-files'
         and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o));

drop policy if exists clinic_files_insert on storage.objects;
create policy clinic_files_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'clinic-files'
              and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o));
