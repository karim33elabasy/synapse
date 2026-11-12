import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';

class BulkChangeState extends Equatable {
  const BulkChangeState({
    this.services = const <ServiceEntity>[],
    this.departmentId,
    this.raise = true,
    this.percent,
    this.step = RoundingStep.five,
    this.note = '',
    this.rows = const <BulkRow>[],
    this.failure,
    this.busy = false,
    this.appliedCount,
  });

  final List<ServiceEntity> services;

  /// Null means every service; otherwise only the specialty's services.
  final String? departmentId;
  final bool raise;

  /// The percent as typed, without its sign (the sign comes from [raise]).
  final double? percent;
  final RoundingStep step;
  final String note;
  final List<BulkRow> rows;
  final Failure? failure;
  final bool busy;

  /// Set after an apply: how many services changed.
  final int? appliedCount;

  int get applying => rows.where((BulkRow r) => r.applies).length;

  BulkChangeState copyWith({
    List<ServiceEntity>? services,
    String? departmentId,
    bool clearDepartment = false,
    bool? raise,
    double? percent,
    bool clearPercent = false,
    RoundingStep? step,
    String? note,
    List<BulkRow>? rows,
    Failure? failure,
    bool clearFailure = false,
    bool? busy,
    int? appliedCount,
  }) => BulkChangeState(
    services: services ?? this.services,
    departmentId: clearDepartment ? null : (departmentId ?? this.departmentId),
    raise: raise ?? this.raise,
    percent: clearPercent ? null : (percent ?? this.percent),
    step: step ?? this.step,
    note: note ?? this.note,
    rows: rows ?? this.rows,
    failure: clearFailure ? null : (failure ?? this.failure),
    busy: busy ?? this.busy,
    appliedCount: appliedCount ?? this.appliedCount,
  );

  @override
  List<Object?> get props => <Object?>[
    services,
    departmentId,
    raise,
    percent,
    step,
    note,
    rows,
    failure,
    busy,
    appliedCount,
  ];
}

/// The bulk price change: scope, direction, percent, rounding and a note, with a live preview.
class BulkChangeCubit extends Cubit<BulkChangeState> {
  BulkChangeCubit({required this.planUsecase, required this.applyUsecase, required this.member})
    : super(const BulkChangeState());

  final PlanBulkChangeUsecase planUsecase;
  final ApplyBulkChangeUsecase applyUsecase;
  final CurrentMember? member;

  void setServices(List<ServiceEntity> services) {
    emit(state.copyWith(services: services));
    _preview();
  }

  void setDepartment(String? departmentId) {
    emit(state.copyWith(departmentId: departmentId, clearDepartment: departmentId == null));
    _preview();
  }

  void setRaise(bool raise) {
    emit(state.copyWith(raise: raise));
    _preview();
  }

  /// [text] is what was typed; a value that is not a number clears the preview.
  void setPercentText(String text) {
    final double? value = double.tryParse(text.trim().replaceAll(',', '.'));
    emit(state.copyWith(percent: value, clearPercent: value == null));
    _preview();
  }

  void setStep(RoundingStep step) {
    emit(state.copyWith(step: step));
    _preview();
  }

  void setNote(String note) => emit(state.copyWith(note: note));

  Future<void> _preview() async {
    final double? p = state.percent;
    if (p == null || p == 0) {
      emit(state.copyWith(rows: const <BulkRow>[], clearFailure: true));
      return;
    }
    final String? dept = state.departmentId;
    final List<ServiceEntity> scope = <ServiceEntity>[
      for (final ServiceEntity s in state.services)
        if (dept == null || s.departmentId == dept) s,
    ];
    final Either<Failure, List<BulkRow>> r = await planUsecase(
      params: PlanBulkParams(services: scope, percent: state.raise ? p : -p, step: state.step),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(rows: const <BulkRow>[], failure: f)),
      (List<BulkRow> rows) => emit(state.copyWith(rows: rows, clearFailure: true)),
    );
  }

  Future<void> apply() async {
    if (state.busy || state.applying == 0) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final int count = state.applying;
    final Either<Failure, Unit> r = await applyUsecase(
      params: ApplyBulkChangeParams(rows: state.rows, note: state.note, member: member),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: f)),
      (_) => emit(state.copyWith(busy: false, appliedCount: count)),
    );
  }
}
