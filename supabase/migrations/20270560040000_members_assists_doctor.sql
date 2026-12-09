-- specs/031 W-06: an assistant (room-only role) cannot be the member linked to a doctor (members_org_doctor_uniq: one
-- member per doctor), so their Room page was always "not linked". New nullable members.assists_doctor_id: SEVERAL
-- assistants may assist the same doctor; NULL = assists nobody in particular. Set from Settings > Team by who holds
-- staff.manage, through staff_set_assists_doctor (called by the staff-admin function with the service role).
alter table public.members add column if not exists assists_doctor_id uuid;

do $mig$
begin
  if not exists (select 1 from pg_constraint where conname = 'members_assists_doctor_fk') then
    alter table public.members
      add constraint members_assists_doctor_fk
      foreign key (assists_doctor_id, org_id) references public.doctors (id, org_id);
  end if;
end;
$mig$;

create index if not exists members_assists_doctor_idx on public.members (assists_doctor_id, org_id)
  where assists_doctor_id is not null;

create or replace function public.staff_set_assists_doctor(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_doctor_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old uuid;
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());
  select m.assists_doctor_id into v_old from public.members m where m.id = p_member_id and m.org_id = p_org_id;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
  if p_doctor_id is not null and not exists (
    select 1 from public.doctors d where d.id = p_doctor_id and d.org_id = p_org_id
  ) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if v_old is distinct from p_doctor_id then
    update public.members
       set assists_doctor_id = p_doctor_id, updated_at = now()
     where id = p_member_id and org_id = p_org_id;
    perform public._audit_safe(p_org_id, p_caller_member_id, 'members', p_member_id, 'assistant_set',
                               jsonb_build_object('from', v_old, 'to', p_doctor_id));
  end if;
end;
$$;

revoke all on function public.staff_set_assists_doctor(uuid, uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.staff_set_assists_doctor(uuid, uuid, uuid, uuid) to service_role;
