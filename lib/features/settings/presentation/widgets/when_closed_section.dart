import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';

/// The words of one [WhenClosed] choice (a translation key).
String whenClosedLabelKey(WhenClosed w) => switch (w) {
  WhenClosed.keepBooked => SettingsStrings.whenClosedKeep,
  WhenClosed.finishWaiting => SettingsStrings.whenClosedFinish,
  WhenClosed.stop => SettingsStrings.whenClosedStop,
};

/// "A doctor whose bookings are closed today": the three choices in a list, with the explanation
/// behind the info icon and the line under the label. Used by Settings and the setup guide.
class WhenClosedField extends StatelessWidget {
  const WhenClosedField({required this.value, required this.onChanged, this.labelOf, super.key});

  final WhenClosed value;
  final ValueChanged<WhenClosed> onChanged;

  /// The words for each choice; the plain labels when null.
  final String Function(WhenClosed w)? labelOf;

  @override
  Widget build(BuildContext context) {
    return AppSelect<WhenClosed>(
      key: const ValueKey<String>('when_closed'),
      label: SettingsStrings.whenClosedLabel.tr(),
      help: SettingsStrings.infoWhenClosed.tr(),
      description: SettingsStrings.descWhenClosed.tr(),
      placeholder: SettingsStrings.whenClosedLabel.tr(),
      items: WhenClosed.values,
      labelOf: labelOf ?? (WhenClosed w) => whenClosedLabelKey(w).tr(),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Settings > Clinic rules > When bookings are closed (`settings.when_closed`, clinic-wide).
class WhenClosedSection extends StatefulWidget {
  const WhenClosedSection({required this.initial, required this.busy, super.key});

  final WhenClosed initial;
  final bool busy;

  @override
  State<WhenClosedSection> createState() => _WhenClosedSectionState();
}

class _WhenClosedSectionState extends State<WhenClosedSection> {
  late WhenClosed _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AppSection(
      title: SettingsStrings.whenClosedTitle.tr(),
      icon: AppIcons.lock,
      help: SettingsStrings.infoWhenClosed.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.whenClosedIntro.tr(), style: context.type.caption),
          WhenClosedField(value: _value, onChanged: (WhenClosed w) => setState(() => _value = w)),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('when_closed_save'),
              label: SettingsStrings.whenClosedSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || _value == widget.initial
                  ? null
                  : () => unawaited(
                      context.read<ClinicRulesCubit>().save(<String, dynamic>{
                        'when_closed': _value.value,
                      }),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
