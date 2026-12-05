#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/mobile"

flutter pub get
flutter_rust_bridge_codegen generate \
  --rust-input crate::api \
  --rust-root "$ROOT/crates/ytm-bridge" \
  --dart-root "$ROOT/mobile" \
  --dart-output "$ROOT/mobile/lib/src/rust" \
  --rust-output "$ROOT/crates/ytm-bridge/src/frb_generated.rs" \
  --no-web \
  --stop-on-error
