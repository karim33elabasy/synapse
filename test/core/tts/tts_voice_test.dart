import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';
import 'package:synapse/core/tts/presentation/voice_tuning_fields.dart';

void main() {
  group('TtsVoices', () {
    test('the default pair is matched, commercial-use and from one download', () {
      final TtsVoice ar = TtsVoices.byId(TtsVoices.defaultArabic)!;
      final TtsVoice en = TtsVoices.byId(TtsVoices.defaultEnglish)!;
      expect(ar.lang, TtsLang.ar);
      expect(en.lang, TtsLang.en);
      expect(ar.gender, en.gender);
      expect(ar.gender, TtsVoices.defaultGender);
      expect(ar.commercialUse && en.commercialUse, isTrue);
      expect(TtsVoices.pairGender(ar.id, en.id), TtsVoices.defaultGender);
      expect(TtsVoices.missingPacks(<String>[ar.id, en.id], const <String>{}), hasLength(1));
    });

    test('both genders have a recommended voice in both languages', () {
      for (final VoiceGender g in VoiceGender.values) {
        for (final TtsLang l in TtsLang.values) {
          final TtsVoice v = TtsVoices.recommended(l, g);
          expect(v.gender, g);
          expect(v.lang, l);
          expect(v.commercialUse, isTrue);
        }
      }
    });

    test('choosing a gender sets a matching pair', () {
      final TtsSettings male = VoiceTuningFields.withGender(const TtsSettings(), VoiceGender.male);
      expect(TtsVoices.pairGender(male.arabicVoice, male.englishVoice), VoiceGender.male);
      final TtsSettings mixed = male.copyWith(englishVoice: TtsVoices.defaultEnglish);
      expect(TtsVoices.pairGender(mixed.arabicVoice, mixed.englishVoice), isNull);
    });

    test('ids, archives and checksums are unique and well formed', () {
      expect(TtsVoices.all.map((TtsVoice v) => v.id).toSet(), hasLength(TtsVoices.all.length));
      expect(
        TtsVoicePacks.all.map((TtsVoicePack p) => p.archive).toSet(),
        hasLength(TtsVoicePacks.all.length),
      );
      for (final TtsVoicePack p in TtsVoicePacks.all) {
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(p.sha256), isTrue, reason: p.id);
        expect(p.archiveBytes, greaterThan(1000000), reason: p.id);
        expect(p.files, isNotEmpty);
        expect(TtsVoicePacks.byArchive(p.archive), p);
        expect(TtsVoices.all.where((TtsVoice v) => v.pack == p), isNotEmpty, reason: p.id);
      }
    });

    test('voices whose licence forbids commercial use are never recommended', () {
      for (final TtsVoice v in TtsVoices.all.where((TtsVoice v) => !v.commercialUse)) {
        expect(v.id, isNot(TtsVoices.defaultArabic));
        expect(v.id, isNot(TtsVoices.defaultEnglish));
      }
    });

    test('old settings move to the Supertonic female voices; a cancelled download is kept', () {
      final TtsSettings old = TtsSettings.fromJson(
        '{"ar_voice": "ar-miro-v2", "en_voice": "en-lessac", "auto_download_off": true}',
      );
      expect(old.arabicVoice, TtsVoices.defaultArabic);
      expect(old.englishVoice, TtsVoices.defaultEnglish);
      expect(old.autoDownloadOff, isTrue);
      expect(TtsSettings.fromJson(old.toJson()), old);
    });
  });
}
