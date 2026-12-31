package com.focuswall.bwallpaper

import android.app.Application
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import com.focuswall.bwallpaper.widgets.AllHomeWidgetsUpdater
import com.focuswall.bwallpaper.widgets.AppUsageHomeWidgetProvider
import com.focuswall.bwallpaper.widgets.BatteryHomeWidgetProvider
import com.focuswall.bwallpaper.widgets.CountdownHomeWidgetProvider
import com.focuswall.bwallpaper.widgets.WidgetSyncJobService

class BWallpaperApp : Application() {

    private var lastBatteryPct: Int = -1
    private var lastCharging: Boolean? = null
    private var lastPowerSave: Boolean? = null

    private val systemReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_BATTERY_CHANGED -> {
                    val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                    val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
                    val pct = if (level >= 0) (level * 100) / scale else -1
                    val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
                    val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                        status == BatteryManager.BATTERY_STATUS_FULL ||
                        intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0
                    val powerSave = context.getSystemService(PowerManager::class.java)?.isPowerSaveMode ?: false

                    if (pct != lastBatteryPct || charging != lastCharging || powerSave != lastPowerSave) {
                        lastBatteryPct = pct
                        lastCharging = charging
                        lastPowerSave = powerSave
                        BatteryHomeWidgetProvider.updateAll(context)
                    }
                }
                Intent.ACTION_POWER_CONNECTED,
                Intent.ACTION_POWER_DISCONNECTED,
                PowerManager.ACTION_POWER_SAVE_MODE_CHANGED -> {
                    BatteryHomeWidgetProvider.updateAll(context)
                }
                Intent.ACTION_TIME_TICK,
                Intent.ACTION_SCREEN_ON -> {
                    BatteryHomeWidgetProvider.updateAll(context)
                    AppUsageHomeWidgetProvider.updateAll(context)
                    CountdownHomeWidgetProvider.updateAll(context)
                }
                Intent.ACTION_DATE_CHANGED,
                Intent.ACTION_TIME_CHANGED,
                Intent.ACTION_TIMEZONE_CHANGED -> {
                    AllHomeWidgetsUpdater.updateAll(context)
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_BATTERY_CHANGED)
            addAction(Intent.ACTION_POWER_CONNECTED)
            addAction(Intent.ACTION_POWER_DISCONNECTED)
            addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
            addAction(Intent.ACTION_TIME_TICK)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_DATE_CHANGED)
            addAction(Intent.ACTION_TIME_CHANGED)
            addAction(Intent.ACTION_TIMEZONE_CHANGED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(systemReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(systemReceiver, filter)
        }
        WidgetSyncJobService.schedule(this)
    }
}
