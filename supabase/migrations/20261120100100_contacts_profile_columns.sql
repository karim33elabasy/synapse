-- Slice 009 / T015: profile columns on contacts. All nullable so older PCs keep syncing.
alter table public.contacts
  add column national_id          text,
  add column email                text,
  add column family_role          text,
  add column guardian_contact_id  uuid,
  add column guardian_name        text,
  add column guardian_phone_e164  text,
  add column guardian_relation    text,
  add column payer_id             uuid,
  add column payer_member_no      text,
  add column alert_kinds          text[],
  add column merged_into_id       uuid;

alter table public.contacts
  add constraint contacts_national_id_check
    check (national_id is null or national_id ~ '^[0-9A-Z]{4,20}$'),
  add constraint contacts_email_check
    check (email is null or (email ~ '^[^@\s]+@[^@\s]+$' and email = lower(email) and char_length(email) <= 254)),
  add constraint contacts_family_role_check
    check (family_role is null or family_role in
      ('mother','father','son','daughter','husband','wife','brother','sister','grandparent','grandchild','other')),
  add constraint contacts_guardian_relation_check
    check (guardian_relation is null or guardian_relation in
      ('mother','father','son','daughter','husband','wife','brother','sister','grandparent','grandchild','other','legal_guardian')),
  add constraint contacts_guardian_name_check
    check (guardian_name is null or char_length(guardian_name) <= 120),
  add constraint contacts_payer_member_no_check
    check (payer_member_no is null or char_length(payer_member_no) <= 40),
  add constraint contacts_guardian_not_self_check
    check (guardian_contact_id is null or guardian_contact_id <> id),
  add constraint contacts_merged_not_self_check
    check (merged_into_id is null or merged_into_id <> id),
  add constraint contacts_lifecycle_check
    check (lifecycle in ('active','inactive','archived','merged')),
  add constraint contacts_guardian_contact_fk
    foreign key (guardian_contact_id, org_id) references public.contacts (id, org_id),
  add constraint contacts_merged_into_fk
    foreign key (merged_into_id, org_id) references public.contacts (id, org_id);

create index contacts_national_id_idx on public.contacts (org_id, national_id)
  where national_id is not null and merged_into_id is null and deleted_at is null;
create index contacts_merged_into_idx on public.contacts (merged_into_id) where merged_into_id is not null;
create index contacts_guardian_idx on public.contacts (guardian_contact_id) where guardian_contact_id is not null;
