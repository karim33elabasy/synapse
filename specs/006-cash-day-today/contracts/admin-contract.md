# Admin console contract: cash days (slice 006)

`admin_money_health(p_org)` gains:

```jsonc
"cash": { "open_over_24h": 0, "closings_30d": 0, "differences_over_threshold_30d": 0, "late_entries_30d": 0 }
```

`admin_list_clinics` gains `days_left_open` (open days older than 24 hours). Console: a "Cash days" block in the
Billing health tab and a warning chip in the clinics list when `days_left_open > 0`. Counts only.
