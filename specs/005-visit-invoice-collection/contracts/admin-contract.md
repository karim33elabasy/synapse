# Admin console contract: money health (slice 005)

Extends the platform admin console (`admin/index.html`, specs/admin-console/plan.md). Every function
starts with `admin_assert()`, is `security definer`, `search_path = ''`, revoked from `public, anon`,
granted to `authenticated`, and reading a clinic's detail is logged with `admin_log` as today.

**Principle (research R16): health, not content.** Platform admins see counts, times and rule names;
never amounts, patient names or receipt contents.

## Function changes

### `admin_overview()` gains

| Field | Meaning |
| --- | --- |
| `invoices_7d` | invoices recorded in the last 7 days, all clinics |
| `payments_7d` | payment rows in the last 7 days |
| `review_open` | open "To review" items, all clinics |
| `money_issues_open` | open `sync_issues` on money tables (malformed rows) |
| `clinics_billing_7d` | clinics with at least one invoice in the last 7 days |

### `admin_list_clinics(p_search)` gains per clinic

| Field | Meaning |
| --- | --- |
| `last_money_at` | latest `server_received_at` of an invoice or payment |
| `review_open` | open review flags |
| `billing_in_use` | `last_money_at` within 7 days |

### `admin_money_health(p_org uuid) returns jsonb` (new)

```jsonc
{
  "counts": { "invoices_7d": 0, "invoices_30d": 0, "payments_7d": 0, "payments_30d": 0,
              "voids_30d": 0, "refunds_30d": 0, "deposits_30d": 0 },
  "review": { "open": 0, "by_rule": { "over_discount_limit": 0, "member_disabled": 0, "...": 0 } },
  "numbering": { "duplicates": 0 },          // from v_money_numbers_check; must be 0
  "money_issues_open": 0,                     // sync_issues on money tables
  "settings": { "fee_due": "on_visit", "paper": "A5", "round_minor": 100,
                "methods": [{ "code": "cash", "kind": "cash", "is_active": true }] },
  "last_money_at": "2026-11-14T10:00:00Z",
  "licence_flags_30d": 0                      // rows flagged licence_expired
}
```

Logged as `money_health_viewed`.

## Console UI (`admin/index.html`)

- **Overview**: four new tiles: invoices (7 days), clinics billing, open "To review", money sync issues.
- **Clinics table**: "Billing" column (a dot: green in use, grey not yet) and a "To review" count badge;
  sort by either.
- **Clinic detail → new "Billing health" card**: the counts table, open review flags by rule (plain
  words, e.g. "Discount above limit: 2"), the numbering check (green "No repeated numbers" or red with
  the count), money sync issues, the clinic's money settings (read-only), and licence flags. A short
  help line: "Amounts and patients are private to the clinic."
- Every string in English and Arabic like the rest of the console; no secrets in `admin/config.js`
  (git-ignored).

## pgTAP

Covered by check 12 of [server-contract.md](server-contract.md): owner refused; admin sees counts and
no `amount` key anywhere in the result.
