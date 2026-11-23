import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// How warm a lead is (specs/016). The words are fixed; the clinic never picks a colour.
enum AppTemperature { hot, warm, cold, notInterested, unreachable, notYet }

extension AppTemperatureLook on AppTemperature {
  /// The word, already translated.
  String get word => switch (this) {
    AppTemperature.hot => InboxStrings.temperatureHot.tr(),
    AppTemperature.warm => InboxStrings.temperatureWarm.tr(),
    AppTemperature.cold => InboxStrings.temperatureCold.tr(),
    AppTemperature.notInterested => InboxStrings.temperatureNotInterested.tr(),
    AppTemperature.unreachable => InboxStrings.temperatureUnreachable.tr(),
    AppTemperature.notYet => InboxStrings.temperatureNotYet.tr(),
  };

  IconData get icon => switch (this) {
    AppTemperature.hot => AppIcons.hot,
    AppTemperature.warm => AppIcons.warm,
    AppTemperature.cold => AppIcons.cold,
    AppTemperature.notInterested => AppIcons.notInterested,
    AppTemperature.unreachable => AppIcons.unreachable,
    AppTemperature.notYet => AppIcons.clock,
  };

  AppTone get tone => switch (this) {
    AppTemperature.hot => AppTone.danger,
    AppTemperature.warm => AppTone.warning,
    AppTemperature.cold => AppTone.info,
    AppTemperature.notInterested ||
    AppTemperature.unreachable ||
    AppTemperature.notYet => AppTone.neutral,
  };
}

/// A person's temperature: word + icon + tone, so colour is never the only signal.
/// Screen readers hear "Temperature: Hot".
class AppTemperatureChip extends StatelessWidget {
  const AppTemperatureChip(this.temperature, {super.key});

  final AppTemperature temperature;

  @override
  Widget build(BuildContext context) {
    final String word = temperature.word;
    return Semantics(
      label: InboxStrings.temperatureSemantics.tr(args: <String>[word]),
      excludeSemantics: true,
      child: AppStatusChip(label: word, tone: temperature.tone, icon: temperature.icon),
    );
  }
}
