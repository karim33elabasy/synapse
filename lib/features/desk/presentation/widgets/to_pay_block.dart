import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/money_glance_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';

/// Patients who left the room and still have to be settled. Each row has one action:
/// "Checkout" when reception enters the services, "Collect {amount}" once they are billed, or a
/// "Waiting for the doctor's services" chip while the doctor still has to enter them.
class ToPayBlock extends StatelessWidget {
  const ToPayBlock({
    required this.rows,
    required this.now,
    required this.fmt,
    required this.onSettle,
    this.doctorName,
    this.onOlder,
    super.key,
  });

  /// Opens "Visits not invoiced" for older days than the Desk keeps (null: hidden).
  final VoidCallback? onOlder;

  final List<ToPayRow> rows;
  final DateTime now;
  final String Function(num minor) fmt;

  /// Opens the checkout sheet or the collect dialog for the row.
  final ValueChanged<ToPayRow> onSettle;
  final String? Function(String doctorId)? doctorName;

  Widget _action(ToPayRow r) {
    switch (r.step) {
      case ToPayStep.checkout:
        return AppButton(
          key: ValueKey<String>('to_pay_act_${r.key}'),
          label: DeskStrings.deskActCheckout.tr(),
          size: AppButtonSize.lg,
          onPressed: () => onSettle(r),
        );
      case ToPayStep.collect:
        return AppButton(
          key: ValueKey<String>('to_pay_act_${r.key}'),
          label: DeskStrings.deskActCollectAmount.tr(args: <String>[fmt(r.balance)]),
          size: AppButtonSize.lg,
          onPressed: () => onSettle(r),
        );
      case ToPayStep.waitingDoctor:
        return Wrap(
          spacing: AppSizes.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AppStatusChip(
              key: ValueKey<String>('to_pay_wait_${r.key}'),
              label: DeskStrings.deskWaitingDoctorServices.tr(),
              tone: AppTone.info,
            ),
            // The way out when the doctor asks reception to enter it after all.
            AppButton(
              key: ValueKey<String>('to_pay_record_${r.key}'),
              label: DeskStrings.deskActRecordHere.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => onSettle(r),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DeskBlock(
      key: const ValueKey<String>('desk_to_pay'),
      title: DeskStrings.deskToPay.tr(),
      icon: AppIcons.money,
      iconTone: context.colors.tag(3),
      emptyText: DeskStrings.deskToPayEmpty.tr(),
      emptyKey: const ValueKey<String>('desk_to_pay_empty'),
      tone: AppTone.warning,
      footer: onOlder == null
          ? null
          : AppButton(
              key: const ValueKey<String>('desk_to_pay_older'),
              label: NotInvoicedStrings.title.tr(),
              help: NotInvoicedStrings.help.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: onOlder,
            ),
      children: <Widget>[
        for (final ToPayRow r in rows)
          DeskRow(
            key: ValueKey<String>('to_pay_${r.key}'),
            title: r.patientName,
            subtitle: <String>[
              ?doctorName?.call(r.doctorId),
              deskAge(now, r.endedAt),
            ].where((String x) => x.isNotEmpty).join(' · '),
            trailing: _action(r),
          ),
      ],
    );
  }
}
