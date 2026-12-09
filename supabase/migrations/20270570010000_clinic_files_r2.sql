-- Clinic files on Cloudflare R2 (owner rule: all clinic storage on R2, one quota per clinic, 100 MB by default).
-- Bill photos, vendor bill photos, patient files and the clinic logo go up through the Worker `synapse-sites`
-- (`https://app.bondxtech.com/_files/...`), which forwards the member's own JWT to these functions: PostgREST verifies
-- the token and every check below runs AS the caller (auth.uid()); the clinic is read from the key and checked against
-- the caller's memberships, never taken from the client on trust. The Worker stores the bytes in R2 under
-- `clinic/<key>` only after `clinic_file_begin` accepted them (permission, per-member rate, clinic quota, counted at
-- once under a per-clinic lock so two uploads cannot both pass the last free megabyte).
--
-- Keys keep the app's existing logical paths (no rewrite of rows that name a file):
--   <org>/expenses/<uuid>.<jpg|png|pdf>        bill photo of an expense
--   <org>/expenses/vb-<uuid>.<jpg|png|pdf>     vendor bill photo
--   <org>/patients/<contact>/<uuid>.<jpg|png|pdf>  patient file
--   <org>/logo.<png|jpg>                       clinic logo (replaced in place)
-- Additive only: new table, new functions, `create or replace` of `_org_storage_used`. No DROP / DELETE.

create table if not exists public.clinic_objects (
  key        text primary key check (char_length(key) between 40 and 300),
  org_id     uuid not null references public.organizations (id),
  area       text not null check (area in ('expenses', 'vendor_bills', 'patients', 'logo')),
  bytes      bigint not null check (bytes between 1 and 10485760),
  mime       text not null check (mime in ('image/jpeg', 'image/png', 'image/webp', 'application/pdf')),
  created_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index if not exists clinic_objects_org_idx on public.clinic_objects (org_id) where deleted_at is null;
create index if not exists clinic_objects_rate_idx on public.clinic_objects (created_by, updated_at);
alter table public.clinic_objects enable row level security;
revoke all on public.clinic_objects from anon, authenticated;

-- The clinic and area of a key, or nulls when the key is not one of the shapes above.
create or replace function public._clinic_file_parse(p_key text, out org_id uuid, out area text)
language plpgsql
immutable
set search_path = ''
as $$
declare
  u constant text := '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}';
begin
  if p_key is null or char_length(p_key) > 300 then
    return;
  end if;
  if p_key ~ ('^' || u || '/expenses/vb-' || u || '\.(jpg|png|pdf)$') then
    area := 'vendor_bills';
  elsif p_key ~ ('^' || u || '/expenses/' || u || '\.(jpg|png|pdf)$') then
    area := 'expenses';
  elsif p_key ~ ('^' || u || '/patients/' || u || '/' || u || '\.(jpg|png|pdf)$') then
    area := 'patients';
  elsif p_key ~ ('^' || u || '/logo\.(png|jpg)$') then
    area := 'logo';
  else
    return;
  end if;
  org_id := split_part(p_key, '/', 1)::uuid;
end;
$$;

-- Whether the caller may read (p_write false) or write a file of [p_area] in [p_org].
--   patients      read patients.view + (edit, visits.record or patients.files)   write patients.edit or visits.record
--   expenses      read expenses.record/manage, cash.oversee      write expenses.record/manage
--   vendor_bills  read the vendor bills' readers (+ cash.manage, reports.view)  write expenses.record/manage
--   logo          read any member                  write settings.clinic
create or replace function public._clinic_file_may(p_org uuid, p_area text, p_write boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null
     and p_org in (select t.x from public.my_org_ids() as t(x))
     and case
       -- Owner decision: patient files are not shown to roles that only view patients (the accountant); a role or
       -- person may be given `patients.files` to see them anyway.
       when p_area = 'patients' and not p_write then public.has_permission(p_org, 'patients.view')
         and (public.has_permission(p_org, 'patients.edit') or public.has_permission(p_org, 'visits.record')
              or public.has_permission(p_org, 'patients.files'))
       when p_area = 'patients' then public.has_permission(p_org, 'patients.edit') or public.has_permission(p_org, 'visits.record')
       when p_area in ('expenses', 'vendor_bills') and p_write then
         public.has_permission(p_org, 'expenses.record') or public.has_permission(p_org, 'expenses.manage')
       when p_area = 'expenses' then public.has_permission(p_org, 'expenses.record')
         or public.has_permission(p_org, 'expenses.manage') or public.has_permission(p_org, 'cash.oversee')
       when p_area = 'vendor_bills' then public.has_permission(p_org, 'expenses.record')
         or public.has_permission(p_org, 'expenses.manage') or public.has_permission(p_org, 'cash.oversee')
         or public.has_permission(p_org, 'cash.manage') or public.has_permission(p_org, 'reports.view')
       when p_area = 'logo' and p_write then public.has_permission(p_org, 'settings.clinic')
       when p_area = 'logo' then true
       else false
     end
$$;

-- Bytes used per clinic: site media, R2 clinic files by area, and what is still in the legacy Storage buckets
-- (objects already copied to R2 are not counted twice). Keys kept for the Settings screen: site_media,
-- bill_photos (expenses + vendor bills), brand (logo), other; new: patient_files.
create or replace function public._org_storage_used(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with media as (
    select coalesce(sum(i.bytes + i.variant_bytes), 0)::bigint as b
      from public.site_images i where i.org_id = p_org and i.deleted_at is null
  ), r2 as (
    select c.area, c.bytes as b from public.clinic_objects c where c.org_id = p_org and c.deleted_at is null
  ), objs as (
    select o.bucket_id, (storage.foldername(o.name))[2] as folder, coalesce((o.metadata ->> 'size')::bigint, 0) as b
      from storage.objects o
     where o.bucket_id in ('clinic-files', 'clinic-brand') and (storage.foldername(o.name))[1] = p_org::text
       and not exists (select 1 from public.clinic_objects c where c.key = o.name)
  )
  select jsonb_build_object(
    'site_media', (select b from media),
    'bill_photos', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-files' and folder = 'expenses')
                   + (select coalesce(sum(b), 0) from r2 where area in ('expenses', 'vendor_bills')),
    'patient_files', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-files' and folder = 'patients')
                     + (select coalesce(sum(b), 0) from r2 where area = 'patients'),
    'brand', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-brand')
             + (select coalesce(sum(b), 0) from r2 where area = 'logo'),
    'other', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-files'
                                                     and folder is distinct from 'expenses' and folder is distinct from 'patients'),
    'total', (select b from media) + (select coalesce(sum(b), 0) from objs) + (select coalesce(sum(b), 0) from r2))
$$;

-- Upload, step 1 (the Worker, as the caller, before it writes to R2). Returns {area, org, exists}: `exists` true means
-- the same file is already stored (a retry whose answer was lost) and nothing is written. Refusals (P0001):
-- bad_key, not_allowed, invalid_value, rate_limited (more than 30 uploads a minute by one person), quota.
create or replace function public.clinic_file_begin(p_key text, p_bytes bigint, p_mime text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  k record;
  v_uid uuid := (select auth.uid());
  v_old public.clinic_objects;
  v_used bigint;
  v_max bigint;
begin
  select x.org_id, x.area into k from public._clinic_file_parse(p_key) x;
  if k.org_id is null then
    raise exception 'bad_key' using errcode = 'P0001';
  end if;
  if not public._clinic_file_may(k.org_id, k.area, true) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_max := case when k.area = 'logo' then 1048576 else 5242880 end;
  if p_bytes is null or p_bytes < 1 or p_bytes > v_max
     or p_mime is null or p_mime not in ('image/jpeg', 'image/png', 'image/webp', 'application/pdf')
     or (k.area = 'logo' and p_mime = 'application/pdf') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(k.org_id, now());
  -- One clinic at a time: the count and the new row are one step.
  perform pg_advisory_xact_lock(hashtextextended('clinic_objects:' || k.org_id::text, 0));
  select * into v_old from public.clinic_objects c where c.key = p_key for update;
  if v_old.key is not null and v_old.deleted_at is null and k.area <> 'logo' then
    return jsonb_build_object('area', k.area, 'org', k.org_id, 'exists', true);
  end if;
  if (select count(*) from public.clinic_objects c
       where c.created_by = v_uid and c.updated_at > now() - interval '1 minute') >= 30 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  v_used := (public._org_storage_used(k.org_id) ->> 'total')::bigint
            - case when v_old.key is not null and v_old.deleted_at is null then v_old.bytes else 0 end;
  if v_used + p_bytes > public._org_storage_limit(k.org_id) then
    raise exception 'quota' using errcode = 'P0001';
  end if;
  insert into public.clinic_objects as c (key, org_id, area, bytes, mime, created_by)
  values (p_key, k.org_id, k.area, p_bytes, p_mime, v_uid)
  on conflict (key) do update
     set bytes = excluded.bytes, mime = excluded.mime, created_by = excluded.created_by, updated_at = now(),
         deleted_at = null;
  return jsonb_build_object('area', k.area, 'org', k.org_id, 'exists', false);
end;
$$;

-- Read check (download or a signed link): {mime, bytes}. Refusals: bad_key, not_allowed, not_found.
create or replace function public.clinic_file_open(p_key text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  k record;
  v public.clinic_objects;
begin
  select x.org_id, x.area into k from public._clinic_file_parse(p_key) x;
  if k.org_id is null then
    raise exception 'bad_key' using errcode = 'P0001';
  end if;
  if not public._clinic_file_may(k.org_id, k.area, false) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into v from public.clinic_objects c where c.key = p_key and c.deleted_at is null;
  if v.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('mime', v.mime, 'bytes', v.bytes, 'area', k.area);
end;
$$;

-- Removal (frees the quota at once; the Worker then removes the R2 object). Also undoes a `begin` whose R2 write
-- failed. Refusals: bad_key, not_allowed. A missing file is not an error (idempotent).
create or replace function public.clinic_file_remove(p_key text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  k record;
  v_n int;
begin
  select x.org_id, x.area into k from public._clinic_file_parse(p_key) x;
  if k.org_id is null then
    raise exception 'bad_key' using errcode = 'P0001';
  end if;
  if not public._clinic_file_may(k.org_id, k.area, true) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.clinic_objects c set deleted_at = now(), updated_at = now()
   where c.key = p_key and c.deleted_at is null;
  get diagnostics v_n = row_count;
  return jsonb_build_object('removed', v_n > 0, 'area', k.area);
end;
$$;

revoke all on function public._clinic_file_parse(text) from public, anon, authenticated;
revoke all on function public._clinic_file_may(uuid, text, boolean) from public, anon, authenticated;
revoke all on function public.clinic_file_begin(text, bigint, text) from public, anon;
revoke all on function public.clinic_file_open(text) from public, anon;
revoke all on function public.clinic_file_remove(text) from public, anon;
grant execute on function public.clinic_file_begin(text, bigint, text) to authenticated;
grant execute on function public.clinic_file_open(text) to authenticated;
grant execute on function public.clinic_file_remove(text) to authenticated;
