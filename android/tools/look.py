#!/usr/bin/env python3
"""The home screen in the desktop's compact-panel look (0.5.3.dev14):

- the desktop's rail as a bar at the bottom (cx.ring.joma.JomaBar): chats, contacts,
  devices, accounts, settings;
- no filter chips (chats and contacts are in the bar) and no "start a chat" button: a +
  in the search bar starts one, as on the desktop; the search bar's overflow menu goes
  (its entries are in the bar);
- the one-line conversation rows are the overlay's item_smartlist.xml.

Usage: look.py <jami-android work dir>
"""
import sys
from pathlib import Path


def edit(path: Path, old: str, new: str, count: int = 1):
    s = path.read_text()
    if new in s and old not in s:
        return
    assert s.count(old) == count, (str(path), s.count(old), old[:80])
    path.write_text(s.replace(old, new))


def main():
    work = Path(sys.argv[1])
    res = work / "app/src/main/res"
    home = res / "layout/frag_home.xml"
    edit(home,
         '            <include\n                android:id="@+id/conversation_filter_bar"\n                layout="@layout/view_conversation_filters" />',
         '            <include\n                android:id="@+id/conversation_filter_bar"\n                android:visibility="gone"\n                layout="@layout/view_conversation_filters" />')
    edit(home,
         '        android:id="@+id/new_swarm_fab"\n',
         '        android:id="@+id/new_swarm_fab"\n        android:visibility="gone"\n')
    edit(home,
         "</androidx.coordinatorlayout.widget.CoordinatorLayout>",
         '    <!-- joma: the desktop\'s rail, at the bottom (JomaBar fills it). -->\n'
         '    <LinearLayout\n'
         '        android:id="@+id/joma_bar"\n'
         '        android:layout_width="match_parent"\n'
         '        android:layout_height="wrap_content"\n'
         '        android:layout_gravity="bottom"\n'
         '        android:elevation="2dp" />\n\n'
         "</androidx.coordinatorlayout.widget.CoordinatorLayout>")

    # The new-chat screen's buttons (QR code, new group, new feed): flat, like the desktop's.
    edit(home,
         '                    android:maxLines="2"\n',
         '                    android:maxLines="2"\n'
         '                    android:backgroundTint="?attr/jc_joma_raised"\n'
         '                    android:textColor="?attr/jc_joma_bright"\n'
         '                    app:iconTint="?attr/jc_joma_bright"\n'
         '                    app:cornerRadius="0dp"\n', count=3)

    menu = res / "menu/smartlist_menu.xml"
    s = menu.read_text()
    if "joma_new" not in s:
        i = s.index("<item")
        s = (s[:i] + '<item\n        android:id="@+id/joma_new"\n        android:icon="@drawable/joma_ic_plus"\n'
             '        android:title="@string/start_conversation"\n        app:iconTint="?attr/jc_joma_bright"\n'
             '        app:showAsAction="always" />\n\n    ' + s[i:])
        # The overflow (account settings, app settings, donate, about) is in the bar now.
        j = s.index("<item", s.index("joma_new"))
        s = s[:j] + '<item\n        android:visible="false"' + s[j + len("<item"):]
        menu.write_text(s)

    frag = work / "app/src/main/java/cx/ring/fragments/HomeFragment.kt"
    edit(frag,
         "                R.id.menu_account_settings -> (activity as? HomeActivity)?.goToAccountSettings()\n",
         "                R.id.joma_new -> expandSearchActionView()\n"
         "                R.id.menu_account_settings -> (activity as? HomeActivity)?.goToAccountSettings()\n")
    # The + replaces the floating button: it never shows again.
    edit(frag, "newSwarmFab.isVisible = true", "newSwarmFab.isVisible = false", count=2)
    edit(frag, "binding.newSwarmFab.isVisible = true", "binding.newSwarmFab.isVisible = false")
    edit(frag,
         "        newSwarmFab.setOnClickListener { expandSearchActionView() }\n",
         "        newSwarmFab.setOnClickListener { expandSearchActionView() }\n"
         "        // joma: the bar at the bottom, like the desktop's compact panel.\n"
         "        cx.ring.joma.JomaBar.install(jomaBar, fragmentContainer, listOf(\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_chat, \"chats\", true) { conversationFilterBar.conversationFilters.check(R.id.filter_all) },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_users, \"contacts\", true) { conversationFilterBar.conversationFilters.check(R.id.filter_contacts) },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_laptop, \"devices\", false) { (activity as? HomeActivity)?.goToAccountSettings() },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_user, \"accounts\", false) { cx.ring.joma.JomaBar.clickNavigation(searchBar) },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_settings, \"settings\", false) { (activity as? HomeActivity)?.goToAdvancedSettings() },\n"
         "        ), if (conversationFilter.value == ConversationFilter.Contacts) 1 else 0)\n")
    edit(work / "app/src/main/java/cx/ring/viewholders/SmartListViewHolder.kt",
         "                    else DateUtils.getRelativeTimeSpanString(lastInteraction, System.currentTimeMillis(), 0L, DateUtils.FORMAT_ABBREV_ALL)\n",
         "                    else cx.ring.joma.JomaBar.listTime(lastInteraction)\n")
    print("look: home in the compact panel's look")


if __name__ == "__main__":
    main()
