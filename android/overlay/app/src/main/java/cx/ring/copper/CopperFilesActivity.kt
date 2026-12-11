/*
 * copper: the files view on the phone, as on the desktop (discussion 2026-12-01-files-view):
 * the conversations with files, and in one of them its Chat, every file sent in it with
 * owner, kind, size and date, sortable (tap a column; again turns the order round). A
 * file that is here opens with the phone's apps; one that is not shows the download icon
 * and downloads with a tap, from any member's device that has it. Folders shared next to
 * Chat sync on the computer (Syncthing); the phone lists those the chat announced.
 * Opened from the bar (all conversations) or from a conversation's folder icon (its Chat:
 * the intent's data is the conversation's path).
 */
package cx.ring.copper

import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.text.format.Formatter
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.res.ResourcesCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.updatePadding
import cx.ring.R
import cx.ring.client.HomeActivity
import cx.ring.utils.ContentUri
import cx.ring.utils.ConversationPath
import cx.ring.utils.DeviceUtils
import dagger.hilt.android.AndroidEntryPoint
import io.reactivex.rxjava3.core.Observable
import io.reactivex.rxjava3.disposables.CompositeDisposable
import net.jami.model.Conversation
import net.jami.model.interaction.DataTransfer
import net.jami.model.interaction.TextMessage
import net.jami.services.AccountService
import net.jami.services.DeviceRuntimeService
import java.util.concurrent.TimeUnit
import javax.inject.Inject

@AndroidEntryPoint
class CopperFilesActivity : AppCompatActivity() {
    @Inject lateinit var accountService: AccountService
    @Inject lateinit var deviceRuntimeService: DeviceRuntimeService

    private class File(val conv: Conversation, val f: DataTransfer)
    private enum class Sort(val label: String) { NAME("name"), OWNER("owner"), KIND("kind"), SIZE("size"), SENT("sent") }

    private val disposables = CompositeDisposable()
    private lateinit var title: TextView
    private lateinit var list: LinearLayout
    private val files = mutableListOf<File>()
    private val names = mutableMapOf<String, String>()
    private val folders = mutableMapOf<String, MutableSet<String>>()
    private var loading = true
    /** The conversation shown (its Chat), or null: the conversations. */
    private var open: Conversation? = null
    private var sort = Sort.SENT
    private var down = true
    private val downloading = mutableSetOf<String>()

    private fun attr(id: Int): Int = TypedValue().also { theme.resolveAttribute(id, it, true) }.data
    private fun dp(n: Int) = (n * resources.displayMetrics.density).toInt()
    private val mono by lazy { ResourcesCompat.getFont(this, R.font.copper_mono) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(attr(R.attr.jc_copper_panel))
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(12), 0)
            minimumHeight = dp(52)
        }
        header.addView(ImageView(this).apply {
            setImageResource(R.drawable.copper_ic_back)
            imageTintList = android.content.res.ColorStateList.valueOf(attr(R.attr.jc_copper_bright))
            setPadding(dp(12), dp(12), dp(12), dp(12))
            contentDescription = "back"
            setOnClickListener { back() }
        }, LinearLayout.LayoutParams(dp(48), dp(48)))
        title = text("Files", 16f, attr(R.attr.jc_copper_bright), bold = true).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END }
        header.addView(title, LinearLayout.LayoutParams(0, -2, 1f))
        root.addView(header)
        root.addView(View(this).apply { setBackgroundColor(attr(R.attr.jc_copper_hair)) }, LinearLayout.LayoutParams(-1, dp(1)))
        list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(ScrollView(this).apply { addView(list) }, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.updatePadding(top = bars.top, bottom = bars.bottom)
            insets
        }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() = back()
        })
        // From a conversation: straight to its Chat.
        ConversationPath.fromUri(intent.data)?.let { p ->
            open = accountService.getAccount(p.accountId)?.getByUri(p.conversationUri)
        }
        draw()
        load()
    }

    private fun back() {
        if (open != null && intent.data == null) {
            open = null
            draw()
        } else finish()
    }

    private fun load() {
        val account = accountService.currentAccount ?: return
        val convs = (open?.let { listOf(it) } ?: account.getConversations()).filter { it.isSwarm }
        if (convs.isEmpty()) {
            loading = false
            return draw()
        }
        disposables.add(Observable.fromIterable(convs)
            .flatMap { c ->
                (c.contact?.profile ?: c.profile).take(1).map { it.displayName.orEmpty() }
                    .timeout(3, TimeUnit.SECONDS, Observable.just(""))
                    .flatMap { name ->
                        names[c.uri.uri] = name.ifEmpty { c.uri.rawRingId.take(8) }
                        val sent = accountService.searchConversation(account.accountId, c.uri, type = "application/data-transfer+json")
                            .map { r -> r.results.filterIsInstance<DataTransfer>().map { File(c, it) } }
                            .timeout(8, TimeUnit.SECONDS, Observable.empty())
                        // The folders the chat announced ("📁 added folder …").
                        val announced = accountService.searchConversation(account.accountId, c.uri, query = CopperNotices.MARK + "folder ")
                            .map { r ->
                                r.results.filterIsInstance<TextMessage>().mapNotNull { m -> m.body?.lines()?.first()?.removePrefix(CopperNotices.MARK + "folder ")?.trim()?.takeIf { it.isNotEmpty() && '/' !in it } }
                                    .forEach { folders.getOrPut(c.uri.uri) { mutableSetOf() }.add(it) }
                                emptyList<File>()
                            }
                            .timeout(8, TimeUnit.SECONDS, Observable.empty())
                        Observable.merge(sent, announced)
                    }
            }
            .observeOn(DeviceUtils.uiScheduler)
            .subscribe({ files += it }, { loading = false; draw() }, { loading = false; draw() }))
    }

    private fun draw() {
        list.removeAllViews()
        val c = open
        if (c == null) {
            title.text = "Files"
            group("conversations")
            val byConv = files.distinctBy { it.f.fileId ?: it.f.messageId }.groupBy { it.conv.uri.uri }
            if (byConv.isEmpty()) note(if (loading) "looking through your conversations…" else "no files in your conversations yet")
            for ((_, fs) in byConv.entries.sortedByDescending { e -> e.value.maxOf { it.f.timestamp } }) {
                val conv = fs.first().conv
                val missing = fs.count { !here(it.f) }
                val n = folders[conv.uri.uri]?.size ?: 0
                val sub = "${fs.size} in Chat" + (if (missing > 0) " · $missing not here" else "") + (if (n > 0) " · $n ${if (n == 1) "folder" else "folders"}" else "")
                list.addView(row(R.drawable.copper_ic_chat, attr(R.attr.jc_copper_bright), names[conv.uri.uri] ?: "", sub) { open = conv; draw() })
            }
            group("your devices")
            note("Folders synced with your devices and in conversations are on your computer: Copper does not sync folders on the phone yet.")
            return
        }
        val name = names[c.uri.uri] ?: ""
        title.text = if (name.isEmpty()) "Files › Chat" else "Files · $name › Chat"
        // Folders next to Chat, as the chat announced them.
        folders[c.uri.uri]?.sorted()?.forEach { f ->
            list.addView(row(R.drawable.copper_ic_folder, attr(R.attr.jc_copper_accent), f, "shared folder · on your computer", null))
        }
        list.addView(sortBar())
        val mine = files.filter { it.conv.uri == c.uri }.distinctBy { it.f.fileId ?: it.f.messageId }
        if (mine.isEmpty()) note(if (loading) "looking…" else "nothing sent in this chat yet")
        val sorted = when (sort) {
            Sort.NAME -> mine.sortedBy { it.f.displayName.lowercase() }
            Sort.OWNER -> mine.sortedBy { who(it) }
            Sort.KIND -> mine.sortedBy { kind(it.f) }
            Sort.SIZE -> mine.sortedBy { it.f.totalSize }
            Sort.SENT -> mine.sortedBy { it.f.timestamp }
        }.let { if (down) it.reversed() else it }
        for (f in sorted) list.addView(fileRow(f))
    }

    /** On the phone: downloaded (a search's result does not carry the transfer's state). */
    private fun here(f: DataTransfer): Boolean = f.isComplete || deviceRuntimeService.getConversationPath(f).let { it.exists() && it.length() > 0 }

    private fun who(f: File): String = if (!f.f.isIncoming) "you" else names[f.conv.uri.uri] ?: ""

    private fun kind(f: DataTransfer): String = when {
        f.isPicture -> if (f.displayName.endsWith(".gif", true)) "GIF" else "image"
        f.isAudio -> if (f.displayName.substringAfterLast('.').lowercase() in setOf("ogg", "opus", "m4a", "aac", "webm")) "voice message" else "audio"
        f.isVideo -> "video"
        else -> "document"
    }

    private fun sortBar(): View {
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(dp(8), dp(8), dp(8), dp(6))
        }
        for (s in Sort.entries) {
            val on = s == sort
            bar.addView(text(s.label.uppercase() + if (on) (if (down) " ↓" else " ↑") else "", 11f, attr(if (on) R.attr.jc_copper_accent else R.attr.jc_copper_quiet)).apply {
                letterSpacing = 0.06f
                setPadding(dp(6), dp(6), dp(6), dp(6))
                setOnClickListener {
                    if (sort == s) down = !down else {
                        sort = s
                        down = s == Sort.SENT || s == Sort.SIZE
                    }
                    draw()
                }
            })
        }
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        box.addView(bar)
        box.addView(View(this).apply { setBackgroundColor(attr(R.attr.jc_copper_hair)) }, LinearLayout.LayoutParams(-1, dp(1)))
        return box
    }

    private fun fileRow(x: File): View {
        val f = x.f
        val here = here(f)
        val busy = (f.fileId ?: f.messageId ?: "") in downloading
        val icon = if (!here) R.drawable.copper_ic_download else when {
            f.isPicture -> R.drawable.copper_ic_image
            f.isAudio -> R.drawable.copper_ic_mic
            f.isVideo -> R.drawable.copper_ic_video
            else -> R.drawable.copper_ic_file
        }
        val sub = listOf(who(x), kind(f), Formatter.formatShortFileSize(this, f.totalSize), CopperBar.listTime(f.timestamp)).joinToString(" · ") +
            if (busy) " · downloading…" else ""
        return row(icon, attr(if (here) R.attr.jc_copper_bright else R.attr.jc_copper_accent), f.displayName, sub) { open(x) }
    }

    private fun row(icon: Int, tint: Int, line1: String, line2: String, click: (() -> Unit)?): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(6), dp(12), dp(6))
            minimumHeight = dp(52)
            if (click != null) {
                isClickable = true
                background = TypedValue().let { tv ->
                    theme.resolveAttribute(android.R.attr.selectableItemBackground, tv, true)
                    ResourcesCompat.getDrawable(resources, tv.resourceId, theme)
                }
                setOnClickListener { click() }
            }
        }
        row.addView(ImageView(this).apply {
            setImageResource(icon)
            imageTintList = android.content.res.ColorStateList.valueOf(tint)
        }, LinearLayout.LayoutParams(dp(20), dp(20)).apply { marginEnd = dp(12) })
        val texts = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        texts.addView(text(line1, 14f, attr(R.attr.jc_copper_bright)).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.MIDDLE })
        texts.addView(text(line2, 12f, attr(R.attr.jc_copper_quiet)).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END })
        row.addView(texts, LinearLayout.LayoutParams(0, -2, 1f))
        return row
    }

    private fun open(x: File) {
        val f = x.f
        val path = deviceRuntimeService.getConversationPath(f)
        if (here(f)) {
            try {
                val uri = ContentUri.getUriForFile(this, path, f.displayName)
                val type = contentResolver.getType(uri) ?: "*/*"
                startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, type).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                return
            } catch (_: Exception) {
                // No app for it: show it in its conversation instead.
            }
            startActivity(Intent(Intent.ACTION_VIEW, ConversationPath.toUri(x.conv), this, HomeActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP))
            return
        }
        // Not here: download it (from any member's device that has it).
        val id = f.fileId ?: return
        downloading += id
        accountService.acceptFileTransfer(x.conv, id, f)
        draw()
    }

    private fun text(s: String, size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        typeface = if (bold) Typeface.create(mono, Typeface.BOLD) else mono
    }

    private fun group(label: String) = list.addView(text(label.uppercase(), 11f, attr(R.attr.jc_copper_quiet)).apply {
        letterSpacing = 0.06f
        setPadding(dp(12), dp(14), dp(12), dp(4))
    })

    private fun note(s: String) = list.addView(text(s, 12f, attr(R.attr.jc_copper_quiet)).apply { setPadding(dp(12), dp(2), dp(12), dp(6)) })

    override fun onDestroy() {
        disposables.clear()
        super.onDestroy()
    }
}
