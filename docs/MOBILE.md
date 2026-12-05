# ytm-rs Mobile (Android & iOS)

`ytm-rs` uses a shared Cargo workspace so Desktop (`ytm-desktop`) and Mobile (`ytm-bridge` + Flutter UI in `mobile/`) run on the exact same `ytm-core` engine.

## Architecture

- `crates/ytm-core`: Pure cross-platform Rust core (InnerTube API, QuickJS stream solver via `rquickjs`, `rustls-tls` networking, lyrics, translation, SponsorBlock, offline vault/cache).
- `crates/ytm-desktop`: Existing native desktop client for Windows, Linux, and macOS (`eframe`/`egui` + `rodio`).
- `crates/ytm-bridge`: `flutter_rust_bridge` v2 FFI layer exposing `ytm-core` async APIs to Flutter (`cdylib` for Android, `staticlib` for iOS).
- `mobile/`: Shared Flutter UI (`just_audio` + `audio_service` background playback, lock-screen controls, Google WebView login with HttpOnly cookie capture, offline downloads, synced lyrics).

## Building locally

### 1. Desktop (Linux / Windows / macOS)

```sh
cargo test --workspace
cargo build --release --locked
```

### 2. Android (`.apk`)

Prerequisites:
- Rust targets: `rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`
- `cargo install cargo-ndk`
- Android SDK + NDK (`ANDROID_NDK_HOME` configured) and Flutter SDK

```sh
bash scripts/build-android.sh
# Output: out/ytm-rs-android.apk
```

### 3. iOS (`.ipa` for SideStore / AltStore 7-day sideload)

Prerequisites (macOS + Xcode):
- Rust target: `rustup target add aarch64-apple-ios`
- Flutter SDK + Xcode + CocoaPods

```sh
bash scripts/build-ios.sh
# Output: out/ytm-rs-ios-sideload.ipa
```

## Installing on iPhone (7-day refresh, zero data loss)

1. Install **SideStore** (or AltStore) on your iPhone.
2. Transfer `ytm-rs-ios-sideload.ipa` to your iPhone and open it in SideStore to sign with your free Apple ID.
3. Turn on background refresh in SideStore over Wi-Fi so it automatically renews the 7-day certificate every week without losing login cookies, queue, or offline downloads.

## Automated CI Builds

Push to `main` (or trigger **Mobile Build (Android APK & iOS IPA)** manually in GitHub Actions) to build `ytm-rs-android.apk` and `ytm-rs-ios-sideload.ipa` automatically on GitHub's Linux & macOS runners.
