#!/usr/bin/env bash
# Install Copper into ~/.local on this machine, or on another one over SSH.
#
#   scripts/install.sh               build (release) and install here
#   scripts/install.sh zavito        build here, copy to zavito and install there
#   scripts/install.sh --no-build …  install the last release build
#
# Installs ~/.local/bin/copper, the icon (hicolor) and ~/.local/share/applications/copper.desktop.
# Copper needs the jami-daemon package (libjami); the script checks for it and says what
# to install, but never installs packages itself.
set -euo pipefail

repo="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"

# A copy here shadows the one mise installs: the launcher and the login unit would keep
# starting this one, whatever version mise has.
if [[ -z ${1:-} || ${1:-} == --no-build ]] && [[ -e ${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims/copper ]]; then
  echo "copper is installed with mise; this would install a second copy in ~/.local/bin that" >&2
  echo "the launcher would start instead. Use mise (mise use -g github:zengarden-labs/copper-messenger@<v>)," >&2
  echo "or remove the mise one first (mise uninstall github:zengarden-labs/copper-messenger)." >&2
  exit 1
fi
build=1
if [[ ${1:-} == --no-build ]]; then build=0; shift; fi
host="${1:-}"

target="$(cd "$repo" && cargo metadata --format-version 1 --no-deps | python3 -c 'import json,sys; print(json.load(sys.stdin)["target_directory"])')"
bin="$target/release/copper"
if ((build)); then
  (cd "$repo" && cargo build --release -p copper)
fi
[[ -x $bin ]] || { echo "no release build at $bin" >&2; exit 1; }

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/bin" "$stage/applications" "$stage/icons/hicolor/scalable/apps"
cp "$bin" "$stage/bin/copper"
cp "$repo/assets/icon/copper.svg" "$stage/icons/hicolor/scalable/apps/copper.svg"
for s in 32 48 64 128 256 512; do
  mkdir -p "$stage/icons/hicolor/${s}x${s}/apps"
  cp "$repo/assets/icon/copper-$s.png" "$stage/icons/hicolor/${s}x${s}/apps/copper.png"
done
cp "$repo/assets/copper.desktop" "$stage/applications/copper.desktop"

# Runs on the target machine, with the staged files in $1.
install_here='
set -e
s="$1"
mkdir -p ~/.local/bin ~/.local/share/applications ~/.local/share/icons
install -m755 "$s/bin/copper" ~/.local/bin/copper.new && mv ~/.local/bin/copper.new ~/.local/bin/copper
cp -r "$s/icons/." ~/.local/share/icons/
sed "s|@BIN@|$HOME/.local/bin/copper|" "$s/applications/copper.desktop" > ~/.local/share/applications/copper.desktop
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -t ~/.local/share/icons/hicolor 2>/dev/null || true
command -v update-desktop-database >/dev/null && update-desktop-database ~/.local/share/applications 2>/dev/null || true
echo "installed $(~/.local/bin/copper --version) on $(hostname)"
if ! pacman -Q jami-daemon >/dev/null 2>&1; then
  echo "missing: the jami-daemon package. Install it with: sudo pacman -S jami-daemon"
fi
missing=$(ldd ~/.local/bin/copper | grep "not found" || true)
[ -z "$missing" ] || { echo "libraries not found:"; echo "$missing"; }
'

if [[ -z $host ]]; then
  bash -c "$install_here" _ "$stage"
else
  remote="$(ssh "$host" mktemp -d)"
  rsync -a --info=progress2 "$stage/" "$host:$remote/"
  ssh "$host" bash -c "$(printf '%q' "$install_here")" _ "$remote"
  ssh "$host" rm -rf "$remote"
fi
