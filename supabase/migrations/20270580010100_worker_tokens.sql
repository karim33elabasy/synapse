-- Infra round: short-lived tokens platform-admin hands the Worker for `/_internal/purge` and `/_internal/orphans`.
-- platform-admin (service role) stores only the SHA-256 of a random token valid for 5 minutes; the Worker asks
-- sites-public (its own shared secret) whether a presented token is one of them. No second shared secret is needed.
create table if not exists public.platform_worker_tokens (
  sha256 text primary key check (sha256 ~ '^[0-9a-f]{64}$'),
  purpose text not null check (purpose in ('purge')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);
alter table public.platform_worker_tokens enable row level security;
revoke all on public.platform_worker_tokens from anon, authenticated;
grant all on public.platform_worker_tokens to service_role;

create or replace function public.platform_worker_token_ok(p_token text)
returns boolean language sql stable security definer set search_path to '' as $$
  select coalesce(p_token ~ '^[0-9a-f]{64}$' and exists (
    select 1 from public.platform_worker_tokens t
     where t.sha256 = encode(sha256(convert_to(p_token, 'UTF8')), 'hex') and t.expires_at > now()), false)
$$;
revoke all on function public.platform_worker_token_ok(text) from public, anon, authenticated;
grant execute on function public.platform_worker_token_ok(text) to service_role;
