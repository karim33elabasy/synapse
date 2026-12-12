import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';

/// Reports > Cash days: a tap on a day that is still open (QA2 F44). Whoever oversees the cash can close it from
/// here with the same closing sheet the Desk uses; anyone else is pointed to the Desk, where their own day closes.
/// [context] is the report page's (under the providers): the dialog below sits outside them and never reads them.
Future<void> openOpenCashDay(BuildContext context, String dayId) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null) {
    return;
  }
  final CashDayView? day = await f.loadDay(dayId);
  if (day == null || !day.day.isOpen || !context.mounted) {
    return;
  }
  final String? choice = await showDialog<String>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) => AppDialog(
      title: CashStrings.reportOpenTitle.tr(),
      body: Text(
        CashStrings.reportOpenBody.tr(
          args: <String>[day.day.businessDate, day.deviceName, day.openedByName],
        ),
        key: const ValueKey<String>('report_open_day_body'),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(dialog).pop(),
        ),
        if (f.canOversee)
          AppButton(
            key: const ValueKey<String>('report_close_day'),
            label: CashStrings.reportCloseDay.tr(),
            onPressed: () => Navigator.of(dialog).pop('close'),
          )
        else
          AppButton(
            key: const ValueKey<String>('report_go_desk'),
            label: CashStrings.reportGoDesk.tr(),
            onPressed: () => Navigator.of(dialog).pop('desk'),
          ),
      ],
    ),
  );
  if (!context.mounted) {
    return;
  }
  if (choice == 'close') {
    await showCloseDaySheet(context, day: day, otherPc: true);
  } else if (choice == 'desk') {
    context.go(AppRoutes.desk);
  }
}
