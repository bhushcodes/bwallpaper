package com.focuswall.bwallpaper.widgets

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent

class WidgetSyncJobService : JobService() {
    override fun onStartJob(params: JobParameters?): Boolean {
        AllHomeWidgetsUpdater.updateAll(applicationContext)
        jobFinished(params, false)
        return false
    }

    override fun onStopJob(params: JobParameters?): Boolean = false

    companion object {
        private const val JOB_ID = 9001

        fun schedule(context: Context) {
            val scheduler = context.getSystemService(JobScheduler::class.java) ?: return
            if (scheduler.getPendingJob(JOB_ID) != null) return
            val info = JobInfo.Builder(JOB_ID, ComponentName(context, WidgetSyncJobService::class.java))
                .setPeriodic(15 * 60 * 1000L)
                .setRequiresBatteryNotLow(false)
                .build()
            scheduler.schedule(info)
        }
    }
}

class SystemWidgetBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AllHomeWidgetsUpdater.updateAll(context)
        WidgetSyncJobService.schedule(context)
    }
}
