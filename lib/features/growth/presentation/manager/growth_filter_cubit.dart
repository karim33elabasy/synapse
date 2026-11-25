import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// The period and branch every Growth screen works on (specs/019 ui-contract): a preset or a custom range of at
/// most 400 days, and a branch (null = all branches). The screens' cubits listen to it.
class GrowthFilter extends Equatable {
  const GrowthFilter({required this.period, this.branchId, this.invalid = false});

  final GrowthPeriod period;
  final String? branchId;

  /// The custom range the member typed cannot be used (to before from, or over 400 days); [period] is the last
  /// good one.
  final bool invalid;

  GrowthPeriod get previous => period.previous();

  @override
  List<Object?> get props => <Object?>[period, branchId, invalid];
}

class GrowthFilterCubit extends Cubit<GrowthFilter> {
  GrowthFilterCubit({
    required DateTime today,
    this.weekStart = 6,
    GrowthPreset preset = GrowthPreset.thisMonth,
  }) : _today = DateTime(today.year, today.month, today.day),
       super(GrowthFilter(period: GrowthPeriods.preset(preset, today, weekStart: weekStart)));

  final DateTime _today;
  final int weekStart;

  void choose(GrowthPreset preset) {
    if (preset == GrowthPreset.custom) {
      emit(
        GrowthFilter(
          period: GrowthPeriod(from: state.period.from, to: state.period.to),
          branchId: state.branchId,
        ),
      );
      return;
    }
    emit(
      GrowthFilter(
        period: GrowthPeriods.preset(preset, _today, weekStart: weekStart),
        branchId: state.branchId,
      ),
    );
  }

  void custom(DateTime from, DateTime to) {
    final GrowthPeriod p = GrowthPeriod(from: from, to: to);
    emit(
      p.isValid
          ? GrowthFilter(period: p, branchId: state.branchId)
          : GrowthFilter(period: state.period, branchId: state.branchId, invalid: true),
    );
  }

  void branch(String? id) => emit(GrowthFilter(period: state.period, branchId: id));
}
