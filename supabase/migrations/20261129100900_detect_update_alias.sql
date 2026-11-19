-- Fix for 20261129100400_covered_for: the first branch of the union in
-- _appointments_detect_update had an unnamed coalesce() column, so the loop record had no
-- `doctor_id` field and every appointment update failed with 42703 ('record "k" has no field
-- "doctor_id"'). Name the column.
create or replace function public._appointments_detect_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  k record;
begin
  for k in
    select org_id, coalesce(covered_for_doctor_id, doctor_id) as doctor_id, branch_id, date from n
    union
    select org_id, coalesce(covered_for_doctor_id, doctor_id), branch_id, date from o
    union
    select org_id, doctor_id, branch_id, date from n
    union
    select org_id, doctor_id, branch_id, date from o
  loop
    if k.date >= current_date - 1 then
      perform public.detect_booking_conflicts(k.org_id, k.doctor_id, k.branch_id, k.date);
    end if;
  end loop;
  return null;
end;
$function$;
