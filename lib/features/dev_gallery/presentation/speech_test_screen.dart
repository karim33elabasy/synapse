import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/tts/presentation/voice_status_bar.dart';
import 'package:synapse/core/tts/presentation/voice_tuning_fields.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Gallery › Test tools › Speech test: type any text or name, choose voice, speed, volume, repeats
/// and chime, play or stop (or play the same text with the female and the male voice), and see
/// the diacritized text and phonemes that went to the voice.
/// Quick buttons play the sample calls; the voices' state and download are at the top.
class SpeechTestScreen extends StatefulWidget {
  const SpeechTestScreen({super.key});

  @override
  State<SpeechTestScreen> createState() => _SpeechTestScreenState();
}

class _SpeechTestScreenState extends State<SpeechTestScreen> {
  final TextEditingController _text = TextEditingController(text: AnnouncementSamples.all.first.$2);
  TtsSettings? _draft;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  TtsCubit get _cubit => context.read<TtsCubit>();

  SpeakOptions _options(TtsSettings s) =>
      SpeakOptions(speed: s.speed, volume: s.volume, repeat: s.repeat, chime: s.chime);

  Future<void> _play(TtsSettings s, String text) async {
    // A changed voice must be saved to be loaded; the rest applies to this test only.
    if (s.arabicVoice != _cubit.state.settings.arabicVoice ||
        s.englishVoice != _cubit.state.settings.englishVoice) {
      await _cubit.save(
        _cubit.state.settings.copyWith(arabicVoice: s.arabicVoice, englishVoice: s.englishVoice),
      );
    }
    await _cubit.speak(text, options: _options(s));
  }

  Future<void> _pickFile() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'voices', extensions: <String>['bz2']),
      ],
    );
    if (file != null) {
      await _cubit.installFromFile(file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: BlocBuilder<TtsCubit, TtsState>(
        builder: (BuildContext context, TtsState st) {
          final TtsSettings s = _draft ?? st.settings;
          final bool ready = st.status.isReady;
          final SpokenText? said = st.lastSpoken;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              AppPageHeader(title: TtsStrings.testTitle.tr()),
              Text(
                TtsStrings.testIntro.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              AppSection(
                title: TtsStrings.testVoices.tr(),
                icon: AppIcons.speaker,
                child: VoiceStatusBar(cubit: _cubit, onPickFile: _pickFile),
              ),
              AppSection(
                title: TtsStrings.testText.tr(),
                icon: AppIcons.speech,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    AppTextField(key: const ValueKey<String>('speech_text'), controller: _text),
                    VoiceTuningFields(
                      value: s,
                      installed: st.status.installed,
                      compact: true,
                      onChanged: (TtsSettings v) => setState(() => _draft = v),
                    ),
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: <Widget>[
                        AppButton(
                          key: const ValueKey<String>('speech_play'),
                          label: TtsStrings.testPlay.tr(),
                          icon: AppIcons.play,
                          onPressed: ready ? () => unawaited(_play(s, _text.text)) : null,
                        ),
                        AppButton(
                          key: const ValueKey<String>('speech_stop'),
                          label: TtsStrings.stop.tr(),
                          icon: AppIcons.stop,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => unawaited(_cubit.stop()),
                        ),
                        for (final VoiceGender g in VoiceGender.values)
                          AppButton(
                            key: ValueKey<String>('speech_play_${g.value}'),
                            label: TtsStrings.testPlayAs.tr(
                              args: <String>[VoiceTuningFields.genderLabel(g)],
                            ),
                            variant: AppButtonVariant.secondary,
                            onPressed: ready
                                ? () {
                                    final TtsSettings v = VoiceTuningFields.withGender(s, g);
                                    setState(() => _draft = v);
                                    unawaited(_play(v, _text.text));
                                  }
                                : null,
                          ),
                        AppButton(
                          key: const ValueKey<String>('speech_preview'),
                          label: TtsStrings.testPreview.tr(),
                          variant: AppButtonVariant.ghost,
                          onPressed: () => unawaited(_cubit.preview(_text.text)),
                        ),
                      ],
                    ),
                    if (said != null) _Said(said: said),
                  ],
                ),
              ),
              AppSection(
                title: TtsStrings.testSamples.tr(),
                icon: AppIcons.megaphone,
                child: Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    for (final (String id, String text) in AnnouncementSamples.all)
                      AppButton(
                        key: ValueKey<String>('speech_sample_$id'),
                        label: id,
                        variant: AppButtonVariant.secondary,
                        onPressed: () {
                          setState(() => _text.text = text);
                          if (ready) {
                            unawaited(_play(s, text));
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// What went to the voice: the diacritized text and the phonemes per language part.
class _Said extends StatelessWidget {
  const _Said({required this.said});

  final SpokenText said;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('speech_sent'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(TtsStrings.testSent.tr(), style: context.type.label.copyWith(color: c.textMuted)),
          Text(said.spoken, style: context.type.title.copyWith(color: c.textPrimary)),
          Text(
            TtsStrings.testPhonemes.tr(),
            style: context.type.label.copyWith(color: c.textMuted),
          ),
          Directionality(
            textDirection: ui.TextDirection.ltr,
            child: Text(said.phonemes, style: context.type.body.copyWith(color: c.textSecondary)),
          ),
        ],
      ),
    );
  }
}
