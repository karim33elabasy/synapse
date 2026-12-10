import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/tts/presentation/voice_status_bar.dart';
import 'package:synapse/core/tts/presentation/voice_tuning_fields.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// Settings › Calling patients › Calling aloud on this PC: the voices, speed, volume, repeats,
/// chime and the spoken sentence. Saved on this PC only. Shows nothing where the app provides no
/// announcer (plain tests of the settings page).
class VoiceCallingPanel extends StatelessWidget {
  const VoiceCallingPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final TtsCubit? cubit = _cubitOf(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<TtsCubit, TtsState>(
      bloc: cubit,
      buildWhen: (TtsState a, TtsState b) => a.settings != b.settings,
      builder: (BuildContext context, TtsState s) =>
          _Form(key: ValueKey<int>(s.settings.hashCode), initial: s.settings, cubit: cubit),
    );
  }

  static TtsCubit? _cubitOf(BuildContext context) {
    try {
      return BlocProvider.of<TtsCubit>(context);
    } on Object {
      return null;
    }
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.initial, required this.cubit, super.key});

  final TtsSettings initial;
  final TtsCubit cubit;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late TtsSettings _draft = widget.initial;
  late final TextEditingController _ar = TextEditingController(text: widget.initial.arabicTemplate);
  late final TextEditingController _en = TextEditingController(
    text: widget.initial.englishTemplate,
  );

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  TtsSettings get _current =>
      _draft.copyWith(arabicTemplate: _ar.text.trim(), englishTemplate: _en.text.trim());

  String? _tooLong(TextEditingController c) =>
      c.text.trim().length > AnnouncementText.maxTemplateLength
      ? SettingsStrings.callingTooLong.counted(AnnouncementText.maxTemplateLength)
      : null;

  Future<void> _pickFile() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'voices', extensions: <String>['bz2']),
      ],
    );
    if (file != null) {
      await widget.cubit.installFromFile(file.path);
    }
  }

  void _test() {
    final TtsSettings s = _current;
    const CallFacts sample = CallFacts(
      name: 'شريف فرج',
      doctor: 'هالة',
      room: '3',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    );
    final String text = AnnouncementText.call(
      sample,
      arabicTemplate: s.arabicTemplate,
      englishTemplate: s.englishTemplate,
      english: s.english,
    );
    unawaited(
      widget.cubit.speak(
        text,
        options: SpeakOptions(speed: s.speed, volume: s.volume, chime: s.chime, repeat: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TtsSettings s = _current;
    final bool valid = _tooLong(_ar) == null && _tooLong(_en) == null;
    return BlocListener<TtsCubit, TtsState>(
      bloc: widget.cubit,
      listenWhen: (TtsState a, TtsState b) =>
          a.saved != b.saved || (b.failureKey != null && a.failureKey != b.failureKey),
      listener: (BuildContext context, TtsState st) {
        if (st.failureKey != null) {
          AppToast.show(context, message: st.failureKey!.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: TtsStrings.saved.tr());
        }
      },
      child: Column(
        key: const ValueKey<String>('voice_calling'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(vertical: AppSizes.s8),
            color: c.border,
          ),
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.speaker, size: AppSizes.iconDesktop, color: c.textMuted),
              Expanded(
                child: AppInfoLabel(
                  label: TtsStrings.sectionTitle.tr(),
                  help: TtsStrings.sectionInfo.tr(),
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          VoiceStatusBar(cubit: widget.cubit, onPickFile: _pickFile),
          AppCheckbox(
            key: const ValueKey<String>('tts_enabled'),
            value: s.enabled,
            label: TtsStrings.enabled.tr(),
            help: TtsStrings.enabledInfo.tr(),
            onChanged: (bool v) => setState(() => _draft = _draft.copyWith(enabled: v)),
          ),
          VoiceTuningFields(
            value: s,
            installed: widget.cubit.state.status.installed,
            onChanged: (TtsSettings v) => setState(() => _draft = v),
          ),
          AppTextField(
            key: const ValueKey<String>('tts_template_ar'),
            controller: _ar,
            label: TtsStrings.templateAr.tr(),
            help: TtsStrings.templateInfo.tr(),
            hint: TtsStrings.templateHint.tr(),
            placeholder: AnnouncementText.defaultArabic,
            errorText: _tooLong(_ar),
            onChanged: (_) => setState(() {}),
          ),
          if (s.english)
            AppTextField(
              key: const ValueKey<String>('tts_template_en'),
              controller: _en,
              label: TtsStrings.templateEn.tr(),
              help: TtsStrings.templateInfo.tr(),
              hint: TtsStrings.templateHint.tr(),
              placeholder: AnnouncementText.defaultEnglish,
              errorText: _tooLong(_en),
              ltr: true,
              onChanged: (_) => setState(() {}),
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('tts_pronunciation'),
                label: TtsStrings.pronunciation.tr(),
                icon: AppIcons.speech,
                variant: AppButtonVariant.ghost,
                onPressed: () => context.push(AppRoutes.pronunciation),
              ),
              BlocBuilder<TtsCubit, TtsState>(
                bloc: widget.cubit,
                buildWhen: (TtsState a, TtsState b) => a.status.isReady != b.status.isReady,
                builder: (BuildContext context, TtsState st) => AppButton(
                  key: const ValueKey<String>('tts_test'),
                  label: TtsStrings.test.tr(),
                  icon: AppIcons.play,
                  variant: AppButtonVariant.secondary,
                  onPressed: st.status.isReady ? _test : null,
                ),
              ),
              AppButton(
                key: const ValueKey<String>('tts_stop'),
                label: TtsStrings.stop.tr(),
                icon: AppIcons.stop,
                variant: AppButtonVariant.ghost,
                onPressed: () => unawaited(widget.cubit.stop()),
              ),
              AppButton(
                key: const ValueKey<String>('tts_save'),
                label: TtsStrings.save.tr(),
                onPressed: !valid || s == widget.initial
                    ? null
                    : () => unawaited(widget.cubit.save(s)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
