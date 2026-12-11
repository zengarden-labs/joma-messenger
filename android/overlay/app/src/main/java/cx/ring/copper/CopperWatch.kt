/*
 * copper: keeps the connection alive without push and without the battery exemption.
 *
 * The phone stopped receiving after a night (2026-12-01, again 2026-12-03 with dev8) until
 * the app was stopped and started; opening it did not help. Jami only reconnects when
 * Android reports a network change, and its refresh job runs every 12 hours. Here:
 *
 * - opening the app, or turning the screen on, checks the accounts and, when the phone was
 *   asleep or away for a few minutes, asks the daemon to reconnect (connectivityChanged:
 *   new DHT and peer connections, as after a network change);
 * - every minute while the phone is awake, the accounts are checked: one that is off, or
 *   not registered for two minutes, is turned on and the daemon reconnects. The timer
 *   stops while the phone sleeps (it costs nothing then); a tick that comes after a long
 *   gap (the phone woke up) reconnects too;
 * - nothing runs while Android blocks the app's network (Doze): DaemonNetworkMonitor
 *   (android/tools/wake.py) brings the accounts back when it is unblocked.
 *
 * What it did goes to copper-watch.log in the app's files (Android/data/<app>/files), the
 * last 500 lines, to see the next time it goes wrong. android/tools/wake.py hooks it into
 * JamiApplication.
 */
package cx.ring.copper

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import net.jami.model.Account
import net.jami.model.AccountConfig.RegistrationState
import net.jami.services.AccountService
import net.jami.services.CallService
import net.jami.services.HardwareService
import net.jami.services.PreferencesService
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object CopperWatch {
    private const val TAG = "CopperWatch"
    private const val TICK = 60_000L
    /** Asleep or away this long: reconnect when it comes back. */
    private const val AWAY = 3 * 60_000L
    /** Not registered this long while the network is there: reconnect. */
    private const val STUCK = 2 * 60_000L
    /** Never reconnect more often than this. */
    private const val MIN_GAP = 30_000L
    private const val LOG_LINES = 500

    private val handler = Handler(Looper.getMainLooper())
    private var started = false
    private lateinit var app: Context
    private lateinit var accounts: AccountService
    private lateinit var calls: CallService
    private lateinit var hardware: HardwareService
    private lateinit var prefs: PreferencesService
    @Volatile private var list: List<Account> = emptyList()

    // Wall clock (elapsedRealtime counts sleep), so a gap shows the phone slept.
    private var lastTick = 0L
    private var lastReconnect = -AWAY
    private var lastAwake = 0L
    private val notRegisteredSince = HashMap<String, Long>()

    private val tick = object : Runnable {
        override fun run() {
            val now = SystemClock.elapsedRealtime()
            val slept = lastTick != 0L && now - lastTick > AWAY
            lastTick = now
            check(if (slept) "woke after ${(now - lastAwake) / 60_000} min" else null)
            lastAwake = now
            handler.removeCallbacks(this)
            handler.postDelayed(this, TICK)
        }
    }

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_ON) awake("screen on")
        }
    }

    @JvmStatic
    fun start(
        context: Context,
        accounts: AccountService,
        calls: CallService,
        hardware: HardwareService,
        prefs: PreferencesService,
    ) {
        if (started) return
        started = true
        app = context.applicationContext
        this.accounts = accounts
        this.calls = calls
        this.hardware = hardware
        this.prefs = prefs
        accounts.observableAccountList.subscribe({ list = it }, { Log.w(TAG, "accounts", it) })
        app.registerReceiver(screen, IntentFilter(Intent.ACTION_SCREEN_ON))
        log("started")
        lastAwake = SystemClock.elapsedRealtime()
        handler.postDelayed(tick, TICK)
    }

    /** The app came to the screen. */
    @JvmStatic
    fun foreground() {
        if (started) awake("opened")
    }

    /** The app left the screen. */
    @JvmStatic
    fun background() {
        if (started) lastAwake = SystemClock.elapsedRealtime()
    }

    private fun awake(why: String) {
        val now = SystemClock.elapsedRealtime()
        val away = now - lastAwake > AWAY || now - lastReconnect > AWAY
        lastAwake = now
        check(if (away) why else null, why)
        // Restart the minute from now.
        lastTick = now
        handler.removeCallbacks(tick)
        handler.postDelayed(tick, TICK)
    }

    /** Checks the accounts; [force] (a reason) reconnects even when they look fine. */
    private fun check(force: String?, note: String? = null) {
        try {
            if (!prefs.hasNetworkConnected()) {
                if (force != null || note != null) log("${force ?: note}: no network allowed (Doze or offline), waiting")
                return
            }
            val now = SystemClock.elapsedRealtime()
            val enabled = list.filter { it.isEnabled }
            var off = false
            val stuck = mutableListOf<String>()
            for (a in enabled) {
                if (!a.isActive) off = true
                val state = a.registrationState
                if (state == RegistrationState.REGISTERED) {
                    notRegisteredSince.remove(a.accountId)
                } else {
                    val since = notRegisteredSince.getOrPut(a.accountId) { now }
                    if (now - since > STUCK) stuck += "${a.accountId.take(6)} $state"
                }
            }
            val why = when {
                off -> "an account was off"
                stuck.isNotEmpty() -> "not registered: ${stuck.joinToString()}"
                else -> force
            }
            if (why == null) {
                if (note != null) log("$note: ${enabled.joinToString { "${it.accountId.take(6)} ${it.registrationState}" }}")
                return
            }
            if (calls.hasActiveCalls()) {
                log("$why: in a call, not reconnecting")
                return
            }
            if (now - lastReconnect < MIN_GAP) return
            lastReconnect = now
            log("$why: reconnecting")
            accounts.setAccountsActive(true)
            hardware.connectivityChanged(true)
            notRegisteredSince.clear()
        } catch (e: Exception) {
            Log.w(TAG, "check failed", e)
        }
    }

    private fun log(line: String) {
        Log.i(TAG, line)
        try {
            val dir = app.getExternalFilesDir(null) ?: app.filesDir
            val f = File(dir, "copper-watch.log")
            val stamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.ROOT).format(Date())
            val lines = (if (f.exists()) f.readLines() else emptyList()) + "$stamp $line"
            f.writeText(lines.takeLast(LOG_LINES).joinToString("\n", postfix = "\n"))
        } catch (e: Exception) {
            Log.w(TAG, "log", e)
        }
    }
}
