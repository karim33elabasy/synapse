-- Review C item 18 (P1): bill photos are money evidence. Only members who work with expenses (and the
-- owner, who holds every permission) may read them: `expenses.record`, `expenses.manage` or
-- `cash.oversee`. Before, any member of the clinic (a doctor, a room assistant) could fetch any bill
-- photo by its predictable path `<org>/expenses/<expense id>.jpg`.
--
-- * storage `clinic-files`: reading or adding a file under `<org>/expenses/` needs one of those
--   permissions; other folders keep the clinic check.
-- * `expenses` over the API: the same permissions (the PCs receive rows through PowerSync, which is not
--   affected by these policies).
-- Policies are changed in place (ALTER POLICY), so nothing is dropped. Safe to run again.

alter policy clinic_files_select on storage.objects
  using (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') <> 'expenses'
      or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
      or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')
      or public.has_permission(((storage.foldername(name))[1])::uuid, 'cash.oversee')
    )
  );

alter policy clinic_files_insert on storage.objects
  with check (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') <> 'expenses'
      or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
      or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')
    )
  );

alter policy expenses_select on public.expenses
  using (
    org_id in (select public.my_org_ids())
    and (
      public.has_permission(org_id, 'expenses.record')
      or public.has_permission(org_id, 'expenses.manage')
      or public.has_permission(org_id, 'cash.oversee')
    )
  );
