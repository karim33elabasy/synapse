# Admin contract: Roles, Limits and Approvals (slice 007)

`supabase/functions/platform-admin` gains, per org, in the clinic detail view:

```jsonc
{
  "roles": { "custom": 2, "total": 6 },
  "approvals": { "pending": 1, "approved_7d": 14, "rejected_7d": 2, "expired_7d": 3 },
  "review_flags_7d": { "approval_invalid": 0, "no_permission": 1, "late_entry": 0 }
}
```

The platform admin sees no names, amounts, reasons or audit details. Counts only.
