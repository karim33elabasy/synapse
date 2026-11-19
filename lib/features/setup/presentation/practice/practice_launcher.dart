import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/app/app_scope.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

/// Starts and ends the practice run (specs/012 US9). Practice restarts the app on a copy of this
/// PC's data that never syncs; ending it restarts on the real data and throws the copy away.
abstract class PracticeLauncher {
  /// Asks once, then restarts on the practice copy. The member unlocks with their PIN again.
  static Future<void> start(BuildContext context) async {
    final bool? go = await showAppDialog<bool>(
      context,
      builder: (BuildContext d) => AppDialog(
        title: SetupStrings.practiceConfirmTitle.tr(),
        body: Text(SetupStrings.practiceConfirmBody.tr()),
        actions: <Widget>[
          AppButton(
            label: SetupStrings.cancel.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(d).pop(false),
          ),
          AppButton(
            key: const ValueKey<String>('practice_confirm'),
            label: SetupStrings.practiceStart.tr(),
            onPressed: () => Navigator.of(d).pop(true),
          ),
        ],
      ),
    );
    if (go == true) {
      await AppScope.relaunch(practice: true);
    }
  }

  /// "Start for real" from practice: back to the real data, then the guide is finished for the
  /// clinic. Works offline (the finish waits on this PC until it reaches the server).
  static Future<void> startForReal() async {
    await AppScope.relaunch(practice: false);
    if (getIt.isRegistered<FinishSetupUsecase>()) {
      unawaited(getIt<FinishSetupUsecase>()(params: const NoParams()));
    }
  }
}
