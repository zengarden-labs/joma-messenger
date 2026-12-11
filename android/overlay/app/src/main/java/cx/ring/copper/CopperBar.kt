/*
 * copper: the desktop's rail as a bar at the bottom of the home screen, like the desktop's
 * compact panel (0.5.3.dev14): one icon per section in the theme's bright colour, the
 * open one in the accent on the raised fill. android/tools/look.py adds the bar to
 * frag_home.xml and calls install() from HomeFragment.
 */
package cx.ring.copper

import android.content.res.ColorStateList
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import androidx.appcompat.widget.Toolbar
import androidx.core.view.updateLayoutParams
import androidx.core.view.updatePadding
import cx.ring.R

object CopperBar {
    /** A section: its icon, its name (the long-press hint), and whether it stays chosen. */
    class Item(val icon: Int, val name: String, val keeps: Boolean, val open: () -> Unit)

    private fun attr(v: View, id: Int): Int {
        val t = TypedValue()
        v.context.theme.resolveAttribute(id, t, true)
        return t.data
    }

    private fun dp(v: View, n: Int) = (n * v.resources.displayMetrics.density).toInt()

    private var avatar: ImageView? = null

    /** Your picture at the end of the bar (it opens the account picker). */
    fun setAvatar(d: android.graphics.drawable.Drawable) {
        avatar?.setImageDrawable(d)
    }

    /** Fills [bar] with [items] and your picture; [list] keeps clear of the bar; [chosen]
     *  starts selected. */
    fun install(bar: LinearLayout, list: View, items: List<Item>, chosen: Int = 0, onAvatar: () -> Unit = {}) {
        bar.removeAllViews()
        bar.orientation = LinearLayout.HORIZONTAL
        bar.gravity = Gravity.CENTER_VERTICAL
        bar.setBackgroundColor(attr(bar, R.attr.jc_copper_bar))
        val bright = attr(bar, R.attr.jc_copper_bright)
        val accent = attr(bar, R.attr.jc_copper_accent)
        val raised = attr(bar, R.attr.jc_copper_raised)
        val cells = mutableListOf<ImageView>()
        fun select(i: Int) = cells.forEachIndexed { n, c ->
            val on = n == i
            c.imageTintList = ColorStateList.valueOf(if (on) accent else bright)
            c.setBackgroundColor(if (on) raised else 0)
        }
        items.forEachIndexed { i, item ->
            val cell = ImageView(bar.context).apply {
                setImageResource(item.icon)
                contentDescription = item.name
                tooltipText = item.name
                scaleType = ImageView.ScaleType.CENTER_INSIDE
                val pad = dp(bar, 13)
                setPadding(pad, pad, pad, pad)
                isClickable = true
                setOnClickListener {
                    if (item.keeps) select(i)
                    item.open()
                }
            }
            bar.addView(cell, LinearLayout.LayoutParams(0, dp(bar, 52), 1f))
            cells += cell
        }
        avatar = ImageView(bar.context).apply {
            contentDescription = "accounts"
            tooltipText = "accounts"
            scaleType = ImageView.ScaleType.FIT_CENTER
            val pad = dp(bar, 12)
            setPadding(pad, pad, pad, pad)
            isClickable = true
            setOnClickListener { onAvatar() }
        }
        bar.addView(avatar, LinearLayout.LayoutParams(dp(bar, 56), dp(bar, 52)))
        select(chosen)
        list.updateLayoutParams<ViewGroup.MarginLayoutParams> { bottomMargin = dp(bar, 52) }
        // The home screen keeps clear of the gesture bar with its own padding: the bar
        // reaches down over it, so the strip under the icons has the bar's fill.
        (bar.parent as? ViewGroup)?.let { parent ->
            parent.clipToPadding = false
            parent.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
                val under = parent.paddingBottom
                if (bar.paddingBottom != under) {
                    bar.updatePadding(bottom = under)
                    bar.translationY = under.toFloat()
                    list.updateLayoutParams<ViewGroup.MarginLayoutParams> { bottomMargin = dp(bar, 52) }
                }
            }
        }
    }

    /** A conversation's time in the list, as on the desktop: "14:32" today, "Sat 28"
     *  this week, "12 Oct" this year, else "12 Oct 2025". */
    @JvmStatic
    fun listTime(ts: Long): String {
        if (ts == 0L) return ""
        val then = java.util.Calendar.getInstance().apply { timeInMillis = ts }
        val now = java.util.Calendar.getInstance()
        val days = ((startOfDay(now) - startOfDay(then)) / 86_400_000L).toInt()
        val pattern = when {
            days <= 0 -> "HH:mm"
            days < 7 -> "EEE d"
            then.get(java.util.Calendar.YEAR) == now.get(java.util.Calendar.YEAR) -> "d MMM"
            else -> "d MMM yyyy"
        }
        return java.text.SimpleDateFormat(pattern, java.util.Locale.ENGLISH).format(then.time)
    }

    private fun startOfDay(c: java.util.Calendar): Long = (c.clone() as java.util.Calendar).apply {
        set(java.util.Calendar.HOUR_OF_DAY, 0); set(java.util.Calendar.MINUTE, 0)
        set(java.util.Calendar.SECOND, 0); set(java.util.Calendar.MILLISECOND, 0)
    }.timeInMillis

    /** Opens what the search bar's leading button (the account avatar) opens. */
    fun clickNavigation(toolbar: Toolbar) {
        for (i in 0 until toolbar.childCount) {
            val c = toolbar.getChildAt(i)
            if (c is ImageButton && c.drawable === toolbar.navigationIcon) {
                c.performClick()
                return
            }
        }
    }
}
