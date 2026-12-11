#!/bin/sh
# Install Copper on Omarchy (or another Arch Linux with Hyprland):
#
#   curl -LsSf https://raw.githubusercontent.com/zengarden-labs/copper-messenger/main/install.sh | sh
#
# 1. installs the Jami daemon (libjami), Syncthing and mise from Arch's repositories with
#    pacman (sudo asks for your password);
# 2. installs the latest Copper release with mise (github:zengarden-labs/copper-messenger);
# 3. tells you how to start it.
#
# COPPER_VERSION=0.5.2 picks a release (default: the latest). Nothing else is changed: Copper
# itself offers the launcher entry, the bar icon, the key binding and the login start the
# first time it runs.
set -eu

repo="zengarden-labs/copper-messenger"
version="${COPPER_VERSION:-latest}"

say() { printf '%s\n' "$*"; }
fail() { printf 'copper install: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Linux ] || fail "Copper runs on Linux (Omarchy, Arch with Hyprland)."
[ "$(uname -m)" = x86_64 ] || fail "releases are built for x86_64 only; build from source on $(uname -m)."
command -v pacman >/dev/null 2>&1 || fail "this script uses pacman (Arch, Omarchy). On another system install the Jami daemon (libjami), syncthing and mise yourself, then run: mise use -g --minimum-release-age 0s github:$repo@$version"

# 1. What Copper needs from the system.
need=""
for p in jami-daemon syncthing mise; do
  pacman -Q "$p" >/dev/null 2>&1 || need="$need $p"
done
if [ -n "$need" ]; then
  say "Installing with pacman:$need"
  if [ "$(id -u)" -eq 0 ]; then
    pacman -S --needed --noconfirm $need
  else
    sudo pacman -S --needed $need
  fi
else
  say "jami-daemon, syncthing and mise are already installed."
fi

# 2. Copper itself, through mise (updates later go the same way, from inside Copper).
# --minimum-release-age 0s: mise otherwise hides releases younger than a few days, so
# "latest" would give the previous one.
say "Installing Copper ($version) with mise…"
mise use -g --minimum-release-age 0s "github:$repo@$version"

# 3. How to start it.
if command -v copper >/dev/null 2>&1; then
  say ""
  say "Copper $(copper --version 2>/dev/null | cut -d' ' -f2) is installed. Start it from the app launcher, or run: copper"
else
  say ""
  say "Copper is installed, but mise's shims are not on your PATH in this shell."
  say "Omarchy sets this up; elsewhere add to your shell's config:"
  say '  eval "$(mise activate bash)"   # or zsh, fish'
  say "then run: copper"
fi
say "Copper runs the Jami daemon itself: quit the Jami app first if it uses the same account."
