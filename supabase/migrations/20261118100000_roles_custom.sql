-- Custom roles (specs/007 data-model §1): `key` is null for a custom role, names are unique per clinic,
-- a role can be soft-deleted (only through delete_role_reassign) and remembers what it was copied from.

alter table public.roles add column if not exists deleted_at timestamptz;
alter table public.roles add column if not exists copied_from uuid;
alter table public.roles add column if not exists updated_by uuid references public.members (id);

alter table public.roles alter column key drop not null;
alter table public.roles drop constraint if exists roles_key_check;

-- Same name twice in one clinic: the later one gets " (2)", " (3)" ... before the unique index is built.
do $$
declare
  v_renamed int := 0;
  r record;
begin
  for r in
    select id, name, row_number() over (partition by org_id, lower(btrim(name)) order by created_at, id) as n
    from public.roles
    where deleted_at is null
  loop
    if r.n > 1 then
      update public.roles set name = left(btrim(r.name), 35) || ' (' || r.n || ')' where id = r.id;
      v_renamed := v_renamed + 1;
    end if;
  end loop;
  raise notice 'roles renamed for duplicate names: %', v_renamed;
end $$;

update public.roles set name = btrim(name) where name <> btrim(name);

alter table public.roles add constraint roles_key_check
  check (key is null or key in ('owner', 'receptionist', 'accountant', 'branch_manager'));
alter table public.roles add constraint roles_name_length_check
  check (char_length(btrim(name)) between 1 and 40);
alter table public.roles add constraint roles_system_key_check
  check (is_system = (key is not null));
alter table public.roles add constraint roles_copied_from_fk
  foreign key (copied_from) references public.roles (id);

create unique index roles_org_name_key on public.roles (org_id, lower(btrim(name)))
  where deleted_at is null;
