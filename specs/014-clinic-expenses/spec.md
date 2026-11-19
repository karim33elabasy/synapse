# Feature Specification: Clinic Expenses

**Feature Branch**: `014-clinic-expenses`

**Created**: 2026-11-19

**Status**: Draft

**Input**: User description: "014"

## Sources

- **Master Plan §12, slice 014.** "Expenses: categories, expenses, recurring, bill photo. Done when net income is correct
  for a test month." It is the first slice of Release 1B (full accounts).
- **Master Plan §7.9 Expenses.** Each expense has a category, an amount, the account it was paid from, who it was paid
  to, a note and an optional photo of the bill. Categories are the clinic's own (rent, salaries, materials, lab,
  utilities). A recurring expense can be repeated monthly with one tap.
- **Master Plan §6.6.** `expense_categories (name, is_active)`. `expenses` holds `branch_id, category_id, amount,
  cash_account_id, cash_day_id null, description, paid_to, spent_at` and `reverses_expense_id null`. The table is
  insert-only. The cash position is opening + payments in − expenses − payouts − transfers, worked out per cash day.
- **Master Plan §7.8 Cash day.** Expected cash at closing is opening + cash payments − cash expenses − payouts. A
  closed day cannot be changed; a correction goes on a later day. Every expense carries the id of the day it was taken
  in.
- **Master Plan §1.1.** Until the inventory and lab module exists, materials and lab bills are recorded as expenses.
- **Master Plan §2, principle 4.** Money is never edited. A mistake is fixed by a reversing entry with a written
  reason.
- **Decision log §5.4.** "مصروفات العيادة ببنود تحددها العيادة" (the clinic's expenses, under items the clinic sets).
  Every payment method is tied to where the money goes, so the day's closing comes out right.
- **Roles (§3).** The accountant records expenses. The cash permission already includes "record expense".

## Baseline: what the app already has

| Already in the app | Gap this slice closes |
|---|---|
| Cash day per drawer (slice 006): open, blind count, close, transfers, late entries, a difference sent to "To review". Expected cash = opening + cash in − refunds − transfers. | Expenses are not part of expected cash. Money spent from the drawer (tea, cleaning, a courier) makes the count look short. |
| Money accounts (drawer, safe, bank, owner, wallet), and payment methods tied to an account (slice 012). | Nothing can be paid out of these accounts except by transfer. |
| Roles with limits and approval requests (slice 007): discount, refund, void, late change, overbook, collect. | There is no expense limit and no expense approval. |
| "To review" (review flags): the server keeps a money row that breaks a rule and flags it. | It has no expense rules. |
| Account totals per day for non-cash methods (slice 012). | Expenses paid from a bank or wallet are not shown. |

## Clarifications

### Session 2026-11-19

The owner asked that every slice suit polyclinics in Egypt and the Gulf and be ready for production. These were
decided on that basis, following earlier slices:

- **Q: Who records an expense, and how big can it be?** → A:
  - A member with the new permission `expenses.record` records expenses.
  - Each role has a limit, `max_expense` (an amount per expense, in the clinic's currency; 0 means no limit). A
    receptionist typically pays small items from the drawer (tea, cleaning, a courier). An expense above the limit
    needs an approval from someone with `expenses.manage`, the same way as a discount above the limit (slice 007).
  - An expense sent anyway, offline or by a changed app, is kept and flagged in "To review".
- **Q: Which accounts can an expense be paid from?** → A: The drawer of this PC (it goes into today's cash day), the
  safe, the bank, the owner's pocket or a wallet. Only members with `cash.oversee` or `expenses.manage` may pay from an
  account other than their own drawer.
- **Q: How is a mistake fixed?** → A: By "Reverse" with a written reason. This makes a negative row on today's date
  (on today's cash day when it was a drawer expense). The original is never changed. Only `expenses.manage` may
  reverse, or the person who recorded it, the same day, before the day is closed.
- **Q: What does "recurring" mean?** → A: A template (rent, salaries, internet, electricity) with a category, an amount,
  an account, who it is paid to and a day of the month. Templates that are due show on the expenses screen and as a
  step in "Next steps" for members with `expenses.record`. One tap records the expense with the template's values,
  which can be changed before saving. Nothing is ever paid by itself.
- **Q: Bill photo?** → A: Optional. It is taken with the camera on a tablet, or picked from a file on a PC. It is kept
  on the PC and uploaded when the internet is there, so recording an expense never waits for it. Viewing a photo needs
  the internet unless it was taken on this PC. Here a photo belongs to one expense, and the camera works now on tablets
  (the owner asked not to wait for slice 018).
- **Q: "Net income for a test month"?** → A: A month page: income (payments − refunds) − expenses = net, per branch,
  with expenses split by category. Doctor shares are added in slice 015, and this page leaves a line for them. The
  full reports are slice 019.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Record an expense from the drawer (Priority: P1)

The receptionist pays the cleaner 150 from the drawer. She opens Expenses (or presses the shortcut on the desk), picks
"Cleaning", types 150 and "Om Ahmed", and saves. The drawer's expected cash drops by 150 at once, and at closing the
count matches.

**Why this priority**: Money leaves the drawer every day in Egyptian clinics (tea, cleaning, couriers, small supplies).
Without this, every closing shows a false shortage and the "difference" reason becomes meaningless.

**Independent Test**: Open the day with 1,000, collect 600 cash, record a 150 expense and close. Expected is 1,450 and
the closing report lists the expense.

**Acceptance Scenarios**:

1. **Given** an open cash day on this PC, **When** the receptionist records a 150 cash expense, **Then** the money card
   on the desk shows expected cash 150 lower, and the expense is on the day's closing report under "Expenses".
2. **Given** no open cash day on this PC, **When** she tries to pay from the drawer, **Then** she is told to open the day
   first, with a button that opens it. Other accounts still work for members allowed to use them.
3. **Given** the PC is offline, **When** she records an expense, **Then** it saves at once, counts in the day, and is
   sent when the internet returns.
4. **Given** the amount is above her role's limit, **When** she saves, **Then** she is asked for an approval (a PIN on
   the same PC or a request to a manager), exactly like a discount above the limit.
5. **Given** the expense was recorded by mistake, **When** a manager presses "Reverse" with a reason, **Then** a negative
   row is added on today's date. Both rows show in the list, linked, and the day's expected cash goes back up.

---

### User Story 2 - Categories the clinic sets (Priority: P1)

The owner keeps the clinic's own list of expense categories. A new clinic starts with a suggested list in plain words:
rent, salaries, electricity and water, internet and phone, cleaning, hospitality (tea and coffee), medical materials,
lab, maintenance, marketing, government fees, and other. The owner renames, adds, reorders or turns off categories.

**Why this priority**: The month page and every report group expenses by category; wrong or vague categories make the
net figure useless.

**Independent Test**: A new clinic sees the suggested categories. The owner renames "Lab" to "معامل الأسنان" and turns
off "Marketing". New expenses offer the new name and no longer offer "Marketing". Old expenses keep their category.

**Acceptance Scenarios**:

1. **Given** a new clinic, **When** the owner opens Settings › Expenses, **Then** the suggested categories are there,
   named in the clinic's language.
2. **Given** a category used by past expenses, **When** the owner turns it off, **Then** it is no longer offered, but
   past expenses and the month page still show it.
3. **Given** a member without `expenses.manage`, **When** she opens the settings, **Then** the categories are read-only.

---

### User Story 3 - Pay from the bank, the safe or the owner (Priority: P2)

The accountant records the monthly rent paid by bank transfer, and the owner records a doctor's lab bill he paid in
person. Neither touches the drawer. Each expense shows on its account's totals for the day.

**Why this priority**: The big expenses of a polyclinic are paid outside the drawer. Without them, the month's net is
wrong.

**Independent Test**: Record rent 20,000 from the bank and a lab bill of 800 from "owner". The drawer's expected cash
does not change. The account totals show −20,000 (bank) and −800 (owner) for the day.

**Acceptance Scenarios**:

1. **Given** a member with `cash.oversee`, **When** she records an expense, **Then** she can choose any active money
   account of the clinic. A receptionist without it sees only her own drawer.
2. **Given** an expense from the bank, **When** it is saved, **Then** it needs no open cash day and does not appear on
   any drawer's closing.
3. **Given** an expense paid by bank transfer, **When** she records it, **Then** she can add the transfer's reference
   number, which shows on the expense.

---

### User Story 4 - Recurring expenses (Priority: P2)

The owner sets "Rent, 20,000, bank, Haj Mahmoud, day 1" and "Internet, 600, bank, WE, day 10". On the 1st, "Next steps"
on the accountant's desk shows "Rent is due: 20,000", and the expenses screen lists it under "Due". One tap records it,
with every field filled and still changeable.

**Why this priority**: Rent, salaries and bills repeat every month; typing them again is slow and easy to forget.

**Independent Test**: Set a template due today. It shows as due. "Record" saves it, and it stops showing as due for
this month. Next month it shows again.

**Acceptance Scenarios**:

1. **Given** a template due on day 1, **When** the date is the 1st or later in the month and it has not been recorded
   this month, **Then** it shows as due, with how many days late.
2. **Given** it was recorded this month, **When** the list refreshes, **Then** it is no longer due until next month.
3. **Given** the accountant changes the amount while recording (the electricity bill varies), **When** she saves,
   **Then** the template keeps its usual amount unless she ticks "Use this amount from now on".
4. **Given** a template is paused, **When** its day comes, **Then** it does not show as due.

---

### User Story 5 - The month at a glance (Priority: P2)

The owner opens "This month": income (payments − refunds), expenses by category and the net, for the whole clinic or
one branch, with last month beside it. Each category opens its list of expenses.

**Why this priority**: The done-when of the slice is "net income is correct for a test month". The owner needs the
figure without exporting anything.

**Independent Test**: In a test month with known payments, refunds and expenses, the page shows exactly the expected
income, expenses, net, and per-category totals, per branch and in total.

**Acceptance Scenarios**:

1. **Given** a month with payments of 50,000, refunds of 2,000 and expenses of 31,000, **When** the owner opens the
   month, **Then** income is 48,000, expenses 31,000 and net 17,000.
2. **Given** a reversed expense, **When** the month is shown, **Then** the original and its reversal cancel out.
3. **Given** two branches, **When** the owner picks one branch, **Then** only that branch's income and expenses are
   counted.
4. **Given** slice 015 is not built yet, **When** the page shows, **Then** a "Doctors' shares" line says "Coming with
   doctor accounts" instead of a number, so nobody mistakes the figure for profit after doctors.
5. **Given** a member without `cash.oversee`, **When** she opens the app, **Then** the month page is
   not offered.

---

### User Story 6 - The bill photo (Priority: P3)

When recording an expense, the receptionist can attach a photo of the bill (the camera on a tablet, a file on a PC). The
expense saves at once. The photo goes up when the internet is there, and the expense shows a small "photo waiting"
mark until it has.

**Why this priority**: It is useful for checking and for the accountant, but no expense must wait for it.

**Independent Test**: Offline, record an expense with a photo. It saves at once with "photo waiting". When back online
the photo uploads by itself, and another PC can open it.

**Acceptance Scenarios**:

1. **Given** a photo larger than 2 MB, **When** it is attached, **Then** it is shrunk to a readable size (about 1600 px
   on the long side) before it is kept.
2. **Given** the upload failed, **When** the internet returns, **Then** it retries by itself. The expense never shows as
   failed because of the photo.
3. **Given** another PC, **When** someone opens the expense, **Then** the photo opens (online), or shows "Photo on PC A,
   not uploaded yet".

---

### Edge Cases

- **The day was closed before the expense synced** (it was recorded offline on another PC). The expense is kept, listed
  as a late entry on that closing, and flagged in "To review", like a late payment.
- **The amount is zero or negative.** It is refused on the PC. Only a reversal makes a negative row, and it is made by
  the "Reverse" action, never typed.
- **A reversal of a reversal.** Not allowed. To undo a wrong reversal, record the expense again.
- **The account was turned off later.** Old expenses keep their account. New expenses cannot use it.
- **Currency.** The clinic's currency, in minor units. EGP has 2 decimals; BHD, KWD and OMR have 3.
- **The expense date.** It defaults to today and can be set up to 7 days back by members whose role allows editing
  that far back (the existing `edit_days_back` limit). A drawer expense always belongs to the open cash day,
  whatever date it is marked with.
- **A member is disabled while offline.** Their expenses still upload and are flagged for review, never refused.
- **A licence that has ended.** Recording is blocked like every other write. Reading the list and the month page still
  works.
- **Arabic and English.** All texts exist in Egyptian Arabic (female and male address), Gulf Arabic, Modern Standard
  Arabic and English. Amounts use the clinic's digits setting.

## Requirements *(mandatory)*

### Functional Requirements

**Categories**

- **FR-001**: The clinic MUST have its own list of expense categories, each with a name, an order and on or off.
- **FR-002**: A new clinic MUST start with these suggested categories: rent, salaries, electricity and water, internet
  and phone, cleaning, hospitality, medical materials, lab, maintenance, marketing, government fees and other.
- **FR-003**: Members with `expenses.manage` MUST be able to add, rename, reorder and turn off categories. A category in
  use MUST NOT be deleted, only turned off.

**Recording**

- **FR-004**: A member with `expenses.record` MUST be able to record an expense with:
  - a category;
  - an amount greater than zero;
  - the account it was paid from;
  - who it was paid to (optional, up to 80 characters);
  - a note (optional, up to 300 characters);
  - a reference number (optional, up to 40 characters);
  - the date, from today to 7 days back, within the role's `edit_days_back` limit;
  - an optional bill photo.
- **FR-005**: A drawer expense MUST belong to this PC's open cash day and lower that day's expected cash. Without an
  open day, paying from the drawer MUST be blocked, with a way to open the day.
- **FR-006**: Members without `cash.oversee` or `expenses.manage` MUST only pay from their own drawer.
- **FR-007**: Recording MUST work offline. The expense counts in the day at once and syncs later.
- **FR-008**: An expense above the role's `max_expense` MUST need an approval from a member with `expenses.manage`. The
  approval works the same way as discount approvals (slice 007): a PIN on the same PC, or a request to another PC.
- **FR-009**: The server MUST keep every well-formed expense from a clinic member, even when it breaks a rule. A rule
  broken here flags the expense in "To review":
  - above the limit without approval;
  - no permission;
  - paid from a closed day;
  - an account the member may not use;
  - the member disabled;
  - the licence ended.
- **FR-010**: Saving an expense twice MUST have no effect (one row per id).

**Correcting**

- **FR-011**: Expenses MUST never be edited or deleted. A mistake MUST be corrected by "Reverse", which needs a written
  reason (picked from the clinic's reasons, or typed) and adds a negative row on today's date, linked to the original.
- **FR-012**: Only members with `expenses.manage`, or the person who recorded the expense on the same day while its
  cash day is open, MUST be able to reverse it. An expense MUST be reversed at most once, and a reversal MUST NOT be
  reversed.

**Cash day and accounts**

- **FR-013**: The cash day's expected cash, its closing screen and its printed closing report MUST include the day's
  drawer expenses (and their reversals) as their own line.
- **FR-014**: An expense that reaches the server after its cash day was closed MUST be kept, listed as a late entry on
  that closing and flagged, like a late payment.
- **FR-015**: Each non-drawer account's day totals MUST include the expenses paid from it.

**Recurring**

- **FR-016**: Members with `expenses.manage` MUST be able to keep recurring templates. Each template holds:
  - a category, an amount, an account and who it is paid to;
  - the day of the month, 1 to 28, or "last day";
  - an optional note;
  - whether it is active or paused.
- **FR-017**: A template MUST show as due from its day until an expense is recorded from it in that month. It shows on
  the expenses screen and as a step in "Next steps" for members who can record it.
- **FR-018**: Recording from a template MUST prefill every field and allow changes before saving. The template's amount
  MUST change only when the member asks for it.
- **FR-019**: Nothing MUST be recorded automatically from a template.

**Photo**

- **FR-020**: An expense MAY have one bill photo. It MUST be:
  - shrunk to about 1600 px on the long side before it is kept;
  - kept on the PC;
  - uploaded in the background when the internet is there, with automatic retries.
- **FR-021**: Recording MUST NOT wait for the photo. The expense MUST show "photo waiting" until the upload is done.
  Another PC MUST open the photo once it is uploaded.

**The month**

- **FR-022**: A month page MUST show, for the whole clinic or one branch:
  - income: payments minus refunds, by clinic day;
  - expenses by category and in total;
  - net income;
  - the same figures for last month.

  It MUST be shown to members with `cash.oversee` (the owner has every permission).
- **FR-023**: The month page MUST show a "Doctors' shares" line marked as coming with doctor accounts (slice 015), so
  the net is not read as profit after doctors.
- **FR-024**: Every total MUST be worked out from the rows (never stored) and MUST match the sum of the expenses listed
  under it.

**Lists and access**

- **FR-025**: The expenses screen MUST list expenses newest first. It MUST filter by date range, branch, category,
  account and who recorded them, show the total of what is listed, and mark reversed and reversal rows.
- **FR-026**: The desk MUST offer "Record expense" to members with `expenses.record`.
- **FR-027**: All texts MUST exist in the five language variants. Every field MUST have a "What is this?" hint, and a
  disabled Save button MUST name what is missing (slice 013 rules).

### Key Entities

- **Expense category.** Belongs to the clinic. It has a name in the clinic's languages, an order, on or off, and a
  suggestion key (rent, salaries…) for the starting list.
- **Expense.** It is insert-only and holds:
  - the branch, category, amount (minor units, above zero) and account;
  - the cash day, for drawer expenses;
  - who it was paid to, a note and a reference;
  - the date it was spent;
  - who recorded it and the device;
  - the approval, when one was needed;
  - the recurring template it came from, if any;
  - for a reversal: the expense it reverses, its reason and a negative amount.
- **Recurring expense template.** It holds a category, an amount, an account, who it is paid to, a day of the month, a
  note and active or paused.
- **Bill photo.** It belongs to one expense. It is kept on the PC with an upload state (waiting, uploaded) and has a
  place in the clinic's file store once uploaded.
- **Role limit `max_expense`.** It belongs to each role and works alongside the existing money limits.
- **Permissions.**
  - `expenses.record`: record expenses.
  - `expenses.manage`: categories, templates, reversing, approving and paying from any account.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For a test month with known payments, refunds and expenses across two branches, the month page shows
  exactly the expected income, expenses per category, total and net, per branch and for the clinic.
- **SC-002**: A drawer expense lowers the day's expected cash by exactly its amount. A day with expenses closes with no
  false difference.
- **SC-003**: A receptionist records a small drawer expense in under 20 seconds.
- **SC-004**: An expense recorded offline on one PC appears on the other PCs, and in the month page, within a minute of
  reconnecting. None is lost or doubled.
- **SC-005**: 100% of expenses above a role's limit either carry an approval or are flagged in "To review". None is
  refused by the server.
- **SC-006**: A recurring template is recorded in one tap plus Save, and no due template goes unseen on its day by a
  member who can record it.
- **SC-007**: A bill photo never delays saving. 100% of photos taken offline upload by themselves within 5 minutes of
  the internet returning.

## Assumptions

- **The approval flow.** Slice 007's approvals are reused, with a new kind `expense`. No new approval screen is needed.
- **Who gets the permissions.** The owner role gets both new permissions. The accountant preset gets both. Reception
  gets `expenses.record` with `max_expense` 500 EGP (or the same value in the clinic's currency), so small drawer
  expenses need no approval. The cashier preset gets `expenses.record` with the same limit. Owners can change all of
  these in the role editor.
- **The month page.** It is a light first version: no export, no charts beyond simple bars, and no doctor shares (slice
  015). The full reports are slice 019.
- **Where photos are stored.** They go in the existing clinic file storage used for logos, under a per-clinic path.
  Size and kind are checked on upload (JPEG or PNG, at most 2 MB after shrinking).
- **Salaries.** Salaries are recorded here as an expense category. A payroll module is out of scope.
- **Doctor payouts.** Payouts to doctors are not expenses. They come in slice 015 and lower cash the same way.
