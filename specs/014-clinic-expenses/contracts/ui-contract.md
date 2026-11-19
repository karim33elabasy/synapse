# UI contract: Clinic Expenses (014)

## Quick expense (receptionist), from the desk money card, F8 or the command palette

- A sheet (not a page) titled "Record an expense · from this PC's drawer".
- **Category chips.** Categories with `desk` on, ordered by how often this member used them in the last 30 days, then
  by `sort`. A last chip "Other…" opens the full list.
- **Amount.** A large field with the clinic's digits and currency suffix. Enter saves.
- **Paid to.** Optional, with the last 10 names used by this clinic suggested.
- **Note.** Optional, behind "Add a note".
- **Photo.** Optional, behind "Add a photo of the bill". On a tablet it offers "Take a photo" (camera) and "Choose
  from gallery"; on a PC it offers "Choose a file". It shows a thumbnail with "Remove".
- **Save.**
  - It is disabled with a reason ("Choose what it was for", "Write the amount").
  - It reads "Ask for approval (limit 500)" when the amount is above the role's limit, and then opens the approval
    dialog (PIN on this PC, or send a request).
- **After saving.** A toast says "Expense saved · drawer now expects 1,450 EGP", with Undo for 10 seconds. Undo makes
  the reversal with the reason "Entered by mistake" while the day is open. The money card updates at once.
- **No open day.** The sheet says "Open the cash day first" and has an "Open the day" button.

## Expenses screen (`/expenses`, in the rail for `expenses.record`)

- The header is "Expenses", with "Add expense" (the full form) and "This month" (the month page, for `cash.oversee`).
- **Due recurring.** A strip at the top lists templates that are due: name, amount, "due since 3 days" and a
  "Record" button.
- **Filters.** Date range (today, this week, this month, a custom range), branch, category, account and recorded by.
- **List.** Newest first. Each row shows the category chip, the amount, the account, who it was paid to, who recorded
  it and the time.
  - Rows show marks for "Reversed", "Reversal", "Photo waiting" and "To review".
  - The total of what is listed is at the bottom.
- **Row details.** A side panel with every field, the photo (opened from the cloud, or "on PC A, not uploaded yet"),
  the linked reversal, and "Reverse…" (with a reason picked from the clinic's list, or typed).

## Full form ("Add expense", for `expenses.record`; account choice for `cash.oversee` or `expenses.manage`)

- The quick-sheet fields, plus:
  - account: a segmented list of active accounts, defaulting to this PC's drawer;
  - date: today back to `edit_days_back`, at most 7 days;
  - reference;
  - "For a doctor" (optional);
  - VAT included and the supplier's tax number (only when the clinic records VAT).

## Month page (`/expenses/month`, `cash.oversee`)

- **Selectors.** Month (‹ ›) and branch (all or one).
- **Summary cards.** Income (payments − refunds), Expenses, Net, and "Doctors' shares: coming with doctor accounts"
  (muted).
- **Breakdown.** Expenses by category as a bar list with amount and percentage. Each category opens the filtered list.
  Last month's figures appear beside this month's.
- **VAT total.** Shown only when the clinic records VAT.
- **Sync note.** "Figures as of the last sync, 10:42" when offline.

## Settings › Expenses (`expenses.manage`; read-only otherwise)

- **Categories.** A list with drag to reorder, rename (Arabic and English), the "Reception may use" toggle, and
  On/Off. "Add category" is at the end.
- **Recurring.** A list of templates with Add, Edit and Pause; each shows the next due date.
- **Options.** "Record VAT on expenses" and "Reasons to reverse an expense" (the list editor).
- **Role limits.** The role editor's money section gains "Most per expense without approval".

## Guided steps

- A new attention flow `expense_due` (urgency 3, needs `expenses.record`) shows "Rent is due: 20,000 EGP" with
  "Record", which opens the full form prefilled.
- The step ticks when the expense for this month is recorded.
