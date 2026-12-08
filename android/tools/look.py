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
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_chat, \"chats\", true) { cx.ring.joma.JomaRows.contacts = false; conversationFilterBar.conversationFilters.check(R.id.filter_all); mSmartListFragment?.getRecyclerView()?.adapter?.notifyDataSetChanged() },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_feed, \"feed\", false) { startActivity(Intent(requireContext(), cx.ring.joma.JomaFeedActivity::class.java)) },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_users, \"contacts\", true) { cx.ring.joma.JomaRows.contacts = true; conversationFilterBar.conversationFilters.check(R.id.filter_contacts); mSmartListFragment?.getRecyclerView()?.adapter?.notifyDataSetChanged() },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_folder, \"files\", false) { startActivity(Intent(requireContext(), cx.ring.joma.JomaFilesActivity::class.java)) },\n"
         "            cx.ring.joma.JomaBar.Item(R.drawable.joma_ic_settings, \"settings\", false) { (activity as? HomeActivity)?.goToAdvancedSettings() },\n"
         "        ), if (conversationFilter.value == ConversationFilter.Contacts) 2 else 0) { cx.ring.joma.JomaBar.clickNavigation(searchBar) }\n"
         "        cx.ring.joma.JomaRows.contacts = conversationFilter.value == ConversationFilter.Contacts\n")
    edit(work / "app/src/main/java/cx/ring/viewholders/SmartListViewHolder.kt",
         "                    else DateUtils.getRelativeTimeSpanString(lastInteraction, System.currentTimeMillis(), 0L, DateUtils.FORMAT_ABBREV_ALL)\n",
         "                    else cx.ring.joma.JomaBar.listTime(lastInteraction)\n")
    # Your picture goes to the end of the bar; the search bar leads with a search icon
    # (it still opens the account picker for clickNavigation, as the picture did).
    edit(frag,
         "                binding.searchBar.navigationIcon =\n                    BitmapUtils.withPadding(\n",
         "                cx.ring.joma.JomaBar.setAvatar(AvatarDrawable.build(binding.root.context, profile.first, profile.second, false, profile.first.presenceStatus))\n"
         "                binding.searchBar.navigationIcon = AppCompatResources.getDrawable(binding.root.context, R.drawable.joma_ic_search)\n"
         "                if (false) binding.searchBar.navigationIcon =\n                    BitmapUtils.withPadding(\n")
    # Rows: the mark of the last event, quick chat and call on the contacts tab.
    holder = work / "app/src/main/java/cx/ring/viewholders/SmartListViewHolder.kt"
    edit(holder,
         "            itemView.setOnClickListener { clickListener.onItemClick(conversation) }\n",
         "            itemView.setOnClickListener { clickListener.onItemClick(conversation) }\n"
         "            cx.ring.joma.JomaRows.bind(binding, conversation)\n")
    edit(holder,
         "                    else cx.ring.joma.JomaBar.listTime(lastInteraction)\n",
         "                    else cx.ring.joma.JomaBar.listTime(lastInteraction)\n"
         "                    cx.ring.joma.JomaRows.mark(binding, lastEvent)\n")
    # Square avatars, like the desktop's.
    edit(work / "app/src/main/java/cx/ring/views/AvatarDrawable.kt",
         "        cropCircle = crop\n",
         "        cropCircle = false // joma: square avatars, like the desktop's\n")
    # Settings opens with the account: Account and Devices rows on top.
    settings_xml = res / "layout/frag_settings.xml"
    first = ('            <TextView\n'
             '                android:layout_width="wrap_content"\n'
             '                android:layout_height="wrap_content"\n'
             '                android:padding="8dp"\n'
             '                android:layout_marginStart="8dp"\n'
             '                android:text="@string/pref_category_appearance"\n')
    def row(rid, icon, title, summary):
        return ('            <RelativeLayout\n'
                f'                android:id="@+id/{rid}"\n'
                '                android:layout_width="match_parent"\n'
                '                android:layout_height="wrap_content"\n'
                '                android:padding="@dimen/padding_large"\n'
                '                android:background="?attr/selectableItemBackground"\n'
                '                style="@style/CustomRelativeLayout">\n\n'
                '                <ImageView\n'
                f'                    android:id="@+id/{rid}_image"\n'
                '                    android:layout_width="24dp"\n'
                '                    android:layout_height="24dp"\n'
                '                    android:layout_alignParentStart="true"\n'
                '                    android:layout_centerVertical="true"\n'
                '                    android:importantForAccessibility="no"\n'
                f'                    android:src="@drawable/{icon}"\n'
                '                    app:tint="?attr/jc_joma_bright"\n'
                '                    android:layout_marginEnd="16dp"/>\n\n'
                '                <TextView\n'
                f'                    android:id="@+id/{rid}_title"\n'
                '                    style="@style/ListPrimary"\n'
                '                    android:layout_width="match_parent"\n'
                '                    android:layout_height="wrap_content"\n'
                f'                    android:text="@string/{title}"\n'
                f'                    android:layout_toEndOf="@id/{rid}_image" />\n\n'
                '                <TextView\n'
                '                    style="@style/ListSecondary"\n'
                '                    android:layout_width="match_parent"\n'
                '                    android:layout_height="wrap_content"\n'
                f'                    android:text="@string/{summary}"\n'
                f'                    android:layout_toEndOf="@id/{rid}_image"\n'
                f'                    android:layout_below="@id/{rid}_title" />\n'
                '            </RelativeLayout>\n\n')
    edit(settings_xml, first,
         '            <TextView\n'
         '                android:layout_width="wrap_content"\n'
         '                android:layout_height="wrap_content"\n'
         '                android:padding="8dp"\n'
         '                android:layout_marginStart="8dp"\n'
         '                android:text="@string/joma_settings_header"\n'
         '                style="@style/SettingsHeader" />\n\n'
         + row("joma_account_row", "joma_ic_user", "joma_settings_account", "joma_settings_account_summary")
         + row("joma_devices_row", "joma_ic_laptop", "joma_settings_devices", "joma_settings_devices_summary")
         + first)
    edit(work / "app/src/main/java/cx/ring/settings/SettingsFragment.kt",
         "            cx.ring.joma.JomaPalette.bindRow(requireActivity(), jomaPaletteRow, jomaPaletteValue)\n",
         "            cx.ring.joma.JomaPalette.bindRow(requireActivity(), jomaPaletteRow, jomaPaletteValue)\n"
         "            jomaAccountRow.setOnClickListener { (activity as? cx.ring.client.HomeActivity)?.goToAccountSettings() }\n"
         "            jomaDevicesRow.setOnClickListener { (activity as? cx.ring.client.HomeActivity)?.goToAccountSettings() }\n")
    edit(work / "app/src/main/AndroidManifest.xml",
         '        <activity\n            android:name=".client.LogsActivity"',
         '        <activity\n'
         '            android:name="cx.ring.joma.JomaFeedActivity"\n'
         '            android:exported="false"\n'
         '            android:label="Feed"\n'
         '            android:windowSoftInputMode="adjustResize"\n'
         '            android:theme="@style/AppTheme" />\n'
         '        <activity\n'
         '            android:name="cx.ring.joma.JomaFilesActivity"\n'
         '            android:exported="false"\n'
         '            android:label="@string/joma_files"\n'
         '            android:theme="@style/AppTheme" />\n'
         '        <activity\n            android:name=".client.LogsActivity"')
    # The conversation (discussion 2026-12-01-android-look, question 5).
    adapter = work / "app/src/main/java/cx/ring/adapters/ConversationAdapter.kt"
    edit(adapter,
         "        val interaction = mInteractions[position]\n        conversationViewHolder.compositeDisposable.clear()\n",
         "        val interaction = mInteractions[position]\n        conversationViewHolder.compositeDisposable.clear()\n"
         "        // joma: a transcript sits under its voice message, not in a row of its own.\n"
         "        if (cx.ring.joma.JomaTranscripts.hideRow(conversationViewHolder.itemView, interaction)) return\n"
         "        // joma: a folder notice (📁 added …) is a coloured line in the event row.\n"
         "        if (cx.ring.joma.JomaNotices.bind(conversationViewHolder.itemView, interaction, conversationViewHolder.compositeDisposable)) return\n")
    # The event row for folder notices (discussion 2026-12-01-files-view, question 5).
    edit(adapter,
         "            Interaction.InteractionType.TEXT -> {\n                if (interaction.isIncoming) {",
         "            Interaction.InteractionType.TEXT -> {\n                if (cx.ring.joma.JomaNotices.isNotice(interaction)) MessageType.CONTACT_EVENT.ordinal\n                else if (interaction.isIncoming) {")
    edit(adapter,
         "            else -> viewHolder.mFileInfoLayout\n        } ?: return\n",
         "            else -> viewHolder.mFileInfoLayout\n        } ?: return\n"
         "        cx.ring.joma.JomaTranscripts.show(longPressView, file.messageId, if (file.isAudio) cx.ring.joma.JomaTranscripts.find(mInteractions, file.messageId) else null)\n")
    edit(adapter,
         "    fun add(e: Interaction): Boolean {\n",
         "    fun add(e: Interaction): Boolean {\n"
         "        // joma: a transcript arriving after its voice message redraws that message.\n"
         "        if (cx.ring.joma.JomaTranscripts.isTranscript(e)) android.os.Handler(android.os.Looper.getMainLooper()).post {\n"
         "            val at = mInteractions.indexOfFirst { it.messageId == e.replyToId }\n"
         "            if (at >= 0) notifyItemChanged(at)\n"
         "        }\n")
    edit(work / "app/src/main/java/cx/ring/viewholders/SmartListViewHolder.kt",
         "                        binding.convLastItem.text = getLastEventSummary(lastEvent, itemView.context)\n",
         "                        binding.convLastItem.text = cx.ring.joma.JomaTranscripts.summary(lastEvent) ?: cx.ring.joma.JomaNotices.summary(lastEvent) ?: getLastEventSummary(lastEvent, itemView.context)\n")
    # 24-hour times, like the desktop.
    edit(work / "app/src/main/java/cx/ring/utils/TextUtils.kt",
         "        return DateUtils // Example of the format in the message = 11:32 A.M.\n"
         "            .formatDateRange(context, formatter, timestamp, timestamp, DateUtils.FORMAT_SHOW_TIME)\n"
         "            .out().toString().uppercase(Locale.getDefault())\n",
         "        return java.text.SimpleDateFormat(\"HH:mm\", Locale.ENGLISH).format(java.util.Date(timestamp)) // joma: 24 hours\n")
    # The send arrow always (dim with nothing to send) instead of the 👍 quick emoji.
    conv = work / "app/src/main/java/cx/ring/fragments/ConversationFragment.kt"
    edit(conv, "        binding.msgSend.isVisible = canText && !binding.msgInputTxt.text.isNullOrEmpty()\n",
         "        binding.msgSend.isVisible = canText\n        binding.msgSend.alpha = if (binding.msgInputTxt.text.isNullOrEmpty()) 0.4f else 1f\n")
    edit(conv, "        binding.emojiSend.isVisible = canText && binding.msgInputTxt.text.isNullOrEmpty()\n",
         "        binding.emojiSend.isVisible = false\n")
    edit(conv, "                    msgSend.isVisible = hasMessage && canText\n",
         "                    msgSend.isVisible = canText\n                    msgSend.alpha = if (hasMessage) 1f else 0.4f\n")
    edit(conv, "                    emojiSend.isVisible = !hasMessage && canText\n",
         "                    emojiSend.isVisible = false\n")
    edit(res / "layout/frag_conversation.xml",
         '                            app:srcCompat="@drawable/send_24px"\n',
         '                            app:srcCompat="@drawable/joma_ic_send"\n                            app:tint="?attr/jc_joma_bright"\n')
    # The header says online / reachable / offline (or a group's size), not the ID.
    edit(conv,
         "            if (conversation.uriTitle != conversation.title) {\n"
         "                contactSubtitle.text = conversation.uriTitle\n",
         "            if (true) { // joma: presence, not the ID\n"
         "                contactSubtitle.text = cx.ring.joma.JomaRows.status(conversation)\n")
    edit(adapter,
         "                        viewHolder.mFileInfoLayout?.setOnClickListener { presenter.acceptFile(file) }\n",
         "                        viewHolder.mFileInfoLayout?.setOnClickListener { presenter.acceptFile(file) }\n"
         "                        if (!status.isError && cx.ring.joma.JomaTranscripts.shouldFetch(file.fileId ?: file.messageId, file.isAudio, file.totalSize)) presenter.acceptFile(file)\n")
    # A folder in the conversation's bar: its files (discussion 2026-12-01-files-view).
    edit(res / "menu/conversation_actions.xml",
         '    <item\n        android:id="@+id/conv_conversation_details"',
         '    <item\n        android:id="@+id/conv_action_joma_files"\n        android:icon="@drawable/joma_ic_folder"\n'
         '        android:title="@string/joma_files"\n        app:showAsAction="always" />\n\n'
         '    <item\n        android:id="@+id/conv_conversation_details"')
    edit(conv,
         "                R.id.conv_conversation_details -> presenter.openContact()\n",
         "                R.id.conv_conversation_details -> presenter.openContact()\n"
         "                R.id.conv_action_joma_files -> startActivity(android.content.Intent(requireContext(), cx.ring.joma.JomaFilesActivity::class.java)\n"
         "                    .setData(ConversationPath.fromBundle(arguments)?.toUri()))\n")
    print("look: home in the compact panel's look")


    # Video messages: a square that plays in the chat (cx.ring.joma.JomaVideo).
    adapter = work / "app/src/main/java/cx/ring/adapters/ConversationAdapter.kt"
    edit(adapter,
         "        imageView.setOnClickListener {\n"
         "            if (!path.exists()) {\n"
         "                Toast.makeText(context, R.string.video_not_found, Toast.LENGTH_SHORT).show()\n"
         "                return@setOnClickListener\n",
         "        val jomaFull = View.OnClickListener {\n"
         "            if (!path.exists()) {\n"
         "                Toast.makeText(context, R.string.video_not_found, Toast.LENGTH_SHORT).show()\n"
         "                return@OnClickListener\n")
    edit(adapter,
         "                Log.e(TAG, \"Failed to open video in MediaViewerActivity\", e)\n"
         "            }\n"
         "        }\n"
         "    }\n",
         "                Log.e(TAG, \"Failed to open video in MediaViewerActivity\", e)\n"
         "            }\n"
         "        }\n"
         "        imageView.setOnClickListener(jomaFull)\n"
         "        cx.ring.joma.JomaVideo.bind(imageView, cardLayout, path, displayName, thumbnail, mPictureMaxSize, cardLayout.foreground, jomaFull)\n"
         "    }\n")
    edit(adapter,
         "        holder.video?.let { video ->\n"
         "            video.setOnClickListener(null)\n",
         "        holder.video?.let { video ->\n"
         "            cx.ring.joma.JomaVideo.release(video)\n"
         "            video.setOnClickListener(null)\n")

if __name__ == "__main__":
    main()
