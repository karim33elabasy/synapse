-- Patients (contacts) and their history (events), synced between PCs (specs/002 data-model.md).
-- contacts is written only through merge_contact (next migration): no insert/update/delete
-- policy. events is insert-only and written by the author through PostgREST.

-- The same normalisation as lib/core/utils/search_normalizer.dart: digits to Western, lower
-- case, Arabic diacritics and tatweel removed, letter variants folded, spaces squeezed. The
-- server rebuilds search_text from the merged row, so two PCs editing different details never
-- leave a stale search column.
create or replace function public.search_normalize(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(
    translate(
      lower(regexp_replace(
        translate(coalesce(p_text, ''), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'),
        '[ً-ٰـ]', '', 'g')),
      'أإآٱةىؤئ', 'ااااهيوي'),
    '\s+', ' ', 'g'))
$$;

create or replace function public.contact_search_text(
  p_full_name text, p_code text, p_phone1 text, p_phone2 text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_parts text[] := array[public.search_normalize(p_full_name)];
  v_phone text;
  v_digits text;
begin
  foreach v_phone in array array[p_phone1, p_phone2] loop
    if v_phone is null or v_phone = '' then
      continue;
    end if;
    v_digits := regexp_replace(v_phone, '\D', '', 'g');
    v_parts := v_parts || v_digits;
    if left(v_digits, 2) = '20' and char_length(v_digits) > 10 then
      v_parts := v_parts || ('0' || substr(v_digits, 3));
    end if;
  end loop;
  v_parts := v_parts || lower(coalesce(p_code, ''));
  return array_to_string(v_parts, ' ');
end;
$$;

create table public.contacts (
  id                     uuid primary key,
  org_id                 uuid not null references public.organizations (id),
  code                   text not null,
  full_name              text not null check (char_length(full_name) between 2 and 120),
  phone_e164             text not null,
  phone2                 text,
  gender                 text check (gender in ('male', 'female')),
  birth_date             date,
  birth_date_is_estimate boolean not null default false,
  area                   text,
  notes                  text,
  family_id              uuid,
  source                 text not null default 'walk_in',
  lifecycle              text not null default 'active',
  first_branch_id        uuid,
  search_text            text not null default '',
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  created_by             uuid references public.members (id),
  updated_by             uuid references public.members (id),
  device_id              uuid references public.devices (id),
  deleted_at             timestamptz,
  server_received_at     timestamptz not null default now(),
  -- Effective time of the last accepted value of each column; server only, never synced.
  field_times            jsonb not null default '{}'::jsonb,
  constraint contacts_org_code_key unique (org_id, code),
  constraint contacts_first_branch_fk foreign key (first_branch_id, org_id)
    references public.branches (id, org_id)
);

create index contacts_org_idx on public.contacts (org_id);
create index contacts_phone_idx on public.contacts (org_id, phone_e164);
create index contacts_family_idx on public.contacts (family_id) where family_id is not null;

create trigger contacts_stamp before insert or update on public.contacts
  for each row execute function public.stamp_server_received_at();

alter table public.contacts enable row level security;

create policy contacts_select on public.contacts
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create table public.events (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null references public.contacts (id),
  event_type_key     text not null,
  occurred_at        timestamptz not null,
  branch_id          uuid,
  actor_member_id    uuid references public.members (id),
  data               jsonb not null default '{}'::jsonb,
  source             text not null default 'manual',
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now()
);

create index events_org_idx on public.events (org_id);
create index events_contact_idx on public.events (contact_id, occurred_at);

create trigger events_stamp before insert or update on public.events
  for each row execute function public.stamp_server_received_at();

create trigger events_insert_only before update or delete on public.events
  for each row execute function public.forbid_change();

alter table public.events enable row level security;

create policy events_select on public.events
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- The author writes their own events: the row names the caller as its author and actor.
create policy events_insert on public.events
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
    and actor_member_id = updated_by
    -- the patient must belong to the same clinic (the lookup runs under row security)
    and exists (select 1 from public.contacts c where c.id = contact_id and c.org_id = events.org_id)
  );
