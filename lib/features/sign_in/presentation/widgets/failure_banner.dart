import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';

/// A plain-words notice for a failure. Needing the internet is calm (info), everything
/// else is a warning. Only the translated message is shown, never a technical one.
class FailureBanner extends StatelessWidget {
  const FailureBanner({required this.failure, super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool calm = failure is NeedsInternetFailure;
    return AppBanner(
      message: failureText(failure),
      icon: calm ? AppIcons.info : AppIcons.warning,
      fg: calm ? c.info : c.warning,
      bg: calm ? c.infoSoft : c.warningSoft,
    );
  }
}

/// The words for [f], with the number a failure carries (a wait, tries left).
String failureText(Failure f) => switch (f) {
  SignInThrottledFailure() => trCounted(f.messageKey, <String>[f.shown]),
  PinWaitFailure() => trCounted(f.messageKey, <String>['${f.seconds}']),
  WrongPinFailure() => trCounted(f.messageKey, <String>['${f.triesLeft}']),
  _ => f.messageKey.tr(),
};
