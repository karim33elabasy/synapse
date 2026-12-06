#!/usr/bin/env bash
# Anonymous calls to every function `anon` may execute (list from pg_proc, 2026-12-06).
# Expect: refusal or harmless constant output. Prints HTTP code + first 160 chars.
set -u
: "${SUPABASE_URL:?}" "${SUPABASE_ANON_KEY:?}"
A='30558b2c-9c1a-4308-acb6-f4214a8d04ed'   # QA clinic A (fake)
Z='00000000-0000-0000-0000-000000000000'
H64=$(printf 'a%.0s' {1..64})
call() { printf "%-28s " "$1"; curl -s -w "  [%{http_code}]" -X POST "$SUPABASE_URL/rest/v1/rpc/$1" \
  -H "apikey: $SUPABASE_ANON_KEY" -H "Content-Type: application/json" -d "$2" | head -c 200; echo; }
call clinic_exists "{\"p_org\":\"$A\"}"
call clinic_exists "{\"p_org\":\"$Z\"}"
call org_storage_ok "{\"p_folder\":\"$A\"}"
call org_storage_ok "{\"p_folder\":\"not-a-uuid\"}"
call effective_price "{\"p_item\":\"$Z\",\"p_branch\":\"$Z\",\"p_doctor\":\"$Z\"}"
call site_editor_open "{\"p_link\":\"$H64\",\"p_host\":\"qa.example.com\"}"
for f in site_editor_call site_editor_c site_editor_gaps site_editor_more; do
  call $f "{\"p_session\":\"$H64\",\"p_host\":\"qa.example.com\",\"p_action\":\"x\",\"p_args\":{}}"
done
call _queue_move_undoes_guard '{}'
call forbid_change '{}'
call stamp_server_received_at '{}'
call _queue_moves_snapshot_parse '{}'
call permission_catalogue '{}'
call roles_fill_limits '{}'
call _site_layouts '{}'
call _site_node_types '{}'
call _sign_in_wait '{"p_failures":3}'
call search_normalize '{"p_text":"<b>x</b>"}'
call role_permissions_valid '{"p":["staff.manage"]}'
call _site_stock_ok '{"p":{}}'
call _site_i18n_ok '{"p":{},"p_max":1}'
call catalog_search_text '{"p_name":"x","p_i18n":{},"p_code":"y"}'
call _appt_is_booking '{"p_status":"booked","p_cancel_reason":null}'
call _appt_takes_place '{"p_status":"booked","p_hold_counts":null}'
# a few authenticated-only definer functions, to confirm anon is refused
for f in has_permission my_org_ids record_money merge_row ; do call $f '{}'; done
