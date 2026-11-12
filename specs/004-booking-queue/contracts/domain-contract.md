# Domain contract: Booking and Queue (slice 004)

Two new features plus one core piece, following `docs/ARCHITECTURE.md` (domain, data, presentation;
one use case per action; `Either<Failure, T>`; get_it registration in `services_locator.dart`).

| Where | What |
| --- | --- |
| `lib/core/region/` | `ClinicRules` (typed `settings`), `RegionDefaults.forCountry`, the clinic phone region |
| `lib/features/booking/` | doctor booking settings, free times, appointments, calendar, confirm tomorrow, clashes |
| `lib/features/queue/` | arrivals, walk-ins, tickets, queue order, moves |

## Rules (pure Dart, unit tested)

```text
FreeTimes.of({required DateTime day, required List<PeriodEntity> periods, required List<AppointmentEntity> booked,
  required int minutes, required BookingSettings settings}) -> List<FreeTime>    // FreeTime: starts, ends, overLimit
DueKey.at({required AppointmentEntity a, required ClinicNow arrival, required int lateAfterMin}) -> double
QueueOrder.of(List<TicketEntity> waiting, QueueRule rule, int clinicMinute) -> List<TicketEntity>  // research R3
DoctorBusy.of({required List<AppointmentEntity> today, required List<TicketEntity> tickets, required int clinicMinute,
  required BookingSettings settings}) -> DoctorBusy                           // waiting, next free time, still booked
QueueOrder.keyBetween(double? before, double? after) -> double                  // midpoint; open ends ±1
QueueOrder.afterNext(List<TicketEntity> ordered, TicketEntity t) -> double      // "called again later"
TicketNumber.format(String deviceCode, int serial) -> String                    // "A-12"
ClashFinder.of(List<AppointmentEntity> day) -> List<Clash>                      // overlap, same doctor, different device
AppointmentStatusRules.can(AppointmentStatus from, AppointmentAction action) -> Failure?
FollowUp.isFollowUp({DateTime? lastDone, required DateTime day, required int days}) -> bool
NextWorkingDay.of({required DateTime today, required Set<DateTime> bookedDays}) -> DateTime?
ClinicRules.fromSettings(Map<String, dynamic> settings, {String? timezone, String? currency}) -> ClinicRules
RegionDefaults.forCountry(String code) -> RegionPreset                          // timezone, weekStart, currency, phoneRegion
```

## Use cases (each registered; the locator test builds every one)

| Use case | Params | Permission | Notes |
| --- | --- | --- | --- |
| `WatchBookingSettingsUsecase` | doctor id | read | the doctor's row, or clinic defaults |
| `SaveBookingSettingsUsecase` | settings, doctor id | `doctors.manage` | validates ranges; audit `booking_settings_changed` |
| `ApplyBookingDefaultsToAllUsecase` | — | `doctors.manage` | one row per doctor, derived ids |
| `WatchFreeTimesUsecase` | doctor, branch, service, day | read | live: re-runs when bookings change |
| `BookAppointmentUsecase` | patient, doctor, branch, service, day, start, kind, source, notes | `appointments.manage` | refuses overlaps on this PC (`TimeTakenFailure`), outside hours (`OutsideHoursFailure`), full (`PeriodFullFailure` unless over allowed); warns `SameDayBookingWarning`; event `appointment_booked` |
| `RescheduleAppointmentUsecase` | appointment, new doctor?, day, start | `appointments.manage` | same checks; audit and event |
| `CancelAppointmentUsecase` | appointment, reason | `appointments.manage` | reason required (`ReasonRequiredFailure`, slice 003); audit and event |
| `MarkNoShowUsecase` | appointments | `appointments.manage` | only late ones; audit and event per appointment |
| `RecordConfirmCallUsecase` | appointment, outcome, reason? | `appointments.manage` | `cancelled` outcome delegates to cancel |
| `WatchDayCalendarUsecase` | branch, day, specialty? | read | appointments by doctor column, with `ClashFinder` marks |
| `WatchDoctorWeekUsecase` | doctor, week | read | |
| `WatchConfirmListUsecase` | branch | read | `NextWorkingDay` and its booked patients, uncalled first |
| `WatchPatientAppointmentsUsecase` | patient | read | upcoming and past |
| `ArriveUsecase` | appointment | `queue.manage` | ticket number, `due_key`, event `patient_arrived` |
| `UndoArrivalUsecase` | ticket, reason | `queue.manage` | only before the call; number retired; move row and audit |
| `WatchDoctorBusyUsecase` | doctor, branch | read | the "how busy" line of the walk-in step (research R16) |
| `AddWalkInUsecase` | patient, doctor, branch | `queue.manage` | walk-in appointment and ticket in one transaction; period maximum check (`PeriodFullFailure` unless over allowed) |
| `WatchQueueUsecase` | branch, doctor? | read | waiting, called, in the room, done; ordered by `QueueOrder` |
| `WatchArrivalsUsecase` | branch | read | today's booked, not yet arrived |
| `CallNextUsecase` | branch, doctor | `queue.manage` | the head of `QueueOrder`; event `patient_called` |
| `SetTicketStageUsecase` | ticket, stage (`in_room`, `done`, `left`, `called_later`) | `queue.manage` | updates the appointment status; events |
| `MoveTicketUsecase` | ticket, before/after ticket, reason | `queue.manage` | `keyBetween`; move row and audit |
| `SetUrgentUsecase` | ticket, urgent, reason | `queue.manage` | move row and audit |
| `WatchQueueMovesUsecase` | branch, day | read | for the owner |
| `WatchClinicRulesUsecase` | — | read | typed rules |
| `SaveClinicRulesUsecase` | patch | `settings.clinic` | calls `set_clinic_rules` (needs the internet, like the idle-lock setting) |

## Failures (new, `lib/core/failure/failure.dart` or the feature's domain)

`TimeTakenFailure`, `OutsideHoursFailure`, `PeriodFullFailure`,
`SameDayBookingWarning` (a warning, like `NameExistsWarning`), `NotCallableFailure` (wrong stage),
`CurrencyLockedFailure`. `ReasonRequiredFailure` and `NotAllowedFailure` are reused.

## Repositories

- `BookingRepo` (booking feature): settings, free-time inputs, appointments (book, reschedule,
  cancel, no-show, confirm), the calendar, the confirm list and the patient's appointments.
- `QueueRepo` (queue feature): arrivals, tickets (arrive, walk-in, undo, stage, move, urgent), the
  queue and the moves.
- `ClinicRulesRepo` (core): watch and save the clinic rules.

Each repository has one local data source over PowerSync. Writes are transactions that also write the
event, `queue_moves` and `audit_log` rows of the action, so either everything is saved or nothing is.

## Strings

`BookingStrings`, `QueueStrings` and additions to `SettingsStrings`; every key in both translation
files and in the glossary (the translations test enforces it).
