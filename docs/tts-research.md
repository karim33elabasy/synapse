# Offline text-to-speech for calling patients — research and decision

Nov 18, 2026 · feature branch `feature/offline-tts-patient-calling`

The goal: the PC in reception says every call over a speaker, offline, in Arabic first
("الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم تلاتة") and optionally in English, with
Egyptian names said right. This file records what was checked, what was measured, and what was
chosen. `docs/tts-setup.md` is the how-to.

§1–9 are round 1 (the first version). **§10–14 are round 2** (same day): a female voice and
matched voice pairs, the licences of every voice, the wording of the call and the sound chain,
measured again. Where they differ, round 2 is what the app does now (default voices: Supertonic
3, female or male; Miro and Lessac are no longer the defaults).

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

*Round 1. Superseded by §10: the defaults are now Supertonic 3, and Miro, Dii, Lessac and HFC turned
out to have non-commercial licences.*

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

*Round 1; the pauses and the loudness were reworked in §12.*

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

*Round 2: `docs/tts-samples/` now holds 24 Arabic + 6 English calls with the new defaults (§13).*
Round 1: `docs/tts-samples/` held 16 Arabic + 3 English sample calls generated with the shipped pipeline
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

## 10. Round 2 (Nov 2026): a female voice, matched pairs, licences

The owner asked for a female Arabic voice (or a male English one) so the two languages match,
and for Arabic that is easier to understand in a noisy waiting room. Everything below was
measured with the loop of §7, rebuilt for this round (scratch scripts `tts2_*`): the app's own
Dart pipeline makes the text and phonemes, the voices speak through sherpa-onnx 2.0.1, and
Whisper large-v3-turbo (int8, beam 5) writes down what it hears. Scores:

- **keys**: share of the words that matter — every word of the patient's name, the doctor's
  name and the room number — found in the transcript. This is the number that decides whether
  the right patient walks to the right room.
- **word acc**: 1 − word error rate over the whole sentence. Both sides are normalised: marks,
  hamza / alef / ya / ta-marbuta forms, ث/ت ذ/د ظ/ض (Egyptian and MSA spellings of one sound),
  number words and digits → numbers (تلاتة = ثلاثة = 3), "Dr" = doctor, common Latin spellings of
  Egyptian names (Mostafa / Mustafa). Earlier rounds counted digits as misses; this one does not.
- **noise 0 dB**: pink-ish "babble" noise mixed in at a fixed level, the file played at full
  volume (its own peak). 0 dB means speech at −20 dBFS RMS is as loud as the noise. A louder file
  for the same peak gets a better SNR, as in the room.
- 24 Arabic calls (names, doctors and rooms of `AnnouncementSamples`, the hard names of round 1
  plus جرجس، أبانوب، نادين وائل، حسام الدين…) and 6 English calls.

**Run-to-run spread.** Supertonic is a flow-matching model: the same sentence is never
synthesized twice the same way. The same template and voice scored 81.9 % and 87.6 % keys in two
runs, so differences under about 5 points are noise; decisions below use several runs or
several voices pooled.

### Every Arabic voice that runs offline in sherpa-onnx (Nov 2026)

Gender from the model card and checked by pitch (median F0 of the same call). Scores: the 24
calls in the round-1 wording, quiet room, Supertonic given the diacritized text unless noted.

| Voice (sherpa-onnx archive) | Gender (F0) | Download | Licence | Keys | Word acc |
| --- | --- | --- | --- | --- | --- |
| **Supertonic 3** `sherpa-onnx-supertonic-3-tts-int8-2026-05-11` (10 speakers, 31 languages) | 5 female (166–208 Hz), 5 male (93–134 Hz) | 128.8 MB (145 MB on disk) | model BigScience **OpenRAIL-M** (commercial use allowed, with its use restrictions), code MIT | F1 84.8 %, F2 86.7 %, F3–F5 82–84 %; M3 88.6 %, M5 86.7 %, M1/M2/M4 83.8 % | 79–85 % |
| Supertonic, same, with the text **without tashkeel** (F2) | | | | **89.5 %** | **89.4 %** |
| `vits-piper-ar_JO-kareem-medium-int8` | male (108 Hz) | 21.0 MB | Piper voice; data licence not stated, **fine-tuned from Lessac (research only)** | 79.0 % | 77.4 % |
| `vits-piper-ar_JO-SA_miro_V2-high-int8` (round-1 default) | male (90 Hz) | 21.9 MB | **CC BY-NC-SA 4.0** (upstream CC BY-NC-ND 4.0): non-commercial | 71.4 % | 73.7 % |
| `vits-piper-ar_JO-SA_dii-high-int8` | **female** (192 Hz; listed as male in round 1 by mistake) | 22.0 MB | **CC BY-NC-SA 4.0**: non-commercial | 77.1 % | 71.5 % |
| `vits-piper-ar_JO-kareem-low` | male (109 Hz) | 67.1 MB | as Kareem medium | 69.5 % | 63.1 % |
| `kokoro-nabra-82m-arabic-int8` (Kokoro / StyleTTS2, MSA) | female (single voice `af_msa`) | 82.8 MB | Apache-2.0 | 68.6 % | 81.6 % |
| Emirati female Piper (Hugging Face `vadimbelsky/arabic-emirati-female-piper`, not on the sherpa release: needs metadata added and self-hosting) | female | 63.5 MB (fp32) | MIT (data not stated) | 49.5 % | 37.7 % |
| `vits-piper-ar_JO-SA_miro-high` (V1) | male | ~22 MB (int8) | CC BY-NC-SA 4.0 | not measured (V2 replaces it) | |
| `vits-mms-ara` (Meta MMS) | male | — | **CC BY-NC 4.0** | not measured (non-commercial, character model without tashkeel) | |

Also looked at, not usable here: other Phoonnx / Hugging Face Arabic VITS models (graphemes,
wasmdashai "huba", "zayd0") have no sherpa-onnx packaging and no stated training data; F5-TTS,
Chatterbox, XTTS, Higgs and NAMAA Egyptian models (some are Egyptian!) are 0.3–4 B parameters,
GPU-class, not sherpa-onnx, several non-commercial. **There is still no Egyptian voice for
sherpa-onnx.**

Nabra speaks clearly but adds a vowel after a final consonant ("كريمة", "طارقة", "هشامة"), which
costs names; the emirati Piper voice is not intelligible enough. Kareem medium is the best Piper
voice and the only light one (21 MB) left with a male timbre, but its licence is unclear.

### English voices

| Voice | Gender | Download | Licence | Keys (6 calls) | Word acc |
| --- | --- | --- | --- | --- | --- |
| **Supertonic 3** F1 / M5 (same download as Arabic) | female / male | — | OpenRAIL-M | F1 83.3 %, M3 83.3 % | 92–94 % |
| `vits-piper-en_US-lessac-medium-int8` (round-1 default) | female | 21.0 MB | data **research only** (Blizzard 2013 Lessac licence) | 70.8 % | 86.4 % |
| `vits-piper-en_US-hfc_female-medium-int8` | female | 21.0 MB | data **CC BY-NC-SA 4.0** | not re-measured | |
| `vits-piper-en_US-joe-medium-int8` | male | 21.2 MB | CC0 data, but fine-tuned from Lessac | 79.2 % | 92.4 % |
| `vits-piper-en_US-john-medium-int8` | male | 20.8 MB | public-domain data (LibriVox) | 50.0 % | 63.6 % |
| `vits-piper-en_US-ryan-medium-int8` / `-high` | male | 21.1 / 34.5 MB | data **CC BY-NC-SA 4.0** | not measured (non-commercial) | |
| `en_GB-alan`, `en_US-norman`, `en_US-bryce`, `en_GB-northern_english_male` | male | ~21 MB | Lessac-based / public domain / CC BY-SA | not measured (Supertonic covers English) | |

### Licences: what this changes

Round 1 shipped four voices whose licences do not allow a commercial product: Miro and Dii
(CC BY-NC-SA), Lessac (research-only data) and HFC female (CC BY-NC-SA data); Kareem's data
licence is not stated and it was fine-tuned from Lessac. SYNAPSE is sold to clinics, so:

- **The defaults are now Supertonic 3**, whose weights are under OpenRAIL-M (commercial use
  allowed; the use restrictions of its Attachment A — no unlawful use, no impersonation, no
  medical advice etc. — must be passed on to users, which the clinic's use does not touch).
- The other voices stay installable (PCs that already have them keep working) but the picker
  marks them "licence not for commercial use" and they are never recommended or default
  (`TtsVoicePack.commercialUse`, unit-tested).

### Chosen

- **Default: female + female** — Supertonic F1 in Arabic and in English (speaker 0). Matches the
  owner's first wish (a woman's voice in Arabic too), best English score, one download.
- **Male + male** — Supertonic M5 (speaker 9) in both languages, same download (M5 and M3 were
  the best male speakers in two template runs; M5 was steadier).
- Settings › *Voice: Female / Male* sets the pair; the per-language pickers remain for mixing.
- Kareem medium int8 is offered as a light male Arabic voice for slow PCs (clearly marked).
- Supertonic gets the **plain letters** of the spoken text, not the tashkeel: with tashkeel it
  stretches shadda and long vowels ("اتفاضل", "ميناء الله"); without it keys rose from 86.7 % to
  89.5 % and word acc from 82.7 % to 89.4 % (same voice, same calls). Dictionary spellings still
  apply through their letters (الأستاز, عمر for عمرو), and staff corrections work by writing the
  name as it sounds.

Cost: 129 MB download instead of 43 MB; 145 MB on disk; about 270 MB of memory while loaded
(one model serves both languages); a call takes about 2 s to synthesize on 2 threads of a
4-vCPU machine (Miro: about 1 s). The announcer prepares the next call while one plays, so
only the first call after a quiet spell waits.

## 11. Wording of the call

Tested on the 24 Arabic calls with Supertonic (F2, then F1 / M3 / M5 for the finalists); keys
pooled over runs where several were made.

| Template | Keys | Room number heard |
| --- | --- | --- |
| `المريض {name}، اتفضل لدكتور {doctor}، غرفة رقم {room}` (round 1) | 82.9 % | 100 % |
| `المريض {name}، اتفضل لدكتور {doctor}، أوضة {room}` | 84.8 % | 79 % |
| `المريض {name}، اتفضل لدكتور {doctor}، غرفة {room}` | 82.9 % | 96 % |
| `{name}، {name}، اتفضل لدكتور …` (name twice) | 80.0 % | — |
| `الأستاذ {name}، اتفضل عند دكتور {doctor}، أوضة {room}` | 81.9–87.6 % (4 voices: 83.8–88.6 %) | 75–92 % |
| `رقم {ticket}، {name}، …` / `دور رقم {ticket}، …` | 87.6 % / 86.0 % (with the ticket as an extra key) | — |
| `المريض {name}، اتفضل عند الدكتور {doctor}، في أوضة {room}` | 82.9 % | 96 % |
| `الأستاذ {name}، اتفضل لدكتور …` (ل instead of عند) | 81.9 % | — |
| `الأستاذ {name}. اتفضل عند دكتور …` (full stop after the name) | F1 89.5 %, M5 91.4 %, F2 81.9 %, M3 82.9 % | 88–92 % |
| `الأستاذ {name}، اتفضل عند دكتور …، أوضة رقم {room}` | 83.8 / 91.4 % (two runs), M3 88.6 % | **96–100 %** |

What the numbers say, and what was chosen:

- **"رقم" before the room number is what makes the number survive**: with "أوضة ٣" the ة is said
  "t" and runs into the number ("أوضتتنين", "أو ذاترات"), and Whisper lost the room in 1 call
  out of 4–8; with "أوضة رقم ٣" it got it in 96–100 %. Round 1's fear of "رقم" (heard "لقم")
  came from the Miro voice; Supertonic says it cleanly.
- **أوضة** rather than غرفة: what Egyptians say, and it scored as well with رقم.
- **"الأستاذ / الأستاذة" + "اتفضل عند دكتور"**: the receptionist's own wording; "عند" scored
  better than "ل" (87.6 % vs 81.9 % in the same run) and the title in front protects the first
  name from being clipped.
- **A full stop after the name** (a longer pause and a falling tone) helped the best voices
  (F1 +5.7, M5 +2.8 points) and never hurt by more than the run-to-run spread.
- **Saying the name twice** inside the sentence made it worse (80 %): the whole call is already
  said twice. **The ticket number** is not in the default: in this app it is a device code and a
  serial ("A-25"), not a number patients hold.
- **Doctor's gender**: "دكتورة هالة" for a female doctor (guessed from the first name with the
  names list, like the patient's), a new `{dr}` placeholder.
- **Egyptian numbers** (تلاتة، اتنين، حداشر، خمسة وعشرين) instead of MSA (ثلاثة، اثنين، أحد عشر):
  natural for the room and no worse for Whisper (room 96–100 % either way).

Default now: `{title} {name}. {please} عند {dr} {doctor}، {room}` →
"الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم تلاتة" / "الأستاذة منة الله محمود. اتفضلي عند
دكتورة هالة، أوضة رقم اتنين".

English: `{title} {name}. {please} doctor {doctor}, {room}` → "Mr. Sherif Farag. please go to
doctor Ahmed, room number 3" ("Mr" / "Ms", nothing when the gender is unknown). Shorter forms
("Mona Ali, please go to doctor Hala, room 2") scored the same (83.3 %); "..." pauses between
every part made it worse (62.5 %).

## 12. Sound: pauses, speed, loudness, clarity

- **Phrase by phrase, silence in the PCM.** The sentence is cut at punctuation and each phrase
  is synthesized alone; the pause after it is inserted as silence (`PhrasePause`): 80 ms
  between languages inside a phrase, **450 ms after a comma** (was 350), **650 ms after a full
  stop**, 900 ms after "…". A longer comma pause (550 ms) scored the same as 380 ms; 450 ms was
  kept as a middle that sounds unhurried without dragging.
- **Speed** stays 0.9 by default (Supertonic at 1.0 scored the same in quiet, 0.9 is calmer).
  `VoiceTuning.speed` can scale it per voice.
- **Per-voice model settings**: `VoiceTuning` carries VITS `noiseScale`, `noiseScaleW`,
  `lengthScale` (passed to `OfflineTtsVitsModelConfig`) and Supertonic's steps; the measured
  defaults (0.667 / 0.8 / 1.0, 5 steps) are kept: for Kareem, noise 0.5 / 0.6 scored the same
  as the defaults (81.9 % vs 83.8 % keys); Supertonic stays at its default 5 steps (not tuned).
- **Clarity chain** (`AudioMix.clarity`, after joining the phrases): 110 Hz high-pass, a +7 dB
  high shelf from 2.5 kHz (the consonants that carry over babble), speech raised to −14 dBFS RMS
  and a 3 ms look-ahead peak limiter at −0.7 dBFS. At 0 dB SNR (same voice, same calls):

  | Processing | Keys in noise | Word acc in noise |
  | --- | --- | --- |
  | peak-normalised only (round 1) | 53.3 % | 59.2 % |
  | + high-pass, RMS −17 dB, limiter | 52.4 % | 60.3 % |
  | + 4 dB shelf | 56.2 % | 64.3 % |
  | + 7 dB shelf | 61.0 % | 66.5 % |
  | + 10 dB shelf | 62.9 % | 67.3 % |
  | **+ 7 dB shelf, RMS −14 dB** (chosen) | **75.2 %** | **79.2 %** |

  The level step is the biggest win: the limiter lets the speech sit 3 dB higher for the same
  peak, so at the same speaker volume the room hears it louder. 10 dB of shelf was only slightly
  better than 7 and sounds harsh on small speakers, so 7 was kept.

## 13. Before / after (the app's own pipeline, `tool/tts_samples.dart`)

Before = round 1 as shipped (Miro + Lessac, `المريض …، اتفضل لدكتور …، غرفة رقم …`, MSA numbers,
peak normalising); after = this change. 24 Arabic + 6 English calls, the WAVs in
`docs/tts-samples/` are the "after, female" set.

| Set | Arabic keys | Arabic word acc | Arabic keys, 0 dB noise | Arabic word acc, 0 dB | English keys | English keys, 0 dB |
| --- | --- | --- | --- | --- | --- | --- |
| **Before** (Miro + Lessac, round-1 wording, MSA numbers, peak normalising) | 68.6 % | 69.3 % | 10.5 % | 6.6 % | 83.3 % | 50.0 % |
| **After, female** (default; `docs/tts-samples/`) | **90.5 %** | **87.0 %** | **83.8 %** | **79.9 %** | 70.8 % (79.2 % in a second run) | 66.7 % (75.0 %) |
| After, male (Supertonic M5 both languages) | 87.6 % | 88.8 % | 71.4 % | 73.7 % | 75.0 % | 70.8 % |
| After, Kareem medium (light male Arabic) + Supertonic English | 83.8 % | 75.9 % | 74.3 % | 65.8 % | 83.3 % | 70.8 % |

Arabic keys by kind, before → after (female): patient's name 61 % → 88 %, doctor 68 % → 92 %, room
88 % → 96 %; in noise: name 13 % → 82 %, doctor 0 % → 80 %, room 17 % → 92 %. Most of the
remaining Arabic "misses" are spellings of a correctly said name (عمر for عمرو, منت الله for منة
الله before a word, هبت, سلمة for سلمى, شيما); most English misses are Latin spellings (Kareem,
Hela, Gurgis, Emin). English in quiet is level with before (6 calls; the spread between two runs
is 8 points); in noise it gains 17–25 points.

Synthesis time per call (2 threads, 4 vCPU, Linux): Miro 1.0 s, Kareem 1.4 s, Supertonic 2.0 s
(median; max 2.3 s).

## 14. Still weak

- **Still not Egyptian.** Supertonic speaks MSA with its own accent (ق as q, ث as θ in
  words it knows); "عند دكتور" often comes out as "عن دكتور" (the two d's merge). An Egyptian
  voice (§9, NileTTS) remains the real fix.
- **Some names**: يوسف رجب → "راجب", أبانوب → "أبا نوب", a final ة before the next word is said
  "t" (منة الله → "مِنّت الله", هبة إبراهيم → "هبت") — correct Arabic, but staff may prefer to respell
  them in *Name pronunciation*. Latin-script Egyptian names in English still vary (Hala → "Hela").
- **Supertonic is not repeatable**: each synthesis differs a little (flow matching), so a call
  said twice is not identical and the scores move ±5 points between runs.
- **Tashkeel does not steer Supertonic**: it gets plain letters, so corrections must be written
  as the name sounds; the *Egyptian ج* switch only acts on the Piper voices.
- **Cost**: 129 MB download (was 43 MB), 145 MB on disk, ~270 MB memory, ~2 s per call
  (the first call after a quiet spell waits that long; later ones are prepared while one plays).
- **No light voice with a clean licence**: Kareem medium (21 MB, 1.4 s) is the only light Arabic
  voice that is clear enough, and its training-data licence is not stated (fine-tuned from the
  research-only Lessac voice), so it is marked and never default.
- **Measurement limits**: Whisper is a proxy for a listener (and leans to MSA spellings), 24 + 6
  calls is a small set, the "waiting room" is synthetic noise, and no listening test with
  Egyptian patients was done. A short check in a real waiting room is worth doing before
  rollout, at the clinic's usual speaker volume.
