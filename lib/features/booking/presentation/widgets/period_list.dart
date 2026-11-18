import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// The doctor's periods of the day with their load ("18/25"); a full period shows its button per the decision.
class PeriodList extends StatelessWidget {
  const PeriodList({
    required this.periods,
    required this.max,
    required this.selectedId,
    required this.decision,
    required this.onChoose,
    required this.onAddExtra,
    required this.clock,
    this.nextNoOf,
    super.key,
  });

  final List<PeriodDay> periods;

  /// The limit per period from the policy (null = no limit).
  final int? max;
  final String? selectedId;

  /// What the last save attempt decided; null until a full period was tried.
  final BookDecision? decision;
  final ValueChanged<PeriodEntity> onChoose;
  final VoidCallback onAddExtra;

  /// Formats a minute-of-day in the clinic's clock.
  final String Function(int minutes) clock;

  /// Booking order: the turn number the next booking in a period gets; null for a plain period.
  final int Function(PeriodDay d)? nextNoOf;

  @override
  Widget build(BuildContext context) {
    if (periods.isEmpty) {
      return AppStatusChip(label: BookingStrings.noFreeTimes.tr());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(BookingStrings.bookingPeriod.tr(), style: context.type.label),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final PeriodDay d in periods)
              AppChip(
                key: ValueKey<String>('book_period_${d.period.id}'),
                label: _label(d),
                selected: selectedId == d.period.id,
                onPressed: () => onChoose(d.period),
              ),
          ],
        ),
        if (decision != null && decision != BookDecision.ok) _decision(),
      ],
    );
  }

  String _label(PeriodDay d) {
    final PeriodLoad l = load(d.lites, d.period.id, max);
    final String when = '${clock(d.period.startsMin)}–${clock(d.period.endsMin)}';
    final String loadText = l.max == null
        ? '${l.active}'
        : BookingStrings.bookingPeriodLoad.tr(args: <String>['${l.active}', '${l.max}']);
    final int Function(PeriodDay d)? next = nextNoOf;
    if (next == null) {
      return '$when · $loadText';
    }
    return '$when · $loadText · ${BookingStrings.nextNo.tr(args: <String>['${next(d)}'])}';
  }

  Widget _decision() {
    switch (decision!) {
      case BookDecision.fullCanOverbook:
        return AppButton(
          key: const ValueKey<String>('book_add_extra'),
          label: BookingStrings.bookingFullAddExtra.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: onAddExtra,
        );
      case BookDecision.fullNeedsApproval:
        return AppButton(
          key: const ValueKey<String>('book_ask_approval'),
          label: BookingStrings.bookingFullAskApproval.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: onAddExtra,
        );
      case BookDecision.fullOverbookOff:
        return AppStatusChip(label: BookingStrings.bookingFullOff.tr());
      case BookDecision.overMaxReached:
        return AppStatusChip(label: BookingStrings.bookingOverMaxReached.tr());
      case BookDecision.ok:
        return const SizedBox.shrink();
    }
  }
}
