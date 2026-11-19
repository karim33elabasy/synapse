-- Gulf country profiles (specs/012 T079): Qatar, Bahrain and Oman join the profiles the server knows,
-- the same three added to specs/009-full-patient-profile/contracts/country-profiles.json (the single
-- source; lib/core/region/country_profiles.g.dart is regenerated from it).
--
-- - QA: +974, no trunk prefix, mobiles 3/5/6/7 + 7 numbers, QAR, QID 11 numbers starting 2 or 3.
-- - BH: +973, no trunk prefix, mobiles 3 or 6 + 7 numbers, BHD (3 decimals), CPR 9 numbers.
-- - OM: +968, no trunk prefix, mobiles 7 or 9 + 7 numbers, OMR (3 decimals), civil number up to 9.
-- None of them defaults to the Hijri calendar.
--
-- `public._country_profile` is patched at one exact anchor (the start of the "XX" profile inside its
-- jsonb literal); the migration stops when the anchor moved and skips a patch that is already there.

do $mig$
declare
  v_def text := pg_get_functiondef('public._country_profile(text)'::regprocedure);
  v_anchor constant text := $a$},"XX":{"code":"XX"$a$;
  v_new constant text := $a$},"QA":{"code":"QA","name":{"ar":"قطر","en":"Qatar"},"dial":"+974","trunk_prefix":"","mobile_pattern":"^[3567][0-9]{7}$","currency":"QAR","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الرقم الشخصي (QID)","en":"Qatar ID (QID)"},"length":11,"pattern":"^[23][0-9]{10}$","checksum":"none","derives":"none","group_for_display":[11],"example":"28963412345"}},"BH":{"code":"BH","name":{"ar":"البحرين","en":"Bahrain"},"dial":"+973","trunk_prefix":"","mobile_pattern":"^[36][0-9]{7}$","currency":"BHD","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الرقم الشخصي (CPR)","en":"CPR number"},"length":9,"pattern":"^[0-9]{9}$","checksum":"none","derives":"none","group_for_display":[9],"example":"900112345"}},"OM":{"code":"OM","name":{"ar":"عُمان","en":"Oman"},"dial":"+968","trunk_prefix":"","mobile_pattern":"^[79][0-9]{7}$","currency":"OMR","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الرقم المدني","en":"Civil number"},"length":null,"pattern":"^[0-9]{1,9}$","checksum":"none","derives":"none","group_for_display":null,"example":"12345678"}},"XX":{"code":"XX"$a$;
begin
  if v_def like '%"QA":{"code":"QA"%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_country_profile anchor not found exactly once (gulf profiles)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;
