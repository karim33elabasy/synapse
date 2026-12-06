#!/usr/bin/env bash
# App sign-in door (Edge Function staff-sign-in) lockout probe with WRONG random passwords only.
# Usage: lockout_probe.sh <sign_in_name> [max_attempts]   (use a non-existent name or a QA account)
set -u
: "${SUPABASE_URL:?}" "${SUPABASE_ANON_KEY:?}"
name=${1:?sign-in name}; max=${2:-12}
for i in $(seq 1 "$max"); do
  pw="wrong-$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  out=$(curl -s -w " [%{http_code}]" -X POST "$SUPABASE_URL/functions/v1/staff-sign-in" \
    -H "apikey: $SUPABASE_ANON_KEY" -H "Authorization: Bearer $SUPABASE_ANON_KEY" -H "Content-Type: application/json" \
    -d "{\"sign_in_name\":\"$name\",\"password\":\"$pw\"}")
  echo "attempt $i: $out"
  [[ "$out" == *"[429]"* ]] && break
done
