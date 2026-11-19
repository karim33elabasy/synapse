#!/usr/bin/env bash
# Development only: serves the announcer's voice from this computer to test devices, so a fresh
# install on a tablet or phone gets the voice over the USB cable in seconds instead of downloading
# 120 MB from the internet.
#
# Runs by itself before every Android debug build (android/app/build.gradle.kts). It:
#   1. keeps the voice unpacked in ~/.cache/synapse-tts (downloaded and checked the first time only);
#   2. serves that folder on 127.0.0.1:8799 (started once, left running in the background);
#   3. maps port 8799 of every connected Android device to this computer (adb reverse).
# A debug build of the app tries http://127.0.0.1:8799 before the internet (ModelStore.mirrors).
#
# Never fails the build: any problem prints a line and the app downloads the voice as before.
# Turn it off with SYNAPSE_NO_TTS_MIRROR=1.
#
# The voice below must match TtsVoicePacks.supertonic (lib/core/tts/domain/tts_voice.dart);
# test/core/tts/tts_mirror_script_test.dart checks it.
set -u

PORT=8799
PACK=supertonic-3
ARCHIVE=sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2
SHA256=82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427
URL="https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$ARCHIVE"
INNER=sherpa-onnx-supertonic-3-tts-int8-2026-05-11
# local name : path in the archive
FILES=(
  "duration_predictor.onnx:$INNER/duration_predictor.int8.onnx"
  "text_encoder.onnx:$INNER/text_encoder.int8.onnx"
  "vector_estimator.onnx:$INNER/vector_estimator.int8.onnx"
  "vocoder.onnx:$INNER/vocoder.int8.onnx"
  "tts.json:$INNER/tts.json"
  "unicode_indexer.bin:$INNER/unicode_indexer.bin"
  "voice.bin:$INNER/voice.bin"
)

say() { echo "tts-mirror: $*"; }

if [ -n "${SYNAPSE_NO_TTS_MIRROR:-}" ] || [ -n "${CI:-}" ]; then
  exit 0
fi

CACHE="${HOME}/.cache/synapse-tts"
OUT="$CACHE/$PACK"
mkdir -p "$CACHE"

ready() {
  for f in "${FILES[@]}"; do
    [ -s "$OUT/${f%%:*}" ] || return 1
  done
  return 0
}

sha_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
  else sha256sum "$1" | cut -d' ' -f1; fi
}

# 1. The voice on this computer.
if ! ready; then
  say "getting the voice once into $CACHE (about 125 MB, later builds skip this)"
  if [ ! -s "$CACHE/$ARCHIVE" ] || [ "$(sha_of "$CACHE/$ARCHIVE")" != "$SHA256" ]; then
    say "downloading (a few minutes, once) ..."
    curl -fsSL --retry 5 -C - -o "$CACHE/$ARCHIVE" "$URL" || { say "download failed, skipped"; exit 0; }
    say "downloaded"
  fi
  if [ "$(sha_of "$CACHE/$ARCHIVE")" != "$SHA256" ]; then
    say "the downloaded file is not the expected voice, removed; skipped"
    rm -f "$CACHE/$ARCHIVE"
    exit 0
  fi
  rm -rf "$OUT.staging" && mkdir -p "$OUT.staging"
  inner=()
  for f in "${FILES[@]}"; do inner+=("${f#*:}"); done
  tar -xjf "$CACHE/$ARCHIVE" -C "$OUT.staging" "${inner[@]}" || { say "unpacking failed, skipped"; exit 0; }
  rm -rf "$OUT" && mkdir -p "$OUT"
  for f in "${FILES[@]}"; do mv "$OUT.staging/${f#*:}" "$OUT/${f%%:*}"; done
  rm -rf "$OUT.staging"
  rm -f "$CACHE/$ARCHIVE"
fi

# 2. The server (one, left running).
if ! curl -fs -o /dev/null "http://127.0.0.1:$PORT/$PACK/tts.json"; then
  if command -v python3 >/dev/null 2>&1; then
    nohup python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$CACHE" \
      >"$CACHE/server.log" 2>&1 &
    sleep 1
  else
    say "python3 not found, the voice is not served"
    exit 0
  fi
fi

# 3. Every connected Android device reaches it at its own 127.0.0.1:8799.
ADB="$(command -v adb || true)"
for d in "${ANDROID_SDK:-}" "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
  if [ -z "$ADB" ] && [ -n "$d" ] && [ -x "$d/platform-tools/adb" ]; then ADB="$d/platform-tools/adb"; fi
done
if [ -z "$ADB" ]; then
  say "adb not found; the voice is served for this computer only"
  exit 0
fi
n=0
for serial in $("$ADB" devices | awk 'NR>1 && $2=="device" {print $1}'); do
  "$ADB" -s "$serial" reverse "tcp:$PORT" "tcp:$PORT" >/dev/null 2>&1 && n=$((n + 1))
done
say "voice ready for $n device(s) over USB"
exit 0
