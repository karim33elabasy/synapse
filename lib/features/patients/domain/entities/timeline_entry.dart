import 'package:equatable/equatable.dart';

enum TimelineGroup {
  visits('visits'),
  money('money'),
  appointments('appointments'),

  /// specs/031: messages (one line per conversation and day), calls, website forms, comments, where they came
  /// from, notes and tasks.
  contact('contact'),
  changes('changes');

  const TimelineGroup(this.value);

  final String value;

  static TimelineGroup fromValue(String? value) {
    for (final TimelineGroup g in TimelineGroup.values) {
      if (g.value == value) {
        return g;
      }
    }
    return TimelineGroup.changes;
  }
}

/// One line of a patient's history.
class TimelineEntry extends Equatable {
  const TimelineEntry({
    required this.at,
    required this.id,
    required this.group,
    required this.type,
    this.branchId,
    this.actorId,
    this.args = const <String, Object?>{},
  });

  final DateTime at;
  final String id;
  final TimelineGroup group;

  /// `visit`, `invoice`, `payment`, `deposit`, `refund`, `void`, `booked`, `cancelled`,
  /// `no_show`, `arrived`, `edited`, `family`, `consent`, `merged`; specs/031 adds `messages_day`, `form`,
  /// `comment`, `call_logged`, `reminder_call`, `touch`, `lead_created`, `note`, `task`, `task_done`,
  /// `plan_proposed`, `plan_accepted`, `plan_declined`, `plan_step_done`, `stage_set`, `phone_released`,
  /// `balance_reminded`.
  final String type;
  final String? branchId;
  final String? actorId;
  final Map<String, Object?> args;

  @override
  List<Object?> get props => <Object?>[at, id, group, type, branchId, actorId, args];
}

/// Where the next page starts: the last row of the previous page.
class TimelineCursor extends Equatable {
  const TimelineCursor({required this.at, required this.id});

  final DateTime at;
  final String id;

  @override
  List<Object?> get props => <Object?>[at, id];
}

class TimelinePage extends Equatable {
  const TimelinePage({required this.entries, this.nextCursor});

  final List<TimelineEntry> entries;

  /// Null when there is nothing older.
  final TimelineCursor? nextCursor;

  @override
  List<Object?> get props => <Object?>[entries, nextCursor];
}
