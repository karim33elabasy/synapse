import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/widgets/bill_photo_field.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_photo_view.dart';

/// An expense's bill photo in its details (review C item 18): the photo saved with it, else one
/// attached later, each with its upload status; with neither, «ضيفي صورة للفاتورة» when [attach]
/// is given. The expense row itself never changes: a late photo is its own insert-only row.
class ExpensePhotoPanel extends StatelessWidget {
  const ExpensePhotoPanel({
    required this.expense,
    required this.uploads,
    required this.watchAttachment,
    this.attach,
    super.key,
  });

  final Expense expense;
  final UploadQueue uploads;
  final Stream<({String id, String path})?> Function(String expenseId) watchAttachment;

  /// Saves a kept photo as the expense's late attachment; null hides the button.
  final Future<void> Function(String expenseId, String localPath)? attach;

  @override
  Widget build(BuildContext context) {
    if (expense.photoPath != null) {
      return ExpensePhotoView(
        expenseId: expense.id,
        photoPath: expense.photoPath!,
        uploads: uploads,
      );
    }
    return StreamBuilder<({String id, String path})?>(
      stream: watchAttachment(expense.id),
      builder: (BuildContext context, AsyncSnapshot<({String id, String path})?> s) {
        final ({String id, String path})? a = s.data;
        if (a != null) {
          return ExpensePhotoView(expenseId: a.id, photoPath: a.path, uploads: uploads);
        }
        final Future<void> Function(String, String)? add = attach;
        if (add == null || expense.isReversal) {
          return Text(ExpenseStrings.detailsPhotoNone.tr());
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('expense_photo_add_later'),
            label: ExpenseStrings.photoAddLater.tr(),
            icon: AppIcons.image,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(_pick(context, add)),
          ),
        );
      },
    );
  }

  Future<void> _pick(BuildContext context, Future<void> Function(String, String) add) async {
    String? kept;
    final bool? ok = await showAppDialog<bool>(
      context,
      builder: (BuildContext d) => StatefulBuilder(
        builder: (BuildContext d, StateSetter set) => AppDialog(
          title: ExpenseStrings.photoAddLater.tr(),
          body: BillPhotoField(
            localPath: kept,
            keep: (bytes) => uploads.keep(bytes),
            onChanged: (String? p) => set(() => kept = p),
          ),
          actions: <Widget>[
            AppButton(
              label: BillingStrings.closeSheet.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(d).pop(false),
            ),
            AppButton(
              label: ExpenseStrings.photoAddLater.tr(),
              onPressed: kept == null ? null : () => Navigator.of(d).pop(true),
            ),
          ],
        ),
      ),
    );
    final String? path = kept;
    if (ok != true || path == null) {
      if (path != null) {
        await uploads.discard(path);
      }
      return;
    }
    await add(expense.id, path);
    if (context.mounted) {
      AppToast.show(context, message: ExpenseStrings.photoAdded.tr(), tone: AppTone.success);
    }
  }
}
