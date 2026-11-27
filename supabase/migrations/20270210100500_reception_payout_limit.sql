-- Review C item 20 / B side finding: the receptionist and cashier presets hold `doctors.pay` with no payout
-- limit (`max_doctor_payout_minor: 0` = none), so reception could pay any doctor any amount.
--
-- Default limit for both presets: 2,000 in the clinic currency (200000 minor units). The owner changes it
-- per role in Settings › Roles (role_money_card). What happens above it is spec 015's rule, unchanged:
-- the payout is never refused (offline-first, money is append-only); the app warns before saving and the
-- server keeps it and flags it `over_payout_limit` for the owner's review. A hard "ask for approval" step
-- (spec 007 style) needs a new approval kind `doctor_payout` (approvals.kind check) and is left for the
-- doctor-pay orders work (review C item 20, plan step 8).
--
-- 1. role_template_limits: receptionist and cashier get the default (new clinics, "reset to preset").
-- 2. Live clinics: system receptionist/cashier roles still on "no limit" get it. A limit an owner set
--    by hand is kept. Safe to run again.

do $mig$
declare
  v_def text;
  v_old text := $a$"max_expense_minor":50000,"max_doctor_payout_minor":0}'::jsonb$a$;
  v_new text := $a$"max_expense_minor":50000,"max_doctor_payout_minor":200000}'::jsonb$a$;
  v_n int;
begin
  select pg_get_functiondef('public.role_template_limits(text)'::regprocedure) into v_def;
  v_n := (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old);
  if v_n = 0 and position(v_new in v_def) > 0 then
    return;  -- already patched
  end if;
  -- receptionist and cashier share this exact tail; nobody else does.
  if v_n <> 2 then
    raise exception 'role_template_limits: anchor found % times, expected 2 (review C20)', v_n;
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

update public.roles r
   set limits = coalesce(r.limits, '{}'::jsonb) || '{"max_doctor_payout_minor":200000}'::jsonb,
       updated_at = now()
 where r.is_system
   and r.key in ('receptionist', 'cashier')
   and r.deleted_at is null
   and coalesce(nullif(r.limits ->> 'max_doctor_payout_minor', '')::bigint, 0) = 0;
