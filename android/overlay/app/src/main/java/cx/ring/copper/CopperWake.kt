/*
 * copper: asks once to be left out of battery optimisation. copper has no push, so it
 * receives only while it runs; Doze blocks the network of apps that are not exempted,
 * and the phone stopped receiving overnight (android/tools/wake.py has the rest).
 */
package cx.ring.copper

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import android.util.Log

object CopperWake {
    private const val ASKED = "copper_battery_asked"

    @SuppressLint("BatteryLife")
    @JvmStatic
    fun ask(activity: Activity) {
        val pm = activity.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        if (pm.isIgnoringBatteryOptimizations(activity.packageName)) return
        val prefs = activity.getSharedPreferences("copper", Context.MODE_PRIVATE)
        if (prefs.getBoolean(ASKED, false)) return
        prefs.edit().putBoolean(ASKED, true).apply()
        try {
            activity.startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${activity.packageName}")))
        } catch (e: Exception) {
            Log.w("CopperWake", "no battery optimisation screen", e)
        }
    }
}
