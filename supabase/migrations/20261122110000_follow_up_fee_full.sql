-- Follow-up fee: free, reduced or full (owner's beta feedback, specs/visit-flow §3.3).
--  * `fee` gains 'full' (charged as a consultation). 'paid' keeps its meaning: the reduced fee, the price of
--    the specialty's follow-up service. Checked by follow_up_policy_ok (set_clinic_rules booking.follow_up,
--    departments.follow_up, and now doctors.follow_up) and by the visits.follow_up_fee check (the doctor's
--    grant at checkout).
--  * doctors.follow_up: the doctor's own rule (null = like the specialty). Resolution doctor -> specialty ->
--    clinic, the first one set wins. doctor_booking_settings (which held it before) was dropped in slice 010.
--  * money.old_dues_at_checkout (boolean): at checkout, what the patient owes from earlier visits starts
--    ticked for today's payment.
-- Append-only; function bodies are copied from the live definitions (follow_up_policy_ok from
-- 20261117100100) or patched by exact anchors (merge_row, set_clinic_rules) like earlier migrations.

-- 1. The policy shape accepts fee 'full'. Body of 20261117100100 with 'full' added.
create or replace function public.follow_up_policy_ok(p jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_k text;
begin
  if p is null or jsonb_typeof(p) = 'null' then
    return true;
  end if;
  if jsonb_typeof(p) <> 'object' then
    return false;
  end if;
  for v_k in select jsonb_object_keys(p) loop
    if v_k not in ('mode', 'days', 'fee', 'max_free') then
      return false;
    end if;
  end loop;
  return (not p ? 'mode' or coalesce((p ->> 'mode') = any (array['auto', 'doctor_decides', 'none']), false))
    and (not p ? 'fee' or coalesce((p ->> 'fee') = any (array['free', 'paid', 'full']), false))
    and (not p ? 'days' or (jsonb_typeof(p -> 'days') = 'number' and (p ->> 'days') ~ '^[0-9]{1,3}$'
                            and (p ->> 'days')::int <= 365))
    and (not p ? 'max_free' or jsonb_typeof(p -> 'max_free') = 'null'
         or (jsonb_typeof(p -> 'max_free') = 'number' and (p ->> 'max_free') ~ '^[0-9]{1,2}$'
             and (p ->> 'max_free')::int <= 20));
end;
$$;

revoke all on function public.follow_up_policy_ok(jsonb) from public, anon;
grant execute on function public.follow_up_policy_ok(jsonb) to authenticated;

-- 2. The doctor's grant at checkout may be a full-fee follow-up.
alter table public.visits drop constraint if exists visits_follow_up_fee_check;
alter table public.visits
  add constraint visits_follow_up_fee_check check (follow_up_fee in ('free', 'paid', 'full'));

-- 3. The doctor's own follow-up rule, the same shape as a specialty's.
alter table public.doctors
  add column if not exists follow_up jsonb;
alter table public.doctors drop constraint if exists doctors_follow_up_shape;
alter table public.doctors
  add constraint doctors_follow_up_shape check (public.follow_up_policy_ok(follow_up));

-- 4. merge_row writes doctors.follow_up (doctors.manage, like the other doctor columns).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    array[$a$'offers_all_of_specialty', 'is_active', 'deleted_at', 'updated_at', 'device_id']$a$,
          $a$'offers_all_of_specialty', 'is_active', 'follow_up', 'deleted_at', 'updated_at', 'device_id']$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like $l$%'offers_all_of_specialty', 'is_active', 'follow_up',%$l$ then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- 5. set_clinic_rules accepts money.old_dues_at_checkout (a boolean).
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    array[$a$'receipt_footer', 'show_balance', 'show_list_price') then$a$,
          $a$'receipt_footer', 'show_balance', 'show_list_price', 'old_dues_at_checkout') then$a$],
    array[$a$array['ask_collect_on_arrival', 'print_slip_on_arrival', 'show_balance', 'show_list_price'] loop$a$,
          $a$array['ask_collect_on_arrival', 'print_slip_on_arrival', 'show_balance', 'show_list_price',
                         'old_dues_at_checkout'] loop$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%old_dues_at_checkout%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;
