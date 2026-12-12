-- QA2 F42: wrong-PIN and lock notes (security_events) had no reader in the app. Each new note now also writes
-- one audit_log row (entity security_events, action security_<kind>), so the owner and every member holding
-- the audit permission see it in the Audit log (the `audit` sync stream already carries audit_log to them).
-- The audit row holds the kind, the PIN's owner and the PC only: never the note's own details (no PIN digits,
-- no free text).

create or replace function public._security_events_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._audit_safe(
    new.org_id,
    coalesce(new.created_by, new.member_id),
    'security_events',
    new.id,
    'security_' || new.kind,
    jsonb_build_object('kind', new.kind, 'member_id', new.member_id, 'device_id', new.device_id)
  );
  return null;
end;
$$;
revoke all on function public._security_events_audit() from public, anon, authenticated;

drop trigger if exists security_events_audit on public.security_events;
create trigger security_events_audit
  after insert on public.security_events
  for each row execute function public._security_events_audit();
