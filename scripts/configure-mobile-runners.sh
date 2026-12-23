#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE="$ROOT/mobile"
cd "$MOBILE"

# Scaffold standard Flutter Android/iOS runner directories if missing.
if [ ! -d "$MOBILE/android" ] || [ ! -d "$MOBILE/ios" ]; then
  flutter create \
    --org io.github.grapedjuice.ytmrs \
    --project-name ytm_mobile \
    --platforms=android,ios \
    .
fi

# Overlay AndroidManifest.xml and MainActivity.kt (supports audio_service + HttpOnly cookies).
if [ -d "$MOBILE/android" ]; then
  cp "$MOBILE/platform/android/AndroidManifest.xml" \
    "$MOBILE/android/app/src/main/AndroidManifest.xml"

  KOTLIN_DIR="$MOBILE/android/app/src/main/kotlin/io/github/grapedjuice/ytmrs/ytm_mobile"
  mkdir -p "$KOTLIN_DIR"
  cp "$MOBILE/platform/android/MainActivity.kt" "$KOTLIN_DIR/MainActivity.kt"

  # Ensure minSdk >= 24 for rust/flutter_rust_bridge/just_audio/webview_flutter.
  python3 - "$MOBILE/android/app/build.gradle.kts" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
if path.exists():
    text = path.read_text()
    text = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", text)
    text = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", text)
    path.write_text(text)
PY
fi

# Overlay iOS AppDelegate.swift, Info.plist background audio, Podfile, and static Rust linking.
if [ -d "$MOBILE/ios" ]; then
  # Wait: audio_service uses Swift/AudioSession; ensure AppDelegate registers our cookie channel
  # while keeping the MainActivity class name consistent if Flutter created MainActivity.kt elsewhere.
  cp "$MOBILE/platform/ios/AppDelegate.swift" "$MOBILE/ios/Runner/AppDelegate.swift"

  python3 - "$MOBILE/ios/Runner/Info.plist" <<'PY'
import pathlib, plistlib, sys
path = pathlib.Path(sys.argv[1])
with path.open("rb") as f:
    data = plistlib.load(f)
data["CFBundleDisplayName"] = "Aeri"
data["CFBundleName"] = "Aeri"
modes = list(data.get("UIBackgroundModes", []))
if "audio" not in modes:
    modes.append("audio")
data["UIBackgroundModes"] = modes
ats = dict(data.get("NSAppTransportSecurity", {}))
ats["NSAllowsArbitraryLoads"] = True
data["NSAppTransportSecurity"] = ats
with path.open("wb") as f:
    plistlib.dump(data, f)
PY

  if [ -f "$MOBILE/ios/Podfile" ]; then
    python3 - "$MOBILE/ios/Podfile" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = re.sub(r"#\s*platform :ios,\s*'[^']+'", "platform :ios, '13.0'", text)
path.write_text(text)
PY
  fi

  PBXPROJ="$MOBILE/ios/Runner.xcodeproj/project.pbxproj"
  if [ -f "$PBXPROJ" ]; then
    python3 - "$PBXPROJ" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
if "-force_load" not in text:
    needle = "OTHER_LDFLAGS = ("
    if needle in text:
        text = text.replace(
            needle,
            'OTHER_LDFLAGS = (\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t\t"-force_load",\n\t\t\t\t\t"$(PROJECT_DIR)/Runner/libytm_bridge.a",',
        )
    else:
        text = text.replace(
            "INFOPLIST_FILE = Runner/Info.plist;",
            'INFOPLIST_FILE = Runner/Info.plist;\n\t\t\t\tOTHER_LDFLAGS = (\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t\t"-force_load",\n\t\t\t\t\t"$(PROJECT_DIR)/Runner/libytm_bridge.a",\n\t\t\t\t);',
        )
# Prevent Xcode Release builds from dead-stripping or stripping global Rust FFI symbols
# looked up via DynamicLibrary.process() / dlsym at runtime on iOS.
if "DEAD_CODE_STRIPPING = NO;" not in text:
    text = text.replace(
        "INFOPLIST_FILE = Runner/Info.plist;",
        'DEAD_CODE_STRIPPING = NO;\n\t\t\t\tINFOPLIST_FILE = Runner/Info.plist;\n\t\t\t\tSTRIP_INSTALLED_PRODUCT = NO;\n\t\t\t\tSTRIP_STYLE = "non-global";',
    )
text = text.replace("IPHONEOS_DEPLOYMENT_TARGET = 12.0;", "IPHONEOS_DEPLOYMENT_TARGET = 15.0;")
text = text.replace("IPHONEOS_DEPLOYMENT_TARGET = 13.0;", "IPHONEOS_DEPLOYMENT_TARGET = 15.0;")
path.write_text(text)
PY
  fi
fi

# Note: MainActivity in AndroidManifest points to com.ryanheise.audioservice.AudioServiceActivity,
# wait - we MUST point AndroidManifest activity android:name to ".MainActivity" so our subclass runs!
python3 - "$MOBILE/android/app/src/main/AndroidManifest.xml" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
if path.exists():
    text = path.read_text()
    text = text.replace(
        'android:name="com.ryanheise.audioservice.AudioServiceActivity"',
        'android:name=".MainActivity"',
    )
    path.write_text(text)
PY

echo "Configured mobile Android & iOS runners."
