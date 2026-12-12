import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// "Sign out of this PC" from the account menu: asks once, then removes the person from the lock
/// screen. Refused, with the number of waiting changes, while any of their work has not reached
/// the clinic (the same rule as the button in "My panel").
Future<void> confirmSignOutOfThisPc(
  BuildContext context, {
  required SignOutOfThisPcUsecase usecase,
  required String memberId,
}) async {
  final bool yes = await showAppConfirm(
    context,
    title: DevicesStrings.thisPcSignOutTitle.tr(),
    body: DevicesStrings.thisPcSignOutBody.tr(),
    confirmLabel: DevicesStrings.thisPcSignOutConfirm.tr(),
    cancelLabel: DevicesStrings.thisPcSignOutCancel.tr(),
    danger: true,
  );
  if (!yes) {
    return;
  }
  final Either<Failure, Unit> r = await usecase(params: memberId);
  if (!context.mounted) {
    return;
  }
  r.fold((Failure f) {
    final String message = f is WaitingChangesFailure
        ? trCounted(f.messageKey, <String>['${f.count}'])
        : f.messageKey.tr();
    AppToast.show(context, message: message, tone: AppTone.warning);
  }, (_) {});
}
