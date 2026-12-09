#!/usr/bin/env bash
# Build the Flutter app (D-29) outside the repository, into $JOMA_MOBILE_BUILD (default
# ~/builds/joma-mobile). Steps:
#   bridge  regenerate the Dart and Rust glue of crates/joma-mobile/src/api (committed);
#   rust    libjoma_mobile.so: crates/joma-mobile with libjami linked in statically
#           ($JOMA_JAMI_STATIC, default ~/builds/joma-android/jami: android/build.sh libs);
#   apk     rust, then the app built: $OUT/joma-flutter.apk.
# Flutter and the codegen write next to the app (.dart_tool, build/), so they run in a copy
# of the repository, $OUT/src; the generated glue comes back into the tree.
# Flutter is the pinned version ($JOMA_FLUTTER, default ~/builds/flutter-tools/flutter-<v>,
# cloned on first use). Usage: mobile/tools/build.sh [bridge|rust|apk] (default apk).
# JOMA_MOBILE_MODE=debug|release (default debug).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO="$(dirname "$HERE")"
FLUTTER_VERSION=3.47.6
FRB_VERSION=2.13.0
OUT="${JOMA_MOBILE_BUILD:-$HOME/builds/joma-mobile}"
FLUTTER="${JOMA_FLUTTER:-$HOME/builds/flutter-tools/flutter-$FLUTTER_VERSION}"
export JOMA_JAMI_STATIC="${JOMA_JAMI_STATIC:-$HOME/builds/joma-android/jami}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
MODE="${JOMA_MOBILE_MODE:-debug}"
STEP="${1:-apk}"

case "$OUT" in "$REPO"/*) echo "refusing to build inside the repository: $OUT" >&2; exit 1 ;; esac

if [ ! -x "$FLUTTER/bin/flutter" ]; then
    mkdir -p "$(dirname "$FLUTTER")"
    git clone -q --depth 1 -b "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$FLUTTER"
fi
export PATH="$FLUTTER/bin:$HOME/.cargo/bin:$PATH"

# A copy of the working tree (committed or not) to build in.
sync_src() {
    mkdir -p "$OUT/src"
    rsync -a --delete --exclude /target/ --exclude /upstream/ --exclude /.cargo/config.toml \
        --exclude /.claude/ --exclude /ios/app/.build/ --exclude /ios/app/xtool/ \
        --exclude /mobile/build/ --exclude /mobile/.dart_tool/ --exclude /mobile/android/.gradle/ \
        --exclude /mobile/android/local.properties --exclude /mobile/pubspec.lock \
        --exclude __pycache__/ "$REPO/" "$OUT/src/"
}

bridge() {
    command -v flutter_rust_bridge_codegen >/dev/null \
        || cargo install --locked "flutter_rust_bridge_codegen@$FRB_VERSION"
    sync_src
    (cd "$OUT/src/mobile" && CARGO_TARGET_DIR="$OUT/target-host" flutter_rust_bridge_codegen generate)
    mkdir -p "$HERE/lib/src/rust"
    rsync -a --delete "$OUT/src/mobile/lib/src/rust/" "$HERE/lib/src/rust/"
    cp "$OUT/src/crates/joma-mobile/src/frb_generated.rs" "$REPO/crates/joma-mobile/src/"
}

rust() {
    command -v cargo-ndk >/dev/null || cargo install --locked cargo-ndk
    sync_src
    local profile=()
    [ "$MODE" = release ] && profile=(--release)
    (cd "$OUT/src" && CARGO_TARGET_DIR="$OUT/target" nice cargo ndk -t arm64-v8a -P 26 \
        -o "$OUT/jniLibs" build -p joma-mobile "${profile[@]}")
}

apk() {
    rust
    cd "$OUT/src/mobile"
    nice flutter build apk "--$MODE" --target-platform android-arm64 -P "jomaJniLibs=$OUT/jniLibs"
    cp "build/app/outputs/flutter-apk/app-$MODE.apk" "$OUT/joma-flutter.apk"
    echo "$OUT/joma-flutter.apk"
}

case "$STEP" in
    bridge) bridge ;;
    rust) rust ;;
    apk) apk ;;
    *) echo "unknown step: $STEP (bridge, rust, apk)" >&2; exit 2 ;;
esac
