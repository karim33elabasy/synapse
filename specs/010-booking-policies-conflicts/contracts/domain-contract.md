# Domain contract (Dart, pure): All booking policies and conflicts

Pure Dart under `lib/`, no Flutter or database imports, 100% branch-tested with `flutter test`. Each class that
mirrors SQL loads its JSON case file from `specs/010-booking-policies-conflicts/contracts/` in its test.

## `core/region/booking_policy.dart`

```dart
enum PolicyKey { policy, slotMinutes, periodMax, allowOver, overMax, lateAfterMin,
                 followUpDays, queueRule, walkInsBetween, workMode, waitLimitMin }
enum PolicyLevel { institution, branch, department, doctor }
enum BookingPolicy { fixedTime, mixed, period, bookingOrder, walkIn }
class PolicyValue { final Object? v; final PolicyLevel? from; } // from == null → built-in default
class BookingSettings { /* typed getters over Map<PolicyKey, PolicyValue> */ }
```

Wire names are snake_case (`fixed_time`, `booking_order`, `slot_minutes`). `PolicyKey.allowedAt(level)`
and `PolicyKey.validate(value)` match `_booking_policy_value_ok`.

## `core/region/policy_resolver.dart`

```dart
BookingSettings resolve({required List<PolicyRow> rows, required String branchId,
                         required String doctorId, String? departmentId});
```

Ignores rows with `deletedAt != null`. Precedence doctor → department → branch → institution → default.
Cases: [policy-resolver-cases.json](policy-resolver-cases.json). Budget ≤ 5 ms for 2,000 rows.

## `features/booking/domain/rules/booking_numbers.dart`

```dart
int nextBookingNo(Iterable<ApptLite> sameDoctorBranchDatePeriod); // 1 + max, all statuses, deleted included
```

Cases: [numbering-cases.json](numbering-cases.json).

## `features/booking/domain/rules/period_capacity.dart`

```dart
PeriodLoad load(Iterable<ApptLite> appts, String periodId, int? periodMax);
// active = not cancelled/no_show and not deleted; extras counted separately
enum BookDecision { ok, full_can_overbook, full_needs_approval, full_overbook_off, over_max_reached }
BookDecision decide(PeriodLoad l, BookingSettings s, {required bool hasOverbook});
```

## `features/queue/domain/queue_rules.dart` (extended)

```dart
double dueKeyFor(QueueInput t, QueueContext ctx);  // adds period + booking_order
bool isArrivedLate(QueueInput t, QueueContext ctx); // booking_order: number below current or done
```

Cases: [queue-order-cases.json](queue-order-cases.json). Urgent / pinned / manual move behaviour from slice 004
unchanged.

## `features/conflicts/domain/conflict_detector.dart`

```dart
List<BookingConflict> detect({required String orgId, required List<ApptLite> appts,
    required List<PeriodLite> periods, required BookingSettings settings});
String conflictId(String orgId, ConflictKind kind, String doctorId, String branchId,
    String date, List<String> apptIds); // DeterministicId v5, ids sorted
```

Same output as SQL for every case in [conflict-cases.json](conflict-cases.json), including ids. Budget ≤ 20 ms for
500 bookings.

## `features/desk/domain/`

```dart
class DeskSnapshot { doctors, tickets, appts, unpaidVisits, roomSignals, conflicts, approvals, now }
List<DoNowItem> doNow(DeskSnapshot s, BookingSettings branchSettings);   // 11 kinds, ranked (research R11)
List<ToPayRow> toPay(DeskSnapshot s);
sealed class NextInResult { Done(undo), Changed(), QueueEmpty() }
NextInPlan planNextIn(DeskSnapshot s, String doctorId, String expectedInRoomTicketId);
```

`DoNowItem.id` is stable (kind + subject id) so the list does not flicker. `planNextIn` is pure; the repository
applies the plan in one SQLite transaction and re-checks `expectedInRoomTicketId` (compare-and-set).

## `features/room/domain/`

```dart
RoomView roomView(DeskSnapshot s, String doctorId); // current patient, next 3, ready state
```
