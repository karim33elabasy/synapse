import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_select.dart';

/// The announcer's sound settings as fields: the voice (female / male, the same in Arabic and
/// English), the voice of each language, speed, volume, repeats, chime, English and the Egyptian
/// ج. Shared by the calling settings and the gallery's speech test page.
class VoiceTuningFields extends StatelessWidget {
  const VoiceTuningFields({
    required this.value,
    required this.installed,
    required this.onChanged,
    this.compact = false,
    super.key,
  });

  final TtsSettings value;

  /// Ids of the voices on this PC (marked in the pickers).
  final Set<String> installed;
  final ValueChanged<TtsSettings> onChanged;

  /// The test page: no English / Egyptian ج switches.
  final bool compact;

  static const List<double> speeds = <double>[0.7, 0.8, 0.9, 1.0, 1.1, 1.2];
  static const List<double> volumes = <double>[0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0];

  String _voiceLabel(TtsVoice v) {
    final String size = TtsStrings.sizeMb.tr(
      args: <String>['${(v.archiveBytes / 1000000).round()}'],
    );
    final String where = installed.contains(v.id)
        ? TtsStrings.installed.tr()
        : TtsStrings.notInstalled.tr();
    final String licence = v.commercialUse ? '' : ' · ${TtsStrings.nonCommercial.tr()}';
    return '${v.name} · $size · $where$licence';
  }

  static String genderLabel(VoiceGender? g) => switch (g) {
    VoiceGender.female => TtsStrings.genderFemale.tr(),
    VoiceGender.male => TtsStrings.genderMale.tr(),
    null => TtsStrings.genderMixed.tr(),
  };

  /// [s] with the recommended pair of [g]: the same gender in Arabic and English.
  static TtsSettings withGender(TtsSettings s, VoiceGender g) => s.copyWith(
    arabicVoice: TtsVoices.recommended(TtsLang.ar, g).id,
    englishVoice: TtsVoices.recommended(TtsLang.en, g).id,
  );

  @override
  Widget build(BuildContext context) {
    final TtsSettings s = value;
    Widget pick<T>({
      required String key,
      required String label,
      required String help,
      required List<T> items,
      required T current,
      required String Function(T v) labelOf,
      required ValueChanged<T> onPick,
    }) => AppSelect<T>(
      key: ValueKey<String>(key),
      label: label,
      help: help,
      items: <T>{...items, current}.toList(),
      labelOf: labelOf,
      value: current,
      placeholder: label,
      onChanged: onPick,
    );

    final VoiceGender? gender = TtsVoices.pairGender(s.arabicVoice, s.englishVoice);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        pick<VoiceGender?>(
          key: 'tts_voice_gender',
          label: TtsStrings.voiceGender.tr(),
          help: TtsStrings.voiceGenderInfo.tr(),
          items: VoiceGender.values,
          current: gender,
          labelOf: genderLabel,
          onPick: (VoiceGender? g) {
            if (g != null) {
              onChanged(withGender(s, g));
            }
          },
        ),
        pick<TtsVoice>(
          key: 'tts_voice_ar',
          label: TtsStrings.voiceAr.tr(),
          help: TtsStrings.voiceArInfo.tr(),
          items: _strong(TtsLang.ar),
          current: TtsVoices.byId(s.arabicVoice) ?? TtsVoices.forLang(TtsLang.ar).first,
          labelOf: _voiceLabel,
          onPick: (TtsVoice v) => onChanged(s.copyWith(arabicVoice: v.id)),
        ),
        pick<TtsVoice>(
          key: 'tts_voice_en',
          label: TtsStrings.voiceEn.tr(),
          help: TtsStrings.englishInfo.tr(),
          items: _strong(TtsLang.en),
          current: TtsVoices.byId(s.englishVoice) ?? TtsVoices.forLang(TtsLang.en).first,
          labelOf: _voiceLabel,
          onPick: (TtsVoice v) => onChanged(s.copyWith(englishVoice: v.id)),
        ),
        Wrap(
          spacing: AppSizes.s16,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            SizedBox(
              width: 200,
              child: pick<double>(
                key: 'tts_speed',
                label: TtsStrings.speed.tr(),
                help: TtsStrings.speedInfo.tr(),
                items: speeds,
                current: s.speed,
                labelOf: (double v) => v.toStringAsFixed(1),
                onPick: (double v) => onChanged(s.copyWith(speed: v)),
              ),
            ),
            SizedBox(
              width: 200,
              child: pick<double>(
                key: 'tts_volume',
                label: TtsStrings.volume.tr(),
                help: TtsStrings.volumeInfo.tr(),
                items: volumes,
                current: s.volume,
                labelOf: (double v) =>
                    TtsStrings.percent.tr(args: <String>['${(v * 100).round()}']),
                onPick: (double v) => onChanged(s.copyWith(volume: v)),
              ),
            ),
            SizedBox(
              width: 200,
              child: pick<int>(
                key: 'tts_repeat',
                label: TtsStrings.repeat.tr(),
                help: TtsStrings.repeatInfo.tr(),
                items: <int>[for (int i = 1; i <= TtsSettings.maxRepeat; i++) i],
                current: s.repeat,
                labelOf: (int v) =>
                    v == 1 ? TtsStrings.repeatOnce.tr() : TtsStrings.repeatTimes.counted(v),
                onPick: (int v) => onChanged(s.copyWith(repeat: v)),
              ),
            ),
          ],
        ),
        AppCheckbox(
          key: const ValueKey<String>('tts_chime'),
          value: s.chime,
          label: TtsStrings.chime.tr(),
          help: TtsStrings.chimeInfo.tr(),
          onChanged: (bool v) => onChanged(s.copyWith(chime: v)),
        ),
        if (!compact) ...<Widget>[
          AppCheckbox(
            key: const ValueKey<String>('tts_english'),
            value: s.english,
            label: TtsStrings.english.tr(),
            help: TtsStrings.englishInfo.tr(),
            onChanged: (bool v) => onChanged(s.copyWith(english: v)),
          ),
          AppCheckbox(
            key: const ValueKey<String>('tts_egyptian_jeem'),
            value: s.egyptianJeem,
            label: TtsStrings.egyptianJeem.tr(),
            help: TtsStrings.egyptianJeemInfo.tr(),
            onChanged: (bool v) => onChanged(s.copyWith(egyptianJeem: v)),
          ),
        ],
      ],
    );
  }
}

/// Only the clearer Supertonic voices are offered (an older saved voice moves to them).
List<TtsVoice> _strong(TtsLang lang) =>
    TtsVoices.forLang(lang).where((TtsVoice v) => v.kind == VoiceKind.supertonic).toList();
