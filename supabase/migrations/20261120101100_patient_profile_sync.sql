-- Slice 009 / T027: the seven profile tables join the PowerSync publication, and the search text learns
-- national_id, email and the local phone forms (SC §3, §9).
do $$
declare
  v_t text;
begin
  foreach v_t in array array['payers', 'patient_flags', 'contact_flags', 'contact_alerts',
                             'channel_consents', 'consent_changes', 'contact_merges'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'powersync' and schemaname = 'public' and tablename = v_t
    ) then
      execute format('alter publication powersync add table public.%I', v_t);
    end if;
  end loop;
end;
$$;

-- Local forms of an international number: +20 100... -> 0100..., 100...
create or replace function public.phone_local_forms(p_phone text)
returns text[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_digits text;
  v_code text;
  v_rest text;
  v_out text[] := '{}';
begin
  if p_phone is null or left(btrim(p_phone), 1) <> '+' then
    return v_out;
  end if;
  v_digits := regexp_replace(p_phone, '\D', '', 'g');
  foreach v_code in array array['20', '966', '971', '965', '974', '973', '968', '962', '961', '964',
                                '212', '213', '216', '218', '249', '967', '963', '970'] loop
    if left(v_digits, char_length(v_code)) = v_code and char_length(v_digits) - char_length(v_code) >= 7 then
      v_rest := substr(v_digits, char_length(v_code) + 1);
      v_out := v_out || ('0' || v_rest) || v_rest;
      exit;
    end if;
  end loop;
  return v_out;
end;
$$;

create or replace function public.contact_search_text(
  p_full_name text, p_code text, p_phone1 text, p_phone2 text, p_national_id text, p_email text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_parts text[] := array[public.search_normalize(p_full_name)];
  v_phone text;
begin
  foreach v_phone in array array[p_phone1, p_phone2] loop
    if v_phone is null or v_phone = '' then
      continue;
    end if;
    v_parts := v_parts || regexp_replace(v_phone, '\D', '', 'g') || public.phone_local_forms(v_phone);
  end loop;
  v_parts := v_parts || lower(coalesce(p_code, ''));
  if coalesce(p_national_id, '') <> '' then
    v_parts := v_parts || public.search_normalize(p_national_id);
  end if;
  if coalesce(p_email, '') <> '' then
    v_parts := v_parts || lower(p_email);
  end if;
  return array_to_string(v_parts, ' ');
end;
$$;

-- The 4-argument form stays for old callers and delegates.
create or replace function public.contact_search_text(
  p_full_name text, p_code text, p_phone1 text, p_phone2 text)
returns text
language sql
immutable
set search_path = ''
as $$ select public.contact_search_text(p_full_name, p_code, p_phone1, p_phone2, null, null) $$;

revoke all on function public.phone_local_forms(text) from public, anon, authenticated;
revoke all on function public.contact_search_text(text, text, text, text, text, text) from public, anon, authenticated;
revoke all on function public.contact_search_text(text, text, text, text) from public, anon, authenticated;

-- merge_contact uses the six-argument form.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contact(uuid,text,jsonb,timestamptz)'::regprocedure);
  v_a text := 'c.code, c.phone_e164, c.phone2)';
begin
  if v_def like '%c.phone2, c.national_id, c.email)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a, ''))) / length(v_a) <> 2 then
    raise exception 'merge_contact search anchor not found twice';
  end if;
  execute replace(v_def, v_a, 'c.code, c.phone_e164, c.phone2, c.national_id, c.email)');
end;
$mig$;

revoke all on function public.merge_contact(uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_contact(uuid, text, jsonb, timestamptz) to authenticated;

-- Backfill in batches of 1,000.
do $$
declare
  v_n int;
begin
  loop
    with b as (
      select id from public.contacts c
      where c.search_text is distinct from public.contact_search_text(
              c.full_name, c.code, c.phone_e164, c.phone2, c.national_id, c.email)
      limit 1000
    )
    update public.contacts c
    set search_text = public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2, c.national_id, c.email)
    from b where c.id = b.id;
    get diagnostics v_n = row_count;
    exit when v_n = 0;
  end loop;
end;
$$;
