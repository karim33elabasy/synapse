# Quickstart: validating slice 008

Prerequisites: slices 001–007 on dev; the six slice 008 migrations applied
([server contract](contracts/server-contract.md)); the PowerSync config with the `subscriptions` query and the
`platform` stream deployed; the renewal contact filled in the console; two PCs of Test Clinic A (Cairo,
`day_change_hour` = 4) and one PC of Test Clinic B (Riyadh); three members: Owner (has `settings.clinic`),
Receptionist and Doctor, each with a PIN set.

Licence rows are set with `admin_set_licence` from the console. Dates below are relative to the clinic's today (T).

Gate before every commit: format, analyze, UI rules, no-stubs, `flutter test` (including the 45 cases in
`licence-cases.json`); pgTAP `licence_states.test.sql` (15 checks).

| # | Steps | Expected |
| --- | --- | --- |
| Q1 (US1) | Active row ending T−8. Sync both PCs. Receptionist opens Patients, a visit, the till | Red "Your licence ended on …" strip on every screen. Lists and details open; New, Edit, Take payment and Save are gone. `/patients/new` typed in opens `/read-only` (SC-001) |
| Q2 (US1) | Same clinic: print an invoice and a prescription; export patients to Excel | Both print; the export completes with every row (SC-001, SC-007) |
| Q3 (US2) | Row ending T−1 (owner travelling). Owner unlocks PC 1, then PC 2; Receptionist unlocks PC 1 | Everything works. Owner sees the reminder once per PC per clinic day and the "Everything works until …" strip; Receptionist sees neither (FR-018, FR-019). Next clinic day the reminder shows again |
| Q4 (US4) | Admin records Suspended at 14:00 with a private note | Today: "will be suspended from tomorrow", work continues. Next clinic day: "account is suspended", no writes, Print refused with the export hint, export works. The note never shows (FR-003a, FR-020, S13) |
| Q5 (US2) | Row ending T+5, then T+0, then a trial ending T+3 | Owner sees "ends in 5 days, on …", then "ends today", then "Your trial ends in 3 days"; Receptionist sees none. Arabic: "خلال 5 أيام"، "ينتهي اليوم"، "3 أيام" |
| Q6 (US1) | From Q1, the owner opens the renewal sheet, taps WhatsApp; admin records a new Active row starting T | WhatsApp opens with the clinic name and code. Within one sync both PCs work fully with no restart (SC-002) |
| Q7 (US5) | During Q1, a modified client uploads a new visit, a price change and a queue move, and records a payment | Visit, price change and queue move refused and parked as "The licence had ended"; the payment is kept and flagged "Taken after the licence ended" (SC-005). After Q6, "Try again" sends the parked visit |
| Q8 (US3) | PC 2 (a second branch) offline; move the trusted clock forward through days 9, 10, 14 and 15 (test hook); PC 1 stays online | Day 10: warning "within 4 days". Day 14 at 15:00 the limit is crossed: still writes until the clinic day ends. Day 15: read-only, still prints. PC 1 unaffected. Reconnect: full work again at once (FR-012, S6, S10) |
| Q9 (US3) | PC 2 offline after a sync; set Windows date to 1 Jan 2010; restart the app | "This PC's date looks wrong" strip; the licence and the offline days are unchanged (not extended). Back online: the strip clears (S7) |
| Q10 (US3) | Set Windows time zone to UTC while online; then jump the clock 20 days ahead offline | Online: no early end, the server offset applies. Offline jump: read-only from the next clinic day; one sync restores everything (S9) |
| Q11 (US5) | Clinic B (Riyadh) with a row ending T; check at 23:30 Riyadh time and at 00:30. Clinic A at 02:00 with the row ending yesterday (night shift) | Riyadh turns to Grace at its own midnight, not Cairo's. Clinic A at 02:00 is still on yesterday's clinic day (S2, S3) |
| Q12 (US6, admin) | Owner opens Settings → Licence after Q6; admin opens the console | Licence page: state, plan, end date, "Next period starts" for a future row, history with amounts in EGP. Console: chips and filters match the PCs for every test clinic; overview counts per state (SC-004) |

Repeat Q1, Q3, Q4 and Q8 in Arabic at 1280 px: no untranslated text, RTL correct, Western digits, Gregorian dates.

**Q8 test hook**: run a debug build with `--dart-define=LICENCE_CLOCK_SHIFT_DAYS=<n>` to move this PC's clock forward n days (use 9, 10, 14, 15). Release builds ignore it.
