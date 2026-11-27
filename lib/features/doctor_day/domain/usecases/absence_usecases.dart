import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/domain/repo/absence_repo.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';

/// What the absence form saves, by whom and on which clinic day.
class RecordAbsenceParams {
  const RecordAbsenceParams({required this.member, required this.draft, required this.clinicToday});

  final CurrentMember? member;
  final AbsenceDraft draft;
  final DateTime clinicToday;
}

/// Records an absence (specs/011 US1): needs `doctors.absence`, and the draft must pass
/// [AbsenceRules] (the server checks the same).
class RecordAbsenceUsecase
    extends MainUsecase<({String absenceId, int affected}), RecordAbsenceParams> {
  const RecordAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, ({String absenceId, int affected})>> call({
    required RecordAbsenceParams params,
  }) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.doctorsAbsence)) {
      return const Left<Failure, ({String absenceId, int affected})>(NotAllowedFailure());
    }
    if (AbsenceRules.validate(params.draft, params.clinicToday).isNotEmpty ||
        params.draft.dayBranchIds.isEmpty) {
      return const Left<Failure, ({String absenceId, int affected})>(
        ValidationFailure(field: 'absence', messageKey: 'errors.required'),
      );
    }
    return repo.record(params.draft);
  }
}

class WatchAbsenceUsecase extends StreamUsecase<AbsenceEntity?, String> {
  const WatchAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, AbsenceEntity?>> call({required String params}) =>
      repo.watchAbsence(params);
}

/// The bookings an absence touches, live.
class WatchAbsenceAffectedUsecase extends StreamUsecase<List<AffectedRow>, String> {
  const WatchAbsenceAffectedUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, List<AffectedRow>>> call({required String params}) =>
      repo.watchAffected(params);
}

/// A doctor's absences ahead.
class WatchDoctorAbsencesUsecase extends StreamUsecase<List<AbsenceEntity>, String> {
  const WatchDoctorAbsencesUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, List<AbsenceEntity>>> call({required String params}) =>
      repo.watchOfDoctor(params);
}

/// "Change dates" of a recorded absence.
class ChangeAbsenceParams {
  const ChangeAbsenceParams({
    required this.member,
    required this.absence,
    required this.from,
    required this.to,
    required this.clinicToday,
  });

  final CurrentMember? member;
  final AbsenceEntity absence;
  final DateTime from;
  final DateTime to;
  final DateTime clinicToday;
}

/// Extends or shortens an absence (specs/011 US6, R11): never before today, the first day only
/// later while it is ahead. Needs `doctors.absence`. Returns how many bookings it now touches.
class ChangeAbsenceUsecase extends MainUsecase<int, ChangeAbsenceParams> {
  const ChangeAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, int>> call({required ChangeAbsenceParams params}) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.doctorsAbsence)) {
      return const Left<Failure, int>(NotAllowedFailure());
    }
    if (params.absence.isEnded ||
        AbsenceRules.validateChange(
          params.absence,
          params.from,
          params.to,
          params.clinicToday,
        ).isNotEmpty) {
      return const Left<Failure, int>(
        ValidationFailure(field: 'absence', messageKey: 'errors.required'),
      );
    }
    return repo.change(params.absence.id, params.from, params.to);
  }
}

/// Ends an absence for all its days and branches at once (specs/011 US6). Needs `doctors.absence`.
class EndAbsenceUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, String absenceId, String reason})> {
  const EndAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, String absenceId, String reason}) params,
  }) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.doctorsAbsence)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.end(params.absenceId, params.reason);
  }
}

/// Who a "Late / leaves early…" change touches before it is saved (review B item 4: reception sees
/// the patients first; nothing moves by itself).
class PreviewShiftChangeUsecase extends MainUsecase<ShiftPreview, ShiftChange> {
  const PreviewShiftChangeUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, ShiftPreview>> call({required ShiftChange params}) =>
      repo.previewShift(params);
}

/// "Late / leaves early…" on any day from today (specs/011 US4). Needs `doctors.absence`. Nothing
/// moves by itself (FR-011): bookings outside the new hours are listed for a decision.
class SaveShiftChangeUsecase
    extends MainUsecase<ShiftSaved, ({CurrentMember? member, ShiftChange change, DateTime today})> {
  const SaveShiftChangeUsecase({required this.repo, required this.policy});

  final AbsenceRepo repo;
  final WatchResolvedPolicyUsecase policy;

  @override
  Future<Either<Failure, ShiftSaved>> call({
    required ({CurrentMember? member, ShiftChange change, DateTime today}) params,
  }) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.doctorsAbsence)) {
      return const Left<Failure, ShiftSaved>(NotAllowedFailure());
    }
    final ShiftChange c = params.change;
    final DateTime? day = DateTime.tryParse(c.date);
    final DateTime t = params.today;
    if (!c.isValid || day == null || day.isBefore(DateTime(t.year, t.month, t.day))) {
      return const Left<Failure, ShiftSaved>(
        ValidationFailure(field: 'shift', messageKey: 'errors.required'),
      );
    }
    final Either<Failure, BookingSettings> s = await policy(
      params: (doctorId: c.doctorId, branchId: c.branchId),
    ).first;
    return repo.saveShift(c, s.getOrElse(() => const BookingSettings()));
  }
}

bool _canDecide(CurrentMember? m) => m != null && m.can(Permission.appointmentsManage);

/// Saves one choice for one affected row (specs/011 US2): substitute in place, new time, cancel or
/// send home. Needs `appointments.manage`. The list prices with the absent doctor and with the new
/// one are saved on the choice (R7).
class DecideAbsenceRowUsecase extends MainUsecase<AbsenceDecision, DecideRowParams> {
  const DecideAbsenceRowUsecase({required this.repo, required this.policy, required this.price});

  final AbsenceRepo repo;
  final WatchResolvedPolicyUsecase policy;
  final ResolveListPriceUsecase price;

  @override
  Future<Either<Failure, AbsenceDecision>> call({required DecideRowParams params}) async {
    if (!_canDecide(params.member)) {
      return const Left<Failure, AbsenceDecision>(NotAllowedFailure());
    }
    final RowChoice c = params.choice;
    final AffectedRow row = params.row;
    if (c.kind == AbsenceChoiceKind.keep ||
        (c.kind == AbsenceChoiceKind.substitute && c.doctorId == null) ||
        (c.kind == AbsenceChoiceKind.newTime && c.place == null)) {
      return const Left<Failure, AbsenceDecision>(NoPlaceFailure());
    }
    final String owner = row.ownerDoctorId;
    final String? newDoctor = switch (c.kind) {
      AbsenceChoiceKind.substitute => c.doctorId,
      AbsenceChoiceKind.newTime => c.doctorId ?? owner,
      _ => null,
    };
    BookingSettings? settings;
    if (c.kind == AbsenceChoiceKind.newTime) {
      final Either<Failure, BookingSettings> s = await policy(
        params: (doctorId: newDoctor!, branchId: row.branchId),
      ).first;
      final Failure? f = s.fold((Failure f) => f, (_) => null);
      if (f != null) {
        return Left<Failure, AbsenceDecision>(f);
      }
      settings = s.getOrElse(() => const BookingSettings());
    }
    int? oldPrice;
    int? newPrice;
    final String? item = row.itemId;
    if (item != null && newDoctor != null) {
      oldPrice = (await price(
        params: ListPriceParams(itemId: item, doctorId: owner, branchId: row.branchId),
      )).fold((_) => null, (ListPrice p) => p.minor);
      newPrice = (await price(
        params: ListPriceParams(itemId: item, doctorId: newDoctor, branchId: row.branchId),
      )).fold((_) => null, (ListPrice p) => p.minor);
    }
    return repo.decide(
      DecisionWrite(
        params: params,
        settings: settings,
        oldPriceMinor: oldPrice,
        newPriceMinor: newPrice,
      ),
    );
  }
}

/// What "Same for all" did: how many rows were decided, which did not fit and why, and which
/// failed while saving.
class SameForAllOutcome {
  const SameForAllOutcome({
    this.done = 0,
    this.notFit = const <(AffectedRow, NotFitReason)>[],
    this.failed = const <(AffectedRow, Failure)>[],
  });

  final int done;
  final List<(AffectedRow, NotFitReason)> notFit;
  final List<(AffectedRow, Failure)> failed;
}

/// One choice for many rows (a selection or a day). A substitute must offer each row's service; a
/// new time takes the next free places of the doctor after the absence, each place once.
class DecideSameForAllUsecase extends MainUsecase<SameForAllOutcome, DecideSameForAllParams> {
  const DecideSameForAllUsecase({required this.repo, required this.decide, required this.places});

  final AbsenceRepo repo;
  final DecideAbsenceRowUsecase decide;
  final NextFreePlacesUsecase places;

  @override
  Future<Either<Failure, SameForAllOutcome>> call({required DecideSameForAllParams params}) async {
    if (!_canDecide(params.member)) {
      return const Left<Failure, SameForAllOutcome>(NotAllowedFailure());
    }
    final List<AffectedRow> rows = <AffectedRow>[
      for (final AffectedRow r in params.rows)
        if (r.decision == null) r,
    ];
    Map<String, SubstituteRanking> rankings = const <String, SubstituteRanking>{};
    List<FreePlace> free = const <FreePlace>[];
    if (params.choice.kind == AbsenceChoiceKind.substitute) {
      final Either<Failure, Map<String, SubstituteRanking>> r = await repo.substitutes(
        params.absence,
        rows,
      );
      rankings = r.getOrElse(() => const <String, SubstituteRanking>{});
    } else if (params.choice.kind == AbsenceChoiceKind.newTime && params.choice.place == null) {
      free = await _placesAfter(params, rows);
    }
    final SameForAllResult plan = DecisionPlan.applySameForAll(
      rows: rows,
      choice: params.choice,
      rankings: rankings,
      places: free,
    );
    int done = 0;
    final List<(AffectedRow, Failure)> failed = <(AffectedRow, Failure)>[];
    for (final (AffectedRow r, RowChoice c) in plan.fits) {
      final Either<Failure, AbsenceDecision> d = await decide(
        params: DecideRowParams(
          member: params.member,
          absence: params.absence,
          row: r,
          choice: c,
          reasonText: params.reasonText,
        ),
      );
      d.fold((Failure f) => failed.add((r, f)), (_) => done++);
    }
    return Right<Failure, SameForAllOutcome>(
      SameForAllOutcome(done: done, notFit: plan.notFit, failed: failed),
    );
  }

  /// The free places of the doctor of the new time after the absence, for every branch of [rows].
  Future<List<FreePlace>> _placesAfter(DecideSameForAllParams p, List<AffectedRow> rows) async {
    final String doctor = p.choice.doctorId ?? p.absence.doctorId;
    final DateTime end = DateTime.parse(p.absence.toDate);
    final DateTime from = doctor == p.absence.doctorId
        ? DateTime(end.year, end.month, end.day + 1)
        : DateTime.parse(rows.isEmpty ? p.absence.fromDate : rows.first.date);
    final List<FreePlace> out = <FreePlace>[];
    for (final String branch in <String>{for (final AffectedRow r in rows) r.branchId}) {
      final Either<Failure, List<FreePlace>> r = await places(
        params: NextPlacesParams(doctorId: doctor, branchId: branch, from: from, count: 200),
      );
      out.addAll(r.getOrElse(() => const <FreePlace>[]));
    }
    return out;
  }
}

/// "Change choice" (specs/011 R8): puts the booking back and saves the reversal, until the patient
/// is told. Needs `appointments.manage`.
class UndoAbsenceDecisionUsecase extends MainUsecase<AbsenceDecision, UndoDecisionParams> {
  const UndoAbsenceDecisionUsecase({required this.repo, required this.policy});

  final AbsenceRepo repo;
  final WatchResolvedPolicyUsecase policy;

  @override
  Future<Either<Failure, AbsenceDecision>> call({required UndoDecisionParams params}) async {
    if (!_canDecide(params.member)) {
      return const Left<Failure, AbsenceDecision>(NotAllowedFailure());
    }
    final AffectedRow row = params.row;
    final String doctor = row.decision?.wasDoctorId ?? row.ownerDoctorId;
    final Either<Failure, BookingSettings> s = await policy(
      params: (doctorId: doctor, branchId: row.branchId),
    ).first;
    return repo.undo(
      UndoWrite(params: params, settings: s.getOrElse(() => const BookingSettings())),
    );
  }
}

/// What [SubstituteOptionsUsecase] ranks: the rows of an absence.
typedef SubstituteQuery = ({AbsenceEntity absence, List<AffectedRow> rows});

/// Who can cover each row of an absence, best first (by appointment id).
class SubstituteOptionsUsecase
    extends MainUsecase<Map<String, SubstituteRanking>, SubstituteQuery> {
  const SubstituteOptionsUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, Map<String, SubstituteRanking>>> call({required SubstituteQuery params}) =>
      repo.substitutes(params.absence, params.rows);
}
