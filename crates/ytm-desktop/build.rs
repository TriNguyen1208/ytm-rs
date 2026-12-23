// Embed the app icon into the Windows executable (Explorer, taskbar, shortcuts).
fn main() {
    let manifest_dir = std::path::PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap());
    let assets_dir = manifest_dir.join("../../assets");
    let icon_ico = assets_dir.join("icon/icon.ico");
    println!("cargo:rerun-if-changed={}", icon_ico.display());
    theme_presets(&assets_dir);
    // Recognize song's Core Audio tap is macOS 14.2 on: weakly, so the app still starts on
    // older macOS, which it checks before tapping.
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        println!("cargo:rustc-link-arg=-Wl,-weak_framework,CoreAudio");
    }
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        if std::env::var("CARGO_CFG_TARGET_ENV").as_deref() == Ok("msvc") {
            // Export `RTSSHooksCompatibility` from the executable so RTSS can read it.
            println!("cargo:rustc-link-arg=/EXPORT:RTSSHooksCompatibility,DATA");
        }
        winresource::WindowsResource::new()
            .set_icon(icon_ico.to_str().expect("valid icon path"))
            // Windows shows these as the program's name. Unset, they're the package's.
            .set("ProductName", "Aeri")
            .set("FileDescription", "Aeri")
            .set_manifest(MANIFEST)
            .compile()
            .expect("failed to embed Windows icon");
    }
}

// The segment heap returns freed memory to the OS far more readily than the default
// NT heap, which keeps the resident footprint down after bursts (images, JSON).
const MANIFEST: &str = r#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <application xmlns="urn:schemas-microsoft-com:asm.v3">
    <windowsSettings>
      <heapType xmlns="http://schemas.microsoft.com/SMI/2020/WindowsSettings">SegmentHeap</heapType>
    </windowsSettings>
  </application>
</assembly>
"#;

// Embed every built-in theme (assets/themes/presets/<id>.json) as a table of id and text.
fn theme_presets(assets_dir: &std::path::Path) {
    let dir = assets_dir.join("themes/presets");
    println!("cargo:rerun-if-changed={}", dir.display());
    let mut entries: Vec<_> = std::fs::read_dir(&dir)
        .map(|rd| rd.filter_map(|e| e.ok()).map(|e| e.path()).filter(|p| p.extension().is_some_and(|x| x == "json")).collect())
        .unwrap_or_default();
    entries.sort();
    let mut out = String::from("&[\n");
    for p in entries {
        println!("cargo:rerun-if-changed={}", p.display());
        let id = p.file_stem().unwrap().to_string_lossy();
        out += &format!("    ({id:?}, include_str!({:?})),\n", p.display().to_string());
    }
    out += "]\n";
    std::fs::write(std::path::Path::new(&std::env::var("OUT_DIR").unwrap()).join("theme_presets.rs"), out).unwrap();
}
