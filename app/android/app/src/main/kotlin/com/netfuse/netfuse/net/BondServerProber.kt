package com.netfuse.netfuse.net

import android.net.Network
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URI
import java.net.URL

/**
 * Validates and actively probes a user-configured NetFuse exit server (Docker host or VPS)
 * across every ready physical Android [Network] before allowing the UI to mark it verified/active.
 *
 * Never fabricates reachability or RTT: requires BOTH a real NetFuse `/healthz` HTTP 200 JSON
 * (`{"status":"ok"}`) AND a live TCP handshake on the `bondd` data-plane port (`8443` / `443`).
 */
object BondServerProber {
    data class ControlTarget(
        val rawInput: String,
        val host: String,
        val apiCandidates: List<String>,
        val udpPort: Int,
        val tcpPort: Int,
    )

    data class LinkProbeOutcome(
        val linkId: String,
        val displayName: String,
        val transport: String,
        val dnsResolved: Boolean,
        val apiReachable: Boolean,
        val isNetFuseApi: Boolean,
        val tunnelPortReachable: Boolean,
        val apiBaseUrl: String?,
        val rttMs: Int,
    )

    data class VerificationReport(
        val validSyntax: Boolean,
        val reachable: Boolean,
        val apiReachable: Boolean,
        val isNetFuseApi: Boolean,
        val tunnelPortReachable: Boolean,
        val host: String,
        val apiBaseUrl: String?,
        val rttMs: Int,
        val reasonCode: String,
        val reachableLinks: List<String>,
        val unreachableLinks: List<String>,
        val isPrivateLanHost: Boolean,
    ) {
        fun toChannelMap(): Map<String, Any?> = mapOf(
            "validSyntax" to validSyntax,
            "reachable" to reachable,
            "apiReachable" to apiReachable,
            "isNetFuseApi" to isNetFuseApi,
            "tunnelPortReachable" to tunnelPortReachable,
            "host" to host,
            "apiBaseUrl" to apiBaseUrl,
            "rttMs" to rttMs,
            "reasonCode" to reasonCode,
            "reachableLinks" to reachableLinks,
            "unreachableLinks" to unreachableLinks,
            "isPrivateLanHost" to isPrivateLanHost,
        )
    }

    private val hostnameRegex = Regex(
        "^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$"
    )
    private val numericDotRegex = Regex("^[0-9.]+$")

    fun isValidHost(host: String): Boolean {
        val h = host.trim()
        if (h.isEmpty() || h.length > 253 || h.contains(" ") || h.contains("/")) return false
        if (h == "localhost") return true
        if (numericDotRegex.matches(h)) {
            val parts = h.split(".")
            if (parts.size != 4) return false
            return parts.all { p ->
                val v = p.toIntOrNull()
                v != null && v in 0..255 && (p.length == 1 || !p.startsWith("0"))
            }
        }
        if (h.contains(":")) {
            // Bracket-stripped IPv6 literal check
            return h.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' || it == ':' }
        }
        return hostnameRegex.matches(h)
    }

    fun isPrivateIpv4(host: String): Boolean {
        val parts = host.trim().split(".")
        if (parts.size != 4) return false
        val a = parts[0].toIntOrNull() ?: return false
        val b = parts[1].toIntOrNull() ?: return false
        if (a == 10) return true
        if (a == 172 && b in 16..31) return true
        if (a == 192 && b == 168) return true
        if (a == 127) return true
        return false
    }

    fun parseTarget(raw: String): ControlTarget? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty() || trimmed.any { it.isWhitespace() }) return null

        if (trimmed.startsWith("http://", ignoreCase = true) || trimmed.startsWith("https://", ignoreCase = true)) {
            val uri = runCatching { URI(trimmed) }.getOrNull() ?: return null
            val scheme = uri.scheme?.lowercase() ?: return null
            if (scheme != "http" && scheme != "https") return null
            val rawHost = uri.host?.trim()?.removePrefix("[")?.removeSuffix("]").orEmpty()
            if (!isValidHost(rawHost)) return null
            if (uri.port != -1 && uri.port !in 1..65535) return null
            val cleanBase = buildString {
                append(scheme).append("://").append(uri.host)
                if (uri.port != -1) append(":").append(uri.port)
            }
            return ControlTarget(
                rawInput = trimmed,
                host = rawHost,
                apiCandidates = listOf(cleanBase),
                udpPort = 51820,
                tcpPort = if (scheme == "https" && (uri.port == -1 || uri.port == 443)) 443 else 8443,
            )
        }

        if (trimmed.contains("://") || trimmed.contains("/")) return null
        val colonIdx = trimmed.lastIndexOf(':')
        val hostPart: String
        val port: Int?
        if (colonIdx != -1 && trimmed.indexOf(':') == colonIdx) {
            hostPart = trimmed.substring(0, colonIdx).trim()
            val portStr = trimmed.substring(colonIdx + 1).trim()
            val parsedPort = portStr.toIntOrNull()
            if (parsedPort == null || parsedPort !in 1..65535) return null
            port = parsedPort
        } else {
            hostPart = trimmed
            port = null
        }

        if (!isValidHost(hostPart)) return null

        val candidates = when (port) {
            null -> listOf("http://$hostPart:8080", "https://$hostPart")
            80, 8080 -> listOf("http://$hostPart:$port")
            443 -> listOf("https://$hostPart", "http://$hostPart:8080")
            51820, 8443 -> listOf("http://$hostPart:8080", "https://$hostPart")
            else -> listOf("http://$hostPart:$port", "http://$hostPart:8080")
        }
        val tcpPort = when (port) {
            443 -> 443
            8443 -> 8443
            else -> 8443
        }
        val udpPort = if (port == 51820) 51820 else 51820
        return ControlTarget(
            rawInput = trimmed,
            host = hostPart,
            apiCandidates = candidates,
            udpPort = udpPort,
            tcpPort = tcpPort,
        )
    }

    suspend fun verify(
        rawEndpoint: String,
        paths: List<ManagedPath>,
        protectSocket: ((Socket) -> Unit)? = null,
        timeoutMs: Int = 2200,
    ): VerificationReport = withContext(Dispatchers.IO) {
        val target = parseTarget(rawEndpoint)
            ?: return@withContext VerificationReport(
                validSyntax = false,
                reachable = false,
                apiReachable = false,
                isNetFuseApi = false,
                tunnelPortReachable = false,
                host = rawEndpoint.trim(),
                apiBaseUrl = null,
                rttMs = 0,
                reasonCode = "invalid_format",
                reachableLinks = emptyList(),
                unreachableLinks = emptyList(),
                isPrivateLanHost = false,
            )

        val isPrivate = isPrivateIpv4(target.host)
        val probeTargets = paths.filter { it.network != null && it.state != "blocked" }

        val outcomes: List<LinkProbeOutcome> = if (probeTargets.isNotEmpty()) {
            coroutineScope {
                probeTargets.map { path ->
                    async(Dispatchers.IO) {
                        probeOnNetwork(
                            target = target,
                            network = path.network,
                            linkId = path.id,
                            displayName = path.displayName,
                            transport = path.transport.name.lowercase(),
                            protectSocket = protectSocket,
                            timeoutMs = timeoutMs,
                        )
                    }
                }.awaitAll()
            }
        } else {
            listOf(
                probeOnNetwork(
                    target = target,
                    network = null,
                    linkId = "default",
                    displayName = "Default network",
                    transport = "default",
                    protectSocket = protectSocket,
                    timeoutMs = timeoutMs,
                ),
            )
        }

        val verifiedLinks = outcomes.filter { it.apiReachable && it.isNetFuseApi && it.tunnelPortReachable }
        val anyDns = outcomes.any { it.dnsResolved }
        val anyApi = outcomes.any { it.apiReachable }
        val anyNetFuse = outcomes.any { it.isNetFuseApi }
        val anyTunnel = outcomes.any { it.tunnelPortReachable }

        val bestOutcome = verifiedLinks.minByOrNull { if (it.rttMs > 0) it.rttMs else Int.MAX_VALUE }
            ?: outcomes.firstOrNull { it.isNetFuseApi }
            ?: outcomes.firstOrNull { it.apiReachable }

        val reason = when {
            verifiedLinks.isNotEmpty() -> "ok"
            !anyDns -> "dns_failed"
            anyApi && !anyNetFuse -> "not_netfuse_api"
            anyNetFuse && !anyTunnel -> "tunnel_port_closed"
            else -> "api_unreachable"
        }

        VerificationReport(
            validSyntax = true,
            reachable = verifiedLinks.isNotEmpty(),
            apiReachable = anyApi,
            isNetFuseApi = anyNetFuse,
            tunnelPortReachable = anyTunnel,
            host = target.host,
            apiBaseUrl = bestOutcome?.apiBaseUrl,
            rttMs = bestOutcome?.rttMs ?: 0,
            reasonCode = reason,
            reachableLinks = verifiedLinks.map { it.displayName },
            unreachableLinks = outcomes
                .filterNot { it.apiReachable && it.isNetFuseApi && it.tunnelPortReachable }
                .map { it.displayName },
            isPrivateLanHost = isPrivate,
        )
    }

    private fun probeOnNetwork(
        target: ControlTarget,
        network: Network?,
        linkId: String,
        displayName: String,
        transport: String,
        protectSocket: ((Socket) -> Unit)?,
        timeoutMs: Int,
    ): LinkProbeOutcome {
        val resolvedAddr = runCatching {
            val all = network?.getAllByName(target.host) ?: InetAddress.getAllByName(target.host)
            all.firstOrNull { it is Inet4Address } ?: all.firstOrNull()
        }.getOrNull() ?: return LinkProbeOutcome(
            linkId = linkId,
            displayName = displayName,
            transport = transport,
            dnsResolved = false,
            apiReachable = false,
            isNetFuseApi = false,
            tunnelPortReachable = false,
            apiBaseUrl = null,
            rttMs = 0,
        )

        var apiReachable = false
        var isNetFuseApi = false
        var matchedBaseUrl: String? = null
        var bestRttMs = 0

        for (base in target.apiCandidates) {
            val t0 = System.nanoTime()
            val (code, body) = runCatching {
                val url = URL("$base/healthz")
                val conn = (runCatching { network?.openConnection(url) }.getOrNull() ?: url.openConnection()) as HttpURLConnection
                conn.requestMethod = "GET"
                conn.connectTimeout = timeoutMs
                conn.readTimeout = timeoutMs
                conn.setRequestProperty("Accept", "application/json")
                try {
                    val rc = conn.responseCode
                    val stream = if (rc in 200..299) conn.inputStream else conn.errorStream
                    val txt = stream?.bufferedReader()?.use { it.readText() }
                    rc to txt
                } finally {
                    conn.disconnect()
                }
            }.getOrDefault(0 to null)

            if (code in 200..299) {
                apiReachable = true
                val elapsed = ((System.nanoTime() - t0) / 1_000_000L).toInt().coerceIn(1, timeoutMs)
                val parsed = body?.let { runCatching { JSONObject(it) }.getOrNull() }
                if (parsed != null && parsed.optString("status") == "ok" && parsed.has("draining")) {
                    isNetFuseApi = true
                    matchedBaseUrl = base
                    bestRttMs = elapsed
                    break
                }
            }
        }

        // Verify live bondd TCP fallback port (8443, or 443) so we know the data-plane container & firewall are reachable
        val tunnelPorts = linkedSetOf(target.tcpPort, 8443, 443).toList()
        var tunnelReachable = false
        var tcpRttMs = 0
        if (isNetFuseApi) {
            for (port in tunnelPorts) {
                val rtt = measureTcpConnect(resolvedAddr, port, network, protectSocket, timeoutMs)
                if (rtt != null) {
                    tunnelReachable = true
                    tcpRttMs = rtt
                    break
                }
            }
        }

        return LinkProbeOutcome(
            linkId = linkId,
            displayName = displayName,
            transport = transport,
            dnsResolved = true,
            apiReachable = apiReachable,
            isNetFuseApi = isNetFuseApi,
            tunnelPortReachable = tunnelReachable,
            apiBaseUrl = matchedBaseUrl,
            rttMs = if (tcpRttMs > 0) tcpRttMs else bestRttMs,
        )
    }

    private fun measureTcpConnect(
        addr: InetAddress,
        port: Int,
        network: Network?,
        protectSocket: ((Socket) -> Unit)?,
        timeoutMs: Int,
    ): Int? {
        return runCatching {
            Socket().use { sock ->
                protectSocket?.invoke(sock)
                network?.bindSocket(sock)
                val t0 = System.nanoTime()
                sock.connect(InetSocketAddress(addr, port), timeoutMs)
                ((System.nanoTime() - t0) / 1_000_000L).toInt().coerceIn(1, timeoutMs)
            }
        }.getOrNull()
    }
}
