import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';

/// "Open the cash day" for a sheet or dialog that sits on the root navigator, OUTSIDE the providers that hold the cash
/// factory (QA2 F73): made from the CALLER's context before the sheet opens, so pressing the button works.
class OpenDayAction {
  const OpenDayAction(this.run);

  final Future<bool> Function() run;

  /// Wraps [child] (a sheet or dialog body) so a [FailureLine] in it can open the day; [caller] is the context
  /// the sheet is opened from. Without a cash day in the app the child is returned as it is.
  static Widget provide(BuildContext caller, Widget child) {
    final BillingFactory? f = readBillingFactory(caller);
    final Future<bool> Function(BuildContext)? open = f?.openCashDay;
    if (open == null) {
      return child;
    }
    return RepositoryProvider<OpenDayAction>.value(
      value: OpenDayAction(() => open(caller)),
      child: child,
    );
  }
}

/// A refusal in plain words. When cash was refused because no cash day is open, it also offers to open the day
/// (specs/006 US2): what was typed stays, and pressing Save again retries the same save.
class FailureLine extends StatelessWidget {
  const FailureLine({required this.failure, super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    Future<bool> Function()? open;
    if (failure is CashDayNotOpenFailure) {
      try {
        open = RepositoryProvider.of<OpenDayAction>(context).run;
      } on FlutterError {
        final Future<bool> Function(BuildContext)? viaFactory = readBillingFactory(
          context,
        )?.openCashDay;
        open = viaFactory == null ? null : () => viaFactory(context);
      }
    }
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
            onPressed: () => open!(),
          ),
      ],
    );
  }
}
