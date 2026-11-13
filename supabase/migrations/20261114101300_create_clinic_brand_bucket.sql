-- The clinic's logo for receipts (specs/005 data-model §1): a private bucket, one folder per clinic
-- (`<org_id>/logo.png|jpg`), at most 512 KB, png or jpeg. Members of the clinic read it; the owner
-- (settings.clinic) writes it.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('clinic-brand', 'clinic-brand', false, 524288, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;

create policy clinic_brand_read on storage.objects
  for select to authenticated
  using (bucket_id = 'clinic-brand'
         and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o));

create policy clinic_brand_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'clinic-brand'
              and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
              and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'));

create policy clinic_brand_update on storage.objects
  for update to authenticated
  using (bucket_id = 'clinic-brand'
         and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
         and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'))
  with check (bucket_id = 'clinic-brand'
              and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
              and public.has_permission(((storage.foldername(name))[1])::uuid, 'settings.clinic'));
