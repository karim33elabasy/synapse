import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';

enum CloseDayChoice { openQueue, closeAnyway, cancel }

/// Closing the day with patients still waiting (specs/013 US2 scenario 4): say so plainly and offer
/// the queue, or closing anyway. It never refuses.
Future<CloseDayChoice> askCloseWithWaiting(BuildContext context, int waiting) async {
  final CloseDayChoice? r = await showAppDialog<CloseDayChoice>(
    context,
    builder: (BuildContext context) => AppDialog(
      key: const ValueKey<String>('close_day_waiting'),
      title: GuideStrings.closeWaitingTitle.counted(waiting),
      body: Text(GuideStrings.closeWaitingBody.tr()),
      actions: <Widget>[
        AppButton(
          label: GuideStrings.closeCancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(CloseDayChoice.cancel),
        ),
        AppButton(
          key: const ValueKey<String>('close_day_anyway'),
          label: GuideStrings.closeAnyway.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(CloseDayChoice.closeAnyway),
        ),
        AppButton(
          key: const ValueKey<String>('close_day_queue'),
          label: GuideStrings.closeOpenQueue.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(CloseDayChoice.openQueue),
        ),
      ],
    ),
  );
  return r ?? CloseDayChoice.cancel;
}
