import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';

/// Settings > Clinic rules > Patient messages (`settings.patient_whatsapp`, specs/011 R10): the
/// clinic's WhatsApp number. With it, each call about a change offers a prepared WhatsApp message;
/// empty hides the button. Nothing is sent by itself.
class PatientMessagesSection extends StatefulWidget {
  const PatientMessagesSection({required this.initial, required this.busy, super.key});

  final String? initial;
  final bool busy;

  @override
  State<PatientMessagesSection> createState() => _PatientMessagesSectionState();
}

class _PatientMessagesSectionState extends State<PatientMessagesSection> {
  late final TextEditingController _number = TextEditingController(text: widget.initial ?? '');
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  String get _value => _number.text.replaceAll(RegExp(r'[\s-]'), '');

  void _save() {
    final String v = _value;
    if (v.isNotEmpty && ClinicRules.whatsappOf(v) == null) {
      setState(() => _error = SettingsStrings.patientMsgBad.tr());
      return;
    }
    setState(() => _error = null);
    unawaited(
      context.read<ClinicRulesCubit>().save(<String, dynamic>{
        'patient_whatsapp': v.isEmpty ? null : v,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool changed = _value != (widget.initial ?? '');
    return AppSection(
      title: SettingsStrings.patientMsgTitle.tr(),
      icon: AppIcons.chat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.patientMsgIntro.tr(), style: context.type.caption),
          AppTextField(
            key: const ValueKey<String>('patient_whatsapp'),
            controller: _number,
            kind: AppTextFieldKind.phone,
            label: SettingsStrings.patientMsgLabel.tr(),
            hint: SettingsStrings.patientMsgHint.tr(),
            errorText: _error,
            maxLength: 20,
            onChanged: (_) => setState(() => _error = null),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('patient_whatsapp_save'),
              label: SettingsStrings.patientMsgSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || !changed ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}
