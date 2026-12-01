/*
 * joma: the files view on the phone (discussion 2026-12-01-android-look, question 1):
 * every file sent in the open account's conversations, newest first, like the desktop's
 * "received" folder. Folder sync on the phone comes later; the screen says so.
 * A file that is here opens with the phone's apps; one not downloaded yet opens its
 * conversation, where it can be fetched.
 */
package cx.ring.joma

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
import net.jami.services.AccountService
import net.jami.services.DeviceRuntimeService
import java.util.concurrent.TimeUnit
import javax.inject.Inject

@AndroidEntryPoint
class JomaFilesActivity : AppCompatActivity() {
    @Inject lateinit var accountService: AccountService
    @Inject lateinit var deviceRuntimeService: DeviceRuntimeService

    private val disposables = CompositeDisposable()
    private lateinit var list: LinearLayout
    private val found = mutableListOf<Triple<Conversation, String, DataTransfer>>()

    private fun attr(id: Int): Int = TypedValue().also { theme.resolveAttribute(id, it, true) }.data
    private fun dp(n: Int) = (n * resources.displayMetrics.density).toInt()
    private val mono by lazy { ResourcesCompat.getFont(this, R.font.joma_mono) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(attr(R.attr.jc_joma_panel))
        }
        // Header: back, "Files".
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(12), 0)
            minimumHeight = dp(52)
        }
        header.addView(ImageView(this).apply {
            setImageResource(R.drawable.joma_ic_back)
            imageTintList = android.content.res.ColorStateList.valueOf(attr(R.attr.jc_joma_bright))
            setPadding(dp(12), dp(12), dp(12), dp(12))
            contentDescription = "back"
            setOnClickListener { finish() }
        }, LinearLayout.LayoutParams(dp(48), dp(48)))
        header.addView(text("Files", 16f, attr(R.attr.jc_joma_bright), bold = true))
        root.addView(header)
        root.addView(View(this).apply { setBackgroundColor(attr(R.attr.jc_joma_hair)) }, LinearLayout.LayoutParams(-1, dp(1)))
        list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(ScrollView(this).apply { addView(list) }, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.updatePadding(top = bars.top, bottom = bars.bottom)
            insets
        }
        group("your devices")
        note("Folders synced with your devices and contacts show here once Joma syncs on the phone. Until then they are on your computer.")
        group("received")
        note("looking through your conversations…")
        load()
    }

    private fun load() {
        val account = accountService.currentAccount ?: return
        val convs = account.getConversations().filter { it.isSwarm }
        if (convs.isEmpty()) return show()
        disposables.add(Observable.fromIterable(convs)
            .flatMap { c ->
                (c.contact?.profile ?: c.profile).take(1).map { it.displayName.orEmpty() }
                    .timeout(3, TimeUnit.SECONDS, Observable.just(""))
                    .flatMap { name ->
                        accountService.searchConversation(account.accountId, c.uri, type = "application/data-transfer+json")
                            .map { r -> r.results.filterIsInstance<DataTransfer>().map { Triple(c, name, it) } }
                            .timeout(8, TimeUnit.SECONDS, Observable.empty())
                    }
            }
            .observeOn(DeviceUtils.uiScheduler)
            .subscribe({ found += it }, { show() }, { show() }))
    }

    private fun show() {
        // Drop the "looking" note and anything shown before.
        while (list.childCount > 3) list.removeViewAt(3)
        val files = found.distinctBy { it.third.fileId ?: it.third.messageId }.sortedByDescending { it.third.timestamp }
        if (files.isEmpty()) {
            note("no files in your conversations yet")
            return
        }
        for ((conv, name, f) in files) list.addView(row(conv, name, f))
    }

    private fun row(conv: Conversation, name: String, f: DataTransfer): View {
        val icon = when {
            f.isPicture -> R.drawable.joma_ic_image
            f.isAudio -> R.drawable.joma_ic_mic
            f.isVideo -> R.drawable.joma_ic_video
            else -> R.drawable.joma_ic_file
        }
        val here = f.isComplete
        val who = name.ifEmpty { conv.uri.rawRingId.take(8) }
        val line2 = listOf(
            Formatter.formatShortFileSize(this, f.totalSize),
            (if (f.isOutgoing) "to " else "from ") + who,
            JomaBar.listTime(f.timestamp),
        ).joinToString(" · ") + if (here) "" else " · not downloaded"
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(6), dp(12), dp(6))
            minimumHeight = dp(52)
            isClickable = true
            background = TypedValue().let { tv ->
                theme.resolveAttribute(android.R.attr.selectableItemBackground, tv, true)
                ResourcesCompat.getDrawable(resources, tv.resourceId, theme)
            }
            setOnClickListener { open(conv, f) }
        }
        row.addView(ImageView(this).apply {
            setImageResource(icon)
            imageTintList = android.content.res.ColorStateList.valueOf(attr(if (here) R.attr.jc_joma_bright else R.attr.jc_joma_quiet))
        }, LinearLayout.LayoutParams(dp(20), dp(20)).apply { marginEnd = dp(12) })
        val texts = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        texts.addView(text(f.displayName, 14f, attr(R.attr.jc_joma_bright)).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.MIDDLE })
        texts.addView(text(line2, 12f, attr(R.attr.jc_joma_quiet)).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END })
        row.addView(texts, LinearLayout.LayoutParams(0, -2, 1f))
        return row
    }

    private fun open(conv: Conversation, f: DataTransfer) {
        val path = deviceRuntimeService.getConversationPath(f)
        if (f.isComplete && path.exists()) {
            try {
                val uri = ContentUri.getUriForFile(this, path, f.displayName)
                val type = contentResolver.getType(uri) ?: "*/*"
                startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, type).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                return
            } catch (_: Exception) {
                // No app for it: show it in its conversation instead.
            }
        }
        startActivity(Intent(Intent.ACTION_VIEW, ConversationPath.toUri(conv), this, HomeActivity::class.java)
            .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP))
    }

    private fun text(s: String, size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        typeface = if (bold) Typeface.create(mono, Typeface.BOLD) else mono
    }

    private fun group(label: String) = list.addView(text(label.uppercase(), 11f, attr(R.attr.jc_joma_quiet)).apply {
        letterSpacing = 0.06f
        setPadding(dp(12), dp(14), dp(12), dp(4))
    })

    private fun note(s: String) = list.addView(text(s, 12f, attr(R.attr.jc_joma_quiet)).apply { setPadding(dp(12), dp(2), dp(12), dp(6)) })

    override fun onDestroy() {
        disposables.clear()
        super.onDestroy()
    }
}
