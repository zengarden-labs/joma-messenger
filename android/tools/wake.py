#!/usr/bin/env python3
"""Keep the phone receiving (copper has no push: the app stays in the background).

On 2026-12-01 the Pixel stopped receiving overnight until the app was restarted. Jami's
DaemonNetworkMonitor turns the accounts off when the network looks gone, and Doze blocks
the network of apps it has not exempted: entering Doze turned the accounts off, and on
leaving it the monitor looked again only at once and 100 ms later, too early for the
network to be back, so the accounts stayed off.

- the monitor looks again after leaving Doze for a minute (1, 5, 15, 60 s), and when the
  default network comes or its blocked state changes;
- the app asks once to be exempted from battery optimisation (cx.ring.copper.CopperWake), so
  Doze does not block its network at all (what messengers without push do).

On 2026-12-03 (dev8, exemption refused) it stopped again and opening the app did not
help: cx.ring.copper.CopperWatch checks the accounts and reconnects when the app opens, the
screen turns on, and every minute while the phone is awake.

Usage: wake.py <jami-android work dir>
"""
import sys
from pathlib import Path


def edit(path: Path, old: str, new: str):
    s = path.read_text()
    if new in s and old not in s:
        return
    assert s.count(old) == 1, (str(path), s.count(old), old[:80])
    path.write_text(s.replace(old, new))


def main():
    work = Path(sys.argv[1])
    java = work / "app/src/main/java/cx/ring"
    mon = java / "services/DaemonNetworkMonitor.kt"
    edit(mon,
         "                    connectivityChecker.run()\n"
         "                    handler.postDelayed(connectivityChecker, 100)\n",
         "                    connectivityChecker.run()\n"
         "                    handler.postDelayed(connectivityChecker, 100)\n"
         "                    // copper: the network comes back later than 100 ms after Doze.\n"
         "                    for (d in longArrayOf(1_000, 5_000, 15_000, 60_000)) handler.postDelayed(connectivityChecker, d)\n")
    edit(mon,
         "            cancelNetworkDeactivation()\n        }\n\n        override fun onLinkPropertiesChanged",
         "            cancelNetworkDeactivation()\n"
         "            // copper: a network that comes turns the accounts back on.\n"
         "            handler.post(connectivityChecker)\n"
         "        }\n\n"
         "        override fun onBlockedStatusChanged(network: Network, blocked: Boolean) {\n"
         "            // copper: Doze blocks and unblocks the network without losing it.\n"
         "            if (!receiverRegistered || network != defaultNetwork) return\n"
         "            Log.i(TAG, \"Default network blocked: $blocked\")\n"
         "            handler.post(connectivityChecker)\n"
         "            handler.postDelayed(connectivityChecker, 1_000)\n"
         "        }\n\n"
         "        override fun onLinkPropertiesChanged")
    edit(work / "app/src/main/AndroidManifest.xml",
         '    <uses-permission android:name="android.permission.WAKE_LOCK" />\n',
         '    <uses-permission android:name="android.permission.WAKE_LOCK" />\n'
         '    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" />\n')
    edit(java / "client/HomeActivity.kt",
         '        Log.d(TAG, "onStart")\n        super.onStart()\n',
         '        Log.d(TAG, "onStart")\n        super.onStart()\n        cx.ring.copper.CopperWake.ask(this)\n')
    app = java / "application/JamiApplication.kt"
    edit(app,
         "            networkMonitor.start()\n",
         "            networkMonitor.start()\n"
         "            cx.ring.copper.CopperWatch.start(this, mAccountService, mCallService, hardwareService, mPreferencesService)\n")
    edit(app,
         "                if (startedActivityCount == 1) appInForeground.onNext(true)\n",
         "                if (startedActivityCount == 1) appInForeground.onNext(true)\n"
         "                if (startedActivityCount == 1) cx.ring.copper.CopperWatch.foreground()\n")
    edit(app,
         "                if (startedActivityCount == 0) appInForeground.onNext(false)\n",
         "                if (startedActivityCount == 0) appInForeground.onNext(false)\n"
         "                if (startedActivityCount == 0) cx.ring.copper.CopperWatch.background()\n")


if __name__ == "__main__":
    main()
