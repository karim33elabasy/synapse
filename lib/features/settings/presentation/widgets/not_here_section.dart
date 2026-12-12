import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/not_here_rule.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';

/// Settings > Clinic rules > When a called patient is not here (`settings.not_here_after`,
/// clinic-wide): how many patients go in before the missing one is called again.
class NotHereSection extends StatefulWidget {
  const NotHereSection({required this.initial, required this.busy, super.key});

  final int initial;
  final bool busy;

  @override
  State<NotHereSection> createState() => _NotHereSectionState();
}

class _NotHereSectionState extends State<NotHereSection> {
  late int _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final List<int> choices = <int>{...NotHereRule.choices, widget.initial}.toList()..sort();
    return AppSection(
      title: SettingsStrings.notHereTitle.tr(),
      icon: AppIcons.queue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.notHereIntro.tr(), style: context.type.caption),
          AppSelect<int>(
            key: const ValueKey<String>('not_here_after'),
            label: SettingsStrings.notHereLabel.tr(),
            placeholder: SettingsStrings.notHereLabel.tr(),
            items: choices,
            labelOf: (int n) => SettingsStrings.notHereOption.counted(n),
            value: _value,
            onChanged: (int n) => setState(() => _value = n),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('not_here_save'),
              label: SettingsStrings.notHereSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || _value == widget.initial
                  ? null
                  : () => unawaited(
                      context.read<ClinicRulesCubit>().save(<String, dynamic>{
                        'not_here_after': _value,
                      }),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
