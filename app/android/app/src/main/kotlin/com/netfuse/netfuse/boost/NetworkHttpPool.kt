package com.netfuse.netfuse.boost

import android.net.Network
import okhttp3.ConnectionPool
import okhttp3.Dns
import okhttp3.OkHttpClient
import java.net.InetAddress
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

/**
 * Maintains one persistent [OkHttpClient] (with dedicated [ConnectionPool], [SocketFactory],
 * and per-Network [Dns]) per Android [Network] so Wi-Fi and Cellular sockets never leak across
 * Android's global pool and reuse warmed TLS 1.3 / HTTP/2 connections across chunks.
 */
class NetworkHttpPool {
    private val clients = ConcurrentHashMap<Long, OkHttpClient>()

    private val loopbackClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(5, TimeUnit.SECONDS)
            .readTimeout(20, TimeUnit.SECONDS)
            .retryOnConnectionFailure(true)
            .build()
    }

    fun loopbackClient(): OkHttpClient = loopbackClient

    fun clientFor(network: Network): OkHttpClient {
        val handle = network.networkHandle
        return clients.computeIfAbsent(handle) {
            OkHttpClient.Builder()
                .socketFactory(network.socketFactory)
                .dns(
                    object : Dns {
                        override fun lookup(hostname: String): List<InetAddress> {
                            return network.getAllByName(hostname).toList()
                        }
                    },
                )
                .connectionPool(ConnectionPool(8, 5, TimeUnit.MINUTES))
                .connectTimeout(10, TimeUnit.SECONDS)
                .readTimeout(15, TimeUnit.SECONDS)
                .followRedirects(true)
                .followSslRedirects(true)
                .build()
        }
    }

    fun evictLostNetworks(activeHandles: Set<Long>) {
        val keys = clients.keys.toList()
        for (h in keys) {
            if (h !in activeHandles) {
                clients.remove(h)?.connectionPool?.evictAll()
            }
        }
    }
}
