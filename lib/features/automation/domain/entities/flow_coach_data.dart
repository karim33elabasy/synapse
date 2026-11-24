import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/rules/cost_estimate.dart';

/// What the coach reads besides the checks (specs/017 US6): Meta's prices of the clinic's country (the planning
/// estimate per person, shown to automation.manage only), the month's free conversation messages used, and the
/// flow's numbers of the last [days] days (`flow_step_stats`) for the suggestions.
class FlowCoachData extends Equatable {
  const FlowCoachData({
    this.country = 'EG',
    this.prices = const <PriceRow>[],
    this.freeServiceUsed = 0,
    this.steps = const <StepNumbers>[],
    this.sides = const <SplitSide>[],
    this.today,
  });

  /// The period the suggestions read.
  static const int days = 90;

  final String country;
  final List<PriceRow> prices;
  final int freeServiceUsed;

  /// Per step key, all versions joined.
  final List<StepNumbers> steps;

  /// The A/B sides.
  final List<SplitSide> sides;

  /// The day the prices were read for (the PC's clock); null before the first read.
  final DateTime? today;

  @override
  List<Object?> get props => <Object?>[country, prices, freeServiceUsed, steps, sides, today];
}
