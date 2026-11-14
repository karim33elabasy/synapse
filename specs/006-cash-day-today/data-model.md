# Data model: Cash Day and Today Screen (slice 006)

Conventions as in slices 002–005: `id` made on the PC, `org_id`, stamps, `server_received_at`; mergeable tables add
`deleted_at` and server-only `field_times`; money tables are insert-only, written only through `record_money`,
select policy only, `forbid_change` trigger. Amounts are `bigint` minor units.

## 1. Settings (`organizations.settings.cash`, new key; written by `set_clinic_rules`)

```jsonc
{
  "cash": {
    "difference_threshold_minor": 5000,   // clarification 3; 5000 = 50.00 EGP, 5000 = 5.000 KWD
    "require_open_day": true,             // false: cash opens a day automatically (opening 0) and flags it
    "day_change_hour": 4,                 // 0–6: before this hour the working date is still yesterday
    "float_minor": null,                  // amount to keep in the drawer; null = no transfer suggestion
    "count_helper": true,                 // count with notes and coins
    "hidden_denominations": [],           // minor values hidden from the helper, e.g. [25]
    "print_closing": true,
    "check_methods": ["card", "transfer"],// method kinds that get a "matches" tick at closing
    "today_home": "receptionists"         // "receptionists" | "everyone"
  }
}
```

Defaults by currency (from the country preset): threshold 50 main units for 2-decimal currencies, 5 main units for
3-decimal currencies; denominations per currency in `core/region` (research R4).

## 2. `cash_accounts` (new, mergeable)

| Column | Type | Rule |
| --- | --- | --- |
| `branch_id` | uuid | same-clinic FK |
| `kind` | text | `drawer` \| `safe` \| `bank` \| `owner` \| `wallet` |
| `name_i18n` | jsonb | `{ar, en}`, each 1–60; a drawer may be empty (shown as "Drawer · PC A") |
| `device_id` | uuid null | set for a `drawer` (its PC); unique live per device |
| `is_active` | boolean | |

A clinic starts with one `owner` account ("Owner"). Each PC's drawer: id `DeterministicId.of(org, 'drawer:<device>')`.

## 3. `cash_days` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `branch_id`, `cash_account_id` | uuid | the drawer; same-clinic FKs |
| `device_id` | uuid | the PC (= the drawer's) |
| `business_date` | date | the working date chosen at opening (research R5) |
| `opening_minor` | bigint | ≥ 0, counted blind |
| `previous_closing_minor` | bigint null | the drawer's last closing counted amount, shown after the count |
| `opening_difference_reason` | text null | required when `opening ≠ previous_closing`, ≤ 200 |
| `count_details` | jsonb | denomination counts, `{ "20000": 3, "5000": 1 }` (optional) |
| `opened_by` | uuid | member |
| `opened_at` | timestamptz | device time |
| `auto_opened` | boolean | opened by a cash payment when `require_open_day` is off |

Unique `(device_id, business_date)`. A day is open while it has no `cash_day_closings` row.

## 4. `cash_day_closings` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `cash_day_id` | uuid | **unique** |
| `counted_minor` | bigint | ≥ 0, typed before the expected amount is shown |
| `expected_minor` | bigint | snapshot the PC computed (research R3) |
| `difference_minor` | bigint | `counted − expected` |
| `difference_reason` | text null | required when difference ≠ 0, ≤ 200 |
| `method_totals` | jsonb | `[{method_id, kind, count, total_minor, matches: true|false|null}]` |
| `count_details` | jsonb | denomination counts |
| `closed_by` | uuid | member (`cash.oversee` when not the day's PC) |
| `closed_at` | timestamptz | device time |
| `closed_elsewhere` | boolean | closed from another PC by the owner (FR edge case "PC replaced") |

## 5. `cash_transfers` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `cash_day_id` | uuid | the open day the cash left |
| `from_account_id` | uuid | the drawer |
| `to_account_id` | uuid | a `bank`, `safe`, `owner` or `wallet` account |
| `amount_minor` | bigint | > 0 for a transfer; < 0 for a reversal |
| `note` | text null | ≤ 200 |
| `reverses_transfer_id` | uuid null | set on a reversal (with `reason`) |
| `reason` | text null | required on a reversal |
| `moved_by` | uuid | member |
| `moved_at` | timestamptz | device time |

## 6. `payments` (existing): `cash_day_id` now set

Set on the PC for every payment, deposit and refund saved while the PC has an open day; FK to `cash_days`. Null for
`credit_use` and for rows made before slice 006.

## 7. `review_flags` (existing): new rules

`late_entry`, `cash_difference`, `expected_mismatch`, plus `entity` gains `cash_days`, `cash_day_closings`,
`cash_transfers`.

## 8. Views

- `v_cash_day(cash_day_id, opening_minor, cash_in_minor, cash_out_minor, transfers_minor, expected_minor, closed)`.
- `v_cash_day_late(cash_day_id, entity, entity_id)`: rows whose `server_received_at` is later than their day's
  closing.
- The PC runs the same arithmetic locally (`CashSql`).

## 9. Local only (PC)

- `guided_steps(id = '<flow>:<ticket>:<step>', state = 'done'|'skipped', at)`: ticks of the colleague panel.
- `device_settings['brand_logo']`: path of the cached logo file and its source path.

## 10. Events and audit

- Events: `cash_day_opened`, `cash_day_closed`, `cash_transfer`, `balance_reminded` (patient history, slice 005
  carry-over). Cash events have no patient: they go to `audit_log` only.
- Audit actions: `cash_day_opened`, `cash_day_closed`, `cash_transfer_made`, `cash_transfer_reversed`,
  `cash_settings_changed`, `diagnosis_changed`.

## 11. Permissions (`roles.permissions`)

`cash.manage` (Owner, Receptionist), `cash.oversee` (Owner).
