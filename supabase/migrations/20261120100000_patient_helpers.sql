-- Slice 009 / T014: helpers for the full patient profile.
create extension if not exists "uuid-ossp" with schema extensions;

create or replace function public._uuid_v5(p_name text)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select extensions.uuid_generate_v5('7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009'::uuid, p_name)
$$;

revoke all on function public._uuid_v5(text) from public, anon;
grant execute on function public._uuid_v5(text) to authenticated;

create or replace function public._country_profile(p_code text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_profiles constant jsonb := $prof${"EG":{"code":"EG","name":{"ar":"مصر","en":"Egypt"},"dial":"+20","trunk_prefix":"0","mobile_pattern":"^1[0125][0-9]{8}$","currency":"EGP","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","syndicate"],"national_id":{"label":{"ar":"الرقم القومي","en":"National ID"},"length":14,"pattern":"^[23][0-9]{13}$","checksum":"none","derives":"eg","group_for_display":[1,6,2,4,1],"example":"29001010112357"}},"SA":{"code":"SA","name":{"ar":"السعودية","en":"Saudi Arabia"},"dial":"+966","trunk_prefix":"0","mobile_pattern":"^5[0-9]{8}$","currency":"SAR","hijri_default":true,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الهوية / الإقامة","en":"National ID / Iqama"},"length":10,"pattern":"^[12][0-9]{9}$","checksum":"luhn","derives":"none","group_for_display":[10],"example":"1087654321"}},"AE":{"code":"AE","name":{"ar":"الإمارات","en":"United Arab Emirates"},"dial":"+971","trunk_prefix":"0","mobile_pattern":"^5[024568][0-9]{7}$","currency":"AED","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الهوية الإماراتية","en":"Emirates ID"},"length":15,"pattern":"^784[0-9]{12}$","checksum":"luhn","derives":"none","group_for_display":[3,4,7,1],"example":"784199012345676"}},"KW":{"code":"KW","name":{"ar":"الكويت","en":"Kuwait"},"dial":"+965","trunk_prefix":"","mobile_pattern":"^[569][0-9]{7}$","currency":"KWD","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الرقم المدني","en":"Civil ID"},"length":12,"pattern":"^[23][0-9]{11}$","checksum":"kw_mod11","derives":"none","group_for_display":[12],"example":"299123109873"}},"JO":{"code":"JO","name":{"ar":"الأردن","en":"Jordan"},"dial":"+962","trunk_prefix":"0","mobile_pattern":"^7[789][0-9]{7}$","currency":"JOD","hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company","government"],"national_id":{"label":{"ar":"الرقم الوطني","en":"National number"},"length":10,"pattern":"^[0-9]{10}$","checksum":"none","derives":"none","group_for_display":[10],"example":"9901012345"}},"XX":{"code":"XX","name":{"ar":"دولة أخرى","en":"Other country"},"dial":null,"trunk_prefix":"0","mobile_pattern":null,"currency":null,"hijri_default":false,"adult_age_default":18,"payer_kinds_default":["insurance","company"],"national_id":{"label":{"ar":"رقم الهوية","en":"ID number"},"length":null,"pattern":"^[A-Z0-9]{4,20}$","checksum":"none","derives":"none","group_for_display":null,"example":"A1234567"}}}$prof$::jsonb;
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_dials constant jsonb := '{"QA":"+974","BH":"+973","OM":"+968","IQ":"+964","LB":"+961","SY":"+963","YE":"+967","LY":"+218","TN":"+216","DZ":"+213","MA":"+212","SD":"+249","PS":"+970","GB":"+44","US":"+1"}'::jsonb;
  v_xx jsonb;
begin
  if v_profiles ? v_code then
    return v_profiles -> v_code;
  end if;
  v_xx := v_profiles -> 'XX';
  if v_dials ? v_code then
    v_xx := jsonb_set(v_xx, '{dial}', v_dials -> v_code);
  end if;
  return v_xx;
end;
$fn$;

revoke all on function public._country_profile(text) from public, anon;
grant execute on function public._country_profile(text) to authenticated;

create or replace function public._contact_root(p_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_cur uuid := p_id;
  v_next uuid;
  v_hops int := 0;
begin
  loop
    select c.merged_into_id into v_next from public.contacts c where c.id = v_cur;
    exit when v_next is null;
    v_hops := v_hops + 1;
    if v_hops > 8 then
      raise exception using errcode = 'P0010', message = 'merge_chain_too_long';
    end if;
    v_cur := v_next;
  end loop;
  return v_cur;
end;
$fn$;

revoke all on function public._contact_root(uuid) from public, anon;
grant execute on function public._contact_root(uuid) to authenticated;
