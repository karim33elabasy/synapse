import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/guide/presentation/manager/guided_steps_settings_cubit.dart';

/// The numbers of Settings › Guided steps, each with what it does and its range.
class GuideNumbersSection extends StatelessWidget {
  const GuideNumbersSection({
    required this.controllers,
    required this.closeAt,
    required this.onCloseAt,
    required this.invalid,
    required this.enabled,
    super.key,
  });

  final Map<GuideNumber, TextEditingController> controllers;

  /// The fixed closing time in minutes since midnight; null when it comes from the doctors' hours.
  final int? closeAt;
  final ValueChanged<int?> onCloseAt;
  final Set<GuideNumber> invalid;
  final bool enabled;

  String _range(GuideNumber n) =>
      (n == GuideNumber.offlineWarn ? GuideStrings.settingsRangeH : GuideStrings.settingsRangeMin)
          .counted(n.max, args: <String>['${n.min}', '${n.max}']);

  Widget _field(GuideNumber n, String label, String desc) => AppTextField(
    key: ValueKey<String>('guide_number_${n.name}'),
    controller: controllers[n],
    label: label.tr(),
    description: '${desc.tr()} ${_range(n)}',
    kind: AppTextFieldKind.number,
    enabled: enabled,
    errorText: invalid.contains(n) ? GuideStrings.settingsInvalid.tr() : null,
  );

  @override
  Widget build(BuildContext context) {
    return AppSection(
      title: GuideStrings.settingsNumbers.tr(),
      help: GuideStrings.settingsNumbersHelp.tr(),
      icon: AppIcons.clock,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          _field(
            GuideNumber.longWait,
            GuideStrings.settingsLongWait,
            GuideStrings.settingsLongWaitDesc,
          ),
          _field(
            GuideNumber.closeWarn,
            GuideStrings.settingsCloseWarn,
            GuideStrings.settingsCloseWarnDesc,
          ),
          IgnorePointer(
            ignoring: !enabled,
            child: AppTimeField(
              key: const ValueKey<String>('guide_close_at'),
              value: closeAt,
              label: GuideStrings.settingsCloseAt.tr(),
              description: GuideStrings.settingsCloseAtDesc.tr(),
              onChanged: onCloseAt,
            ),
          ),
          _field(
            GuideNumber.offlineWarn,
            GuideStrings.settingsOffline,
            GuideStrings.settingsOfflineDesc,
          ),
          _field(
            GuideNumber.doctorLate,
            GuideStrings.settingsDoctorLate,
            GuideStrings.settingsDoctorLateDesc,
          ),
        ],
      ),
    );
  }
}
