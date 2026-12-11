package io.github.zengardenlabs.copper

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.app.RemoteInput
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Notifications for the Dart side (lib/notify.dart), on the channel `copper/notify`.
 *
 * Dart to here: `start` (the service), `ask` (permission, then battery), `show` (one
 * conversation's unread messages, Android's messaging style, with Reply), `request`
 * (someone asking to talk), `cancel`, `ready` (returns the conversation a tap opened
 * before Dart listened).
 * Here to Dart: `open` (a notification was tapped), `reply` (text typed in one).
 */
@SuppressLint("StaticFieldLeak")
object Notify {
    const val ASK_NOTIFY = 7
    private const val MESSAGES = "messages"
    private const val REQUESTS = "requests"
    private const val CHAT = "chat"
    private const val REPLY = "reply"
    private const val ASKED_BATTERY = "battery_asked"

    private lateinit var app: Context
    private var channel: MethodChannel? = null
    var activity: Activity? = null
    private var ready = false
    private var pending: String? = null
    private var asked = false
    private val main = Handler(Looper.getMainLooper())

    fun attach(context: Context, engine: FlutterEngine) {
        app = context.applicationContext
        channels()
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "copper/notify").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "start" -> { CopperService.start(app); result.success(null) }
                        "ask" -> { ask(); result.success(null) }
                        "show" -> {
                            show(call.argument<String>("chat")!!, call.argument<String>("title")!!,
                                call.argument<Boolean>("group") ?: false, call.argument<String>("me")!!,
                                call.argument<List<Map<String, Any>>>("lines")!!)
                            result.success(null)
                        }
                        "request" -> {
                            request(call.argument<String>("id")!!, call.argument<String>("title")!!, call.argument<String>("text")!!)
                            result.success(null)
                        }
                        "cancel" -> {
                            NotificationManagerCompat.from(app).cancel(call.argument<String>("tag")!!, 0)
                            result.success(null)
                        }
                        "ready" -> { ready = true; result.success(pending); pending = null }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("notify", e.message, null)
                }
            }
        }
    }

    private fun channels() {
        val nm = app.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(MESSAGES, "Messages", NotificationManager.IMPORTANCE_HIGH))
        nm.createNotificationChannel(NotificationChannel(REQUESTS, "Requests", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Someone adding you, an invitation to a group"
        })
    }

    /** Ask to post notifications (Android 13+), then to be left out of battery saving. */
    fun ask() {
        val a = activity ?: return
        // Dart and the activity both ask on the first start: once per run.
        if (asked) return
        asked = true
        if (Build.VERSION.SDK_INT >= 33 &&
            a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            a.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK_NOTIFY)
        } else {
            askBattery(a)
        }
    }

    /** Once: Doze cuts the network of apps not left out of it, and Copper has no push. */
    @SuppressLint("BatteryLife")
    fun askBattery(a: Activity) {
        val pm = a.getSystemService(PowerManager::class.java) ?: return
        if (pm.isIgnoringBatteryOptimizations(a.packageName)) return
        val prefs = CopperService.prefs(a)
        if (prefs.getBoolean(ASKED_BATTERY, false)) return
        prefs.edit().putBoolean(ASKED_BATTERY, true).apply()
        try {
            a.startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${a.packageName}")))
        } catch (e: Exception) {
            Log.w("Copper", "no battery optimisation screen", e)
        }
    }

    private fun tap(chat: String): PendingIntent {
        val i = Intent(app, MainActivity::class.java)
            .putExtra(CHAT, chat)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(app, chat.hashCode(), i,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    @SuppressLint("MissingPermission")
    private fun show(chat: String, title: String, group: Boolean, me: String, lines: List<Map<String, Any>>) {
        val nm = NotificationManagerCompat.from(app)
        if (!nm.areNotificationsEnabled()) return
        val style = NotificationCompat.MessagingStyle(Person.Builder().setName(me).build())
            .setConversationTitle(if (group) title else null)
            .setGroupConversation(group)
        for (l in lines) {
            val who = l["who"] as String
            val person = if (l["mine"] == true) null else Person.Builder().setName(who).setKey(who).build()
            style.addMessage(l["text"] as String, (l["time"] as Number).toLong(), person)
        }
        val input = RemoteInput.Builder(REPLY).setLabel("Reply").build()
        val replyIntent = Intent(app, ReplyReceiver::class.java).putExtra(CHAT, chat)
        val reply = NotificationCompat.Action.Builder(R.drawable.ic_notify, "Reply",
            PendingIntent.getBroadcast(app, chat.hashCode(), replyIntent,
                PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            .addRemoteInput(input)
            .setSemanticAction(NotificationCompat.Action.SEMANTIC_ACTION_REPLY)
            .setAllowGeneratedReplies(true)
            .build()
        val last = lines.lastOrNull()
        val n = NotificationCompat.Builder(app, MESSAGES)
            .setSmallIcon(R.drawable.ic_notify)
            .setStyle(style)
            .setContentTitle(title)
            .setContentText(last?.get("text") as String?)
            .setContentIntent(tap(chat))
            .addAction(reply)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setAutoCancel(true)
            // A reply re-posts it with your line: no second sound.
            .setOnlyAlertOnce(last?.get("mine") == true)
            .build()
        nm.notify(chat, 0, n)
    }

    @SuppressLint("MissingPermission")
    private fun request(id: String, title: String, text: String) {
        val nm = NotificationManagerCompat.from(app)
        if (!nm.areNotificationsEnabled()) return
        val n = NotificationCompat.Builder(app, REQUESTS)
            .setSmallIcon(R.drawable.ic_notify)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(tap(""))
            .setAutoCancel(true)
            .build()
        nm.notify(id, 0, n)
    }

    /** A notification opened the app: tell Dart which conversation, now or when it listens. */
    fun opened(intent: Intent?) {
        val chat = intent?.getStringExtra(CHAT) ?: return
        intent.removeExtra(CHAT)
        if (ready) channel?.invokeMethod("open", chat) else pending = chat
    }

    fun replied(chat: String, text: String) {
        main.post { channel?.invokeMethod("reply", mapOf("chat" to chat, "text" to text)) }
    }
}

/** Text typed under a notification: Dart sends it and posts the notification again. */
class ReplyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val chat = intent.getStringExtra("chat") ?: return
        val text = RemoteInput.getResultsFromIntent(intent)?.getCharSequence("reply")?.toString() ?: return
        if (text.isNotBlank()) Notify.replied(chat, text)
    }
}
