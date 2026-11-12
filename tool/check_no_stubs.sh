#!/usr/bin/env bash
# Fails when placeholder code is left in the app or the migrations (specs/003 T001).
# Run: bash tool/check_no_stubs.sh
cd "$(dirname "$0")/.." || exit 2
matches=$(grep -rnE "UnimplementedError|TODO|FIXME" lib supabase/migrations 2>/dev/null || true)
if [ -n "$matches" ]; then
  echo "$matches"
  exit 1
fi
echo "No stubs"
