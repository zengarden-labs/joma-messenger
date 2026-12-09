# joma for the phones in Flutter (D-29)

One app for Android and iOS: Flutter screens on the Rust crates the desktop uses. It
replaces Android 0.1.x (Jami Android reskinned) and the SwiftUI app once it reaches the
daily bar; until then both stay as they are.

## Architecture

```
crates/joma-mobile/        the Rust side: src/api/joma.rs is what Dart calls
                           (flutter_rust_bridge 2.13.0; frb_generated.rs is generated)
crates/joma-jami/          libjami through the desktop's shim; on a phone it links the
                           static libjami of JOMA_JAMI_STATIC, and shim/mobile.cpp
                           answers libjami's GetAppDataPath and GetDeviceName
mobile/                    the Flutter app (Flutter 3.47.6, pinned in tools/build.sh)
  lib/src/rust/            the Dart side of the bridge (generated, committed)
  lib/model.dart           state fed by libjami's signals
  lib/github.dart          GitHub's device flow and the backup repository (as on iOS)
  lib/screens/             restore, chats, conversation
  tools/build.sh           bridge | rust | apk, in a copy under ~/builds/joma-mobile
```

**libjami on Android** comes from `android/build.sh libs`: the gradle CMake build's
`libjami-core.a` (LTO bitcode: the NDK's lld links it, strip cannot touch it), the
contribs' archives and the headers, in `~/builds/joma-android/jami`. `joma-jami`'s
build script links them statically into `libjoma_mobile.so` (with the NDK's static
libc++), which Flutter loads; no Java is involved. The phones' daemon is newer than
Arch's, so the shim is built with `JOMA_JAMI_SHARED_SERVICES`. libjami starts with no
local media (calls come with the native plugins, D-29 question 3).

**Folders**: Application Support/jami (config in `config/`) and the cache's `jami`, as
the SwiftUI app does it.

**Restore**: Dart signs in with GitHub (device flow) and downloads the chosen
`<jami id>.jomabk`; Rust decrypts it (`joma-backup`) and adds the account
(`joma_jami::import_archive`).

**Ids**: Joma's id, `io.github.dzanaga.joma`, with `.flutter` added while the app grows,
so it installs next to Android 0.1.x.

## Building

`scripts/remote-build.sh mobile [bridge|rust|apk]` on the build machine, or
`mobile/tools/build.sh` there: `bridge` after changing `src/api` (brings back the
generated Dart and Rust), `apk` for `~/builds/joma-mobile/joma-flutter.apk`. The
headless emulator (`android/tools/emulator.sh`) runs the arm64 APK through its ARM
translation (the APK carries arm64 libraries only: with an x86_64 one Android
runs the app natively and finds no Flutter engine). `scrcpy --force-adb-forward` over an
SSH tunnel (ports 5037 and 27183) shows it on another machine.

**Names** come from libjami's stored vCards (`<account>/profiles/<base64 uri>.vcf`) and
`ProfileReceived`, then the name server, as on the desktop.
