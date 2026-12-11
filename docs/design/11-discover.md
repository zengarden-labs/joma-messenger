# Discover: public channels, presets, the leaderboard (proposed)

Discussion: [2026-12-03-discover](../discussions/2026-12-03-discover.qmd), mock-ups in
the Copper Discover page. Builds on [10-feed](10-feed.md). Nothing built yet.

- **Three layers.** A *preset* is a recipe without posts: copied, your @copper runs it as
  your own channel. A *public channel* is someone's channel others follow without running
  anything. A *contact's channel* is today's: a Jami conversation with comments.
- **Why public channels are not conversations.** A swarm conversation keeps every post on
  every member's devices and syncs through the members: fine for a few dozen, not for
  thousands. Proposed (option B): a public channel's posts are published as a file signed
  with its Jami key (the owner's GitHub repo, as with backups, or any address); followers'
  Copper fetch it on a schedule. Comments stay among contacts. Alternatives: one big
  conversation (A), a relay server of ours (C).
- **Official account and presets.** `copper-presets` (a public repo) holds the official
  recipes by category, versioned; an official account "copper" (✓ through the GitHub
  organisation) runs them headless as public channels on cheap models.
- **Directory and leaderboard.** `copper-directory` (a repo built daily by a GitHub Action)
  lists official presets and channels people made public (entries signed by their
  owner's key). Followers are counted from opt-in lists in people's public gists (the ✓
  GitHub badge's gist): followers, the week's change, copies.
- **Copy and personalise.** The recipe form, filled from the preset; the channel keeps
  "based on X, version n" and @copper offers the preset's later changes as a change card.
- **Phone.** Feed in the bottom bar (chats, feed, contacts, files, settings); channels
  and @copper's channel chat leave the chat list; filter, sort and mute on both.
- **Order.** Feed tab and filtering → presets, Discover, copy → make public, published
  feed, follow → official account and leaderboard.
