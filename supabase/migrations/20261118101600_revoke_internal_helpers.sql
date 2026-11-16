-- Slice 007 review (Opus): internal helpers are called only from security-definer functions and
-- triggers; signed-in users must not reach them through /rest/v1/rpc.
revoke all on function public._caller_is_owner(uuid) from public, anon, authenticated;
revoke all on function public._check_no_escalation(uuid, text[], jsonb) from public, anon, authenticated;
revoke all on function public._clinic_date(uuid, timestamptz) from public, anon, authenticated;
