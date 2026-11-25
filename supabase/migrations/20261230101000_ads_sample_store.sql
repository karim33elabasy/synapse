-- Growth engine part 3 (specs/018, M11): the recorded sample account on the server, not inside the function.
--   The meta-ads Edge Function's sample transport (research R20) used to import the 13 recorded Meta answers
--   (supabase/functions/_shared/fixtures/meta_ads_sample/*.json, ~264 KB) into the deployed bundle. They now live in a
--   server-only table and are read per invocation through ads_sample_file(name) with the service-role client. The
--   JSON files stay in the repository for the Deno test, which reads them from disk; M12
--   (20261230101100_ads_sample_data.sql) seeds this table from them.
--     * ad_sample_files(name, body, updated_at): RLS on and no policy; nothing for anon or authenticated.
--     * ads_sample_file(p_name) → jsonb (null when unknown): service_role only.
-- No drop, delete or truncate. Safe to run again. Needs M1–M10.

create table if not exists public.ad_sample_files (
  name text primary key check (name ~ '^[a-z0-9_]+\.json$'),
  body jsonb not null,
  updated_at timestamptz default now()
);
comment on table public.ad_sample_files is
  'specs/018 R20: the recorded Meta answers of the sample ad account, read by the meta-ads Edge Function only.';

alter table public.ad_sample_files enable row level security;
revoke all on table public.ad_sample_files from public, anon, authenticated;

create or replace function public.ads_sample_file(p_name text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select f.body from public.ad_sample_files f where f.name = p_name;
$$;
comment on function public.ads_sample_file(text) is
  'specs/018 R20: one recorded file of the sample ad account (null when unknown). service_role only.';

revoke all on function public.ads_sample_file(text) from public, anon, authenticated;
grant execute on function public.ads_sample_file(text) to service_role;
