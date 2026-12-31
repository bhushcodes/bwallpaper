package com.focuswall.bwallpaper.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.BatteryManager
import android.os.PowerManager
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import com.focuswall.bwallpaper.MainActivity
import com.focuswall.bwallpaper.R
import com.focuswall.bwallpaper.usage.AppUsageRepository
import org.json.JSONArray

object AllHomeWidgetsUpdater {
    fun updateAll(context: Context) {
        TodoHomeWidgetProvider.updateAll(context)
        IntentionHomeWidgetProvider.updateAll(context)
        ScratchpadHomeWidgetProvider.updateAll(context)
        CountdownHomeWidgetProvider.updateAll(context)
        PomodoroHomeWidgetProvider.updateAll(context)
        AppUsageHomeWidgetProvider.updateAll(context)
        BatteryHomeWidgetProvider.updateAll(context)
    }
}

private fun launchAppIntent(context: Context, requestCode: Int): PendingIntent =
    PendingIntent.getActivity(
        context,
        requestCode,
        Intent(context, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

private fun broadcastActionIntent(
    context: Context,
    cls: Class<out AppWidgetProvider>,
    action: String,
    requestCode: Int
): PendingIntent =
    PendingIntent.getBroadcast(
        context,
        requestCode,
        Intent(context, cls).apply { this.action = action },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

// 1. Digital Clock Widget
class ClockHomeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_clock_home).apply {
                setOnClickPendingIntent(R.id.w_clock_root, launchAppIntent(context, 100))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

// 2. Interactive Pomodoro Widget (live Chronometer countdown + Start/Pause/Reset/Mode + Sound)
class PomodoroHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
        when (intent.action) {
            ACTION_TOGGLE -> {
                val running = prefs.getBoolean("hw_pomo_running", false)
                val phaseMins = prefs.getInt("hw_pomo_mins", 25)
                val remMs = prefs.getLong("hw_pomo_rem_ms", phaseMins * 60_000L)
                if (running) {
                    val endElapsed = prefs.getLong("hw_pomo_end_elapsed", SystemClock.elapsedRealtime())
                    val left = (endElapsed - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
                    prefs.edit().putBoolean("hw_pomo_running", false).putLong("hw_pomo_rem_ms", left).apply()
                    playBeep(prefs)
                } else {
                    val startFrom = if (remMs <= 0L) phaseMins * 60_000L else remMs
                    val endElapsed = SystemClock.elapsedRealtime() + startFrom
                    prefs.edit().putBoolean("hw_pomo_running", true).putLong("hw_pomo_end_elapsed", endElapsed).apply()
                    playBeep(prefs)
                }
                updateAll(context)
            }
            ACTION_RESET -> {
                val phaseMins = prefs.getInt("hw_pomo_mins", 25)
                prefs.edit()
                    .putBoolean("hw_pomo_running", false)
                    .putLong("hw_pomo_rem_ms", phaseMins * 60_000L)
                    .apply()
                updateAll(context)
            }
            ACTION_PHASE -> {
                val cur = prefs.getInt("hw_pomo_mins", 25)
                val next = when (cur) {
                    25 -> 5
                    5 -> 15
                    else -> 25
                }
                prefs.edit()
                    .putBoolean("hw_pomo_running", false)
                    .putInt("hw_pomo_mins", next)
                    .putLong("hw_pomo_rem_ms", next * 60_000L)
                    .apply()
                updateAll(context)
            }
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    private fun playBeep(prefs: android.content.SharedPreferences) {
        if (!prefs.getBoolean("pomo_sound", true)) return
        runCatching { ToneGenerator(AudioManager.STREAM_NOTIFICATION, 60).startTone(ToneGenerator.TONE_PROP_BEEP, 120) }
    }

    companion object {
        private const val ACTION_TOGGLE = "com.focuswall.bwallpaper.POMO_TOGGLE"
        private const val ACTION_RESET = "com.focuswall.bwallpaper.POMO_RESET"
        private const val ACTION_PHASE = "com.focuswall.bwallpaper.POMO_PHASE"

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, PomodoroHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return

            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            var running = prefs.getBoolean("hw_pomo_running", false)
            val phaseMins = prefs.getInt("hw_pomo_mins", 25)
            val phaseName = when (phaseMins) {
                5 -> "SHORT BREAK · 5M"
                15 -> "LONG BREAK · 15M"
                else -> "FOCUS · 25M"
            }

            if (running) {
                val endElapsed = prefs.getLong("hw_pomo_end_elapsed", SystemClock.elapsedRealtime() + phaseMins * 60_000L)
                if (endElapsed <= SystemClock.elapsedRealtime()) {
                    running = false
                    prefs.edit().putBoolean("hw_pomo_running", false).putLong("hw_pomo_rem_ms", 0L).apply()
                }
            }

            val baseElapsed = if (running) {
                prefs.getLong("hw_pomo_end_elapsed", SystemClock.elapsedRealtime() + phaseMins * 60_000L)
            } else {
                val remMs = prefs.getLong("hw_pomo_rem_ms", phaseMins * 60_000L)
                SystemClock.elapsedRealtime() + remMs
            }

            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_pomodoro_home).apply {
                    setTextViewText(R.id.pomo_widget_phase, phaseName)
                    setChronometerCountDown(R.id.pomo_widget_chrono, true)
                    setChronometer(R.id.pomo_widget_chrono, baseElapsed, null, running)
                    setTextViewText(R.id.pomo_btn_toggle, if (running) "Pause" else "Start")
                    setOnClickPendingIntent(R.id.pomo_widget_root, launchAppIntent(context, 200))
                    setOnClickPendingIntent(R.id.pomo_btn_toggle, broadcastActionIntent(context, PomodoroHomeWidgetProvider::class.java, ACTION_TOGGLE, 201))
                    setOnClickPendingIntent(R.id.pomo_btn_reset, broadcastActionIntent(context, PomodoroHomeWidgetProvider::class.java, ACTION_RESET, 202))
                    setOnClickPendingIntent(R.id.pomo_btn_phase, broadcastActionIntent(context, PomodoroHomeWidgetProvider::class.java, ACTION_PHASE, 203))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 3. Interactive To-Do Widget (tap task directly on Home Screen to mark done)
class TodoHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val idx = when (intent.action) {
            ACTION_TOGGLE_0 -> 0
            ACTION_TOGGLE_1 -> 1
            ACTION_TOGGLE_2 -> 2
            else -> -1
        }
        if (idx >= 0) {
            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            val raw = prefs.getString("todos_json", null)
            if (raw != null) {
                runCatching {
                    val arr = JSONArray(raw)
                    var pendingSeen = 0
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        if (!obj.getBoolean("done")) {
                            if (pendingSeen == idx) {
                                obj.put("done", true)
                                break
                            }
                            pendingSeen++
                        }
                    }
                    prefs.edit().putString("todos_json", arr.toString()).apply()
                }
            }
            updateAll(context)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    companion object {
        private const val ACTION_TOGGLE_0 = "com.focuswall.bwallpaper.TODO_0"
        private const val ACTION_TOGGLE_1 = "com.focuswall.bwallpaper.TODO_1"
        private const val ACTION_TOGGLE_2 = "com.focuswall.bwallpaper.TODO_2"

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, TodoHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return

            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            val pendingTitles = mutableListOf<String>()
            val raw = prefs.getString("todos_json", null)
            if (raw != null) {
                runCatching {
                    val arr = JSONArray(raw)
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        if (!obj.getBoolean("done")) pendingTitles.add(obj.getString("title"))
                    }
                }
            }

            val rowIds = intArrayOf(R.id.w_todo_item_0, R.id.w_todo_item_1, R.id.w_todo_item_2)
            val actions = arrayOf(ACTION_TOGGLE_0, ACTION_TOGGLE_1, ACTION_TOGGLE_2)

            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_todo_home).apply {
                    setTextViewText(R.id.w_todo_header, "TO-DO · ${pendingTitles.size} PENDING")
                    setOnClickPendingIntent(R.id.w_todo_root, launchAppIntent(context, 300))

                    if (pendingTitles.isEmpty()) {
                        setTextViewText(R.id.w_todo_item_0, "✓ All caught up (tap to add)")
                        setViewVisibility(R.id.w_todo_item_0, View.VISIBLE)
                        setOnClickPendingIntent(R.id.w_todo_item_0, launchAppIntent(context, 301))
                        setViewVisibility(R.id.w_todo_item_1, View.GONE)
                        setViewVisibility(R.id.w_todo_item_2, View.GONE)
                    } else {
                        for (i in 0 until 3) {
                            if (i < pendingTitles.size) {
                                setViewVisibility(rowIds[i], View.VISIBLE)
                                setTextViewText(rowIds[i], "☐ ${pendingTitles[i]}")
                                setOnClickPendingIntent(rowIds[i], broadcastActionIntent(context, TodoHomeWidgetProvider::class.java, actions[i], 310 + i))
                            } else {
                                setViewVisibility(rowIds[i], View.GONE)
                            }
                        }
                    }
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 4. App Usage Widget (interactive refresh)
class AppUsageHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) updateAll(context)
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    companion object {
        private const val ACTION_REFRESH = "com.focuswall.bwallpaper.USAGE_REFRESH"

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, AppUsageHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return

            val body = if (!AppUsageRepository.hasUsagePermission(context)) {
                "Tap to grant Usage Access"
            } else {
                val top = AppUsageRepository.queryTodayUsage(context).take(3)
                if (top.isEmpty()) "No app usage today"
                else top.joinToString("\n") { "${it.appName} — ${it.totalMinutes}m" }
            }

            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_usage_home).apply {
                    setTextViewText(R.id.w_usage_body, body)
                    setOnClickPendingIntent(R.id.w_usage_root, launchAppIntent(context, 400))
                    setOnClickPendingIntent(R.id.w_usage_refresh, broadcastActionIntent(context, AppUsageHomeWidgetProvider::class.java, ACTION_REFRESH, 401))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 5. Focus Intention Widget
class IntentionHomeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, IntentionHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            val text = prefs.getString("intention", "Deep focus on one priority") ?: "Deep focus on one priority"
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_intention_home).apply {
                    setTextViewText(R.id.w_intention_text, text.ifBlank { "Tap to set intention" })
                    setOnClickPendingIntent(R.id.w_intention_root, launchAppIntent(context, 500))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 6. Quick Scratchpad Widget (interactive Clear button)
class ScratchpadHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_CLEAR) {
            context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
                .edit().putString("scratchpad", "").apply()
            updateAll(context)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    companion object {
        private const val ACTION_CLEAR = "com.focuswall.bwallpaper.SCRATCH_CLEAR"

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ScratchpadHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val note = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
                .getString("scratchpad", "") ?: ""
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_scratchpad_home).apply {
                    setTextViewText(R.id.w_scratch_text, note.ifBlank { "Tap to add a quick note..." })
                    setOnClickPendingIntent(R.id.w_scratch_root, launchAppIntent(context, 600))
                    setOnClickPendingIntent(R.id.w_scratch_clear, broadcastActionIntent(context, ScratchpadHomeWidgetProvider::class.java, ACTION_CLEAR, 601))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 7. Deadline Countdown Widget (dynamic target date + interactive -1d / +1d)
class CountdownHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
        val currentTarget = ensureTargetMs(prefs)
        when (intent.action) {
            ACTION_DEC -> {
                val nextTarget = (currentTarget - DAY_MS).coerceAtLeast(System.currentTimeMillis())
                val days = remainingDays(nextTarget)
                prefs.edit()
                    .putLong("countdown_target_ms", nextTarget)
                    .putInt("countdown_days", days)
                    .apply()
                updateAll(context)
            }
            ACTION_INC -> {
                val maxTarget = System.currentTimeMillis() + 365L * DAY_MS
                val nextTarget = (currentTarget + DAY_MS).coerceAtMost(maxTarget)
                val days = remainingDays(nextTarget)
                prefs.edit()
                    .putLong("countdown_target_ms", nextTarget)
                    .putInt("countdown_days", days)
                    .apply()
                updateAll(context)
            }
        }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        WidgetSyncJobService.schedule(context)
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        WidgetSyncJobService.schedule(context)
        updateAll(context)
    }

    companion object {
        private const val ACTION_DEC = "com.focuswall.bwallpaper.COUNT_DEC"
        private const val ACTION_INC = "com.focuswall.bwallpaper.COUNT_INC"
        private const val DAY_MS = 86_400_000L

        fun ensureTargetMs(prefs: android.content.SharedPreferences): Long {
            val existing = prefs.getLong("countdown_target_ms", -1L)
            if (existing > 0L) return existing
            val days = prefs.getInt("countdown_days", 7).coerceAtLeast(0)
            val target = System.currentTimeMillis() + days * DAY_MS
            prefs.edit().putLong("countdown_target_ms", target).apply()
            return target
        }

        fun remainingDays(targetMs: Long): Int {
            val diff = targetMs - System.currentTimeMillis()
            if (diff <= 0L) return 0
            return ((diff + DAY_MS - 1L) / DAY_MS).toInt()
        }

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, CountdownHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            val title = (prefs.getString("countdown_title", "Milestone") ?: "Milestone").uppercase()
            val targetMs = ensureTargetMs(prefs)
            val days = remainingDays(targetMs)
            val display = if (days <= 0) "Reached" else "${days}d"
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_countdown_home).apply {
                    setTextViewText(R.id.w_countdown_title, title)
                    setTextViewText(R.id.w_countdown_days, display)
                    setOnClickPendingIntent(R.id.w_countdown_root, launchAppIntent(context, 700))
                    setOnClickPendingIntent(R.id.w_countdown_dec, broadcastActionIntent(context, CountdownHomeWidgetProvider::class.java, ACTION_DEC, 701))
                    setOnClickPendingIntent(R.id.w_countdown_inc, broadcastActionIntent(context, CountdownHomeWidgetProvider::class.java, ACTION_INC, 702))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 8. Breathing Pacer Widget (interactive step cycle)
class BreathingHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_STEP) {
            val prefs = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE)
            val next = (prefs.getInt("hw_breath_step", 0) + 1) % 5
            prefs.edit().putInt("hw_breath_step", next).apply()
            updateAll(context)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    companion object {
        private const val ACTION_STEP = "com.focuswall.bwallpaper.BREATH_STEP"
        private val labels = arrayOf("Ready", "Inhale 4s", "Hold 4s", "Exhale 4s", "Hold 4s")

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, BreathingHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val step = context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE).getInt("hw_breath_step", 0)
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_breathing_home).apply {
                    setTextViewText(R.id.w_breath_phase, labels[step.coerceIn(0, 4)])
                    setOnClickPendingIntent(R.id.w_breath_root, launchAppIntent(context, 800))
                    setOnClickPendingIntent(R.id.w_breath_step, broadcastActionIntent(context, BreathingHomeWidgetProvider::class.java, ACTION_STEP, 801))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

// 9. Battery & Power Widget (real-time system synced)
class BatteryHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) updateAll(context)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        WidgetSyncJobService.schedule(context)
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        WidgetSyncJobService.schedule(context)
        updateAll(context)
    }

    companion object {
        private const val ACTION_REFRESH = "com.focuswall.bwallpaper.BATTERY_REFRESH"

        fun readBatteryState(context: Context): Triple<Int, Boolean, Boolean> {
            val batteryIntent = context.applicationContext.registerReceiver(
                null,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            )
            val bm = context.getSystemService(BatteryManager::class.java)
            val pct = if (batteryIntent != null) {
                val level = batteryIntent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                val scale = batteryIntent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
                if (level >= 0) (level * 100) / scale
                else bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: 100
            } else {
                bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: 100
            }
            val charging = if (batteryIntent != null) {
                val status = batteryIntent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
                status == BatteryManager.BATTERY_STATUS_CHARGING ||
                    status == BatteryManager.BATTERY_STATUS_FULL ||
                    batteryIntent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0
            } else {
                bm?.isCharging ?: false
            }
            val powerSave = context.getSystemService(PowerManager::class.java)?.isPowerSaveMode ?: false
            return Triple(pct, charging, powerSave)
        }

        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, BatteryHomeWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val (pct, charging, powerSave) = readBatteryState(context)
            val subtitle = when {
                powerSave && charging -> "Charging · Saver"
                powerSave -> "Battery Saver"
                charging -> "Charging"
                else -> "On Battery"
            }
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_battery_home).apply {
                    setTextViewText(R.id.w_battery_pct, "$pct%")
                    setTextViewText(R.id.w_battery_refresh, subtitle)
                    setOnClickPendingIntent(R.id.w_battery_root, launchAppIntent(context, 900))
                    setOnClickPendingIntent(R.id.w_battery_refresh, broadcastActionIntent(context, BatteryHomeWidgetProvider::class.java, ACTION_REFRESH, 901))
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}
