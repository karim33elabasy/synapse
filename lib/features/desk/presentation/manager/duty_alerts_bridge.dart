import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

/// Rings the bell when one of the member's tasks or a call becomes due, on any screen (not only
/// on the Desk). Each item rings once a day per member; it raises through [raise] (the alerts
/// cubit), which keeps the alert in the list and shows the system toast.
class DutyAlertsBridge {
  DutyAlertsBridge({
    required this.watchDuties,
    required this.raise,
    required this.clock,
    required this.branchId,
    this.tick = const Duration(minutes: 1),
  });

  final WatchDeskDutiesUsecase watchDuties;
  final Future<void> Function(AlertEntity alert) raise;
  final ClockService clock;

  /// This PC's branch (read when a member unlocks).
  final String Function() branchId;
  final Duration tick;

  CurrentMember? _member;
  String _branch = '';
  String? _day;
  DeskDuties? _duties;
  StreamSubscription<Either<Failure, DeskDuties>>? _sub;
  Timer? _timer;

  /// Items already announced (`<item id>@<day>` per member); kept across lock and unlock.
  final Set<String> _announced = <String>{};

  /// Call when the unlocked member changes. A null member stops watching.
  void setMember(CurrentMember? member) {
    _member = member;
    unawaited(_sub?.cancel());
    _sub = null;
    _timer?.cancel();
    _timer = null;
    _duties = null;
    _day = null;
    if (member == null) {
      return;
    }
    try {
      _branch = branchId();
    } on Object {
      // This PC has no branch yet (not registered): nothing to ring for.
      _branch = '';
    }
    if (_branch.isEmpty) {
      return;
    }
    _listen();
    _timer = Timer.periodic(tick, (_) {
      // A new clinic day: read that day's tasks.
      if (_today().$1 != _day) {
        _listen();
      } else {
        _check();
      }
    });
  }

  (String, ClinicNow) _today() {
    final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
    final DateTime d = now.date;
    return (
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}',
      now,
    );
  }

  void _listen() {
    final CurrentMember? me = _member;
    if (me == null) {
      return;
    }
    unawaited(_sub?.cancel());
    final (String day, ClinicNow now) = _today();
    _day = day;
    _duties = null;
    _sub =
        watchDuties(
          params: DutiesParams(branchId: _branch, memberId: me.memberId, day: now.date),
        ).listen((Either<Failure, DeskDuties> r) {
          r.fold((_) {}, (DeskDuties d) {
            _duties = d;
            _check();
          });
        }, onError: (_) {});
  }

  void _check() {
    final CurrentMember? me = _member;
    final DeskDuties? d = _duties;
    if (me == null || d == null) {
      return;
    }
    final (String day, ClinicNow now) = _today();
    final DutyLists lists = dutyItems(
      d,
      now: clock.now(),
      clinicMinute: now.minutes,
      today: day,
      weekday: now.date.weekday,
      viewer: TaskViewer(memberId: me.memberId, branchId: _branch, roleId: d.myRoleId),
    );
    final bool phones = me.can(Permission.appointmentsManage);
    for (final DoNowItem i in lists.now) {
      final String? title = switch (i.kind) {
        DoNowKind.task => TaskStrings.alertTaskDue,
        // Calls ring only for who phones the patients (reception), not for a doctor's room.
        DoNowKind.reminderCall when phones => TaskStrings.alertCallDue,
        DoNowKind.changeCall when phones => TaskStrings.alertChangeCallDue,
        _ => null,
      };
      // A call that comes back after "no answer" rings again (the tries so far are in the id).
      final String id = '${me.memberId}:${i.id}@$day:${_tries(d, i)}';
      if (title != null && _announced.add(id)) {
        unawaited(raise(AlertEntity(id: id, titleKey: title, createdAt: clock.now())));
      }
    }
  }

  static int _tries(DeskDuties d, DoNowItem i) => switch (i.kind) {
    DoNowKind.changeCall => d.callItem(i.subjectId)?.noAnswers ?? 0,
    DoNowKind.reminderCall =>
      d.calls
          .where((ReminderCallLite c) => reminderSubject(c.appointmentId, c.ruleKey) == i.subjectId)
          .length,
    _ => 0,
  };

  Future<void> dispose() async {
    _timer?.cancel();
    await _sub?.cancel();
  }
}
