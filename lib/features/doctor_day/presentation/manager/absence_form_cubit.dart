import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// How long the absence is.
enum AbsenceSpan { oneDay, severalDays, partOfDay }

/// Where the doctor is away.
enum AbsenceWhere { thisBranch, allBranches, pick }

class AbsenceFormState {
  const AbsenceFormState({
    required this.draft,
    this.span = AbsenceSpan.oneDay,
    this.where = AbsenceWhere.thisBranch,
    this.picked = const <String>{},
    this.periods = const <PeriodEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.problems = const <AbsenceProblem>[],
    this.saving = false,
    this.failure,
    this.saved,
    this.joinOffer,
    this.joinAsked = false,
  });

  final AbsenceDraft draft;
  final AbsenceSpan span;
  final AbsenceWhere where;

  /// The branches picked by hand ([AbsenceWhere.pick]).
  final Set<String> picked;

  /// The doctor's periods on the chosen day at this branch (part of a day).
  final List<PeriodEntity> periods;

  /// The other active doctors (the default substitute).
  final List<DoctorEntity> doctors;
  final List<AbsenceProblem> problems;
  final bool saving;
  final Failure? failure;

  /// Set once saved.
  final ({String absenceId, int affected})? saved;

  /// An open absence of the same doctor these days overlap or follow (specs/011 US6): the form
  /// offers to add the days to it instead of a second list.
  final AbsenceEntity? joinOffer;

  /// The offer was answered ("Record separately" saves a new absence).
  final bool joinAsked;

  bool get canSave => problems.isEmpty && draft.dayBranchIds.isNotEmpty && !saving && saved == null;

  AbsenceFormState copyWith({
    AbsenceDraft? draft,
    AbsenceSpan? span,
    AbsenceWhere? where,
    Set<String>? picked,
    List<PeriodEntity>? periods,
    List<DoctorEntity>? doctors,
    List<AbsenceProblem>? problems,
    bool? saving,
    Failure? failure,
    bool clearFailure = false,
    ({String absenceId, int affected})? saved,
    AbsenceEntity? joinOffer,
    bool clearJoin = false,
    bool? joinAsked,
  }) => AbsenceFormState(
    draft: draft ?? this.draft,
    span: span ?? this.span,
    where: where ?? this.where,
    picked: picked ?? this.picked,
    periods: periods ?? this.periods,
    doctors: doctors ?? this.doctors,
    problems: problems ?? this.problems,
    saving: saving ?? this.saving,
    failure: clearFailure ? null : (failure ?? this.failure),
    saved: saved ?? this.saved,
    joinOffer: clearJoin ? null : (joinOffer ?? this.joinOffer),
    joinAsked: joinAsked ?? this.joinAsked,
  );
}

/// The absence form (specs/011 US1): one day, several days or part of a day; this branch, all
/// the doctor's branches or some; the reason and note; an optional default substitute.
class AbsenceFormCubit extends Cubit<AbsenceFormState> {
  AbsenceFormCubit({
    required this.actions,
    required this.doctor,
    required this.branchId,
    required this.allBranchIds,
    DateTime? day,
  }) : super(
         AbsenceFormState(
           draft: AbsenceDraft(
             doctorId: doctor.id,
             branchIds: <String>[branchId],
             dayBranchIds: <String>[branchId],
             from: day ?? ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date,
             to: day ?? ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date,
             reason: DayAbsenceReason.sick,
           ),
         ),
       );

  final AbsenceActions actions;
  final DoctorEntity doctor;

  /// The branch the form was opened from.
  final String branchId;

  /// Every branch of the clinic (a doctor with no list works in all of them).
  final List<String> allBranchIds;

  StreamSubscription<Either<Failure, List<PeriodDay>>>? _periods;

  DateTime get today => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date;

  /// The doctor's branches, this one first.
  List<String> get doctorBranches => <String>{
    branchId,
    ...?doctor.branchIds,
    if (doctor.branchIds == null) ...allBranchIds,
  }.toList();

  Future<void> start() async {
    _emitDraft(state.draft);
    _watchPeriods();
    final Either<Failure, List<DoctorEntity>> r = await actions
        .watchDoctors(params: const WatchDoctorsParams())
        .first;
    if (isClosed) {
      return;
    }
    final List<DoctorEntity> others = <DoctorEntity>[
      for (final DoctorEntity d in r.getOrElse(() => const <DoctorEntity>[]))
        if (d.isActive && d.id != doctor.id) d,
    ];
    emit(state.copyWith(doctors: others));
    // The default substitute is picked among the doctors who can cover him (SubstituteFit, US2):
    // same specialty, the branch, not away that day; best first.
    final Either<Failure, Map<String, SubstituteRanking>> fit = await actions.substitutes(
      params: (
        absence: AbsenceEntity(
          id: '',
          doctorId: doctor.id,
          fromDate: AgeUtil.toDateText(state.draft.from),
          toDate: AgeUtil.toDateText(state.draft.to),
          reason: state.draft.reason,
        ),
        rows: <AffectedRow>[
          AffectedRow(
            appointmentId: '',
            doctorId: doctor.id,
            branchId: branchId,
            date: AgeUtil.toDateText(state.draft.from),
            status: 'booked',
            contactId: '',
          ),
        ],
      ),
    );
    if (isClosed) {
      return;
    }
    final List<SubstituteOption> options =
        fit.getOrElse(() => const <String, SubstituteRanking>{})['']?.options ??
        const <SubstituteOption>[];
    if (options.isNotEmpty) {
      final Map<String, DoctorEntity> by = <String, DoctorEntity>{
        for (final DoctorEntity d in others) d.id: d,
      };
      emit(
        state.copyWith(
          doctors: <DoctorEntity>[
            for (final SubstituteOption o in options)
              if (by[o.doctorId] != null) by[o.doctorId]!,
          ],
        ),
      );
    }
  }

  void _watchPeriods() {
    unawaited(_periods?.cancel());
    _periods = actions
        .periods(params: (doctorId: doctor.id, branchId: branchId, date: state.draft.from))
        .listen((Either<Failure, List<PeriodDay>> r) {
          if (!isClosed) {
            emit(
              state.copyWith(
                periods: <PeriodEntity>[
                  for (final PeriodDay p in r.getOrElse(() => const <PeriodDay>[])) p.period,
                ],
              ),
            );
          }
        });
  }

  void _emitDraft(AbsenceDraft d) {
    final AbsenceDraft withDays = d.copyWith(dayBranchIds: _dayBranches(d));
    emit(
      state.copyWith(
        draft: withDays,
        problems: AbsenceRules.validate(withDays, today),
        clearFailure: true,
      ),
    );
  }

  /// The branches that get a day row: the ones chosen, never one the member cannot reach.
  List<String> _dayBranches(AbsenceDraft d) => <String>[
    for (final String b in d.branchIds ?? doctorBranches)
      if (actions.reaches(b)) b,
  ];

  void setSpan(AbsenceSpan s) {
    final AbsenceDraft d = state.draft;
    emit(state.copyWith(span: s));
    switch (s) {
      case AbsenceSpan.oneDay:
        _emitDraft(d.copyWith(to: d.from, clearWindow: true));
      case AbsenceSpan.severalDays:
        _emitDraft(
          d.copyWith(
            to: d.to.isAfter(d.from) ? d.to : DateTime(d.from.year, d.from.month, d.from.day + 1),
            clearWindow: true,
          ),
        );
      case AbsenceSpan.partOfDay:
        _emitDraft(d.copyWith(to: d.from));
    }
  }

  void setFrom(DateTime? day) {
    if (day == null) {
      return;
    }
    final DateTime from = DateTime(day.year, day.month, day.day);
    final AbsenceDraft d = state.draft;
    _emitDraft(
      d.copyWith(
        from: from,
        to: state.span == AbsenceSpan.severalDays && d.to.isAfter(from) ? d.to : from,
      ),
    );
    _watchPeriods();
  }

  void setTo(DateTime? day) {
    if (day != null) {
      _emitDraft(state.draft.copyWith(to: DateTime(day.year, day.month, day.day)));
    }
  }

  /// One of the doctor's periods as the part of the day.
  void pickPeriod(PeriodEntity p) => _emitDraft(
    state.draft.copyWith(
      fromMin: p.startsMin,
      toMin: p.endsNextDay ? 24 * 60 : p.endsMin,
      periodId: p.id,
    ),
  );

  void setFromMin(int? m) => _emitDraft(_window(m, state.draft.toMin));

  void setToMin(int? m) => _emitDraft(_window(state.draft.fromMin, m));

  AbsenceDraft _window(int? from, int? to) {
    final AbsenceDraft d = state.draft;
    return AbsenceDraft(
      doctorId: d.doctorId,
      branchIds: d.branchIds,
      dayBranchIds: d.dayBranchIds,
      from: d.from,
      to: d.to,
      fromMin: from,
      toMin: to,
      reason: d.reason,
      reasonText: d.reasonText,
      defaultSubstituteId: d.defaultSubstituteId,
    );
  }

  void setWhere(AbsenceWhere w) {
    emit(state.copyWith(where: w));
    switch (w) {
      case AbsenceWhere.thisBranch:
        _emitDraft(state.draft.copyWith(branchIds: <String>[branchId]));
      case AbsenceWhere.allBranches:
        // All of them, stored as "all" only when the member reaches every one (R12).
        final bool reachesAll = doctorBranches.every(actions.reaches);
        _emitDraft(
          reachesAll
              ? state.draft.copyWith(allBranches: true)
              : state.draft.copyWith(branchIds: doctorBranches.where(actions.reaches).toList()),
        );
      case AbsenceWhere.pick:
        final Set<String> picked = state.picked.isEmpty ? <String>{branchId} : state.picked;
        emit(state.copyWith(picked: picked));
        _emitDraft(state.draft.copyWith(branchIds: picked.toList()));
    }
  }

  void togglePicked(String b) {
    if (!actions.reaches(b)) {
      return;
    }
    final Set<String> picked = <String>{...state.picked};
    if (!picked.remove(b)) {
      picked.add(b);
    }
    emit(state.copyWith(picked: picked));
    _emitDraft(state.draft.copyWith(branchIds: picked.toList()));
  }

  void setReason(DayAbsenceReason r) => _emitDraft(state.draft.copyWith(reason: r));

  void setNote(String t) => _emitDraft(state.draft.copyWith(reasonText: t));

  void setSubstitute(String? id) => _emitDraft(
    id == null
        ? state.draft.copyWith(clearSubstitute: true)
        : state.draft.copyWith(defaultSubstituteId: id),
  );

  /// The open absence of the doctor [d] can be added to: whole days, the same branches, starting
  /// on or after its first day and at most one day after its last, within [AbsenceRules.maxDays].
  static AbsenceEntity? joinable(AbsenceDraft d, List<AbsenceEntity> open) {
    if (d.hasWindow) {
      return null;
    }
    final DateTime from = DateTime(d.from.year, d.from.month, d.from.day);
    final DateTime to = DateTime(d.to.year, d.to.month, d.to.day);
    for (final AbsenceEntity a in open) {
      final DateTime f = DateTime.parse(a.fromDate);
      final DateTime t = DateTime.parse(a.toDate);
      final bool sameBranches =
          (a.branchIds == null && d.branchIds == null) ||
          (a.branchIds != null &&
              d.branchIds != null &&
              a.branchIds!.toSet().containsAll(d.branchIds!) &&
              d.branchIds!.toSet().containsAll(a.branchIds!));
      final DateTime end = to.isAfter(t) ? to : t;
      if (a.isEnded ||
          a.isShift ||
          a.hasWindow ||
          !sameBranches ||
          from.isBefore(f) ||
          from.isAfter(DateTime(t.year, t.month, t.day + 1)) ||
          DateTime.utc(
                end.year,
                end.month,
                end.day,
              ).difference(DateTime.utc(f.year, f.month, f.day)).inDays >=
              AbsenceRules.maxDays) {
        continue;
      }
      return a;
    }
    return null;
  }

  /// "Add to that absence": its last day moves to the new last day; no second record.
  Future<void> join() async {
    final AbsenceEntity? a = state.joinOffer;
    final ChangeAbsenceUsecase? change = actions.change;
    if (a == null || change == null || state.saving) {
      return;
    }
    emit(state.copyWith(saving: true, clearFailure: true, joinAsked: true));
    final DateTime t = DateTime.parse(a.toDate);
    final DateTime to = state.draft.to.isAfter(t) ? state.draft.to : t;
    final Either<Failure, int> r = await change(
      params: ChangeAbsenceParams(
        member: actions.member,
        absence: a,
        from: DateTime.parse(a.fromDate),
        to: to,
        clinicToday: today,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(saving: false, failure: f, clearJoin: true)),
      (int n) => emit(
        state.copyWith(saving: false, saved: (absenceId: a.id, affected: n), clearJoin: true),
      ),
    );
  }

  /// The offer was closed without an answer: nothing is saved.
  void dismissJoin() => emit(state.copyWith(clearJoin: true));

  /// "Record separately".
  Future<void> recordSeparately() async {
    emit(state.copyWith(joinAsked: true, clearJoin: true));
    await save();
  }

  Future<void> save() async {
    if (!state.canSave) {
      return;
    }
    if (!state.joinAsked && actions.change != null) {
      final List<AbsenceEntity> open = (await actions.watchOfDoctor(params: doctor.id).first)
          .getOrElse(() => const <AbsenceEntity>[]);
      final AbsenceEntity? join = joinable(state.draft, open);
      if (isClosed) {
        return;
      }
      if (join != null) {
        emit(state.copyWith(joinOffer: join));
        return;
      }
    }
    emit(state.copyWith(saving: true, clearFailure: true));
    final Either<Failure, ({String absenceId, int affected})> r = await actions.record(
      params: RecordAbsenceParams(member: actions.member, draft: state.draft, clinicToday: today),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(saving: false, failure: f)),
      (({String absenceId, int affected}) saved) =>
          emit(state.copyWith(saving: false, saved: saved)),
    );
  }

  @override
  Future<void> close() async {
    await _periods?.cancel();
    return super.close();
  }
}
