#!/usr/bin/env python3
# Generates the ads_sample_data migrations (specs/018 M12, five parts) from the recorded sample account
# supabase/functions/_shared/fixtures/meta_ads_sample/*.json: minified, exact content, dollar-quoted ($j$).
# Usage (from the repository root): python3 tool/gen_ads_sample_sql.py supabase/functions/_shared/fixtures/meta_ads_sample supabase/migrations
# Applied migrations are never edited: when a fixture changes, write the parts as a new numbered migration instead.
import json, sys, os
fx = sys.argv[1]; outdir = sys.argv[2]
parts = [
  ("20261230101100_ads_sample_data.sql", 1, ["account.json", "ads_removed.json", "dataset.json", "debug_token.json",
    "debug_token_broken.json", "events_ok.json", "insights_throttled.json", "insights_base_p3.json",
    "insights_day8_corrected_p3.json"]),
  ("20261230101110_ads_sample_data_2.sql", 2, ["insights_base_p1.json"]),
  ("20261230101120_ads_sample_data_3.sql", 3, ["insights_base_p2.json"]),
  ("20261230101130_ads_sample_data_4.sql", 4, ["insights_day8_corrected_p1.json"]),
  ("20261230101140_ads_sample_data_5.sql", 5, ["insights_day8_corrected_p2.json"]),
]
for fname, k, names in parts:
    rows = []
    for n in names:
        body = json.dumps(json.load(open(os.path.join(fx, n), encoding="utf-8")), separators=(",", ":"), ensure_ascii=False)
        assert "$j$" not in body
        rows.append(f"  ('{n}', $j${body}$j$::jsonb)")
    head = (f"-- Growth engine part 3 (specs/018, M12 part {k} of 5): recorded files of the sample ad account into\n"
            "-- ad_sample_files (M11). Generated from supabase/functions/_shared/fixtures/meta_ads_sample/*.json (minified,\n"
            "-- exact content); regenerate all five parts the same way when a fixture changes. An existing row takes the\n"
            "-- file's content. No drop, delete or truncate. Safe to run again. Needs M11.\n\n"
            "insert into public.ad_sample_files (name, body) values\n")
    sql = head + ",\n".join(rows) + "\non conflict (name) do update set body = excluded.body, updated_at = now();\n"
    open(os.path.join(outdir, fname), "w", encoding="utf-8").write(sql)
    print(fname, len(sql.encode()))
