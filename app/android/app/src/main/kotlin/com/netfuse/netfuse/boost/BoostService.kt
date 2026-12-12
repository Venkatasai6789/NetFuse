package com.netfuse.netfuse.boost

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import com.netfuse.netfuse.MainActivity
import com.netfuse.netfuse.R
import com.netfuse.netfuse.bridge.boost.BoostJobStatus

/**
 * Foreground Android service (`dataSync`) executing On-Device Multi-Link Boost downloads
 * without VPN/VPS overhead. Implements [onTimeout] for Android 15+ dataSync limits.
 */
class BoostService : Service() {
    companion object {
        const val ACTION_START = "com.netfuse.netfuse.boost.ACTION_START"
        const val ACTION_PAUSE_ALL = "com.netfuse.netfuse.boost.ACTION_PAUSE_ALL"
        private const val CHANNEL_ID = "netfuse_boost"
        private const val NOTIF_ID = 4202

        @Volatile
        var instance: BoostService? = null
            private set
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        com.netfuse.netfuse.net.SharedNetworkRuntime.ensureStarted(applicationContext).scanCurrentNetworks()
        when (intent?.action) {
            ACTION_PAUSE_ALL -> {
                BoostRuntime.pauseAllActiveJobs()
                stopWhenIdle()
                return START_NOT_STICKY
            }
            else -> {
                val notif = buildNotification()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    ServiceCompat.startForeground(
                        this,
                        NOTIF_ID,
                        notif,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                    )
                } else {
                    startForeground(NOTIF_ID, notif)
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        BoostRuntime.pauseAllActiveJobs(errorCode = "BST-006")
        stopWhenIdle()
    }

    fun refreshNotification() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_ID, buildNotification())
        if (!BoostRuntime.hasActiveJobs()) {
            stopWhenIdle()
        }
    }

    fun stopWhenIdle() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "NetFuse Boost Transfers",
                        NotificationManager.IMPORTANCE_LOW,
                    ).apply {
                        description = "Multi-link on-device downloads"
                    },
                )
            }
        }
    }

    private fun buildNotification(): Notification {
        val jobs = BoostRuntime.listJobs().filter {
            it.status == BoostJobStatus.RUNNING ||
                it.status == BoostJobStatus.QUEUED ||
                it.status == BoostJobStatus.RESOLVING_METADATA
        }
        val activeCount = jobs.size
        val totalDownMbps = jobs.sumOf { it.downMbps }
        val title = if (activeCount <= 1) {
            jobs.firstOrNull()?.title ?: "NetFuse Boost"
        } else {
            "Boosting $activeCount transfers"
        }
        val subtitle = if (totalDownMbps >= 1.0) {
            "Combining connections · ${String.format("%.1f", totalDownMbps)} Mbps"
        } else {
            "On-Device Boost active (No VPS)"
        }

        val openIntent = Intent(this, MainActivity::class.java).apply {
            data = android.net.Uri.parse("netfuse://boost")
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            101,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val pauseIntent = Intent(this, BoostService::class.java).apply {
            action = ACTION_PAUSE_ALL
        }
        val pausePending = PendingIntent.getService(
            this,
            102,
            pauseIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setOngoing(activeCount > 0)
            .setOnlyAlertOnce(true)
            .setContentIntent(openPending)
            .addAction(0, "Pause all", pausePending)
            .build()
    }
}
