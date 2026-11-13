# Server contract: Visit, Invoice and Collection (slice 005)

Supabase dev project `cusbnavrvygblecvqlcj`. Rule for every step: write the migration file first,
apply the same SQL to dev, run `get_advisors` (security and performance), record it in
`docs/SUPABASE.md`, then run the pgTAP file. Tables and columns: [data-model.md](../data-model.md).

## Migrations (in order)

| # | File (`supabase/migrations/`) | What |
| --- | --- | --- |
| 1 | `20261114100000_create_payment_methods.sql` | table, RLS select, `merge_row` whitelist entry, the four starting rows for existing clinics, `create_clinic` creates them for new clinics |
| 2 | `20261114100100_create_visits.sql` | `visits`, `visit_items`, RLS select, indexes `(org_id, contact_id, visited_at desc)`, `(org_id, doctor_id, visited_at desc)`, unique live visit per appointment |
| 3 | `20261114100200_create_invoices.sql` | `invoices`, `invoice_lines`, `invoice_voids`; `forbid_change` triggers; select policies only; unique `(org_id, number)`; unique `invoice_voids (invoice_id)` |
| 4 | `20261114100300_create_payments.sql` | `payments`; checks by kind (sign, method, reverses, reason); `forbid_change`; select only; index `(org_id, contact_id, paid_at)`, `(org_id, invoice_id)`, `(org_id, receipt_no)` (not unique: shared by a group) |
| 5 | `20261114100400_create_review_flags.sql` | `review_flags`, select policy for the clinic, unique `(entity, entity_id, rule)` |
| 6 | `20261114100500_create_money_views.sql` | `v_invoice_state`, `v_contact_balance`, `v_money_numbers_check` (`security_invoker = true`) |
| 7 | `20261114100600_create_record_money.sql` | `record_money(p_table text, p_row jsonb) returns jsonb` (below) |
| 8 | `20261114100700_create_decide_review_flag.sql` | `decide_review_flag(p_id uuid, p_decision text, p_reason text, p_reversing_entity text, p_reversing_id uuid)` |
| 9 | `20261114100800_extend_permissions_money.sql` | `role_templates()` gains the five keys and the Receptionist's `limits.max_discount_pct = 10`; existing roles updated |
| 10 | `20261114100900_create_set_role_money.sql` | `set_role_money(p_role uuid, p_patch jsonb)`: only `billing.*`, `visits.record` and `max_discount_pct`; Owner role cannot lose `billing.review`; audit row |
| 11 | `20261114101000_extend_set_clinic_rules_money.sql` | validates `settings.money` and reason lists `discount`, `void`, `refund`; brand fields; `money_settings_changed` audit |
| 12 | `20261114101100_extend_merge_row_money.sql` | whitelist `payment_methods`, `visits`, `visit_items` with permissions (`settings.clinic`; `visits.record`) |
| 13 | `20261114101200_extend_audit_log_money.sql` | entities and actions of data-model §13; insert policy: money actions need the matching permission |
| 14 | `20261114101300_create_clinic_brand_bucket.sql` | Storage bucket `clinic-brand` (private), policies: clinic members read, `settings.clinic` writes, path `<org_id>/logo.*`, ≤ 512 KB, png/jpeg |
| 15 | `20261114101400_publication_money.sql` | add the eight tables to the PowerSync publication |
| 16 | `20261114101500_extend_admin_console_money.sql` | `admin_money_health(p_org)`; `admin_overview` and `admin_list_clinics` gain money fields ([admin-contract.md](admin-contract.md)) |

## `record_money(p_table text, p_row jsonb) returns jsonb`

Security definer, `search_path = ''`, granted to `authenticated` only.

1. `p_table` ∈ `invoices`, `invoice_lines`, `invoice_voids`, `payments`; otherwise error `bad_table`.
2. Author: `p_row.created_by` must be a `members` row of `p_row.org_id` whose `user_id = auth.uid()`
   (**active or not**); otherwise error `not_author` (the PC parks it in "Needs attention").
3. Shape: required columns present, types parse, amounts within checks, references in the same clinic,
   `currency` = the clinic's currency; otherwise error `bad_row` with the column name.
4. Insert with `on conflict (id) do nothing`; a second void for the same invoice is written to
   `audit_log` (`void_duplicate`) instead (data-model §8). A repeat upload returns `{ "status": "exists" }`.
5. Rules (each broken rule inserts a `review_flags` row, `on conflict do nothing`):

   | Rule | When |
   | --- | --- |
   | `member_disabled` | the author's member row is not active |
   | `no_permission` | the author's role lacks `billing.collect` (payment, deposit, credit_use), `billing.void` (void), `billing.refund` (refund), or `visits.record` (invoice) |
   | `over_discount_limit` | invoice: (line + invoice discounts) ÷ subtotal × 100 > role `max_discount_pct` |
   | `over_refund` | refund: Σ refunds of `reverses_payment_id` > that payment |
   | `void_with_payments` | void: the invoice has payments net ≠ 0 |
   | `totals_mismatch` | the last line of an invoice arrived and Σ lines ≠ the invoice's figures |
   | `licence_expired` | the clinic's latest `subscriptions` row has `ends_on` < the row's date and status not `grace` |

6. Returns `{ "status": "inserted", "flags": ["over_discount_limit"] }`.

The function never refuses a well-formed row for a business rule (constitution III).

## `decide_review_flag(...)`

- Caller needs `billing.review` in the flag's clinic.
- `accepted`: status → accepted, `reason` optional.
- `reversed`: requires `p_reason` and a reversing row (`invoice_voids` or a `refund` payment) that
  already exists in the clinic and points to the flagged row; status → reversed.
- Only `open` flags can be decided (`already_decided`). Writes `audit_log` (`review_accepted` |
  `review_reversed`).

## `merge_row` whitelist (additions)

| Table | Columns | Permission |
| --- | --- | --- |
| `payment_methods` | `code`, `kind`, `name_i18n`, `needs_reference`, `sort`, `is_active` | `settings.clinic` |
| `visits` | `contact_id`, `branch_id`, `doctor_id`, `department_id`, `appointment_id`, `visited_at`, `notes`, `deleted_at` | `visits.record` |
| `visit_items` | `visit_id`, `item_id`, `kind`, `qty`, `site`, `notes`, `deleted_at` | `visits.record` |

## Sync (`powersync/sync-config.yaml`, clinic stream)

Eight new queries (explicit columns, `WHERE org_id IN my_org`): `payment_methods`, `visits`,
`visit_items`, `invoices`, `invoice_lines`, `invoice_voids`, `payments`, `review_flags`. Deploy the
config in the PowerSync dashboard (owner step; the browser-extension prompt is in
`supabase-steps.md`).

## Upload routing (`SynapseConnector`)

| Tables | Path |
| --- | --- |
| `payment_methods`, `visits`, `visit_items` | `merge_row` (deletes refused; soft delete only) |
| `invoices`, `invoice_lines`, `invoice_voids`, `payments` | `rpc('record_money')`; only `put` is sent; `bad_row` / `not_author` → "Needs attention" |
| `review_flags` | never uploaded (`ChangeNotSendable('server_only')`) |

## Errors the app shows

| Code | Message (strings in `MoneyStrings`) |
| --- | --- |
| `not_author` | "This payment was saved by another member's session. Sign in as that member to send it." |
| `bad_row` | "This money entry could not be sent: {column}. Contact support." |
| `already_decided` | "Someone already decided this item." |
| `not_allowed` | "You don't have permission for this." |

## pgTAP (`supabase/tests/money_security.test.sql`)

1. A member cannot `insert`, `update` or `delete` money tables directly (all three refused).
2. Clinic B cannot read clinic A's invoices, payments, review flags (tenant isolation).
3. `record_money` inserts a valid payment; a second call returns `exists`.
4. A discount above the role limit is inserted **and** flagged `over_discount_limit`.
5. A payment by a turned-off member is inserted and flagged `member_disabled`.
6. A row whose `created_by` is another member is refused `not_author`.
7. A row with a negative `payment` amount is refused `bad_row`.
8. Two refunds over the payment: both kept, second flagged `over_refund`.
9. `decide_review_flag` by a receptionist refused; by the owner accepted; reversed without a reversing
   row refused.
10. `v_contact_balance` = invoices − payments for a mixed case (deposit, part payment, credit use,
    refund, void).
11. `set_role_money` refused for a receptionist; owner cannot remove `billing.review` from Owner.
12. `admin_money_health` refused for an owner; works for a platform admin and returns no amounts.

Run through `tool/pgtap_wrap.py` and `execute_sql` in a rolled-back transaction, as for slice 004.
