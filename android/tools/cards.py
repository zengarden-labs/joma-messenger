#!/usr/bin/env python3
"""Cards on the phone (cx.ring.joma.JomaCards): @joma's posts and stories, its drafts and
recipe changes, the cards people post in chats. Like X posts, the comments open under
the card (user, 2026-12-03).

- a card takes the event row (the whole width) and draws itself there;
- a reply to a card is one of its comments: its own row is hidden, and a new one redraws
  its card;
- the chat list and the notifications show a card in words, not its JSON.

Run after look.py (it edits the same lines). Usage: cards.py <jami-android work dir>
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
    adapter = java / "adapters/ConversationAdapter.kt"
    edit(adapter,
         "        if (cx.ring.joma.JomaTranscripts.hideRow(conversationViewHolder.itemView, interaction)) return\n",
         "        if (cx.ring.joma.JomaTranscripts.hideRow(conversationViewHolder.itemView, interaction)) return\n"
         "        // joma: a card's comments sit under it; the card draws itself in the event row.\n"
         "        if (cx.ring.joma.JomaCards.hideRow(conversationViewHolder.itemView, interaction, mInteractions)) return\n"
         "        if (cx.ring.joma.JomaCards.bind(conversationViewHolder.itemView, interaction, mInteractions, presenter, conversationViewHolder.compositeDisposable) {\n"
         "                val at = conversationViewHolder.bindingAdapterPosition\n"
         "                if (at >= 0) notifyItemChanged(at)\n"
         "            }) return\n")
    edit(adapter,
         "                if (cx.ring.joma.JomaNotices.isNotice(interaction)) MessageType.CONTACT_EVENT.ordinal\n",
         "                if (cx.ring.joma.JomaNotices.isNotice(interaction) || cx.ring.joma.JomaCards.isCard(interaction)) MessageType.CONTACT_EVENT.ordinal\n")
    edit(adapter,
         "    fun add(e: Interaction): Boolean {\n",
         "    fun add(e: Interaction): Boolean {\n"
         "        // joma: a comment arriving redraws its card.\n"
         "        cx.ring.joma.JomaCards.parentOf(e)?.let { parent ->\n"
         "            android.os.Handler(android.os.Looper.getMainLooper()).post {\n"
         "                val at = mInteractions.indexOfFirst { it.messageId == parent }\n"
         "                if (at >= 0 && cx.ring.joma.JomaCards.isCard(mInteractions[at])) notifyItemChanged(at)\n"
         "            }\n"
         "        }\n")
    edit(java / "viewholders/SmartListViewHolder.kt",
         "cx.ring.joma.JomaTranscripts.summary(lastEvent) ?: cx.ring.joma.JomaNotices.summary(lastEvent) ?: getLastEventSummary(lastEvent, itemView.context)",
         "cx.ring.joma.JomaTranscripts.summary(lastEvent) ?: cx.ring.joma.JomaNotices.summary(lastEvent) ?: cx.ring.joma.JomaCards.summary(lastEvent) ?: getLastEventSummary(lastEvent, itemView.context)")
    notif = java / "services/NotificationServiceImpl.kt"
    edit(notif, "            .setContentText(last?.body)\n", "            .setContentText(cx.ring.joma.JomaCards.notification(last?.body))\n")
    edit(notif, "            history.addMessage(NotificationCompat.MessagingStyle.Message(\n                textMessage.body,\n",
         "            history.addMessage(NotificationCompat.MessagingStyle.Message(\n                cx.ring.joma.JomaCards.notification(textMessage.body),\n")
    print("cards: posts, stories and their comments")


if __name__ == "__main__":
    main()
