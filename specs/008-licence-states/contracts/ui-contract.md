# UI contract: Licence states (slice 008)

Built from `docs/DESIGN_SYSTEM.md` components only. Every string lives in `lib/core/strings/licence_strings.dart`
with English and Arabic. Dates use `DateFormat.yMMMMd(locale)`: Gregorian, with Arabic month names in Arabic.
Digits are always Western (0–9). Layout uses `EdgeInsetsDirectional`, so in Arabic the strip's action sits on the
left, at the end of the reading line.

## 1. Router and `/read-only`

- `_can(context, permission)` in `lib/core/router/app_router.dart` returns false for every permission in
  `Permission.writes` when `!licence.canWrite`. Each existing `lock && _can(...)` door closes with no per-screen code.
- A write route opened directly (deep link, back stack) redirects to `/read-only`.
- Screens that list and view stay open. Their write buttons are hidden by the same `_can`.
- Forms already open when the state changes keep the typed text and disable Save, with the strip explaining why.

`/read-only`:

```
┌───────────────────────────────────────────────────────────┐
│  🔒  This clinic is read-only                             │
│                                                           │
│  Your licence ended on 3 November 2026.                   │
│  You can still view, print and export everything.         │
│                                                           │
│  [ Call Synapse ]   [ WhatsApp ]   [ Licence details ]    │
│                                                           │
│  [ Back ]                                                 │
└───────────────────────────────────────────────────────────┘
```

Arabic: "العيادة في وضع القراءة فقط" / "انتهى ترخيصك في 3 نوفمبر 2026." / "يمكنك عرض كل البيانات وطباعتها وتصديرها."

## 2. `LicenceAppStrip` (an `AppAlertStrip`, above the router outlet)

Full width, cannot be covered (DESIGN_SYSTEM.md:223). At most one shows, in this priority:

| # | Strip | When | Who | Tone | English | Arabic | Action |
|---|---|---|---|---|---|---|---|
| 1 | `suspended` | state Suspended | all | danger | Your clinic's account is suspended. Contact Synapse. | تم إيقاف حساب العيادة. تواصل مع Synapse. | Contact |
| 2 | `expired` | state Expired | all | danger | Your licence ended on 3 Nov. You can view, print and export. Renew to make changes. | انتهى الترخيص في 3 نوفمبر. يمكنك العرض والطباعة والتصدير. جدّد الترخيص للتعديل. | Renew |
| 3 | `offlineReadOnly` | offline > 14 days | all | danger | This PC has not connected for 15 days. Connect to the internet to make changes. | لم يتصل هذا الجهاز بالإنترنت منذ 15 يومًا. اتصل بالإنترنت لتتمكن من التعديل. | — |
| 4 | `pendingSuspension` | `pending_status = suspended` | all | warning | This clinic's account will be suspended from tomorrow. | سيتم إيقاف حساب العيادة اعتبارًا من الغد. | Contact |
| 5 | `pendingExpiry` | `pending_status = expired` | `settings.clinic` | warning | Your licence ends tonight. From tomorrow the clinic is read-only. | ينتهي ترخيصك الليلة. من الغد تصبح العيادة للقراءة فقط. | Renew |
| 6 | `offlineWarn` | offline 10–14 days | all | warning | This PC has not connected for 10 days. Connect to the internet within 4 days to keep making changes. | لم يتصل هذا الجهاز منذ 10 أيام. اتصل بالإنترنت خلال 4 أيام لتستمر في التعديل. | — |
| 7 | `inGrace` | state Grace | `settings.clinic` | warning | Your licence ended. Everything works until 10 Nov. Renew now. | انتهى ترخيصك. كل شيء يعمل حتى 10 نوفمبر. جدّد الآن. | Renew |
| 8 | `endingSoon` | Trial/Active, `days_left` ≤ 14 | `settings.clinic` | info | Your licence ends in 5 days, on 3 Nov. | ينتهي ترخيصك خلال 5 أيام، في 3 نوفمبر. | Renew |
| 9 | `clockWrong` | `clockLooksWrong` | all | info | This PC's date looks wrong. Check the date and time in Windows. | يبدو أن تاريخ الجهاز غير صحيح. راجع التاريخ والوقت في Windows. | — |

- "Renew" and "Contact" open the renewal sheet (§4).
- Trial uses "trial" in place of "licence": "Your trial ends in 5 days". Arabic: "تنتهي الفترة التجريبية خلال 5 أيام".
- `days_left = 0` reads "ends today" / "ينتهي اليوم".
- The suspension reason never shows (FR-020).

## 3. Grace reminder dialog

On the first unlock of each clinic day by a member with `settings.clinic`, while in Grace (`ReminderRule.due`):

```
┌──────────────────────────────────────────────┐
│  Your licence has ended                      │
│                                              │
│  The clinic keeps working until 10 Nov.      │
│  After that it becomes read-only.            │
│  7 days left.                                │
│                                              │
│  [ Remind me tomorrow ]        [ Renew now ] │
└──────────────────────────────────────────────┘
```

Both buttons call `MarkReminded`. It never blocks work.

## 4. Renewal sheet

```
┌──────────────────────────────────────────────┐
│  Renew your licence                          │
│  Phone      +20 100 000 0000   [ Call ]      │
│  WhatsApp   +20 100 000 0000   [ Open ]      │
│  Hours      Sun–Thu, 10 am – 6 pm            │
│                                              │
│  Ways to pay                                 │
│  • Bank transfer   CIB 1000…                 │
│  • InstaPay        synapse@instapay          │
│  • Vodafone Cash   010…                      │
│  • Fawry           code 123                  │
│  • Cash at our office                        │
│                                              │
│  Clinic code: CLN-0042        [ Copy ]       │
└──────────────────────────────────────────────┘
```

- From `platform_settings.licence_contact`, else `LicenceContact.builtIn`.
- WhatsApp message: "Hello, I want to renew the licence for <clinic name> (<clinic code>)." /
  "مرحبًا، أريد تجديد ترخيص <اسم العيادة> (<رمز العيادة>)."
- If no link can be opened, the number is shown with Copy.

## 5. Licence page (Settings → Licence)

Visible to members with `settings.clinic`. Others see only the state line.

```
┌───────────────────────────────────────────────────────────┐
│  Licence                                     [ Renew ]    │
│  State      Active                                        │
│  Plan       Yearly                                        │
│  Ends       3 November 2026  (5 days left)                │
│  Next period starts 4 November 2026                       │
│  This PC last connected  2 hours ago                      │
│                                                           │
│  History                                                  │
│  Period                      Status     Amount            │
│  4 Nov 2026 – 3 Nov 2027     Active     12,000 EGP        │
│  4 Nov 2025 – 3 Nov 2026     Active     10,000 EGP        │
│  21 Oct 2025 – 3 Nov 2025    Trial      —                 │
└───────────────────────────────────────────────────────────┘
```

- "Next period starts" shows when a future row exists (case `renewal-ahead-of-end`).
- Amounts use the clinic's money format with the row's currency (FR-027).
- Suspended rows show "Suspended" with no reason.

## 6. Printing and exporting

- `DocumentPrinter.print` checks `canPrint`. In Suspended it shows "Printing is off while the account is suspended.
  You can still export." / "الطباعة متوقفة أثناء إيقاف الحساب. يمكنك التصدير." It prints in Expired and offline
  read-only.
- Export never checks the licence (SC-007).

## 7. Sync "Needs attention"

A parked `licence_ended` entry reads "The licence had ended" / "كان الترخيص منتهيًا", with "Try again" enabled once
`canWrite` is true.

## 8. Widget tests

Each strip in both languages and at 1280 px wide; `settings.clinic` gating; `/read-only` redirect; licence page with
history and amounts; print blocked only when suspended; Save disabled on an open form.
