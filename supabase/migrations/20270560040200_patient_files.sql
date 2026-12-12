-- specs/031 W-12: PATIENT FILES (X-rays, before/after photos, consent forms, lab slips, referral letters).
-- Metadata is a synced table (offline first, written through merge_row; the same people who may edit a patient or
-- record a visit may add or remove a file). The file itself is in the private storage bucket `clinic-files` under
-- `<org>/patients/<contact>/<file id>.<ext>` (where bill photos live today), uploaded by the app's upload queue, and
-- counted by the clinic's storage limit (org_storage_usage). Removing a file is a soft delete (the object stays).
-- Additive only (no DROP of any kind): policies are altered in place, the bucket row is updated.

create table if not exists public.patient_files (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  contact_id         uuid not null,
  kind               text not null default 'other'
                       check (kind in ('xray', 'photo', 'consent', 'lab', 'referral', 'other')),
  title              text not null check (char_length(btrim(title)) between 1 and 120),
  taken_at           date,
  teeth              text check (teeth is null or char_length(teeth) <= 60),
  visit_id           uuid,
  plan_id            uuid,
  phase              text check (phase is null or phase in ('before', 'after')),
  pair_of            uuid,
  size_bytes         bigint not null check (size_bytes between 1 and 5242880),
  mime               text not null check (mime in ('image/jpeg', 'image/png', 'application/pdf')),
  storage_key        text not null check (char_length(storage_key) between 40 and 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint patient_files_id_org_key unique (id, org_id),
  constraint patient_files_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint patient_files_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint patient_files_visit_fk foreign key (visit_id, org_id) references public.visits (id, org_id),
  constraint patient_files_plan_fk foreign key (plan_id, org_id) references public.treatment_plans (id, org_id),
  constraint patient_files_pair_fk foreign key (pair_of, org_id) references public.patient_files (id, org_id)
);

create index if not exists patient_files_contact_idx on public.patient_files (contact_id, org_id)
  where deleted_at is null;
create index if not exists patient_files_branch_fk_idx on public.patient_files (branch_id, org_id);
create index if not exists patient_files_visit_fk_idx on public.patient_files (visit_id, org_id);
create index if not exists patient_files_plan_fk_idx on public.patient_files (plan_id, org_id);
create index if not exists patient_files_pair_fk_idx on public.patient_files (pair_of, org_id);
create index if not exists patient_files_created_by_idx on public.patient_files (created_by);
create index if not exists patient_files_updated_by_idx on public.patient_files (updated_by);
create index if not exists patient_files_device_idx on public.patient_files (device_id);

create or replace trigger patient_files_stamp before insert or update on public.patient_files
  for each row execute function public.stamp_server_received_at();

-- What a file may never change after it is saved (the object in storage is tied to these), and where it lives.
create or replace function public._patient_file_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.storage_key not like new.org_id::text || '/patients/' || new.contact_id::text || '/%' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  elsif new.storage_key is distinct from old.storage_key or new.contact_id is distinct from old.contact_id
        or new.mime is distinct from old.mime or new.size_bytes is distinct from old.size_bytes then
    raise exception 'immutable_field' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function public._patient_file_guard() from public, anon, authenticated;

create or replace trigger patient_files_guard before insert or update on public.patient_files
  for each row execute function public._patient_file_guard();

-- Added and removed files are written to the audit log (skipped until the action names are in the check, see
-- 20270560040100_patient_audit_actions_destructive.sql).
create or replace function public._patient_file_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public._audit_safe(new.org_id, coalesce(new.updated_by, new.created_by), 'patient_files', new.id,
                               'patient_file_added', jsonb_build_object('kind', new.kind, 'contact_id', new.contact_id));
  elsif new.deleted_at is not null and old.deleted_at is null then
    perform public._audit_safe(new.org_id, coalesce(new.updated_by, new.created_by), 'patient_files', new.id,
                               'patient_file_deleted', jsonb_build_object('kind', new.kind, 'contact_id', new.contact_id));
  end if;
  return null;
end;
$$;
revoke all on function public._patient_file_audit() from public, anon, authenticated;

create or replace trigger patient_files_audit after insert or update of deleted_at on public.patient_files
  for each row execute function public._patient_file_audit();

alter table public.patient_files enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'patient_files'
                 and policyname = 'patient_files_select') then
    create policy patient_files_select on public.patient_files
      for select to authenticated
      using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'patients.view'));
  end if;
end $$;

-- merge_row learns the table: columns, and who may write it (patients.edit or visits.record).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$,
          $a$    when 'patient_files' then array['branch_id', 'contact_id', 'kind', 'title', 'taken_at', 'teeth', 'visit_id',
      'plan_id', 'phase', 'pair_of', 'size_bytes', 'mime', 'storage_key', 'deleted_at', 'updated_at', 'device_id']
    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$],
    array[$a$    when p_table = 'contacts' then 'patients.edit'$a$,
          $a$    when p_table = 'patient_files' then 'patients.edit'
    when p_table = 'contacts' then 'patients.edit'$a$],
    array[$a$  elsif v_perm = 'call_list'
        and (public.has_permission(v_org, 'appointments.manage') or public.has_permission(v_org, 'queue.manage')) then
    null;$a$,
          $a$  elsif p_table = 'patient_files' and (public.has_permission(v_org, 'patients.edit')
        or public.has_permission(v_org, 'visits.record')) then
    null;
  elsif v_perm = 'call_list'
        and (public.has_permission(v_org, 'appointments.manage') or public.has_permission(v_org, 'queue.manage')) then
    null;$a$]
  ];
  i int;
begin
  if v_def like '%patient_files%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'powersync' and tablename = 'patient_files') then
    alter publication powersync add table public.patient_files;
  end if;
end $$;

-- Storage: PDFs too, up to 5 MB (X-rays and scans are larger than a bill). Patient folders follow the table's rule:
-- read needs patients.view, add needs patients.edit or visits.record (expense folders keep theirs).
update storage.buckets
   set file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'application/pdf']
 where id = 'clinic-files';

alter policy clinic_files_select on storage.objects
  using (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') not in ('expenses', 'patients')
      or (coalesce((storage.foldername(name))[2], '') = 'expenses' and (
            public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'cash.oversee')))
      or (coalesce((storage.foldername(name))[2], '') = 'patients'
          and public.has_permission(((storage.foldername(name))[1])::uuid, 'patients.view'))
    )
  );

alter policy clinic_files_insert on storage.objects
  with check (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') not in ('expenses', 'patients')
      or (coalesce((storage.foldername(name))[2], '') = 'expenses' and (
            public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')))
      or (coalesce((storage.foldername(name))[2], '') = 'patients' and (
            public.has_permission(((storage.foldername(name))[1])::uuid, 'patients.edit')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'visits.record')))
    )
  );
