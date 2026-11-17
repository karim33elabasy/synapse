-- Slice 009 security review.
--
-- 1. History and ledger tables are append-only (constitution: "history is never rewritten").
--    The app sends them only as inserts (insert ... on conflict do nothing) or through
--    security-definer RPCs (merge_row, merge_contacts), so clients never need UPDATE, DELETE
--    or TRUNCATE. The anon role needs nothing beyond what RLS already denies.
-- 2. contacts.search_text is kept by a trigger, so every write path (RPC, direct insert,
--    backfill, future code) gets the same six-field search text.

-- 1. append-only grants -----------------------------------------------------------------
revoke update, delete, truncate on table
  public.consent_changes,
  public.contact_merges,
  public.events,
  public.audit_log,
  public.price_changes,
  public.queue_moves
from anon, authenticated;

-- channel_consents is changed only through merge_row (security definer).
revoke update, delete, truncate on table public.channel_consents from anon, authenticated;

revoke insert, update, delete, truncate on table
  public.consent_changes,
  public.contact_merges,
  public.channel_consents,
  public.events,
  public.audit_log,
  public.price_changes,
  public.queue_moves
from anon;

-- 2. search_text trigger ----------------------------------------------------------------
create or replace function public.contacts_search_text()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.search_text := public.contact_search_text(
    new.full_name, new.code, new.phone_e164, new.phone2, new.national_id, new.email);
  return new;
end;
$$;

revoke execute on function public.contacts_search_text() from public, anon, authenticated;

drop trigger if exists contacts_search_text on public.contacts;
create trigger contacts_search_text
  before insert or update of full_name, code, phone_e164, phone2, national_id, email, search_text
  on public.contacts
  for each row execute function public.contacts_search_text();

update public.contacts c
set search_text = public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2, c.national_id, c.email)
where c.search_text is distinct from
      public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2, c.national_id, c.email);
