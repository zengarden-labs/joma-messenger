# Quick Messages

Canned messages (`messages`) and favourite conversations (`favorites`) in
`~/.config/copper/quick.toml`; when favourites are few, the most recent conversations fill
the list (`recent`, default 6).

- In the window: Ctrl+. shows the bar of messages; Alt+1…9 sends one to the open
  conversation; Ctrl+Shift+F stars it.
- `copper send` / `copper send-quick`: for scripts and launchers.
- `copper quick --json` lists contacts ranked by `QuickConfig::rank` (pinned and unread
  first, then online ones, recent ones up to `recent`), for scripts. The bar plugin
  that used it is gone (0.4): Copper lives in the tray (`05-tray-and-panel.md`).
- Presence: Copper subscribes to every contact (`subscribeBuddy`); `NewBuddyNotification`
  status above 0 counts as reachable (a device announced on the DHT in the last ten
  minutes, or connected). On top, Copper's own presence (`presence.rs`): account messages
  of type `application/x-copper-presence+json` (`active`, `away` with `since`, `hidden`)
  to the one-to-one contacts still listed, on every change and every 4 minutes to the
  reachable ones; a state not refreshed in 10 minutes is dropped. Away comes from the
  compositor's `ext-idle-notify-v1` after 5 minutes.
- `copper share <to>` shares in the call with `<to>` if one runs; otherwise without a
  call (see `desk.rs`): the handshake goes as account messages (`sendAccountTextMessage`,
  kept in no history), the viewer's Copper answers `Hello` and asks its user (`copper watch
  <to>` or the watch button). No `Hello` within 8 s: the peer has no Copper, so Copper calls
  with the microphone off and shares through Jami's portal once connected.
- `copper send-file <to>` without a path opens the desktop's file chooser from Copper
  (skipped in test profiles unless `COPPER_PORTAL=1`).

All of them reach the running Copper over `$XDG_RUNTIME_DIR/copper.sock` (one JSON line each
way, `copper_quick::ipc`), since only that process holds the account.
