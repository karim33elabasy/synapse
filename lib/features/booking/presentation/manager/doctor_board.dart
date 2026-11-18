import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// Keeps what the doctor picker shows about each doctor up to date: the next working days with their
/// free times, and how many patients wait now. Shared by the Book sheet and the walk-in sheet.
class DoctorBoard {
  DoctorBoard({
    required this.watchDayChoicesUsecase,
    required this.onDays,
    required this.onWaiting,
    this.watchWaitingCountsUsecase,
  });

  final WatchDayChoicesUsecase? watchDayChoicesUsecase;
  final WatchWaitingCountsUsecase? watchWaitingCountsUsecase;

  /// A doctor's days arrived (an empty list when they could not be read).
  final void Function(String doctorId, List<DayChoice> days) onDays;
  final void Function(Map<String, int> waiting) onWaiting;

  final List<StreamSubscription<dynamic>> _days = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _waiting;
  String? _key;
  String? _waitingKey;

  /// Watches [doctors] at [branchId]. Does nothing when the same doctors are already watched.
  void watch({
    required List<DoctorEntity> doctors,
    required String branchId,
    required DateTime today,
    required int nowMin,
  }) {
    _watchWaiting(branchId, today);
    final WatchDayChoicesUsecase? u = watchDayChoicesUsecase;
    final String key = '$branchId|$today|${doctors.map((DoctorEntity d) => d.id).join(',')}';
    if (u == null || key == _key) {
      return;
    }
    _key = key;
    _cancelDays();
    for (final DoctorEntity d in doctors) {
      _days.add(
        u(
          params: DayChoicesParams(
            doctorId: d.id,
            branchId: branchId,
            from: today,
            // 0 = the doctor's own usual visit length.
            minutes: 0,
            nowMin: nowMin,
          ),
        ).listen(
          (Either<Failure, List<DayChoice>> r) =>
              onDays(d.id, r.fold((_) => const <DayChoice>[], (List<DayChoice> l) => l)),
        ),
      );
    }
  }

  void _watchWaiting(String branchId, DateTime today) {
    final WatchWaitingCountsUsecase? u = watchWaitingCountsUsecase;
    final String key = '$branchId|$today';
    if (u == null || key == _waitingKey) {
      return;
    }
    _waitingKey = key;
    unawaited(_waiting?.cancel());
    _waiting = u(
      params: (branchId: branchId, day: today),
    ).listen((Either<Failure, Map<String, int>> r) => r.fold((_) {}, onWaiting));
  }

  void _cancelDays() {
    for (final StreamSubscription<dynamic> s in _days) {
      unawaited(s.cancel());
    }
    _days.clear();
  }

  Future<void> close() async {
    await Future.wait(<Future<void>>[
      for (final StreamSubscription<dynamic> s in _days) s.cancel(),
      ?_waiting?.cancel(),
    ]);
    _days.clear();
  }
}
