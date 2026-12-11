/*
 * copper: what was added to a conversation's folders, as the desktop shows it (discussion
 * 2026-12-01-files-view, question 5). The desktop sends a text message starting with
 * "📁 added " ("📁 added folder Trip plans", "📁 added Trip plans/plan.pdf", or
 * "📁 added 3 files to Trip plans" and one path per line); here it is a coloured line in
 * the middle, in the row Jami uses for "Bob joined", and several files open into the list
 * with a tap. android/tools/look.py calls these from Jami's ConversationAdapter.
 */
package cx.ring.copper

import android.util.TypedValue
import android.view.View
import android.widget.TextView
import cx.ring.R
import cx.ring.utils.DeviceUtils
import io.reactivex.rxjava3.disposables.CompositeDisposable
import net.jami.model.interaction.Interaction
import net.jami.model.interaction.TextMessage

object CopperNotices {
    const val MARK = "📁 added "
    private val open = mutableSetOf<String>()

    @JvmStatic
    fun isNotice(i: Interaction): Boolean = i is TextMessage && i.body?.startsWith(MARK) == true

    /** Fills a notice's row (Jami's contact-event row); false for any other message. */
    @JvmStatic
    fun bind(row: View, i: Interaction, disposables: CompositeDisposable): Boolean {
        val date = row.findViewById<TextView>(R.id.contact_event_details_txt)
        val line = row.findViewById<TextView>(R.id.contact_event_txt)
        if (!isNotice(i)) {
            // An event row that showed a notice before: as Jami had it.
            val was = line?.getTag(R.id.copper_notice) as? Int
            if (line != null && was != null) {
                line.setTag(R.id.copper_notice, null)
                line.setTextColor(was)
                line.isSingleLine = true
                line.maxLines = 1
                date?.visibility = View.VISIBLE
                row.setOnClickListener(null)
                row.isClickable = false
            }
            return false
        }
        line ?: return true
        if (line.getTag(R.id.copper_notice) == null) line.setTag(R.id.copper_notice, line.currentTextColor)
        date?.visibility = View.GONE
        val lines = i.body!!.trim().lines()
        val head = lines.first().removePrefix("📁").trim()
        val paths = lines.drop(1).map { it.trim() }.filter { it.isNotEmpty() }
        val key = i.messageId ?: i.id.toString()
        val time = java.text.SimpleDateFormat("HH:mm", java.util.Locale.ENGLISH).format(java.util.Date(i.timestamp))
        val accent = TypedValue().also { row.context.theme.resolveAttribute(R.attr.jc_copper_accent, it, true) }.data
        line.setTextColor(accent)
        line.isSingleLine = false
        line.maxLines = 40
        line.gravity = android.view.Gravity.CENTER_HORIZONTAL
        fun draw(who: String) {
            val many = paths.isNotEmpty()
            val shown = many && key in open
            val first = "📁 $who $head" + (if (many) (if (shown) " ▾" else " ▸") else "") + " · $time"
            line.text = if (shown) first + "\n" + paths.joinToString("\n") else first
        }
        var who = if (i.isIncoming) "…" else "you"
        draw(who)
        if (i.isIncoming) {
            i.contact?.profile?.firstElement()?.let { p ->
                disposables.add(p.observeOn(DeviceUtils.uiScheduler).subscribe({
                    who = it.displayName?.takeIf { n -> n.isNotBlank() } ?: i.contact!!.uri.rawRingId.take(8)
                    draw(who)
                }, {}))
            }
        }
        row.isClickable = paths.isNotEmpty()
        row.setOnClickListener(if (paths.isEmpty()) null else View.OnClickListener {
            if (!open.remove(key)) open.add(key)
            draw(who)
        })
        return true
    }

    /** The list's last line for a notice. */
    @JvmStatic
    fun summary(i: Interaction): String? = if (isNotice(i)) i.body!!.trim().lines().first() else null
}
