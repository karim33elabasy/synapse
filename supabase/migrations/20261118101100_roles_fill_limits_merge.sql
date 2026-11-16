-- Slice 007 fix: create_clinic seeds the receptionist with only {"max_discount_pct":10}, so the old
-- "fill when empty" trigger left edit_days_back, branch_ids and can_approve_up_to_pct missing in new
-- clinics. Fill every missing key from the template; keys given on insert win.
create or replace function public.roles_fill_limits()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.limits := public.role_template_limits(new.key) || coalesce(new.limits, '{}'::jsonb);
  return new;
end;
$$;
