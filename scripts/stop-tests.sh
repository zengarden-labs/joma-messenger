#!/usr/bin/env bash
# Stop the Copper test instances, and only those: processes started with COPPER_PROFILE.
# Never match by binary path or name: the user's own Copper may run the same dev build.
for p in $(pgrep -x copper); do
  if tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null | grep -q '^COPPER_PROFILE='; then
    kill "$p" && echo "stopped test instance $p"
  fi
done
# Copper's own Syncthing (folder sync) inherits COPPER_PROFILE: stop it too.
for p in $(pgrep -x syncthing); do
  if tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null | grep -q '^COPPER_PROFILE='; then
    kill "$p" 2>/dev/null && echo "stopped test syncthing $p"
  fi
done
