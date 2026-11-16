import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/approvals/domain/approval_rules.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/repo/approvals_repo.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';

/// Turns approval changes into bell alerts (T045): an approver is told once about each new
/// request they may decide; a requester is told when their own request is approved or rejected.
/// It raises through [raise] (the alerts cubit), so the shell needs no change.
class ApprovalAlertsBridge {
  ApprovalAlertsBridge({
    required this.repo,
    required this.raise,
    required this.policy,
    DateTime Function()? now,
    int Function()? dayChangeHour,
    this.timezone,
    this.sweepEvery = const Duration(minutes: 5),
  }) : _now = now ?? DateTime.now,
       _dayChangeHour = dayChangeHour ?? (() => 4);

  final ApprovalsRepo repo;
  final Future<void> Function(AlertEntity alert) raise;
  final ApprovalPolicy Function() policy;
  final DateTime Function() _now;

  /// The hour the working day changes (clinic-local); used to expire requests (T046).
  final int Function() _dayChangeHour;

  /// The clinic's zone; null keeps [_now] as is (tests).
  final String Function()? timezone;
  final Duration sweepEvery;
  Timer? _timer;
  List<Approval> _last = const <Approval>[];

  StreamSubscription<Either<Failure, List<Approval>>>? _sub;
  CurrentMember? _member;
  final Set<String> _seenForApprover = <String>{};
  final Set<String> _myPending = <String>{};
  bool _primed = false;

  /// Call when the unlocked member changes. A null member stops watching.
  void setMember(CurrentMember? member) {
    _member = member;
    _sub?.cancel();
    _sub = null;
    _timer?.cancel();
    _timer = null;
    _last = const <Approval>[];
    _seenForApprover.clear();
    _myPending.clear();
    _primed = false;
    if (member == null) {
      return;
    }
    _timer = Timer.periodic(sweepEvery, (_) => _expireMine());
    _sub = repo.watchPending().listen((Either<Failure, List<Approval>> r) {
      r.fold((Failure _) {}, _onPending);
    });
  }

  void _onPending(List<Approval> pending) {
    final CurrentMember? me = _member;
    if (me == null) {
      return;
    }
    final bool canDecide =
        me.can(Permission.adminApproveRequests) && policy().mode != ApprovalMode.pinOnly;
    _last = pending;
    _expireMine();
    final Set<String> ids = pending.map((Approval a) => a.id).toSet();
    for (final Approval a in pending) {
      if (a.requestedBy == me.memberId) {
        _myPending.add(a.id);
        continue;
      }
      // The first list is what was already waiting at sign-in: remember it, do not announce it.
      if (canDecide &&
          me.limits.branches.covers(a.branchId) &&
          _primed &&
          _seenForApprover.add(a.id)) {
        unawaited(
          raise(
            AlertEntity(
              id: 'approval_new_${a.id}',
              titleKey: ApprovalStrings.approvalsNewRequestToast,
              createdAt: _now(),
            ),
          ),
        );
      } else {
        _seenForApprover.add(a.id);
      }
    }
    final List<String> gone = _myPending.where((String id) => !ids.contains(id)).toList();
    for (final String id in gone) {
      _myPending.remove(id);
      unawaited(_announceOutcome(id));
    }
    _primed = true;
  }

  /// Marks this member's own pending requests `expired` once their day (or N hours) is over.
  /// Also runs at sign-in through the first list. The server cron does the same for the rest.
  void _expireMine() {
    final CurrentMember? me = _member;
    if (me == null) {
      return;
    }
    final DateTime now = _clinicNow();
    final int hour = _dayChangeHour();
    for (final Approval a in _last) {
      if (a.requestedBy == me.memberId && ApprovalRules.isExpired(a, now, hour, policy())) {
        unawaited(repo.close(a.id, ApprovalStatus.expired));
      }
    }
  }

  /// Wall-clock time in the clinic's zone, as [ApprovalRules.isExpired] expects.
  DateTime _clinicNow() {
    final String Function()? tz = timezone;
    if (tz == null) {
      return _now();
    }
    final ClinicNow n = ClinicTime.at(_now().toUtc(), tz());
    return n.date.add(Duration(minutes: n.minutes));
  }

  Future<void> _announceOutcome(String id) async {
    final Either<Failure, Approval?> r = await repo.get(id);
    final Approval? a = r.fold((Failure _) => null, (Approval? v) => v);
    if (a == null) {
      return;
    }
    final String? key = switch (a.status) {
      ApprovalStatus.approved => ApprovalStrings.approvalsDecidedApproved,
      ApprovalStatus.rejected => ApprovalStrings.approvalsDecidedRejected,
      _ => null,
    };
    if (key == null) {
      return;
    }
    await raise(AlertEntity(id: 'approval_out_$id', titleKey: key, createdAt: _now()));
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _sub?.cancel();
    _sub = null;
  }
}
