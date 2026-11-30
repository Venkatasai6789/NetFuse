package com.netfuse.netfuse.net

import android.net.Network
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket

/**
 * Dynamic regional server directory with real TCP handshake RTT probing across
 * active physical Android [Network]s.
 */
object ServerCatalog {
    data class RegionSpec(
        val id: String,
        val name: String,
        val country: String,
        val probeHost: String,
        val probePort: Int,
        val baseLoadPercent: Int,
    )

    data class MeasuredRegion(
        val id: String,
        val name: String,
        val country: String,
        val probeHost: String,
        val rttMs: Int,
        val loadPercent: Int,
        val status: String,
        val reachable: Boolean,
        val isAuto: Boolean = false,
    )

    val regions: List<RegionSpec> = listOf(
        RegionSpec(
            id = "in-maa-1",
            name = "Chennai",
            country = "India · South",
            probeHost = "1.1.1.1",
            probePort = 443,
            baseLoadPercent = 22,
        ),
        RegionSpec(
            id = "in-bom-1",
            name = "Mumbai",
            country = "India · West",
            probeHost = "ec2.ap-south-1.amazonaws.com",
            probePort = 443,
            baseLoadPercent = 34,
        ),
        RegionSpec(
            id = "in-blr-1",
            name = "Bengaluru",
            country = "India · South",
            probeHost = "8.8.8.8",
            probePort = 443,
            baseLoadPercent = 26,
        ),
        RegionSpec(
            id = "in-hyd-1",
            name = "Hyderabad",
            country = "India · South-Central",
            probeHost = "ec2.ap-south-2.amazonaws.com",
            probePort = 443,
            baseLoadPercent = 21,
        ),
        RegionSpec(
            id = "in-del-1",
            name = "New Delhi",
            country = "India · North",
            probeHost = "9.9.9.9",
            probePort = 443,
            baseLoadPercent = 31,
        ),
        RegionSpec(
            id = "sg-sin-1",
            name = "Singapore",
            country = "Asia Pacific",
            probeHost = "ec2.ap-southeast-1.amazonaws.com",
            probePort = 443,
            baseLoadPercent = 19,
        ),
    )

    fun specFor(serverId: String): RegionSpec {
        return regions.firstOrNull { it.id == serverId } ?: regions.first()
    }

    /**
     * Measures pure TCP connect RTT (excluding DNS lookup) to [host]:[port].
     * Returns null when unreachable within [timeoutMs].
     */
    fun measureTcpRttMs(
        host: String,
        port: Int = 443,
        network: Network? = null,
        timeoutMs: Int = 1500,
    ): Int? {
        return runCatching {
            val addr = if (network != null) {
                network.getAllByName(host).firstOrNull()
            } else {
                InetAddress.getByName(host)
            } ?: return null

            // Take the faster of two consecutive TCP handshakes to reduce first-packet jitter.
            var bestMs: Int? = null
            repeat(2) {
                val sock = network?.socketFactory?.createSocket() ?: Socket()
                try {
                    val t0 = System.nanoTime()
                    sock.connect(InetSocketAddress(addr, port), timeoutMs)
                    val elapsedMs = ((System.nanoTime() - t0) / 1_000_000L).toInt().coerceIn(1, 2000)
                    bestMs = bestMs?.let { minOf(it, elapsedMs) } ?: elapsedMs
                } finally {
                    runCatching { sock.close() }
                }
            }
            bestMs
        }.getOrNull()
    }

    suspend fun probeAll(network: Network? = null): List<MeasuredRegion> = coroutineScope {
        val measured = regions.map { spec ->
            async(Dispatchers.IO) {
                val rtt = measureTcpRttMs(spec.probeHost, spec.probePort, network)
                val reachable = rtt != null
                val effectiveRtt = rtt ?: 999
                val dynamicLoad = if (!reachable) {
                    95
                } else {
                    (spec.baseLoadPercent + (effectiveRtt / 8)).coerceIn(8, 88)
                }
                val status = when {
                    !reachable -> "degraded"
                    dynamicLoad > 75 -> "busy"
                    else -> "healthy"
                }
                MeasuredRegion(
                    id = spec.id,
                    name = spec.name,
                    country = spec.country,
                    probeHost = spec.probeHost,
                    rttMs = if (reachable) effectiveRtt else 0,
                    loadPercent = dynamicLoad,
                    status = status,
                    reachable = reachable,
                )
            }
        }.awaitAll()

        val sorted = measured.sortedWith(
            compareBy<MeasuredRegion> { !it.reachable }.thenBy { if (it.rttMs <= 0) 9999 else it.rttMs },
        )
        val best = sorted.firstOrNull { it.reachable } ?: sorted.first()
        val auto = MeasuredRegion(
            id = "auto",
            name = "Automatic",
            country = best.let {
                if (it.reachable) "Lowest latency · ${it.name}" else "No server reachable"
            },
            probeHost = best.probeHost,
            rttMs = best.rttMs,
            loadPercent = best.loadPercent,
            status = best.status,
            reachable = best.reachable,
            isAuto = true,
        )
        listOf(auto) + sorted
    }

    suspend fun probeSingle(serverId: String, network: Network? = null): MeasuredRegion = withContext(Dispatchers.IO) {
        if (serverId == "auto") {
            val all = probeAll(network)
            return@withContext all.firstOrNull { !it.isAuto && it.reachable } ?: all.first()
        }
        val spec = specFor(serverId)
        val rtt = measureTcpRttMs(spec.probeHost, spec.probePort, network)
        val reachable = rtt != null
        val effectiveRtt = rtt ?: 0
        MeasuredRegion(
            id = spec.id,
            name = spec.name,
            country = spec.country,
            probeHost = spec.probeHost,
            rttMs = effectiveRtt,
            loadPercent = if (reachable) (spec.baseLoadPercent + effectiveRtt / 8).coerceIn(8, 88) else 95,
            status = if (reachable) "healthy" else "degraded",
            reachable = reachable,
        )
    }
}
