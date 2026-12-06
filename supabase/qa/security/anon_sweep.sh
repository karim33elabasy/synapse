#!/usr/bin/env bash
# Anonymous (no JWT, publishable key only) sweep of every public table/view.
# Reads: GET ?limit=1 with count=exact. Writes: PATCH/DELETE with an id filter that
# matches nothing (never changes data) and INSERT of an empty row (refused by RLS:
# there is no policy for anon/public on any table). Exit 1 if anything leaks.
# Needs: SUPABASE_URL, SUPABASE_ANON_KEY (publishable key; not a secret).
set -u
cd "$(dirname "$0")"
: "${SUPABASE_URL:?}" "${SUPABASE_ANON_KEY:?}"
H=(-H "apikey: $SUPABASE_ANON_KEY" -H "Content-Type: application/json")
NOID="id=eq.00000000-0000-0000-0000-000000000000"
fail=0
printf "%-32s %-6s %-8s %-6s %-6s %-6s\n" table GET rows POST PATCH DELETE
for t in $(cat tables.txt); do
  g=$(curl -s -o /tmp/qa_anon_body -w "%{http_code}" "${H[@]}" -H "Prefer: count=exact" -D /tmp/qa_anon_hdr "$SUPABASE_URL/rest/v1/$t?select=*&limit=1")
  rows=$(grep -i '^content-range' /tmp/qa_anon_hdr | sed 's/.*\///' | tr -d '\r')
  p=$(curl -s -o /dev/null -w "%{http_code}" "${H[@]}" -X POST "$SUPABASE_URL/rest/v1/$t" -d '{}')
  u=$(curl -s -o /dev/null -w "%{http_code}" "${H[@]}" -X PATCH "$SUPABASE_URL/rest/v1/$t?$NOID" -d '{}')
  d=$(curl -s -o /dev/null -w "%{http_code}" "${H[@]}" -X DELETE "$SUPABASE_URL/rest/v1/$t?$NOID")
  printf "%-32s %-6s %-8s %-6s %-6s %-6s\n" "$t" "$g" "${rows:--}" "$p" "$u" "$d"
  if [[ "$g" == 2* && "${rows:-0}" != "0" && "${rows:-*}" != "*" ]]; then echo "  LEAK: anon reads $rows rows of $t"; fail=1; fi
  if [[ "$p" == 2* ]]; then echo "  LEAK: anon insert accepted on $t"; fail=1; fi
done
rm -f /tmp/qa_anon_body /tmp/qa_anon_hdr
exit $fail
