# Domain contract: Cash Day and Today Screen (slice 006)

Features: `cash` (days, closings, transfers, accounts), `today` (screen, colleague). Pure domain, use cases
registered in the locator and its test.

## Rules (pure, unit-tested)

| Rule | Contract |
| --- | --- |
| `CashMath.expected(day, payments, transfers, methods)` | opening + cash-kind payments (refunds negative) − transfers; credit use and non-cash ignored |
| `CashMath.methodTotals(payments, methods)` | count and total per method of the day |
| `CashMath.suggestTransfer(expected, floatMinor)` | `expected − float` when positive, else null |
| `WorkingDate.of(now, changeHour, zone)` | the working date (before the change hour → yesterday) |
| `Denominations.forCurrency(code)` / `total(counts)` | the grid of research R4; the exact total in minor units |
| `DayGuard.canOpen(lastServerTime, now, openDay)` | `clockBehind`, `alreadyOpen`, `previousOpen(date)` or ok |
| `GuidedFlows.of(TodayState, ticks)` | the colleague steps of research R11, each `{flow, key, textKey, action, done}` |

## Use cases

| Use case | Does | Failures |
| --- | --- | --- |
| `WatchCashDayUsecase` | this PC's open day (or null), expected cash, method totals, transfers, live | — |
| `OpenCashDayUsecase(counted, date, reason?, counts?)` | drawer row if missing, `cash_days` row, audit, event | `ClockBehind`, `AlreadyOpen`, `PreviousDayOpen(date)`, `ReasonRequired`, `NoPermission` |
| `CloseCashDayUsecase(counted, reason?, matches, counts?)` | closing row (expected snapshot), audit; prints when set | `ClockBehind`, `ReasonRequired`, `NotOpen`, `NoPermission` |
| `TransferCashUsecase(toAccount, amount, note, confirmedOver)` | transfer row | `OverExpected` (needs confirm), `NotOpen`, `NoPermission` |
| `ReverseTransferUsecase(transferId, reason)` | reversing transfer on today's open day | `NoPermission` (needs `cash.oversee`) |
| `CloseOtherPcDayUsecase(dayId, counted, reason)` | owner closes a PC's open day | `NoPermission` |
| `WatchCashAccountsUsecase` / `SaveCashAccountUsecase` | destinations | `NoPermission` |
| `WatchTodayUsecase` | appointments of today, queue counts per doctor, money card, guided flows | — |
| `TickStepUsecase(stepId, done | skipped)` | local tick | — |
| `UploadLogoUsecase(bytes, ext)` | Storage upload + `brand.logo_path` | `Offline`, `FileTooLarge`, `BadImage` |
| `SaveDiagnosisUsecase` | add or rename or turn off a diagnosis | `NoPermission`, `Invalid(name)` |

`billing`'s `CollectUsecase` and `RecordVisitAndBillUsecase` set `cash_day_id` from `WatchCashDayUsecase`'s open
day, and refuse a cash payment with `CashDayClosed` when `require_open_day` is on and no day is open (the screen
offers "Open the day").
