# Data model: Visit, Invoice and Collection (slice 005)

Conventions from slices 002–004 apply to every synced table: `id uuid` made on the PC, `org_id`,
`created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `server_received_at`; mergeable
tables also have `deleted_at` and server-only `field_times`. Same-clinic foreign keys use
`(id, org_id)`. Money is `bigint` minor units (`*_minor`), never decimals (constitution III).

Two kinds of table:
- **Mergeable** (written through `merge_row`, field-level last writer wins): `payment_methods`,
  `visits`, `visit_items`.
- **Money, insert-only** (written only through `record_money`, `forbid_change` trigger, select policy
  only): `invoices`, `invoice_lines`, `invoice_voids`, `payments` (research R1, R2).
- **Server-made**: `review_flags` (written by `record_money` and `decide_review_flag`, synced down,
  read-only on the PC).

## 1. Clinic money settings (existing `organizations.settings`, new `money` key)

```jsonc
{
  "money": {
    "fee_due": "on_visit",          // "on_visit" | "on_arrival"           (FR-008)
    "ask_collect_on_arrival": true, // with on_arrival: show Collect now / Not yet
    "print_slip_on_arrival": false, // FR-024
    "round_minor": 100,             // 1 | 50 | 100 | 500: rounding step of percent discounts (R5)
    "paper": "A5",                  // "A5" | "A4"                          (clarification 3)
    "copies": 1,                    // 1 | 2
    "receipt_header": { "ar": "", "en": "" },   // ≤ 200 each
    "receipt_footer": { "ar": "", "en": "" },   // ≤ 200 each
    "show_balance": true,
    "show_list_price": false
  },
  "reasons": {                      // existing (slice 004), three new lists, same shape
    "discount": [{ "code": "family" }, { "code": "staff" }, { "code": "follow_up" },
                 { "code": "loyal" }, { "code": "doctor_request" }],
    "void":     [{ "code": "wrong_patient" }, { "code": "wrong_service" }, { "code": "entered_twice" }],
    "refund":   [{ "code": "patient_returned" }, { "code": "overcharged" }, { "code": "not_done" }]
  }
}
```

- Absent keys mean the defaults above. `round_minor` default: 100 when the currency has 2 decimals and
  is EGP; 1 otherwise (Gulf currencies with 3 decimals, e.g. KWD, BHD, OMR, use 1 or a step the owner
  picks).
- System reason codes never shown in the lists: `services_changed`, `arrival_undone` (void),
  `review_reversed` (void or refund made from "To review").
- `organizations.brand` (exists in the Master Plan; added if missing): `logo_path`, `phone`, `address`
  in each language. Logo stored in Supabase Storage bucket `clinic-brand` and cached on the PC.
- Written only through `set_clinic_rules` (extended to validate `money` and the three new reason lists).

## 2. `roles` (existing): new permission keys and limit

- Permissions: `visits.record`, `billing.collect`, `billing.void`, `billing.refund`, `billing.review`.
  Defaults: Owner all five; Receptionist `visits.record`, `billing.collect`, `billing.void` (clarification 4).
- `limits.max_discount_pct`: integer 0–100; absent = no limit. Owner absent; Receptionist 10.
- Changed through `set_role_money(p_role, p_patch)` (owner, `settings.clinic`).

## 3. `payment_methods` (new, mergeable)

| Column | Type | Rule |
| --- | --- | --- |
| `code` | text | `cash`, `card`, `instapay`, `wallet`, or `c_<random>` for the owner's own; unique per clinic |
| `kind` | text | `cash` \| `card` \| `transfer` \| `wallet` \| `other` (slice 006 totals by kind) |
| `name_i18n` | jsonb | `{ "ar": …, "en": … }`, each 1–40; system rows may leave it empty and use the glossary |
| `needs_reference` | boolean | the collect step asks for a reference (card slip, transfer id) |
| `sort` | smallint | order of the chips |
| `is_active` | boolean | turned off = not offered; never deleted (payments point to it) |

Deterministic ids for the four starting rows (`DeterministicId.of(org, 'pm:<code>')`), created by
`create_clinic` and by the migration for existing clinics. At least one active method of kind `cash`
must remain (checked on the PC and by `merge_row`'s validation).

## 4. `visits` (new, mergeable)

| Column | Type | Rule |
| --- | --- | --- |
| `contact_id`, `branch_id`, `doctor_id` | uuid | same-clinic FKs |
| `department_id` | uuid null | the doctor's specialty at the time |
| `appointment_id` | uuid null | same-clinic FK; at most one live visit per appointment |
| `visited_at` | timestamptz | when the visit was recorded (device time) |
| `notes` | text null | ≤ 1000 |

## 5. `visit_items` (new, mergeable)

| Column | Type | Rule |
| --- | --- | --- |
| `visit_id` | uuid | same-clinic FK |
| `item_id` | uuid | a catalog item: kind `service` or `diagnosis` |
| `kind` | text | `service` \| `diagnosis` |
| `qty` | smallint | 1–99; 1 for diagnoses |
| `site` | text null | tooth number (FDI `11`–`48`, `51`–`85`) or a body part, ≤ 40 |
| `notes` | text null | ≤ 200 |

A visit must keep at least one live `service` item (FR-003), checked on the PC.

## 6. `invoices` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `number` | text | `CAI-A-I000123` (research R3); unique per clinic |
| `contact_id`, `branch_id` | uuid | same-clinic FKs |
| `doctor_id` | uuid null | the visit's doctor |
| `visit_id` | uuid null | set when made from a recorded visit |
| `appointment_id` | uuid null | set when made at arrival or from a booked visit |
| `replaces_invoice_id` | uuid null | the voided invoice this one replaces (services changed) |
| `currency` | text | the clinic's currency at issue time (ISO 4217) |
| `subtotal_minor` | bigint | Σ lines qty × unit price; ≥ 0 |
| `line_discount_minor` | bigint | Σ line discounts; ≥ 0 |
| `invoice_discount_minor` | bigint | ≥ 0 |
| `invoice_discount_reason_code`, `invoice_discount_reason_text` | text null | required when `invoice_discount_minor > 0` |
| `total_minor` | bigint | subtotal − line discounts − invoice discount; ≥ 0 |
| `payer_share_minor` | bigint | 0 in this slice (insurance is slice 016) |
| `line_count` | smallint | number of lines, 1–60 (lets the server check totals once all lines arrived) |
| `issued_at` | timestamptz | device time |
| `issued_by` | uuid | the member (= `created_by`) |

Checks: `total_minor = subtotal_minor - line_discount_minor - invoice_discount_minor`; the sums of its
lines match (checked by `record_money` once all lines have arrived; see §11).

**Derived status** (`InvoiceStatus.of`, and the server view `v_invoice_state`):

```text
void         when an invoice_voids row exists
paid         when Σ payments on it (payment + credit_use − refunds) = total   (total 0 → paid)
overpaid     when that sum > total
partly_paid  when 0 < sum < total
open         when sum = 0 and total > 0
```

## 7. `invoice_lines` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `invoice_id` | uuid | same-clinic FK |
| `item_id` | uuid null | the service; null only for a typed line with a description |
| `description` | text | the service name at the time, in the screen's language, ≤ 120 |
| `qty` | smallint | 1–99 |
| `site` | text null | copied from the visit item (shown on the receipt) |
| `list_price_minor` | bigint null | the price list's price, null when there was none |
| `unit_price_minor` | bigint | charged price, ≥ 0 |
| `price_source` | text | `rule` \| `typed` \| `edited` (research R4) |
| `discount_minor` | bigint | this line's own discount, 0 … qty × unit |
| `discount_reason_code`, `discount_reason_text` | text null | required when `discount_minor > 0` |
| `invoice_discount_share_minor` | bigint | its share of the invoice discount (largest remainder) |
| `total_minor` | bigint | qty × unit − discount − share; ≥ 0 |
| `doctor_id` | uuid null | for doctor shares (slice 015) |
| `external_cost_minor` | bigint | 0 (lab costs come in slice 1B) |
| `sort` | smallint | line order |

## 8. `invoice_voids` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `invoice_id` | uuid | same-clinic FK; **unique** (a second void of the same invoice from another PC is kept as an audit duplicate: `record_money` stores it in `audit_log` and skips the insert) |
| `reason_code` | text | from the void list, or `services_changed`, `arrival_undone`, `review_reversed` |
| `reason_text` | text null | words at the time, ≤ 200 |
| `voided_by` | uuid | member (= `created_by`) |
| `voided_at` | timestamptz | device time |

The PC allows a void only when the invoice has no payments left (Σ = 0) (FR-020). If a payment
arrived meanwhile from another PC, the server keeps both and flags `void_with_payments`.

## 9. `payments` (new, money, insert-only)

| Column | Type | Rule |
| --- | --- | --- |
| `receipt_no` | text | `CAI-A-R000123`; shared by the rows saved together (research R3) |
| `group_id` | uuid | rows saved together (split payment, credit use pair, refund into credit) |
| `kind` | text | `payment` \| `deposit` \| `refund` \| `credit_use` \| `opening_balance` |
| `contact_id`, `branch_id` | uuid | same-clinic FKs |
| `invoice_id` | uuid null | set for `payment`; set or null for `refund` and `credit_use` (see R8) |
| `payment_method_id` | uuid null | required for `payment`, `deposit` and cash-out `refund`; null for `credit_use` and refund into credit |
| `amount_minor` | bigint | ≠ 0; > 0 for `payment`, `deposit`; < 0 for `refund`; ± for `credit_use` |
| `currency` | text | the clinic's currency |
| `reference` | text null | ≤ 60; required when the method `needs_reference` |
| `reverses_payment_id` | uuid null | required for `refund`; same-clinic FK |
| `reason_code`, `reason_text` | text null | required for `refund` |
| `received_by` | uuid | member (= `created_by`) |
| `paid_at` | timestamptz | device time |
| `cash_day_id` | uuid null | always null in this slice; slice 006 sets it for drawer money |

## 10. `review_flags` (new, server-made, synced)

| Column | Type | Rule |
| --- | --- | --- |
| `entity` | text | `invoices` \| `invoice_voids` \| `payments` |
| `entity_id` | uuid | the money row |
| `rule` | text | `over_discount_limit` \| `no_permission` \| `member_disabled` \| `over_refund` \| `void_with_payments` \| `licence_expired` \| `totals_mismatch` |
| `details` | jsonb | e.g. `{ "limit_pct": 10, "given_pct": 15, "member": "…" }` |
| `status` | text | `open` \| `accepted` \| `reversed` |
| `decided_by`, `decided_at`, `reason` | | set by `decide_review_flag` |
| `reversing_entity`, `reversing_id` | text, uuid null | the void or refund that reversed it |

`unique (entity, entity_id, rule)`: re-uploads never flag twice.

## 11. Views (server) and local queries (PC)

- `v_invoice_state(invoice_id, paid_minor, refunded_minor, status)`: R1 status.
- `v_contact_balance(contact_id, owed_minor)`: Σ non-void invoice totals − Σ payments; > 0 owes,
  < 0 credit (research R8).
- `v_money_numbers_check(org_id, kind, number, n)`: numbers used more than once (admin numbering check).
- The PC runs the same SQL on its local tables (`MoneyQueries`), never a stored balance.
- `totals_mismatch`: `record_money` re-checks an invoice when its last expected line arrives
  (`invoices` carries `line_count`); a mismatch is flagged, never refused.

## 12. `events` (existing): new types

`visit_recorded`, `diagnosis_recorded`, `invoice_issued`, `invoice_voided`, `payment_received`,
`deposit_received`, `payment_refunded`, `credit_used`, `balance_reminded`. Data: ids and minor amounts.

## 13. `audit_log` (existing): new entities and actions

Entities: `visits`, `invoices`, `payments`, `payment_methods`, `review_flags`, `roles`.
Actions: `visit_changed`, `price_typed`, `price_edited`, `discount_given`, `invoice_voided`,
`payment_refunded`, `payment_method_changed`, `money_settings_changed`, `role_money_changed`,
`review_accepted`, `review_reversed`, `void_duplicate`.

## 14. Local-only (PC)

- `local_counters`: two new counters per PC, `invoice:<branch>-<device>` and `receipt:<branch>-<device>`.
- `pdf_cache` is not needed: documents are built on demand.

## Relationships

```text
appointments 1─0..1 visits 1─* visit_items
appointments 1─* invoices (arrival, extra)        visits 1─* invoices
invoices 1─* invoice_lines        invoices 1─0..1 invoice_voids
invoices 1─* payments             payments 1─* payments (refunds via reverses_payment_id)
contacts 1─* invoices, payments   payment_methods 1─* payments
review_flags *─1 (invoices | invoice_voids | payments)
```
