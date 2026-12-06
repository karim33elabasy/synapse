#!/usr/bin/env bash
# F10 probe: WRONG random passwords straight at Supabase Auth (/auth/v1/token), bypassing the app's
# staff-sign-in throttle. Prints only status codes. Then run 01/02 (or the pg_net sign-in) to show the
# right password still works at once (no lock). Usage: direct_auth_probe.sh <email> [attempts]
set -u
: "${SUPABASE_URL:?}" "${SUPABASE_ANON_KEY:?}"
email=${1:?email}; n=${2:-10}
for i in $(seq 1 "$n"); do
  pw="wrong-$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  code=$(curl -s -o /tmp/qa_da_body -w "%{http_code}" -X POST "$SUPABASE_URL/auth/v1/token?grant_type=password" \
    -H "apikey: $SUPABASE_ANON_KEY" -H "Content-Type: application/json" \
    --data "{\"email\":\"$email\",\"password\":\"$pw\"}")
  echo "attempt $i: $code $(grep -o '"error_code":"[a-z_]*"' /tmp/qa_da_body)"
done
rm -f /tmp/qa_da_body
