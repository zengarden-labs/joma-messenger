#!/usr/bin/env bash
# Optional: build on another Linux machine ($JOMA_BUILD_HOST=user@host). Copies this
# working tree (committed or not, without upstream/ and build output) and this machine's
# current Omarchy theme there, runs the build, and brings the result back.
# Usage: scripts/remote-build.sh android [prepare|daemon|libs|apk]        (default apk)
#        scripts/remote-build.sh ios [tools|fetch|contrib|daemon|libs]   (default all)
#        scripts/remote-build.sh mobile [bridge|rust|apk|ios-rust]       (default apk)
# The APK lands in ~/builds/joma-android/ here, as android/build.sh names it; libjami
# for iOS in ~/builds/joma-ios/jami/ here, where ios/app looks for it.
set -euo pipefail

HOST="${JOMA_BUILD_HOST:?set JOMA_BUILD_HOST=user@host (the build machine)}"
REMOTE_REPO="Work/joma-messenger"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WHAT="${1:-android}"
STEP="${2:-}"

ssh -o ConnectTimeout=5 "$HOST" true 2>/dev/null \
    || { echo "$HOST does not answer: is the build machine on?" >&2; exit 1; }

rsync -a --delete \
    --exclude /target/ --exclude /upstream/ --exclude /.cargo/config.toml \
    --exclude /.claude/worktrees/ --exclude __pycache__/ \
    --exclude /ios/app/.build/ --exclude /ios/app/xtool/ \
    --exclude /mobile/build/ --exclude /mobile/.dart_tool/ --exclude /mobile/android/.gradle/ \
    "$REPO/" "$HOST:$REMOTE_REPO/"

case "$WHAT" in
    android)
        # android/build.sh reads <state>/current/theme/colors.toml and
        # <state>/current/theme.name: the same layout, under the build folder.
        theme="$HOME/.local/state/omarchy/current"
        ssh "$HOST" "mkdir -p builds/joma-android/theme/current/theme"
        if [ -f "$theme/theme/colors.toml" ]; then
            rsync -a "$theme/theme/colors.toml" "$HOST:builds/joma-android/theme/current/theme/"
            rsync -a "$theme/theme.name" "$HOST:builds/joma-android/theme/current/" 2>/dev/null || true
        fi
        # A login shell for PATH (cargo, the SDK); nice keeps the machine usable meanwhile.
        apk="$(ssh "$HOST" "bash -lc 'export PATH=\$HOME/.cargo/bin:\$PATH; \
            export JOMA_ANDROID_THEME=\$HOME/builds/joma-android/theme/current/theme/colors.toml; \
            cd $REMOTE_REPO && nice android/build.sh ${STEP:-apk}'" | tee /dev/stderr | tail -1)"
        if [ "${STEP:-apk}" = apk ] && [[ "$apk" == *.apk ]]; then
            mkdir -p "$HOME/builds/joma-android"
            rsync -a "$HOST:$apk" "$HOME/builds/joma-android/"
            echo "$HOME/builds/joma-android/$(basename "$apk")"
        fi
        ;;
    ios)
        # The iPhoneOS SDK and xtool's ld64.lld come from this machine's xtool setup;
        # rsync sends them once (unchanged files are skipped later).
        xt="$HOME/.config/swiftpm/swift-sdks/darwin.artifactbundle"
        sdk="${JOMA_IOS_SDK:-$xt/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk}"
        ld="${JOMA_IOS_LD:-$xt/toolset/bin/orig/ld64.lld}"
        ssh "$HOST" "mkdir -p builds/joma-ios/toolchain"
        rsync -a --delete "$(readlink -f "$sdk")/" "$HOST:builds/joma-ios/toolchain/iPhoneOS.sdk/"
        rsync -a "$ld" "$HOST:builds/joma-ios/toolchain/ld64.lld"
        ssh "$HOST" "bash -lc 'export PATH=\$HOME/.cargo/bin:\$PATH; \
            export JOMA_IOS_SDK=\$HOME/builds/joma-ios/toolchain/iPhoneOS.sdk \
                JOMA_IOS_LD=\$HOME/builds/joma-ios/toolchain/ld64.lld; \
            cd $REMOTE_REPO && nice ios/build.sh ${STEP:-all}'"
        if [ "${STEP:-all}" = all ] || [ "$STEP" = libs ]; then
            mkdir -p "$HOME/builds/joma-ios/jami"
            rsync -a --delete "$HOST:builds/joma-ios/jami/" "$HOME/builds/joma-ios/jami/"
            echo "$HOME/builds/joma-ios/jami"
        fi
        ;;
    mobile)
        # The Flutter app (mobile/tools/build.sh); `bridge` brings the generated glue back,
        # `apk` the APK (into ~/builds/joma-mobile/ here).
        out="$(ssh "$HOST" "bash -lc 'export PATH=\$HOME/.cargo/bin:\$PATH; \
            cd $REMOTE_REPO && mobile/tools/build.sh ${STEP:-apk}'" | tee /dev/stderr | tail -1)"
        case "${STEP:-apk}" in
            bridge)
                mkdir -p "$REPO/mobile/lib/src/rust"
                rsync -a --delete "$HOST:$REMOTE_REPO/mobile/lib/src/rust/" "$REPO/mobile/lib/src/rust/"
                rsync -a "$HOST:$REMOTE_REPO/crates/joma-mobile/src/frb_generated.rs" "$REPO/crates/joma-mobile/src/"
                ;;
            ios-rust)
                mkdir -p "$HOME/builds/joma-mobile/ios/lib"
                rsync -a "$HOST:$(dirname "$out")/" "$HOME/builds/joma-mobile/ios/lib/"
                echo "$HOME/builds/joma-mobile/ios/lib/$(basename "$out")"
                ;;
            apk)
                mkdir -p "$HOME/builds/joma-mobile"
                rsync -a "$HOST:$out" "$HOME/builds/joma-mobile/"
                echo "$HOME/builds/joma-mobile/$(basename "$out")"
                ;;
        esac
        ;;
    *) echo "unknown target: $WHAT (android, ios, mobile)" >&2; exit 2 ;;
esac
