# Slice 006 notes

## Server (dev project, applied via MCP)
- Migrations 20261115100000–101000 applied (cash accounts, days/closings/transfers + payments FK, review flags,
  views, record_money, permissions, set_clinic_rules, merge_row, audit log + publication). Migrations 2 and 3 were
  applied as one call, audit log and publication as one call. The review_flags and audit_log constraint changes
  went through without a confirmation prompt.
- pgTAP `cash_security`: 6/6 ok.
- Advisors: no new findings.
- Owner step: deploy the new `powersync/sync-config.yaml` (four cash queries added) in the PowerSync dashboard.
