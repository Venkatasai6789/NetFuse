package com.netfuse.netfuse.vpn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import com.netfuse.netfuse.MainActivity

/**
 * Produces all five NetFuse notifications matching FLOW F11 and DS NF-58.
 * Disconnect action stops [BondVpnService] directly without opening the UI.
 */
object NotificationBuilder {
    const val CHANNEL_TUNNEL = "netfuse_tunnel"
    const val CHANNEL_ALERTS = "netfuse_alerts"
    const val NOTIF_ID_FOREGROUND = 1001
    const val NOTIF_ID_ALERT = 1002
    const val ACTION_DISCONNECT = "com.netfuse.netfuse.ACTION_DISCONNECT"

    fun ensureChannels(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_TUNNEL,
                "Active connection",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Persistent NetFuse tunnel status and quick Disconnect button"
            },
        )
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ALERTS,
                "Connection alerts",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Failover, data budget, and background stop notices"
            },
        )
    }

    private fun deepLinkIntent(context: Context, uri: String, reqCode: Int): PendingIntent {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri), context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun buildForeground(
        context: Context,
        title: String,
        body: String,
    ): Notification {
        ensureChannels(context)
        val disconnectIntent = Intent(context, BondVpnService::class.java).apply {
            action = ACTION_DISCONNECT
        }
        val disconnectPending = PendingIntent.getService(
            context,
            10,
            disconnectIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(context, CHANNEL_TUNNEL)
            .setSmallIcon(android.R.drawable.stat_sys_upload_done)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(deepLinkIntent(context, "netfuse://home", 1))
            .addAction(0, "Disconnect", disconnectPending)
            .build()
    }

    fun postAlert(
        context: Context,
        title: String,
        body: String,
        actionLabel: String,
        deepLink: String,
    ) {
        ensureChannels(context)
        val openPending = deepLinkIntent(context, deepLink, deepLink.hashCode())
        val notif = NotificationCompat.Builder(context, CHANNEL_ALERTS)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .addAction(0, actionLabel, openPending)
            .build()
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        runCatching { nm.notify(NOTIF_ID_ALERT, notif) }
    }
}
