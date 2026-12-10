import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/call_settings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/queue/presentation/widgets/call_bar.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/voice_calling_panel.dart';

/// Settings > Clinic > Calling patients: the sentence the call bar shows when a patient is sent
/// in, per language, how much of the name, and how long the bar stays; then how this PC says the
/// call aloud ([VoiceCallingPanel]).
class CallingSection extends StatefulWidget {
  const CallingSection({required this.initial, required this.busy, super.key});

  final CallSettings initial;
  final bool busy;

  @override
  State<CallingSection> createState() => _CallingSectionState();
}

class _CallingSectionState extends State<CallingSection> {
  static const List<int> _hideChoices = <int>[10, 20, 30, 60, 0];

  late final TextEditingController _ar = TextEditingController(
    text: widget.initial.templates['ar'] ?? '',
  );
  late final TextEditingController _en = TextEditingController(
    text: widget.initial.templates['en'] ?? '',
  );
  late CallNameStyle _name = widget.initial.nameStyle;
  late int _hide = widget.initial.hideAfterSec;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  CallSettings get _draft => CallSettings(
    templates: <String, String>{
      if (_ar.text.trim().isNotEmpty) 'ar': _ar.text.trim(),
      if (_en.text.trim().isNotEmpty) 'en': _en.text.trim(),
    },
    nameStyle: _name,
    hideAfterSec: _hide,
  );

  String? _tooLong(TextEditingController c) => c.text.trim().length > CallSettings.maxTemplateLength
      ? SettingsStrings.callingTooLong.counted(CallSettings.maxTemplateLength)
      : null;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CallSettings draft = _draft;
    final bool valid = _tooLong(_ar) == null && _tooLong(_en) == null;
    String sample(String name, PatientGender g) => callSentenceFor(
      context,
      settings: draft,
      name: name,
      doctor: SettingsStrings.callingSampleDoctor.tr(),
      ticket: 'A-12',
      gender: g,
      room: '2',
    );
    return AppSection(
      title: SettingsStrings.callingTitle.tr(),
      icon: AppIcons.megaphone,
      help: SettingsStrings.infoCalling.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.callingIntro.tr(), style: context.type.caption),
          AppTextField(
            key: const ValueKey<String>('calling_template_ar'),
            controller: _ar,
            label: SettingsStrings.callingTemplateAr.tr(),
            help: SettingsStrings.infoCalling.tr(),
            hint: SettingsStrings.callingTemplateHint.tr(),
            errorText: _tooLong(_ar),
            onChanged: (_) => setState(() {}),
          ),
          AppTextField(
            key: const ValueKey<String>('calling_template_en'),
            controller: _en,
            label: SettingsStrings.callingTemplateEn.tr(),
            help: SettingsStrings.infoCalling.tr(),
            hint: SettingsStrings.callingTemplateHint.tr(),
            errorText: _tooLong(_en),
            ltr: true,
            onChanged: (_) => setState(() {}),
          ),
          AppSegmented<CallNameStyle>(
            key: const ValueKey<String>('calling_name'),
            label: SettingsStrings.callingName.tr(),
            help: SettingsStrings.infoCallingName.tr(),
            value: _name,
            onChanged: (CallNameStyle s) => setState(() => _name = s),
            segments: <AppSegment<CallNameStyle>>[
              AppSegment<CallNameStyle>(
                value: CallNameStyle.first,
                label: SettingsStrings.callingNameFirst.tr(),
              ),
              AppSegment<CallNameStyle>(
                value: CallNameStyle.two,
                label: SettingsStrings.callingNameTwo.tr(),
              ),
              AppSegment<CallNameStyle>(
                value: CallNameStyle.full,
                label: SettingsStrings.callingNameFull.tr(),
              ),
            ],
          ),
          AppSelect<int>(
            key: const ValueKey<String>('calling_hide'),
            label: SettingsStrings.callingHide.tr(),
            help: SettingsStrings.infoCallingHide.tr(),
            items: <int>{..._hideChoices, _hide}.toList(),
            labelOf: (int s) => s == 0
                ? SettingsStrings.callingHideNever.tr()
                : SettingsStrings.callingHideSec.counted(s),
            value: _hide,
            placeholder: SettingsStrings.callingHide.tr(),
            onChanged: (int s) => setState(() => _hide = s),
          ),
          // What the bar will say, in the language on screen.
          Container(
            key: const ValueKey<String>('calling_preview'),
            padding: const EdgeInsets.all(AppSizes.s12),
            decoration: BoxDecoration(
              color: c.primarySoft,
              borderRadius: BorderRadius.circular(AppSizes.rLg),
              border: Border.all(color: c.primary),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(
                  SettingsStrings.callingPreview.tr(),
                  style: context.type.label.copyWith(color: c.primary),
                ),
                Text(
                  sample(SettingsStrings.callingSampleMale.tr(), PatientGender.male),
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
                Text(
                  sample(SettingsStrings.callingSampleFemale.tr(), PatientGender.female),
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('calling_save'),
              label: SettingsStrings.callingSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || !valid || draft == widget.initial
                  ? null
                  : () => unawaited(
                      context.read<ClinicRulesCubit>().save(<String, dynamic>{
                        'calling': draft.toMap(),
                      }),
                    ),
            ),
          ),
          // Saying the call aloud on this PC (its own settings, saved on the PC). The voice is a file on the
          // PC; the web build has no files, so the panel only shows on installed apps.
          if (!kIsWeb) const VoiceCallingPanel(),
        ],
      ),
    );
  }
}
