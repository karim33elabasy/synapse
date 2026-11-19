# Research: Clinic Expenses (014)

The owner asked for a plan that is dependable, fits every polyclinic in Egypt and the Gulf, can be customised, and is
easy to use, above all for the receptionist.

## 1. What the code has today

| Area | Where | State |
|---|---|---|
| Money rows | Server function `record_money(p_table, p_row)`, about 17k characters | Insert-only. It checks the author, keeps rule-breaking rows, and writes `review_flags` (late entry, limit, permission). It covers invoices, invoice lines, voids, payments, cash days, cash day closings and cash transfers. The PC's connector sends those tables through it. |
| Cash day | `lib/features/cash/data/datasources/cash_sql.dart`, `cash_models.dart`, `close_day_sheet.dart`, the closing PDF | Expected cash is opening + cash in + cash out (refunds, negative) − transfers. A late transfer is counted from `server_received_at > closing`. |
| Accounts | `cash_accounts` (drawer per PC, safe, bank, owner, wallet), and the view `account_money` (slice 012) for non-cash money per account and day | — |
| Approvals | `approvals` with kinds discount, refund, void, late_change, overbook and collect; `approver_ok`, `approval_for`; a PIN on the same PC or a request to another PC (slice 007) | — |
| Role limits | `RoleLimits` (`max_discount_pct`, `edit_days_back`, `branch_ids`, `can_approve_up_to_pct`, `max_discount_minor`), `role_template_limits()`, `set_role_money` | — |
| Review flags | `review_flags` | `entity` is one of invoices, invoice_voids or payments. `rule` is read from the live check (it was extended in 012). |
| Files | Private bucket `clinic-brand` with one folder per clinic (the logo) | — |
| Guided steps | `assets/guide/flows.json` with attention flows, from slice 013 | A due recurring expense can be one more flow. |

## 2. Situations in Egyptian and Gulf polyclinics

| # | Situation | What the design does |
|---|---|---|
| E1 | **Petty cash at reception** ("نثرية"): tea and coffee for the clinic, cleaning, a courier, printer paper, water bottles. Several times a day, 20–300 EGP. | A **quick expense** sheet opens from the desk money card and with F8. It offers the reception categories as big chips, an amount, an optional "paid to" with recent names suggested, and Save. It takes three taps plus the amount. The drawer is preset. |
| E2 | **Big bills paid by the owner or accountant**: rent, salaries, electricity, internet, the lab, material suppliers. Paid from the bank, the owner's pocket, a wallet (Vodafone Cash or STC Pay) or the safe. | The full form, with any account for `cash.oversee` or `expenses.manage`, a reference number, a date up to 7 days back, and recurring templates. |
| E3 | **The owner doesn't trust everyone with the drawer.** | Each role has an expense limit (`max_expense`). Above it, an approval is needed: a PIN on the PC or a request. Each category can be marked "reception may use", so reception sees only its petty-cash categories. Every expense shows who recorded it. |
| E4 | **Lab and material bills for a patient or doctor** (dental labs above all). | This slice gives the expense an optional **doctor** tag ("for Dr Sara") and an optional note. A link to a patient or invoice line waits for the lab module (backlog). The doctor tag lets slice 015 show "lab costs" on doctor statements. |
| E5 | **Two shifts on one drawer.** | The expense belongs to the open cash day of the PC, whoever opened it. The closing report lists each expense with who recorded it. |
| E6 | **Gulf VAT**: Saudi Arabia 15 %, UAE 5 %, Bahrain 10 %, Oman 5 %; not Qatar or Kuwait. Egypt has 14 % VAT, but most clinics there do not reclaim it. | A clinic setting, "Record VAT on expenses", is off by default (on by default for SA, AE, BH and OM). When it is on, the full form shows an optional "VAT included" amount and the supplier's tax number. The month page shows the VAT total. Nothing changes for clinics that leave it off. |
| E7 | **Salaries split across the month** (advances, "سلفة"). | Salaries are a category. "Paid to" holds the employee's name. An advance is just an expense with the note "advance". A payroll module is out of scope (backlog). |
| E8 | **Internet and power cuts.** | Recording is fully offline. The photo waits in a local queue. The drawer's expected cash updates at once. |
| E9 | **A wrong expense found days later.** | It is reversed with a reason, as a negative row on today's date and today's cash day. A closed day is never touched. |
| E10 | **Several branches.** | Each expense carries the branch of the PC (or the one picked by the owner). The month page filters by branch. Categories are clinic-wide. |
| E11 | **Monthly fixed bills that change** (electricity). | A template carries the usual amount. When recording, the amount can be changed, with "use this amount from now on" if wanted. |
| E12 | **The licence has ended, or the member was disabled offline.** | The same rules as every money row: the row is kept and flagged, never refused. |

## 3. Decisions

### R1. A dedicated server function `record_expense(p_row)`

- **Decision.** A new security-definer function writes `expenses` rows. It follows `record_money`'s rules:
  - the author is the caller, and stays so even if the member was disabled later;
  - the currency is the clinic's;
  - an id that already exists does nothing (idempotent);
  - a rule-breaking row is kept and a `review_flags` row is written.

  `record_money` is not changed.
- **Rationale.** `record_money` is about 17k characters and holds most of the money logic. Patching it by anchors for a
  new table is the riskiest change we could make. A separate function is short, can be tested on its own, and shares
  the rules through the same helpers (`approver_ok`, the licence check).
- **Alternatives considered.**
  - Patching `record_money` (rejected: risk to payments).
  - Using `merge_row` (rejected: money must be insert-only, and `merge_row` merges fields).

### R2. Expected cash includes drawer expenses (PC and server)

- **Decision.** In `cash_sql.dart`, add `_expenses = COALESCE((SELECT SUM(e.amount_minor) FROM expenses e WHERE
  e.cash_day_id = d.id), 0)`. A reversal row is negative, so the sum is net.
  - `expected = opening + cash_in + cash_out − transfers − expenses`.
  - The closing sheet, the closing report and the PDF gain an "Expenses" line.
  - Late expenses are counted like late transfers.
  - The server's late-entry rule for expenses is: a row whose `cash_day_id` already has a closing gets the flag
    `late_entry`.
- **Rationale.** This meets SC-002, with no false difference.

### R3. Permissions, limits and the approval kind

- **Decision.**
  - Two new permission keys: `expenses.record` and `expenses.manage`, in both the SQL and Dart catalogues.
  - `RoleLimits.maxExpenseMinor` (`max_expense_minor`; 0 or missing means no limit for owners).
  - The role presets:

    | Role | Permissions | `max_expense_minor` |
    |---|---|---|
    | Owner | both | no limit |
    | Accountant | both | 0 |
    | Receptionist | `expenses.record` | 50000 (500 in the currency's major unit; for currencies with 3 decimals the same value means 50) |
    | Cashier | `expenses.record` | 50000 |
    | Branch manager | `expenses.record` | 200000 |

  - Existing clinics' roles are backfilled the same way.
  - Approval kind `expense` (`approvals_kind_check`; amount required). `record_expense` accepts `approval_id` when the
    approval is approved, of kind `expense`, for this entity and with an amount ≥ the row's amount.
- **Rationale.** The model is the same as discounts (slice 007), so it is learned once.

### R4. The categories, and "reception may use"

- **Decision.**
  - `expense_categories` holds:
    - id, org_id;
    - `name_i18n` jsonb ({ar, en}, like payment methods);
    - `preset_key`;
    - `sort`, `is_active`;
    - `desk` (bool: offered in the quick sheet).
  - It is a synced, mutable table written through `merge_row` with `expenses.manage`.
  - The presets have deterministic ids (uuid v5 of org || 'expense_cat|' || key), so two PCs make one row:
    - **with `desk` on:** cleaning, hospitality, courier and transport, office supplies;
    - **the others:** rent, salaries, electricity and water, internet and phone, medical materials, lab, maintenance,
      marketing, government fees, other.

    They are created by `create_clinic` and backfilled for existing clinics.
- **Rationale.** Reception sees four to six relevant chips instead of fourteen. The owner can change which ones (E1,
  E3).

### R5. The receptionist's quick sheet (UX)

- **Decision.**
  - "Record expense" sits on the desk's money card, uses the shortcut F8, and is in the command palette.
  - The quick sheet holds:
    1. Category chips (the categories with `desk` on, most used first, plus "Other…" which opens the full list).
    2. An amount field (numeric, the clinic's digits).
    3. "Paid to" (optional, with the last 10 names suggested).
    4. A note (optional, collapsed).
    5. Photo (optional).
    6. Save.

    The account is this PC's drawer and is shown as a fact, not as a field.
  - Above the limit, the Save label changes to "Ask for approval".
  - The full form (Expenses screen › Add) adds the account, the date, a reference number, a doctor tag and VAT (when the
    clinic records VAT).
- **Rationale.** This meets SC-003 (under 20 seconds) and the owner's "not complicated" for reception.

### R6. Recurring templates

- **Decision.**
  - `expense_templates` holds:
    - category, amount, account, paid_to, note;
    - `day_of_month` (1–28 or 0 = last day);
    - `is_active`.

    It is synced and mutable through `merge_row` with `expenses.manage`.
  - "Due" means: active, today's day ≥ the template's day, and no expense with `template_id` = id and a `spent_at` in
    the current month in the clinic's time zone.
  - The guided steps get a flow `expense_due` (attention, urgency 3, needs `expenses.record`). Its action records from
    the template.
- **Rationale.** Nothing is paid by itself (FR-019), and nothing due is missed (SC-006).

### R7. The bill photo: a local queue, then upload

- **Decision.**
  - The photo is shrunk on the PC to 1600 px on the long side and saved as JPEG at quality 80 into the app's documents
    folder.
  - A device-only table `upload_queue` (path, bucket key, entity, attempts, last_error) holds it, and an uploader
    retries with backoff while online.
  - The new private bucket `clinic-files` uses the path `<org>/expenses/<expense_id>.jpg`. Its policies let members of
    the org read and insert, with no update or delete.
  - `expenses.photo_path` is set by the client in the row, because the path is known in advance, and `photo_uploaded`
    is computed from `upload_queue` locally. Other PCs try to open the path and show "not uploaded yet" when it is
    missing.
  - The shrinking uses the `image` package. It is already in the build (pulled in by `pdf`), so it is declared as a
    direct dependency at the locked version and no new code comes in.
  - **Camera now (owner, 2026-11-19: "do not defer it to 018").** On Android tablets and phones the photo is taken
    straight from the camera with `image_picker` (Flutter team package, a new dependency approved by the owner), and
    can also be picked from the gallery. On Windows, `image_picker` falls back to choosing a file, together with
    `file_selector`, which is already used for the logo. A PC with a webcam takes no picture; a file is picked instead.
    Android needs the camera permission in the manifest; the app asks for it on first use and explains why when it
    is refused.
- **Rationale.** Recording never waits (FR-021). Slice 018 can reuse the queue and the bucket for all attachments.

### R8. The month page

- **Decision.**
  - It is worked out on the PC from synced rows by clinic day (`_clinic_date` rules): payments − refunds, and expenses
    grouped by category.
  - It offers a branch filter, this month and last month, the net, the VAT total (when the clinic records VAT), and a
    "Doctors' shares" placeholder line.
  - It is shown to `cash.oversee`. It works offline from local data and says "as of last sync".
- **Rationale.** The done-when of the slice. The full reports are slice 019.

### R9. Reversal

- **Decision.**
  - `expenses.reverses_expense_id` and `reason`. The amount is the negative of the original. The row goes on today's
    cash day for drawer expenses; for other accounts it is just today's date.
  - The PC allows it to `expenses.manage`, or to the author on the same day while the day is open.
  - The server keeps any reversal and flags the ones that break a rule:
    - a second reversal of the same expense;
    - the reversal of a reversal;
    - an amount that does not match.

    These go to `review_flags` with the rules `bad_reversal` and `no_permission`.
  - A unique partial index on `reverses_expense_id` keeps reversals to one per expense. A second one is caught before
    the insert, kept as a flagged row with `reverses_expense_id` null, and the details hold the target.

### R10. "To review" for expenses

- **Decision.**
  - `review_flags.entity` gains `expenses`.
  - The rules gain `over_expense_limit`, `account_not_allowed` and `bad_reversal`, read from the live checks as in
    012.
  - `decide_review_flag` works for expenses:
    - "Accept" keeps the row;
    - "Reverse" makes the reversing expense.

    It is patched by anchors.

### R11. Customisation summary (owner)

The owner can customise, in Settings › Expenses:

- the categories, with names, order, on or off, and "reception may use";
- the role limits (role editor);
- the recurring templates;
- "Record VAT on expenses";
- the reasons used to reverse an expense (the clinic's reason lists, with a new list `expense_reverse`).

### R12. Languages and hints

Every new text goes through `add_strings.py` and `make_male_arabic`. Every field has `help:`. Save shows its
`disabledReason`. The quick sheet is added to the daily screens of the help rule (slice 013).
