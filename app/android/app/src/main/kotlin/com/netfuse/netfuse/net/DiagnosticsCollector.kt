package com.netfuse.netfuse.net

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.Collections

/**
 * Native Android device diagnostics collector & OEM-aware battery settings launcher.
 */
object DiagnosticsCollector {
    private const val MAX_LOGS = 250
    private val ringLogs = ArrayDeque<String>(MAX_LOGS)

    fun log(level: String, tag: String, message: String) {
        val line = "${System.currentTimeMillis()} $level [$tag] $message"
        synchronized(ringLogs) {
            if (ringLogs.size >= MAX_LOGS) {
                ringLogs.removeFirst()
            }
            ringLogs.addLast(line)
        }
    }

    fun nativeLogLines(): List<String> = synchronized(ringLogs) { ringLogs.toList() }

    fun nativeLogText(): String = nativeLogLines().joinToString("\n")

    /**
     * Collects device identity, all active non-loopback interface IP addresses,
     * native NetFuse ring logs, and recent logcat lines for this app's PID.
     */
    fun collectBundle(context: Context): Map<String, Any?> {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager

        val ifaceEntries = mutableListOf<Map<String, String>>()
        val flatIps = linkedSetOf<String>()

        runCatching {
            @Suppress("DEPRECATION")
            for (net in cm.allNetworks) {
                val lp = cm.getLinkProperties(net) ?: continue
                val caps = cm.getNetworkCapabilities(net)
                val transport = when {
                    caps == null -> "other"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "vpn"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH) -> "bluetooth"
                    else -> "other"
                }
                val ifName = lp.interfaceName ?: transport
                for (la in lp.linkAddresses) {
                    val addr = la.address
                    if (addr.isLoopbackAddress || addr.isLinkLocalAddress) continue
                    val hostAddr = addr.hostAddress?.substringBefore('%') ?: continue
                    flatIps.add(hostAddr)
                    ifaceEntries.add(
                        mapOf(
                            "interface" to ifName,
                            "address" to hostAddr,
                            "family" to if (addr is Inet4Address) "ipv4" else "ipv6",
                            "transport" to transport,
                        ),
                    )
                }
            }
        }

        // Fallback interface enumeration for addresses not attached to ConnectivityManager networks.
        runCatching {
            val ifaces = Collections.list(NetworkInterface.getNetworkInterfaces())
            for (ni in ifaces) {
                if (!ni.isUp || ni.isLoopback) continue
                for (addr in Collections.list(ni.inetAddresses)) {
                    if (addr.isLoopbackAddress || addr.isLinkLocalAddress) continue
                    val hostAddr = addr.hostAddress?.substringBefore('%') ?: continue
                    if (flatIps.add(hostAddr)) {
                        ifaceEntries.add(
                            mapOf(
                                "interface" to ni.name,
                                "address" to hostAddr,
                                "family" to if (addr is Inet4Address) "ipv4" else "ipv6",
                                "transport" to "interface",
                            ),
                        )
                    }
                }
            }
        }

        val logcatLines = readPidLogcat(maxLines = 120)
        val manufacturer = (Build.MANUFACTURER ?: "").trim()
        val model = (Build.MODEL ?: "").trim()
        val fullName = listOf(manufacturer, model)
            .filter { it.isNotEmpty() }
            .distinct()
            .joinToString(" ")
            .ifEmpty { Build.BRAND ?: "Android" }

        return mapOf(
            "deviceName" to fullName,
            "manufacturer" to manufacturer,
            "model" to model,
            "brand" to (Build.BRAND ?: "Android"),
            "device" to (Build.DEVICE ?: ""),
            "androidSdk" to Build.VERSION.SDK_INT,
            "packageName" to context.packageName,
            "batteryExempt" to pm.isIgnoringBatteryOptimizations(context.packageName),
            "ipAddresses" to flatIps.toList(),
            "interfaces" to ifaceEntries,
            "nativeLogs" to nativeLogLines(),
            "logcatLines" to logcatLines,
        )
    }

    private fun readPidLogcat(maxLines: Int): List<String> {
        return runCatching {
            val pid = Process.myPid()
            val proc = Runtime.getRuntime().exec(
                arrayOf("logcat", "-d", "-t", maxLines.toString(), "--pid=$pid", "-v", "time"),
            )
            val lines = mutableListOf<String>()
            BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                var line: String?
                while (reader.readLine().also { line = it } != null) {
                    val l = line!!.trim()
                    if (l.isNotEmpty()) lines.add(l)
                }
            }
            proc.destroy()
            lines
        }.getOrElse { emptyList() }
    }

    /**
     * Launches Android / OEM battery & background execution settings reliably across Vivo/iQOO,
     * Xiaomi, Samsung, OnePlus, Oppo, and stock Android. Returns (opened, targetName).
     */
    fun openBatterySettings(context: Context, activity: Activity?): Pair<Boolean, String> {
        val pkg = context.packageName
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val alreadyExempt = pm.isIgnoringBatteryOptimizations(pkg)
        val brand = (Build.BRAND ?: "").lowercase()
        val candidates = mutableListOf<Pair<String, Intent>>()

        // On Vivo / iQOO (Funtouch / OriginOS), prefer direct power/app-info targets when already exempt
        // or when OEM battery manager resolves cleanly.
        if (brand.contains("vivo") || brand.contains("iqoo")) {
            candidates.add(
                "vivo_high_power" to Intent().apply {
                    component = ComponentName(
                        "com.iqoo.powersaving",
                        "com.iqoo.powersaving.PowerSavingManagerActivity",
                    )
                },
            )
            candidates.add(
                "vivo_bg_power" to Intent().apply {
                    component = ComponentName(
                        "com.vivo.abe",
                        "com.vivo.applicationbehaviorengine.ui.ExcessivePowerManagerActivity",
                    )
                },
            )
        }

        if (!alreadyExempt) {
            candidates.add(
                "request_ignore_battery_opt" to Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:$pkg")
                },
            )
        }

        candidates.add(
            "ignore_battery_opt_list" to Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
        )
        candidates.add(
            "app_details_settings" to Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$pkg")
            },
        )
        candidates.add(
            "battery_saver_settings" to Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS),
        )

        val pkgMgr = context.packageManager
        for ((name, intent) in candidates) {
            val resolved = runCatching { pkgMgr.resolveActivity(intent, 0) }.getOrNull()
            if (resolved == null) continue
            val started = runCatching {
                if (activity != null) {
                    activity.startActivity(intent)
                } else {
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.startActivity(intent)
                }
                true
            }.getOrDefault(false)
            if (started) {
                log("INFO", "BatterySettings", "Opened target=$name alreadyExempt=$alreadyExempt")
                return true to name
            }
        }

        log("WARN", "BatterySettings", "No battery settings activity could be opened")
        return false to "none"
    }
}
