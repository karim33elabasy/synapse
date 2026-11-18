# Offline text-to-speech for calling patients — research and decision

Nov 18, 2026 · feature branch `feature/offline-tts-patient-calling`

The goal: the PC in reception says every call over a speaker, offline, in Arabic first
("المريض شريف فرج، اتفضل لدكتور أحمد، غرفة رقم ٣") and optionally in English, with Egyptian
names said right. This file records what was checked, what was measured, and what was chosen.
`docs/tts-setup.md` is the how-to.

## 1. The app (what the feature has to fit)

- Flutter, feature-first clean architecture (`docs/ARCHITECTURE.md`): cubits → use cases →
  repository (`Either<Failure, T>`) → data sources; `get_it` in `services_locator.dart`; strings
  through `tool/add_strings.py` (en, ar-EG + male, ar-SA, ar).
- Targets in the repo: **windows, macos, linux, android, ios, web** (all six folders exist).
  The reception PC is a Windows desktop in practice; the web build must keep building.
- The existing call flow: `announceCall(context, ticket)` (Desk, Queue, Room) →
  `CallBarCubit.announce` → `LoadCallInfoUsecase` (patient name, gender, birth date, doctor,
  room) → the call bar card shows the sentence to read aloud; "Call again" re-announces.
  Calling settings (`organizations.settings.calling`: templates, name style, hide time) are
  clinic-wide and synced. There was no sound at all, no chime asset.
- Per-PC settings live in the local `device_settings` table (`LocalDeviceSettingsDatasource`).

## 2. sherpa-onnx (k2-fsa) — current state

| Item | Finding |
| --- | --- |
| Latest Flutter package | `sherpa_onnx` **2.0.1** on pub.dev (platform packages for Android arm64/armv7/x86/x86_64, iOS, Linux x64/aarch64, macOS, Windows x64/arm64, Web/WASM). |
| Bundled runtime | onnxruntime **1.28.2** (Linux/Windows/Android: separate `libonnxruntime.so` / `onnxruntime.dll`; macOS/iOS: linked into the sherpa framework, `OrtGetApiBase` exported). |
| TTS API | `OfflineTts(OfflineTtsConfig(model: OfflineTtsModelConfig(vits: OfflineTtsVitsModelConfig(model, tokens, …))))`, `generateWithConfig(text, OfflineTtsGenerationConfig(speed, sid, phonemeCodepoints, …))` → `GeneratedAudio(samples: Float32List, sampleRate)`. `initBindings()` must run in **every isolate** that uses it. |
| **Breaking change in 2.0.0** | "Remove espeak-ng and piper-phonemize from sherpa-onnx (#4055)". Piper/VITS models no longer phonemize text: `generate(text)` on a Piper voice fails with *"phoneme_codepoints is empty, no lexicon, and no frontend available"* (reproduced here). The caller must pass phonemes (`phonemeCodepoints`) or a lexicon. The suggested companion is the `piper_phonemize` package (1.5.9) — **GPL-3.0**, because espeak-ng is GPL-3.0. The online docs and model pages still show the 1.x `text` examples. |
| Web | Supported through `sherpa_onnx_web` (WASM, ~15 MB of assets). Not used by this feature (see §8). |
| Diacritization | 2.0 also has `OfflineDiacritization` (CATT encoder/decoder models) in C/Python/Kotlin, not yet in Dart. |

**Licence consequence.** SYNAPSE is a closed commercial product. Linking a GPL-3.0 phonemizer
(espeak-ng through `piper_phonemize`, or sherpa-onnx 1.x which had espeak-ng built in) would put
the app under GPL obligations. So the app **phonemizes itself**, license-clean:

- **Arabic**: fully diacritized Arabic maps to sound almost one to one, so a small rule set
  (`lib/core/tts/domain/rules/arabic_g2p.dart`) writes the same IPA symbols espeak-ng writes for
  Arabic (the Piper Arabic voices were trained on espeak-ng output: ص → s̪, ط → t̪, ظ → ð,
  diphthongs "ai"/"au", stress marks). espeak-ng was used **only at development time** in a
  scratch environment as a reference to copy its symbol conventions; it is not shipped.
  The rules also fix two espeak-ng errors seen while testing: a shadda typed after its vowel
  loses the vowel ("مُحَمَّد" → "muħammd"), and lam before a sun letter is kept.
- **English**: the CMU Pronouncing Dictionary (BSD licence, 124k words, 0.85 MB gzipped asset,
  licence shipped as `assets/tts/CMUDICT_LICENSE.txt`) converted from ARPAbet to the same IPA,
  plus a small list of Egyptian names in Latin letters, plus simple letter rules for unknown
  words.

## 3. Voices (sherpa-onnx "tts-models" release)

Arabic voices available for sherpa-onnx today (k2-fsa.github.io/sherpa/onnx/tts/all/Arabic):
`vits-piper-ar_JO-kareem-low`, `-kareem-medium`, `vits-piper-ar_JO-SA_miro-high`,
`-SA_miro_V2-high`, `-SA_dii-high` (each also as int8/fp16), `kokoro-nabra-82m-arabic-int8`
(Kokoro, 24 kHz, needs espeak-ng too) and `supertonic-3-ar` (multilingual Supertonic, 31
languages, 128 MB). **No Egyptian-Arabic voice exists for sherpa-onnx/Piper.** NileTTS
(Feb 2026, 38 h synthetic Egyptian speech, two speakers) ships an XTTS-v2 model, not a Piper one.

Measured here (Linux, 4 vCPU, sherpa-onnx 2.0.1, the app's own pipeline, the 19 sample calls of
§7, speed 0.9, chime and 2× repeat not counted in synth time):

| Voice | Download | Model on disk | Synth time, 19 calls | Whisper round-trip word match |
| --- | --- | --- | --- | --- |
| **ar_JO-SA_miro_V2-high int8** (default) | 21.9 MB | 18.6 MB | 19.1 s (≈1.0 s/call) | **68.7 %** |
| ar_JO-SA_miro_V2-high fp32 | 67.0 MB | 63.1 MB | 8.6 s | 68.7 % |
| ar_JO-kareem-low | 67.1 MB | 63.1 MB | 7.4 s | 67.0 % |
| ar_JO-SA_dii-high int8 | 22.0 MB | 18.6 MB | 19.2 s | 65.4 % |
| en_US-lessac-medium int8 (English default) | 21.0 MB | 18.6 MB | — | (3 English samples all understood) |

"Word match" = share of the sentence's words Whisper large-v3-turbo found in its transcript of
the WAV (digits in the reference count as misses, so 100 % is not reachable; it is for
comparing voices, not an absolute score). After the tuning of §7 the default voice scores
**72.0 %** on the final pipeline (`docs/tts-samples/samples_asr.json`). The int8 models are as clear as fp32 at a third of
the size and synthesize a 6 s call in about 1 s on a modest CPU, which is enough because the
next call is synthesized while the current one plays. **Kareem** (low, slower and calmer) is
offered as the alternative for clinics that prefer it; **Dii** as a second Miro-sized voice.
Kokoro Nabra and Supertonic were not adopted: Nabra also needs espeak-ng phonemes, Supertonic is
6× bigger and its Arabic is character-based without tashkeel support documented.

Egyptian **ج = g**: with "ɡ" the Arabic voices (trained on Levantine/Gulf speech) blur the
names (Whisper on 4 test calls: 29 % with ɡ vs 62.5 % with dʒ). It is a switch in the settings,
**off by default**, until an Egyptian voice is trained (§9).

## 4. libtashkeel (automatic diacritization)

- mush42/libtashkeel, MIT. ONNX mirror: Hugging Face `TigreGotico/libtashkeel-diacritizer`
  (rev `ee43300a`): `libtashkeel.onnx` 4.79 MB (sha256 `52c40d42…955f`), int8 4.0 MB (the mirror
  notes ~10 % divergence, so fp32 is shipped), `libtashkeel.maps.json`.
- Model I/O (inspected with onnxruntime): inputs `char_inputs` int64 [batch, seq] (ids from
  `maps.input`: Arabic letters, a few punctuation marks, space; digits map to `#`),
  `diac_inputs` int64 [batch, seq] (ids from `maps.hint`: the marks already on each letter, ""
  = 1 when none), `input_lengths` int64 [batch]; outputs `predictions` uint8 [batch, seq] (ids
  of `maps.target`) and `logits`.
- **Hints are respected**: tested with "عبد الرحمن" / "مَحْمُود اتفضل" — the hinted marks come back
  unchanged and they change the context of the neighbours (e.g. "عَبْدُ" → "عَبْدِ" next to a
  hinted name). The app also re-imposes dictionary spellings after the model, so a staff
  correction can never be overwritten.
- How it runs in Flutter: no second onnxruntime is bundled (two different onnxruntime copies in
  one process conflict on Windows/Linux). `ort_tashkeel.dart` calls the **onnxruntime C API that
  sherpa-onnx already ships** through `dart:ffi` (`OrtGetApiBase` → `OrtApi` v15 function
  table; `CreateSessionFromArray`, `CreateTensorWithDataAsOrtValue`, `Run`). It runs in the same
  background isolate as the voices. The model is small enough to ship as an asset, so
  diacritization works before any download.
- Known limits: it predicts Classical/MSA case endings (removed by the pipeline: Egyptians do not
  say them), and it misreads colloquial words ("اتفضل" → "اتَّفَضَلَ"), which is why call words are
  in the dictionary too.

## 5. Arabic pipeline (what happens to a call)

1. Template → sentence: `{patient} {name}، {please} لدكتور {doctor}، {room}` with المريض /
   المريضة and اتفضل / اتفضلي by gender (gender from the patient file, else guessed from the
   first name in the Egyptian list). A clause whose own fields are empty is dropped.
2. Language runs: Arabic and Latin script parts go to their own voice; digits stay with the run.
3. Normalize: Arabic-Indic digits, "د." → دكتور, numbers → diacritized words (غرفة رقم ٣ →
   غرفة رقم ثَلَاثَة).
4. Names dictionary (≥ 280 entries: 150+ male, 120+ female, family names, call words), longest
   match first, any hamza / ta-marbuta spelling, through a joined و/ل/ب/ف; staff corrections on
   this PC win.
5. libtashkeel fills the rest with the dictionary words as hints; case endings it adds are
   dropped.
6. Phonemes (rules above), ة said "at" before another word and "a" before a pause, a glottal
   stop at a phrase start, Cairene-leaning stress.
7. Each comma-separated phrase is synthesized separately and joined with 350 ms of silence.

## 6. Announcement best practice (public address)

Sources: public-address and queue-calling guidance (chime-then-message pattern used in
airports, hospitals, banks), and what reception staff do by voice.

- **Attention chime first** (two-tone "ding-dong", ~1 s, E5 → C5, bell-like decay), a 250 ms
  gap, then speech. It is generated in code (no asset) and also plays alone as the fallback when
  no voice is installed.
- **Say it twice** (default 2, up to 4) with a 1.2 s pause: the first time people look up, the
  second time they listen.
- **Slightly slow** (0.9×) and **pauses at commas** (350 ms) for noisy rooms; level normalised
  to the same peak (−0.7 dBFS) for every voice, then the per-PC volume.
- A 150 ms lead-in silence so a speaker waking from standby does not cut the chime.
- **Never overlap**: one queue per PC; the next call is prepared while the current one plays; the
  same call pressed again while it is still waiting is said once.

## 7. Samples and pronunciation check

`docs/tts-samples/` holds 16 Arabic + 3 English sample calls generated with the shipped pipeline
(`dart run tool/tts_samples.dart`), plus `samples.json` (text, the diacritized text sent to the
voice, phonemes) and `samples_asr.json` (Whisper transcript per file). See `docs/tts-setup.md`
§6 for the list of wrong pronunciations found and their fixes.

## 8. Platforms

| Platform | Status |
| --- | --- |
| Windows x64/arm64 | sherpa-onnx (`sherpa-onnx-c-api.dll`, `onnxruntime.dll`, ~22 MB), SoLoud audio. Main target. Not buildable in this Linux container. |
| Linux x64 | Built here (`flutter build linux`, release bundle 88 MB). Engine, libtashkeel FFI and voices run here through the samples tool. A headless in-app run was blocked by the secure store (no unlocked keyring in the container), not by the speech code. Audio through miniaudio (PulseAudio/ALSA). |
| macOS / iOS | sherpa-onnx xcframeworks; onnxruntime symbols are inside the sherpa library (`DynamicLibrary.process()`). Network entitlement for the download is already present on macOS. Not buildable here. |
| Android | Plugin supports arm64-v8a, armeabi-v7a, x86, x86_64 (+20–30 MB per ABI; use `--split-per-abi`). No Android SDK in this container, not built. |
| Web | No speech: `tts_engine_web.dart` reports "not available in this version", calls stay on screen. The native engine is behind a conditional import, so `dart:ffi` never reaches the web build. `flutter build web` checked here. |

App size added: sherpa-onnx native libraries (≈22 MB Windows x64, ≈32 MB Linux x64 with the cxx
API), SoLoud (~2 MB), assets 5.7 MB (libtashkeel 4.8 MB, CMU dictionary 0.85 MB, names list).
Voices are downloaded once per PC (43 MB for Miro + Lessac, checked by SHA-256) and work offline
after that; a PC without internet installs the same archives from a file.

## 9. Not chosen, and next steps

- **piper_phonemize / sherpa-onnx 1.x with espeak-ng**: better English OOV coverage, but GPL-3.0.
  If the owner accepts GPL obligations it can replace the English rules in one class
  (`EnglishG2p`) — not done.
- **Cloud TTS** (Azure/Google Egyptian voices): best Egyptian accent, but not offline, costs
  per call and sends patient names to a third party. Rejected.
- **System TTS** (Windows SAPI "Hoda"/"Naayf"): robotic, MSA only, no control over names.
- **Next**: train or fine-tune a Piper voice on NileTTS (Egyptian, ~38 h) — see
  `docs/tts-setup.md` §5 — then ship it as one more `TtsVoice` with Egyptian ج turned on.
