import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';

/// A refusal in plain words. When cash was refused because no cash day is open, it also offers to open the day
/// (specs/006 US2): what was typed stays, and pressing Save again retries the same save.
class FailureLine extends StatelessWidget {
  const FailureLine({required this.failure, super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Future<bool> Function(BuildContext)? open = failure is CashDayNotOpenFailure
        ? readBillingFactory(context)?.openCashDay
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(failure.messageKey.tr(), style: context.type.body.copyWith(color: c.danger)),
        if (open != null)
          AppButton(
            key: const ValueKey<String>('open_day_from_money'),
            label: CashStrings.openDayToTake.tr(),
            variant: AppButtonVariant.soft,
            onPressed: () => open(context),
          ),
      ],
    );
  }
}
