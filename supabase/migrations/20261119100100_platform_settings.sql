-- Slice 008, migration 2: server-wide settings. Only the renewal contact for now.
create table public.platform_settings (
  key        text primary key,
  value      jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.platform_settings enable row level security;

create policy platform_settings_read on public.platform_settings
  for select to authenticated
  using (key = 'licence_contact');
-- No insert, update or delete policy: written only by admin_set_platform_setting.

-- Placeholder numbers. The owner fills in the real ones in the console.
insert into public.platform_settings (key, value) values (
  'licence_contact',
  '{"phone":"+201000000000","whatsapp":"+201000000000","hours_en":"Sat to Thu, 9 am to 6 pm","hours_ar":"السبت إلى الخميس، ٩ ص إلى ٦ م","methods":[]}'::jsonb
) on conflict (key) do nothing;

create or replace function public.admin_set_platform_setting(p_key text, p_value jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_before jsonb;
  v_m      jsonb;
  v_f      text;
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_key is distinct from 'licence_contact' then
    raise exception 'invalid_setting' using errcode = 'P0001', detail = 'key';
  end if;
  if p_value is null or jsonb_typeof(p_value) <> 'object' then
    raise exception 'invalid_setting' using errcode = 'P0001', detail = 'value';
  end if;

  if coalesce(p_value ->> 'phone', '') !~ '^\+[1-9][0-9]{7,14}$' then
    raise exception 'invalid_setting' using errcode = 'P0001', detail = 'phone';
  end if;
  if coalesce(p_value ->> 'whatsapp', '') !~ '^\+[1-9][0-9]{7,14}$' then
    raise exception 'invalid_setting' using errcode = 'P0001', detail = 'whatsapp';
  end if;
  foreach v_f in array array['hours_en', 'hours_ar'] loop
    if jsonb_typeof(p_value -> v_f) is distinct from 'string'
       or char_length(p_value ->> v_f) > 60 then
      raise exception 'invalid_setting' using errcode = 'P0001', detail = v_f;
    end if;
  end loop;
  if jsonb_typeof(p_value -> 'methods') is distinct from 'array'
     or jsonb_array_length(p_value -> 'methods') > 8 then
    raise exception 'invalid_setting' using errcode = 'P0001', detail = 'methods';
  end if;
  for v_m in select * from jsonb_array_elements(p_value -> 'methods') loop
    if jsonb_typeof(v_m) <> 'object'
       or coalesce(v_m ->> 'kind', '') not in
          ('bank_transfer', 'instapay', 'vodafone_cash', 'fawry', 'cash_office', 'other') then
      raise exception 'invalid_setting' using errcode = 'P0001', detail = 'methods.kind';
    end if;
    foreach v_f in array array['label_en', 'label_ar', 'detail'] loop
      if jsonb_typeof(v_m -> v_f) is distinct from 'string'
         or char_length(v_m ->> v_f) > 120 then
        raise exception 'invalid_setting' using errcode = 'P0001', detail = 'methods.' || v_f;
      end if;
    end loop;
  end loop;

  select value into v_before from public.platform_settings where key = p_key;
  insert into public.platform_settings (key, value, updated_at)
  values (p_key, p_value, now())
  on conflict (key) do update set value = excluded.value, updated_at = now();

  perform public.admin_log('set_platform_setting', null,
    jsonb_build_object('key', p_key, 'before', v_before, 'after', p_value));
end;
$$;

revoke all on function public.admin_set_platform_setting(text, jsonb) from public, anon;
grant execute on function public.admin_set_platform_setting(text, jsonb) to authenticated;
