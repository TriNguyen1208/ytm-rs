#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODE="${1:-all}"
JNI_DIR="$ROOT/mobile/android/app/src/main/jniLibs"

if [ "$MODE" = "all" ] || [ "$MODE" = "--rust-only" ]; then
  mkdir -p "$JNI_DIR"
  cargo ndk \
    -t arm64-v8a \
    -t armeabi-v7a \
    -t x86_64 \
    -o "$JNI_DIR" \
    build -p ytm_bridge --release
fi

if [ "$MODE" = "all" ] || [ "$MODE" = "--flutter-only" ]; then
  bash "$ROOT/scripts/configure-mobile-runners.sh"
  cd "$ROOT/mobile"
  flutter pub get
  flutter build apk --release
  mkdir -p "$ROOT/out"
  cp build/app/outputs/flutter-apk/app-release.apk "$ROOT/out/ytm-rs-android.apk"
  echo "Built: $ROOT/out/ytm-rs-android.apk"
fi
