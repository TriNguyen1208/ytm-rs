#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"
export IPHONEOS_DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:-15.0}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODE="${1:-all}"
IOS_LIB="$ROOT/mobile/ios/Runner/libytm_bridge.a"

if [ "$MODE" = "all" ] || [ "$MODE" = "--rust-only" ]; then
  cargo build -p ytm_bridge --release --target aarch64-apple-ios
  mkdir -p "$(dirname "$IOS_LIB")"
  cp "$ROOT/target/aarch64-apple-ios/release/libytm_bridge.a" "$IOS_LIB"
fi

if [ "$MODE" = "all" ] || [ "$MODE" = "--flutter-only" ]; then
  bash "$ROOT/scripts/configure-mobile-runners.sh"
  cd "$ROOT/mobile"
  flutter pub get
  flutter build ios --release --no-codesign
  RUNNER_BIN="build/ios/iphoneos/Runner.app/Runner"
  if ! nm -gU "$RUNNER_BIN" | grep "frb_get_rust_content_hash" >/dev/null; then
    echo "ERROR: Rust FFI symbols (frb_*) were stripped from $RUNNER_BIN!" >&2
    exit 1
  fi
  STAGE="$ROOT/out/ios-payload"
  rm -rf "$STAGE"
  mkdir -p "$STAGE/Payload" "$ROOT/out"
  cp -R build/ios/iphoneos/Runner.app "$STAGE/Payload/Runner.app"
  (cd "$STAGE" && zip -qry "$ROOT/out/ytm-rs-ios-sideload.ipa" Payload)
  rm -rf "$STAGE"
  echo "Built: $ROOT/out/ytm-rs-ios-sideload.ipa"
fi
