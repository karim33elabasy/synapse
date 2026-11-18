# Calling patients aloud — setup and maintenance

How the announcer works, how to install the voices on a PC, add names, change the sentence,
swap voices, and later replace the voice with an Egyptian-accent one. The research and the
choices are in `docs/tts-research.md`.

## 1. Where things are

| What | Where |
| --- | --- |
| Engine (voices + libtashkeel in one background isolate) | `lib/core/tts/data/engine/sherpa_tts_engine.dart`, `ort_tashkeel.dart`; web stub `tts_engine_web.dart` |
| Text → phonemes (pure Dart, unit-tested) | `lib/core/tts/domain/rules/` (`speech_pipeline.dart`, `arabic_g2p.dart`, `english_g2p.dart`, `arabic_numbers.dart`, `names_dictionary.dart`, `language_segmenter.dart`, `announcement_text.dart`, `audio_mix.dart`) |
| Queue + speaker | `lib/core/tts/data/announcer.dart`, `audio_out.dart` (SoLoud) |
| Voice files | `lib/core/tts/data/model_store.dart`, catalog `lib/core/tts/domain/tts_voice.dart` |
| Settings / corrections (this PC) | `device_settings` rows `tts_settings`, `tts_name_corrections` (`tts_local_datasource.dart`) |
| Use cases, repo, cubit | `tts_usecases.dart`, `tts_repo.dart`, `data/tts_repo_impl.dart`, `manager/tts_cubit.dart` (app-wide in `app_providers.dart`) |
| Hook into calls | `CallBarCubit._say` (`lib/features/queue/presentation/manager/call_bar_cubit.dart`): every `announce` and "Call again" |
| Settings UI | Settings › Clinic › Calling patients › *Calling aloud on this PC* (`voice_calling_panel.dart`) |
| Pronunciation screen | `/settings/pronunciation` (`pronunciation_screen.dart`) |
| Test page | Design gallery › *Test tools* › Speech test (`/dev/speech-test`, dev tools builds) |
| Shipped data | `assets/tts/egyptian_names.json`, `libtashkeel.onnx` + `.maps.json`, `cmudict.txt.gz` (+ licence) |
| Samples tool | `tool/tts_samples.dart` → `docs/tts-samples/` |

Flow: Desk / Queue / Room → `announceCall` → `CallBarCubit.announce` → `AnnounceCallUsecase` →
`TtsRepoImpl.announceCall` → sentence from the template → `SpeechPipeline.plan` → engine
`synthesize` per phrase → `AudioMix.announcement` (chime, pauses, repeats, loudness) →
`Announcer` (one at a time) → speaker. If the voices are missing or failed, the chime alone plays
and the call bar still shows the sentence.

## 2. Installing the voices on a PC

1. Settings › Clinic › Calling patients › *Calling aloud on this PC* shows the state.
2. **Download the voices (43 MB)** fetches the chosen Arabic and English voices once from the
   sherpa-onnx GitHub release, checks SHA-256, keeps only `model.onnx` + `tokens.txt` in
   `<app support folder>/tts/<voice id>/` and loads them. From then on it works offline.
3. A PC without internet: download the archive(s) on another computer, copy them, and use
   **Install from a file**. Archives (name → SHA-256 in `tts_voice.dart`):
   - `https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-ar_JO-SA_miro_V2-high-int8.tar.bz2` (21.9 MB, default Arabic)
   - `…/vits-piper-ar_JO-kareem-low.tar.bz2` (67.1 MB)
   - `…/vits-piper-ar_JO-SA_dii-high-int8.tar.bz2` (22.0 MB)
   - `…/vits-piper-en_US-lessac-medium-int8.tar.bz2` (21.0 MB, default English)
   - `…/vits-piper-en_US-hfc_female-medium-int8.tar.bz2` (21.0 MB)
4. Press **Test the voice**. Keep the PC volume high and tune *Volume* here.

Recommended for a noisy waiting room: speed 0.9, said 2 times, chime on, volume 100 % with the
PC/speaker loud. Turn *Say calls aloud* off on PCs that are not next to the waiting room.

## 3. Adding or fixing names

- **On one PC, by staff**: Settings › Calling patients › *Name pronunciation*: type the name as it
  is written, *Listen*, correct the spelling in "How it is said" with tashkeel (or write it as it
  sounds), *Listen to the fix*, *Save*. Kept in `tts_name_corrections`, wins over the list.
- **For every clinic (in the app)**: edit `assets/tts/egyptian_names.json`. Groups: `male`,
  `female` (also used to guess المريض/المريضة when the file has no gender), `family`, `words`
  (call words). Key = the name as typed (any hamza form), value = the spoken spelling with full
  tashkeel. The spoken spelling may differ from the written one on purpose (فَاطْمَة "Fatma",
  عَمْر for عمرو, أُسْتَاز for أستاذ). Multi-word names ("عبد الرحمن", "منة الله") are matched first.
  Tips: put the case vowel you want on a joining word (عَبْدِ الرَّحْمٰن → "ʕabdirraħmaːn"), use
  ٰ (superscript alef) for a hidden long a (الرَّحْمٰن). Run `flutter test test/core/tts` (checks
  ≥150 names, tashkeel present, no conflicting keys).

## 4. Changing the sentence

Settings › Calling patients › *Spoken sentence in Arabic / English* (per PC). Placeholders:
`{patient}` المريض/المريضة ("Patient"), `{name}` (first / two / full name as the clinic's
*Name to call* setting), `{please}` اتفضل/اتفضلي ("please go to"), `{doctor}` (without "د." /
"Dr"), `{room}` "غرفة رقم ٣" / "room number 3" (a room that is not a number is said as written),
`{ticket}`. Commas make pauses; a part between commas whose fields are empty is skipped.
Default: `{patient} {name}، {please} لدكتور {doctor}، {room}`. Turn on *Also say it in English*
for the English sentence after the Arabic one (Arabic names inside it stay in the Arabic voice).

## 5. Swapping or adding a voice (and an Egyptian voice later)

Any Piper VITS voice that sherpa-onnx can load works, as long as its phonemes are espeak-style
IPA (all Piper voices are).

1. Add a `TtsVoice` to `TtsVoices.all` in `lib/core/tts/domain/tts_voice.dart`: id, language,
   name, archive file name, size, SHA-256 (`sha256sum file.tar.bz2`), the paths of the `.onnx`
   and `tokens.txt` inside the archive. If it is not on the sherpa-onnx release, host the
   `.tar.bz2` and change `TtsVoice.url` for it (add a `url` field).
2. Make it the default with `TtsVoices.defaultArabic` (existing PCs keep their choice).
3. Regenerate the samples (§7) and compare with Whisper or by ear.

**Egyptian-accent voice from NileTTS** (the real fix for Egyptian ج, ق and vowels):

1. Data: NileTTS (Hugging Face `KickItLikeShika`, ~38 h, two speakers, synthetic Egyptian
   speech) — check its licence for commercial use first. Diacritize the transcripts with
   libtashkeel and the names list, or keep them undiacritized and rely on step 2.
2. Phonemes: train on the **same phonemizer the app uses** (`ArabicG2p` with
   `egyptianJeem: true`), so training and inference match — export transcripts as phoneme
   strings with a small Dart script over `SpeechPipeline`, and write a `phoneme_id_map` with the
   symbols of `tokens.txt` (keep the existing id table so the app needs no change). Add Egyptian
   mappings as needed (ق → ʔ in colloquial words) in `arabic_g2p.dart` behind a voice flag.
3. Train: Piper training (OHF-Voice/piper1-gpl training scripts, or the older rhasspy/piper
   `piper_train`), fine-tuning from `ar_JO-SA_miro_V2-high` (`--resume_from_checkpoint`) for a
   few thousand steps on one GPU; medium or high quality at 22.05 kHz.
4. Export to ONNX (`piper_train.export_onnx`), add sherpa-onnx metadata with
   sherpa-onnx's `scripts/piper/add_meta_data.py` (gives `model.onnx` + `tokens.txt`),
   optionally quantize to int8 (`onnxruntime.quantization.quantize_dynamic`).
5. Package as `.tar.bz2` with `<folder>/<name>.onnx` and `<folder>/tokens.txt`, add it as in
   step 1, turn *Egyptian G for ج* on by default for it.

## 6. Known pronunciation problems and fixes

Checked by playing the 19 samples through Whisper large-v3-turbo and reading the transcripts
(`docs/tts-samples/samples_asr.json`). Fixed in this change:

| Heard | Cause | Fix |
| --- | --- | --- |
| "اتَّفَضَلَ" instead of "اِتْفَضَّل" | libtashkeel knows MSA, not the colloquial verb | call words in the dictionary (`words`) |
| "عَلَى" for the name علي | the word على collided with علي in the lookup key | "على" removed from the call words; test for conflicting keys |
| "مُحَمّد" read "muħammd" (vowel lost) | espeak-style shadda-after-vowel bug | marks reordered (shadda first) before phonemizing |
| "غرفة رقم" heard as "غور فرقا" | pausal "ɣurfa" + "raqam" blend | ة said "at" before a following word (غُرْفَة رَقَم → ɣurfat raqam) |
| First word clipped ("المريد") | phrase starting on a bare vowel; silence trim too tight | glottal stop at phrase start; gentler trim (60 ms pad) |
| Egyptian names with ج blurred ("رابل" for جابر) | the voices never heard "ɡ" | Egyptian ج off by default (switch available) |
| "Karim" said as "cream" in English | CMU dictionary entry | Egyptian Latin-name list before the dictionary |
| Case endings (شَرِيفٌ) | libtashkeel adds MSA endings | endings removed from model words (not from dictionary words) |

Still imperfect (by design or until an Egyptian voice exists):

- The accent is Levantine/Gulf MSA, not Egyptian: ج is "dʒ", ق is "q", ث is "θ".
- Rare names not in the list get libtashkeel's MSA reading (e.g. a foreign or rare family name);
  fix them once in *Name pronunciation*.
- Some short names are weak at the start of a phrase (هبة → "ابت", "هالة" → "هالا") — clear to a
  listener in the room, but worth a correction if staff hear it.
- عمرو is said "ʕamr" (no final vowel) — correct, but short.
- "رقم" is sometimes heard as "لقم"/"عقم" (the voice's flapped r after "غرفة"); "منة الله" can
  blur into one word. Both are intelligible in context; staff can respell them if they prefer
  (e.g. a template with "أوضة رقم" or "غرفة ٣" without رقم).
- English names typed in Latin that are neither in CMU nor the Egyptian list use spelling rules.

## 7. Samples and tests

```bash
# voices unpacked under <dir>/<archive name without .tar.bz2>/
dart run tool/tts_samples.dart --models <dir> --out docs/tts-samples \
    --ort ~/.pub-cache/hosted/pub.dev/sherpa_onnx_linux-2.0.1/linux/x64/libonnxruntime.so
dart run tool/tts_samples.dart --models <dir> --only-text   # text + phonemes, no audio
flutter test test/core/tts
```

The tool uses the same pipeline and engine as the app (it reads `assets/tts` directly).

## 8. Troubleshooting

- *Voices could not be started*: the files are damaged (delete `<app support>/tts/` and download
  again) or the platform library failed to load (check the sherpa-onnx DLLs next to the exe on
  Windows).
- *Checksum* error: the download or the copied file is incomplete or not the expected archive.
- No sound but status *ready*: check the Windows output device; SoLoud uses the default device.
- The web build never speaks (by design).

## macOS: onnxruntime for automatic tashkeel

The sherpa-onnx macOS library has onnxruntime built in but keeps its C API private, so
libtashkeel cannot use it. `macos/onnxruntime_mac/onnxruntime_mac.podspec` adds Microsoft's
official onnxruntime 1.22.0 dylib, which `macos/Podfile` installs:

- `pod install` downloads the `Microsoft.ML.OnnxRuntime` NuGet package (about 120 MB, once,
  checked against its SHA-256 and then cached by CocoaPods). It joins the arm64 and x86_64
  builds into one universal `libonnxruntime.dylib` (about 70 MB) and embeds it in
  `SYNAPSE.app/Contents/Frameworks`.
- `ort_tashkeel.dart` opens it from there. The dylib needs macOS 13.3 or later. On an older Mac,
  or if it is missing, the voices still speak without automatic tashkeel (the names dictionary
  still applies) and the log says `tts: automatic tashkeel is off on this device`.
- To change the version: set `ORT_VERSION` and `:sha256` in the podspec
  (`sha256sum microsoft.ml.onnxruntime.<v>.nupkg`), then run `pod install` in `macos/`.

## Android and iOS: onnxruntime for automatic tashkeel

- **Android:** nothing extra. The sherpa-onnx Android packages ship `libonnxruntime.so` with a
  public `OrtGetApiBase`, which `ort_tashkeel.dart` opens by name.
- **iOS:** the sherpa-onnx iOS framework keeps its onnxruntime private, so `ios/Podfile` adds the
  official static `onnxruntime-c` pod (1.20.0, iOS 13+). `ios/Runner/AppDelegate.swift` calls
  `OrtGetApiBase()` once at launch (declared in `Runner-Bridging-Header.h`), which keeps it linked
  and exported, and Dart finds it with `DynamicLibrary.process()`. If it can't be found, the voices
  still speak without automatic tashkeel.
