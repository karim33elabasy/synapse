# UI Contract: slice 015

Every screen:
- is built from the design system: `AppSection` and `AppSectionHeader` with icon badges, `AppCard`, `AppTable`,
  `AppMoney`, `AppSideSheet`;
- works in Arabic (Egyptian and Gulf wording, male and female forms) and in English, RTL and LTR;
- gives every field a hint (the slice 013 help rule).

Keyboard first on the PC; touch targets of 56 on the tablet.

## Rail

| Tab | Who sees it | Opens |
|---|---|---|
| Money (الحسابات) | owner, `doctors.manage`, `doctors.pay` | `/money`: Doctors' accounts |
| Reports (التقارير) | owner, `reports.view` | `/reports`: the day's summary and the report list |

Both lose the "soon" tag.

## /money: Doctors' accounts

- **The list:** one card per doctor:
  - name and plan in words ("50% after lab");
  - **Due today**;
  - **Balance** (red when the doctor owes the clinic);
  - **Advance left**.
- **Buttons:**
  - **Pay** opens the payout sheet;
  - **Statement** opens the statement.
- **Filters:** branch, and "Only doctors with money due".
- **Owner only:** a strip with **Set pay** for doctors with no plan.

## Payout sheet (side sheet; also opened from the desk card)

- **What is paid.** The amount is prefilled with the due amount. "Pay up to" defaults to today, so the payout covers
  the work up to that date.
- **Where from.**
  - The account defaults to this PC's drawer. Others need `cash.oversee`.
  - It shows the drawer's cash after this payout.
- **Withholding.** Shown when the plan has it: "Withholding 5%: 50 · Paid 950".
- **Over the balance.** Above the balance a line says "1,000 of this is an advance". Saving then asks for approval
  when the member lacks `doctors.manage`.
- **Instalments.** For an advance, how many months to take it back over (1–24).
- **Save, then the slip.** Save prints or shows the slip in A4 or receipt width, in Arabic or English.

## Statement (`/money/doctor/:id?from&to`)

- **Header:** doctor, period (this month by default; quick choices Today, This week, Last month), plan version(s)
  used, and the opening balance.
- **Table rows:** date, patient, service, collected, deductions, rate, share. Shifts, guarantee top-ups, cost
  adjustments (with the bill photo), adjustments (with the reason), payouts, advances and recoveries each have their
  own icon and colour.
- **Footer:** totals and the closing balance, which must add up. Then "Still to come", from unpaid invoices.
- **Buttons:**
  - **Print**, **PDF** and **Excel**;
  - **Adjust** (`doctors.manage`: amount, + or −, reason from the list `doctor_adjust` or free text);
  - **Reverse** on a payout or adjustment (reason required).

## Settings › Doctors › Pay (`/settings/doctors/:id/pay`)

1. **Choose a way of paying.** Seven cards (the presets), each with a one-line example.
2. **Its numbers.** Only those the preset needs: a percent, an amount per shift, a guarantee.
3. **Preview.** "A sample day" (editable: number of check-ups, a procedure with lab) shows what the doctor earns,
   worked out line by line by the same calculator.
4. **Advanced** (folded):
   - rules per service, category and branch (a table);
   - who carries a discount;
   - card fee;
   - production basis;
   - withholding;
   - the assistant's share;
   - the doctor may see their statement.
5. **From date.** Defaults to today. The earliest allowed date is the day after the last payout ("Pay was settled up to
   12 Nov").
6. **History.** A list of earlier versions, each with its dates.

**Services** (Settings › Services): each item gains "Lab or material cost": none, fixed amount, or percent of the price.

## Desk

- **The doctor card.** "Due today 1,450 · Pay" shows once the doctor's last shift of the day ends, or after "Out" on
  the last patient. "Doctor arrived" is in the card's menu, for a shift with no patients yet.
- **The guided steps** (slice 013):
  - `doctor_pay_setup` in the setup flow, "Set how each doctor is paid";
  - `day_end.pay_doctors`, "Pay the doctors who are due", ticked by itself when nothing is due.

## /reports

- **Left:** "Today" (the summary). **Right:** a grouped list:
  - **Money:** Income, Expenses and net, Doctors, Services, Cash days, Debts.
  - **Patients:** New and returning, Appointments.
  - **Control:** Activity log.
- **Every report page:** the period (Today, This week, This month, Last month, a custom range), branch, doctor (where
  it applies), and group by (where it applies). Then a table with totals and, where it helps, one simple bar chart.
  Then **Print**, **PDF** and **Excel**.
- **The daily summary:**
  - income by method;
  - expenses;
  - doctors' shares;
  - net;
  - patients seen and new;
  - no-shows;
  - each drawer's difference;
  - a comparison with the same weekday last week.
- **The notice.** When the last drawer of a branch closes, the bell gets "The day closed at Main: net 12,400", for
  members with `reports.view`.

## Month page (slice 014)

"Doctors' shares" becomes a real figure, so the page reads income − expenses − doctors' shares = net.
