package io.github.zengardenlabs.copper

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Keeps Copper's process, and libjami in it, alive while no screen is open: a foreground
 * service with a quiet notification of its own (hide it in Android's settings for the
 * "Running" channel). Started by the Dart side once an account is here, and at boot.
 */
class CopperService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "Running", NotificationManager.IMPORTANCE_MIN).apply {
                description = "Copper staying connected to receive your messages"
                setShowBadge(false)
            })
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val n = NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notify)
            .setContentTitle("Copper is connected")
            .setContentText("Receiving your messages")
            .setContentIntent(open)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(ID, n)
        }
        return START_STICKY
    }

    companion object {
        const val CHANNEL = "running"
        const val ID = 1
        private const val ON = "service"

        /** Start it, and remember to start it at boot. */
        fun start(context: Context) {
            prefs(context).edit().putBoolean(ON, true).apply()
            try {
                context.startForegroundService(Intent(context, CopperService::class.java))
            } catch (e: Exception) {
                // Android refuses a start from the background (since 12); the next screen
                // or the next boot starts it.
                Log.w("Copper", "service not started", e)
            }
        }

        fun wanted(context: Context) = prefs(context).getBoolean(ON, false)

        fun prefs(context: Context) = context.getSharedPreferences("copper", Context.MODE_PRIVATE)
    }
}

/** Starts Copper at boot when it has an account (the service's start brings the engine). */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (CopperService.wanted(context)) CopperService.start(context)
    }
}
