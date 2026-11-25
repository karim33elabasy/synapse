-- Growth engine part 3 (specs/018, M2, US1): connecting a clinic's Meta ad account and events dataset, or the
-- recorded sample account; the sample and live modes; the broken state; the token and test code in Vault.
--
-- Callers: only the meta-ads Edge Function with the service role (console entry, after it has checked the platform
-- admin and Meta's answers; the jobs entry for the token and ads_mark_broken). Every function here is revoked from
-- public, anon and authenticated. The Edge Function writes the console's platform_audit rows; ads_mark_broken writes
-- its own (one a day per clinic). No token value is ever returned except by ads_token_for, and none is logged.
--
-- Deletes inside function bodies (none runs when this file is applied):
--   * ads_go_live: the clinic's sample rows (outcomes, pull runs, spend, objects, the sample accounts), by design
--     (data-model.md state rules: a clinic is never both sample and live);
--   * ads_disconnect: the clinic's Vault secrets when no account is left connected (data-model.md retention).
-- No drop, no truncate. Safe to run again.

-- The recorded sample account's month (supabase/functions/_shared/fixtures/meta_ads_sample: October 2026). A sample
-- clinic's first pull starts on its first day, and its "yesterday" never passes its last day, so the nightly
-- 28-day window of a sample clinic is 4–31 October (it re-reads day 8 for the corrected variant, quickstart Q5).
create or replace function public._ads_sample_first_day()
returns date
language sql
immutable
set search_path = ''
as $$ select date '2026-10-01' $$;

create or replace function public._ads_sample_last_day()
returns date
language sql
immutable
set search_path = ''
as $$ select date '2026-10-31' $$;

-- The reasons a connection can be broken (data-model.md ad_settings.broken_reason).
create or replace function public._ads_broken_reason_ok(p_reason text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_reason in ('token_expired', 'token_revoked', 'no_ads_read', 'no_events_permission',
                               'account_not_assigned', 'dataset_not_found'), false)
$$;

-- Creates or replaces one of the clinic's Vault secrets (`ads_token:<org>` or `ads_test_code:<org>`) and records
-- its id in ad_secrets. Never returns or logs the value.
create or replace function public._ads_vault_put(p_org uuid, p_kind text, p_value text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := 'ads_' || p_kind || ':' || p_org::text;
  v_id uuid;
begin
  if p_kind not in ('token', 'test_code') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.ad_secrets (org_id) values (p_org) on conflict (org_id) do nothing;
  select case p_kind when 'token' then s.token_secret_id else s.test_code_secret_id end into v_id
    from public.ad_secrets s where s.org_id = p_org for update;
  if v_id is null or not exists (select 1 from vault.secrets v where v.id = v_id) then
    v_id := (select v.id from vault.secrets v where v.name = v_name);
  end if;
  if v_id is null then
    v_id := vault.create_secret(p_value, v_name,
      case p_kind when 'token' then 'Meta ads token of a clinic (specs/018)' else 'Meta test event code (specs/018)' end);
  else
    perform vault.update_secret(v_id, p_value);
  end if;
  if p_kind = 'token' then
    update public.ad_secrets set token_secret_id = v_id, updated_at = now() where org_id = p_org;
  else
    update public.ad_secrets set test_code_secret_id = v_id, updated_at = now() where org_id = p_org;
  end if;
end;
$$;

-- Validates the console's account list: 1–5 objects {meta_account_id, name, currency, timezone_name, meta_status}
-- as Meta answered them (the Edge Function reads them with GET /act_{id}).
create or replace function public._ads_accounts_ok(p_accounts jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p_accounts) = 'array'
     and jsonb_array_length(p_accounts) between 1 and 5
     and not exists (
       select 1 from jsonb_array_elements(p_accounts) e
        where jsonb_typeof(e) <> 'object'
           or coalesce(e ->> 'meta_account_id', '') !~ '^[0-9]{1,30}$'
           or coalesce(e ->> 'currency', '') !~ '^[A-Z]{3}$'
           or char_length(coalesce(e ->> 'timezone_name', '')) not between 1 and 60)
     and (select count(distinct e ->> 'meta_account_id') from jsonb_array_elements(p_accounts) e)
         = jsonb_array_length(p_accounts)
$$;

-- Upserts the clinic's accounts from the validated list (connected again if they were disconnected; history kept).
create or replace function public._ads_accounts_put(p_org uuid, p_accounts jsonb, p_sample boolean, p_first date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- FR-004: an ad account belongs to one clinic at a time.
  if exists (select 1 from public.ad_accounts a, jsonb_array_elements(p_accounts) e
              where a.meta_account_id = e ->> 'meta_account_id' and a.state = 'connected' and a.org_id <> p_org) then
    raise exception 'account_in_other_clinic' using errcode = 'P0001';
  end if;
  insert into public.ad_accounts as a (org_id, meta_account_id, name, currency, timezone_name, meta_status, state,
                                       connected_at, first_pull_from, is_sample)
  select p_org, e ->> 'meta_account_id', left(coalesce(e ->> 'name', ''), 120), e ->> 'currency',
         e ->> 'timezone_name', case when coalesce(e ->> 'meta_status', '') ~ '^-?[0-9]{1,9}$'
                                     then (e ->> 'meta_status')::int end,
         'connected', now(), p_first, p_sample
    from jsonb_array_elements(p_accounts) e
  on conflict (org_id, meta_account_id) do update set
    name = excluded.name, currency = excluded.currency, timezone_name = excluded.timezone_name,
    meta_status = excluded.meta_status, state = 'connected',
    connected_at = case when a.state = 'connected' then a.connected_at else now() end,
    disconnected_at = null,
    first_pull_from = coalesce(a.first_pull_from, excluded.first_pull_from),
    is_sample = excluded.is_sample, updated_at = now();
  if (select count(*) from public.ad_accounts a where a.org_id = p_org and a.state = 'connected') > 5 then
    raise exception 'too_many_accounts' using errcode = 'P0001';
  end if;
end;
$$;

-- The token, the test code, the WABA id (016's channel_connections.business_id) and the dataset of a clinic, for the
-- meta-ads function only (service role).
create or replace function public.ads_token_for(p_org uuid)
returns table (token text, test_code text, waba_id text, dataset_id text, page_id text, mode text,
               test_mode boolean, sample_variant text)
language sql
stable
security definer
set search_path = ''
as $$
  select (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.token_secret_id),
         (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.test_code_secret_id),
         (select c.business_id from public.channel_connections c
           where c.org_id = st.org_id and c.channel = 'whatsapp' and c.deleted_at is null
           order by c.created_at limit 1),
         st.dataset_id, st.page_id, st.mode, st.test_mode, st.sample_variant
    from public.ad_settings st
    left join public.ad_secrets s on s.org_id = st.org_id
   where st.org_id = p_org
$$;

-- connect (live): after the Edge Function's access check (research R8, R11) passed. The token goes to Vault; the
-- accounts are upserted; the clinic becomes live and connected; first_pull_from is the clinic's earliest ad touch,
-- at most 12 months back (null: the nightly 28 days only).
create or replace function public.ads_connect(p_org uuid, p_accounts jsonb, p_dataset text, p_dataset_name text,
                                              p_page text, p_token text, p_expires timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
  v_first date;
begin
  if not public._ads_accounts_ok(p_accounts)
     or coalesce(char_length(p_token), 0) not between 20 and 1000 or p_token ~ '\s'
     or (p_dataset is not null and p_dataset !~ '^[0-9]{1,30}$')
     or (p_page is not null and p_page !~ '^[0-9]{1,30}$') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into s from public.ad_settings where org_id = p_org for update;
  if s.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if s.mode = 'sample' then
    raise exception 'sample_mode' using errcode = 'P0001';  -- "Go live" first: a clinic is never both
  end if;
  v_first := greatest((select min(t.touched_at)::date from public.ad_touches t
                        where t.org_id = p_org and t.ad_id is not null),
                      (current_date - interval '12 months')::date);
  perform public._ads_accounts_put(p_org, p_accounts, false, v_first);
  perform public._ads_vault_put(p_org, 'token', p_token);
  update public.ad_settings set mode = 'live', state = 'connected', broken_reason = null,
         dataset_id = p_dataset, dataset_name = left(p_dataset_name, 120), page_id = p_page,
         token_expires_at = p_expires, updated_at = now()
   where org_id = p_org;
  return jsonb_build_object('mode', 'live', 'first_pull_from', v_first,
    'accounts', (select jsonb_agg(e ->> 'meta_account_id') from jsonb_array_elements(p_accounts) e));
end;
$$;

-- reconnect: a new token after the same checks; the accounts and the dataset stay (FR-006).
create or replace function public.ads_set_token(p_org uuid, p_token text, p_expires timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(char_length(p_token), 0) not between 20 and 1000 or p_token ~ '\s' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.ad_settings s where s.org_id = p_org and s.mode = 'live') then
    raise exception 'not_live' using errcode = 'P0001';
  end if;
  perform public._ads_vault_put(p_org, 'token', p_token);
  update public.ad_settings set state = case when exists (select 1 from public.ad_accounts a
                                                          where a.org_id = p_org and a.state = 'connected')
                                             then 'connected' else 'not_connected' end,
         broken_reason = null, token_expires_at = p_expires, updated_at = now()
   where org_id = p_org;
end;
$$;

-- connect_sample: the recorded account (no token, research R20). Refused while the clinic has live spend.
create or replace function public.ads_connect_sample(p_org uuid, p_variant text, p_accounts jsonb, p_dataset text,
                                                     p_dataset_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
begin
  if coalesce(p_variant, '') not in ('base', 'day8_corrected', 'broken_token', 'throttled')
     or not public._ads_accounts_ok(p_accounts)
     or (p_dataset is not null and p_dataset !~ '^[0-9]{1,30}$') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into s from public.ad_settings where org_id = p_org for update;
  if s.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if s.mode = 'live' and (
       exists (select 1 from public.ad_accounts a where a.org_id = p_org and a.state = 'connected' and not a.is_sample)
       or exists (select 1 from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
                   where d.org_id = p_org and not a.is_sample)) then
    raise exception 'live_clinic' using errcode = 'P0001';
  end if;
  perform public._ads_accounts_put(p_org, p_accounts, true, public._ads_sample_first_day());
  update public.ad_settings set mode = 'sample', state = 'connected', broken_reason = null,
         sample_variant = p_variant, dataset_id = p_dataset, dataset_name = left(p_dataset_name, 120), page_id = null,
         token_expires_at = null, updated_at = now()
   where org_id = p_org;
  return jsonb_build_object('mode', 'sample', 'variant', p_variant, 'first_pull_from', public._ads_sample_first_day());
end;
$$;

-- set_variant: sample clinics only. Choosing a variant again heals a sample "broken" state (like a reconnect).
create or replace function public.ads_set_variant(p_org uuid, p_variant text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(p_variant, '') not in ('base', 'day8_corrected', 'broken_token', 'throttled') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.ad_settings set sample_variant = p_variant, broken_reason = null,
         state = case when exists (select 1 from public.ad_accounts a where a.org_id = p_org and a.state = 'connected')
                      then 'connected' else 'not_connected' end,
         updated_at = now()
   where org_id = p_org and mode = 'sample';
  if not found then
    raise exception 'not_sample' using errcode = 'P0001';
  end if;
end;
$$;

-- go_live: removes the clinic's sample rows in one transaction (spec edge case; quickstart Q22); the live connect
-- follows. Refused for a clinic that is not in sample mode.
create or replace function public.ads_go_live(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_out int; v_runs int; v_spend int; v_obj int; v_acc int;
begin
  perform 1 from public.ad_settings s where s.org_id = p_org and s.mode = 'sample' for update;
  if not found then
    raise exception 'not_sample' using errcode = 'P0001';
  end if;
  delete from public.ad_outcomes o where o.org_id = p_org;
  get diagnostics v_out = row_count;
  delete from public.ad_pull_runs r where r.org_id = p_org
     and r.account_id in (select a.id from public.ad_accounts a where a.org_id = p_org and a.is_sample);
  get diagnostics v_runs = row_count;
  delete from public.ad_spend_days d where d.org_id = p_org
     and d.account_id in (select a.id from public.ad_accounts a where a.org_id = p_org and a.is_sample);
  get diagnostics v_spend = row_count;
  delete from public.ad_objects o where o.org_id = p_org
     and o.account_id in (select a.id from public.ad_accounts a where a.org_id = p_org and a.is_sample);
  get diagnostics v_obj = row_count;
  delete from public.ad_accounts a where a.org_id = p_org and a.is_sample;
  get diagnostics v_acc = row_count;
  update public.ad_settings set mode = 'off', state = 'not_connected', broken_reason = null, dataset_id = null,
         dataset_name = null, page_id = null, sample_variant = 'base', test_mode = false, blocked_events = '',
         spend_updated_at = null, last_pull_at = null, last_pull_state = null, updated_at = now()
   where org_id = p_org;
  return jsonb_build_object('outcomes', v_out, 'runs', v_runs, 'spend_days', v_spend, 'objects', v_obj,
                            'accounts', v_acc);
end;
$$;

-- disconnect one account (by Meta id) or all: history kept (FR-006); the Vault secrets go when none is left.
create or replace function public.ads_disconnect(p_org uuid, p_account text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n int;
  v_left int;
  v_ids uuid[];
begin
  if p_account is not null and p_account !~ '^[0-9]{1,30}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.ad_accounts set state = 'disconnected', disconnected_at = now(), updated_at = now()
   where org_id = p_org and state = 'connected' and (p_account is null or meta_account_id = p_account);
  get diagnostics v_n = row_count;
  if v_n = 0 then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_left := (select count(*) from public.ad_accounts a where a.org_id = p_org and a.state = 'connected');
  if v_left = 0 then
    update public.ad_settings set state = 'not_connected', broken_reason = null, test_mode = false, updated_at = now()
     where org_id = p_org;
    select array_remove(array[s.token_secret_id, s.test_code_secret_id], null) into v_ids
      from public.ad_secrets s where s.org_id = p_org for update;
    if coalesce(cardinality(v_ids), 0) > 0 then
      delete from vault.secrets v where v.id = any (v_ids);
      update public.ad_secrets set token_secret_id = null, test_code_secret_id = null, updated_at = now()
       where org_id = p_org;
    end if;
  end if;
  return jsonb_build_object('disconnected', v_n, 'left', v_left);
end;
$$;

-- A refused token or scope at pull or send (190/102, research R8): the connection becomes broken with its reason in
-- words on the PCs (Settings › Ads) and one platform_audit ads_token_broken a day for the Synapse team.
create or replace function public.ads_mark_broken(p_org uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public._ads_broken_reason_ok(p_reason) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.ad_settings set state = 'broken', broken_reason = p_reason, last_pull_at = now(),
         last_pull_state = 'failed', updated_at = now()
   where org_id = p_org and mode in ('live', 'sample');
  if found and not exists (select 1 from public.platform_audit a where a.action = 'ads_token_broken'
                             and a.org_id = p_org and a.at > now() - interval '1 day') then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'ads_token_broken', p_org, jsonb_build_object('reason', p_reason));
  end if;
end;
$$;

-- Test mode (FR-036): the code goes to Vault (write-only); test mode needs a stored code.
create or replace function public.ads_set_test(p_org uuid, p_on boolean, p_code text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if nullif(btrim(p_code), '') is not null then
    if btrim(p_code) !~ '^[A-Za-z0-9_-]{4,64}$' then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    perform public._ads_vault_put(p_org, 'test_code', btrim(p_code));
  end if;
  if coalesce(p_on, false) and not exists (
       select 1 from public.ad_secrets s join vault.secrets v on v.id = s.test_code_secret_id where s.org_id = p_org) then
    raise exception 'no_test_code' using errcode = 'P0001';
  end if;
  update public.ad_settings set test_mode = coalesce(p_on, false), updated_at = now() where org_id = p_org;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- The Synapse team's side of the "send outcomes" switch (FR-037). The owner's side is merge_row (M6).
create or replace function public.ads_set_sending(p_org uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.ad_settings set send_outcomes = coalesce(p_on, false), send_outcomes_at = now(),
         send_outcomes_by = null, updated_at = now()
   where org_id = p_org;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- The console's view of one clinic's connection (no secret: only whether one is stored). M3 adds the pull runs and
-- the rates; M9 replaces the console's reads with platform_ads_clinic.
create or replace function public.ads_status(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'settings', (select to_jsonb(s) - 'field_times' - 'device_id' from public.ad_settings s where s.org_id = p_org),
    'has_token', exists (select 1 from public.ad_secrets x join vault.secrets v on v.id = x.token_secret_id
                          where x.org_id = p_org),
    'has_test_code', exists (select 1 from public.ad_secrets x join vault.secrets v on v.id = x.test_code_secret_id
                              where x.org_id = p_org),
    'has_whatsapp', exists (select 1 from public.channel_connections c where c.org_id = p_org
                             and c.channel = 'whatsapp' and c.deleted_at is null and c.business_id is not null),
    'accounts', coalesce((select jsonb_agg(jsonb_build_object('meta_account_id', a.meta_account_id, 'name', a.name,
                  'currency', a.currency, 'timezone_name', a.timezone_name, 'state', a.state, 'is_sample', a.is_sample,
                  'connected_at', a.connected_at, 'disconnected_at', a.disconnected_at,
                  'first_pull_from', a.first_pull_from, 'pulled_through', a.pulled_through)
                  order by a.state, a.connected_at)
                from public.ad_accounts a where a.org_id = p_org), '[]'::jsonb))
$$;

do $do$
declare
  f text;
begin
  foreach f in array array[
    'public._ads_sample_first_day()', 'public._ads_sample_last_day()', 'public._ads_broken_reason_ok(text)',
    'public._ads_vault_put(uuid,text,text)', 'public._ads_accounts_ok(jsonb)',
    'public._ads_accounts_put(uuid,jsonb,boolean,date)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'public.ads_token_for(uuid)', 'public.ads_connect(uuid,jsonb,text,text,text,text,timestamptz)',
    'public.ads_set_token(uuid,text,timestamptz)', 'public.ads_connect_sample(uuid,text,jsonb,text,text)',
    'public.ads_set_variant(uuid,text)', 'public.ads_go_live(uuid)', 'public.ads_disconnect(uuid,text)',
    'public.ads_mark_broken(uuid,text)', 'public.ads_set_test(uuid,boolean,text)',
    'public.ads_set_sending(uuid,boolean)', 'public.ads_status(uuid)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end
$do$;
