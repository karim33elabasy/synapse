import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';

/// Pretend values for the texts shown on Settings › Guided steps (its step lines and preview card).
abstract class GuideSamples {
  /// A value for each text value name (`GuideKeys.args`).
  static Map<String, String> values() => <String, String>{
    'patient': GuideStrings.settingsSamplePatient.tr(),
    'doctor': GuideStrings.settingsSampleDoctor.tr(),
    'name': GuideStrings.settingsSampleColleague.tr(),
    'ticket_no': 'A-5',
    'amount': GuideStrings.settingsSampleAmount.tr(),
    'count': '3',
    'unpaid': '2',
    'calls': '4',
    'minutes': '20',
    'hours': '2',
    'days': '7',
  };

  static List<String> argsOf(List<String> names, Map<String, String> values) => <String>[
    for (final String n in names) values[n] ?? '',
  ];

  /// The step's line with pretend values in place of `{}`.
  static String stepText(StepDef s, Map<String, String> values) =>
      trCounted(s.textKey, argsOf(s.args, values));

  /// The flow's plain name: its title, or a name of its own when the title takes values.
  static String flowName(FlowDef f) =>
      f.titleArgs.isEmpty ? f.titleKey.tr() : 'guide.settings.names.${f.key}'.tr();

  /// Why a required step cannot be turned off.
  static String reasonOf(FlowDef f) => switch (f.key) {
    'day_start' => GuideStrings.settingsReasonOpen.tr(),
    'day_end' => GuideStrings.settingsReasonClose.tr(),
    'doctor_absent' => GuideStrings.settingsReasonAbsence.tr(),
    _ => GuideStrings.settingsReasonMoney.tr(),
  };
}
