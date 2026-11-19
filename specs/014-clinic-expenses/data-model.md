# Data Model: Clinic Expenses (014)

## Server and sync

### `expense_categories` (new, synced, written through merge_row with `expenses.manage`)

| Column | Type | Rules |
|---|---|---|
| id | uuid pk | presets: uuid v5 of `org || 'expense_cat|' || preset_key` |
| org_id | uuid not null | RLS: the caller's clinic |
| name_i18n | jsonb not null | `{"ar": 1–40 characters, "en": 1–40 characters}` (at least one) |
| preset_key | text null | `^[a-z_]{2,30}$`, unique per clinic |
| sort | smallint not null default 0 | |
| desk | boolean not null default false | offered in the receptionist's quick sheet |
| is_active | boolean not null default true | |
| standard columns | | created_* / updated_* / device_id / deleted_at / server_received_at / field_times |

- Presets created by `create_clinic` and backfilled for existing clinics:

  | Category | Arabic name | `desk` |
  |---|---|---|
  | cleaning | نظافة | yes |
  | hospitality | ضيافة | yes |
  | courier | مواصلات ومندوب | yes |
  | office | أدوات مكتبية | yes |
  | rent | إيجار | no |
  | salaries | مرتبات | no |
  | utilities | كهرباء ومياه | no |
  | internet | نت وتليفون | no |
  | medical_materials | خامات طبية | no |
  | lab | معامل | no |
  | maintenance | صيانة | no |
  | marketing | دعاية | no |
  | government | رسوم حكومية | no |
  | other | أخرى | no |

- A category is never deleted; it is turned off with `is_active = false`.

### `expenses` (new, synced, insert-only through `record_expense`)

| Column | Type | Rules |
|---|---|---|
| id | uuid pk | made on the PC |
| org_id | uuid not null | |
| branch_id | uuid not null | FK `(branch_id, org_id)` |
| category_id | uuid not null | FK `(category_id, org_id)` expense_categories |
| amount_minor | bigint not null | > 0 for an expense; < 0 only for a reversal (= − the original) |
| currency | text not null | = the clinic's currency |
| account_id | uuid not null | FK `(account_id, org_id)` cash_accounts |
| cash_day_id | uuid null | required when the account is a drawer; FK cash_days |
| paid_to | text null | ≤ 80 characters |
| note | text null | ≤ 300 characters |
| reference | text null | ≤ 40 characters |
| doctor_id | uuid null | FK doctors (lab or material costs for a doctor, research E4) |
| vat_minor | bigint null | ≥ 0 and ≤ abs(amount_minor); only when the clinic records VAT |
| supplier_tax_no | text null | ≤ 30 characters |
| template_id | uuid null | FK expense_templates |
| approval_id | uuid null | FK approvals (kind `expense`) |
| reverses_expense_id | uuid null | FK expenses; unique where not null |
| reason | text null | required for a reversal, ≤ 200 characters |
| photo_path | text null | `<org>/expenses/<id>.jpg` in bucket `clinic-files` |
| spent_at | date not null | the clinic day it is counted on |
| recorded_by | uuid not null | the member |
| created_at, created_by, device_id, server_received_at | | standard; no updated_* columns change, because rows are never updated |

- `record_expense(p_row jsonb) returns jsonb` returns `{id, flags[]}` and works as follows:
  - **Who may write.** The author must be the caller; otherwise the call fails with `not_author`.
  - **A second save.** A row whose id already exists returns it with nothing done.
  - **Checks that refuse the row.** The function raises `bad_row` for:
    - a currency that is not the clinic's;
    - an account or category from another clinic;
    - a drawer account with no `cash_day_id`;
    - an amount ≤ 0 that is not a reversal;
    - a reversal whose amount is not the negative of the original.
  - **Rules that keep the row.** A row that breaks a rule is still inserted, and each broken rule writes one
    `review_flags` row (entity `expenses`):

    | Rule | When |
    |---|---|
    | `no_permission` | no `expenses.record` |
    | `member_disabled` | the member was disabled |
    | `licence_expired` | the licence has ended |
    | `over_expense_limit` | above `max_expense_minor` with no valid approval |
    | `account_not_allowed` | a non-drawer account without `cash.oversee` or `expenses.manage`, or another PC's drawer |
    | `late_entry` | the cash day has a closing |
    | `bad_reversal` | a second reversal, or the reversal of a reversal |
- The view `v_cash_position` (if present) and the server's closing checks count `sum(expenses.amount_minor)` by
  `cash_day_id`.
- RLS: select for the caller's clinic. There are no direct writes.

### `expense_templates` (new, synced, merge_row with `expenses.manage`)

| Column | Type | Rules |
|---|---|---|
| id, org_id, branch_id | | |
| category_id | uuid not null | |
| amount_minor | bigint not null | > 0 |
| account_id | uuid not null | |
| paid_to, note | text | ≤ 80 and ≤ 300 characters |
| day_of_month | smallint not null | 0 (last day) or 1–28 |
| is_active | boolean not null default true | |
| standard columns | | |

### Changes to existing objects

- **Permissions catalogue:** add `expenses.record` and `expenses.manage`.
- **Roles:**
  - `role_template_limits` gains `max_expense_minor`: receptionist 50000, cashier 50000, branch_manager 200000,
    accountant 0, owner none.
  - Role presets get the permissions (research R3), and existing clinics are backfilled.
  - `set_role_money` accepts `max_expense_minor` (≥ 0).
- **Approvals:** `approvals_kind_check` adds `expense`, and `approvals_amount_kind` requires an amount for `expense`.
  `approver_ok` needs `expenses.manage` for kind `expense`.
- **Review flags:**
  - `review_flags_entity_check` adds `expenses`.
  - `review_flags_rule_check` adds `over_expense_limit`, `account_not_allowed` and `bad_reversal`.
  - `reversing_entity` adds `expenses`.
  - `decide_review_flag` reverses an expense by inserting the reversal.
- **Clinic rules (`set_clinic_rules`):**
  - `expenses.record_vat` (boolean; default true for SA, AE, BH and OM, otherwise false);
  - the reason list `expense_reverse`.
- **Storage:** private bucket `clinic-files` (JPEG or PNG, at most 2 MB). Members of the clinic may select and insert
  under `<org>/`. There is no update or delete.
- **Sync:** streams for `expense_categories`, `expenses` and `expense_templates`.

## On the PC

- **`upload_queue`** is device-only and holds:
  - id, bucket, path;
  - local_path, entity, entity_id;
  - attempts, last_error, created_at.
- **The cash SQL** adds `_expenses` and `expected = opening + cash_in + cash_out − transfers − expenses`. Late expenses
  count like late transfers.
- **`RoleLimits.maxExpenseMinor`** is an `int?`, where 0 or null means no limit.
- **Domain entities:**
  - `ExpenseCategory`;
  - `Expense`, with `isReversal`, `reversedBy` (worked out), `photoState` (none, waiting, uploaded);
  - `ExpenseTemplate`, with `dueOn(month)` and `isDue(today, recorded)`;
  - `MonthSummary` (income, refunds, expenses by category, VAT, net, last month).
