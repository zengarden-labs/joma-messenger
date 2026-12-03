#!/usr/bin/env bash
# Optional: build on another Linux machine ($JOMA_BUILD_HOST=user@host). Copies this
# working tree (committed or not, without upstream/ and build output) and this machine's
# current Omarchy theme there, runs the build, and brings the result back.
# Usage: scripts/remote-build.sh android [prepare|daemon|apk]  (default apk)
# The APK lands in ~/builds/joma-android/ here, as android/build.sh names it.
set -euo pipefail

HOST="${JOMA_BUILD_HOST:?set JOMA_BUILD_HOST=user@host (the build machine)}"
REMOTE_REPO="Work/joma-messenger"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WHAT="${1:-android}"
STEP="${2:-apk}"

ssh -o ConnectTimeout=5 "$HOST" true 2>/dev/null \
    || { echo "$HOST does not answer: is the build machine on?" >&2; exit 1; }

rsync -a --delete \
    --exclude /target/ --exclude /upstream/ --exclude /.cargo/config.toml \
    --exclude /.claude/worktrees/ --exclude __pycache__/ \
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
            cd $REMOTE_REPO && nice android/build.sh $STEP'" | tee /dev/stderr | tail -1)"
        if [ "$STEP" = apk ] && [[ "$apk" == *.apk ]]; then
            mkdir -p "$HOME/builds/joma-android"
            rsync -a "$HOST:$apk" "$HOME/builds/joma-android/"
            echo "$HOME/builds/joma-android/$(basename "$apk")"
        fi
        ;;
    *) echo "unknown target: $WHAT (android)" >&2; exit 2 ;;
esac
