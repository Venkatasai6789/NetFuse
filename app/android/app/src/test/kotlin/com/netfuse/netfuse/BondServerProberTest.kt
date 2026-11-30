package com.netfuse.netfuse

import com.netfuse.netfuse.net.BondServerProber
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.OutputStream
import java.net.ServerSocket
import kotlin.concurrent.thread

class BondServerProberTest {

    @Test
    fun parseTargetRejectsMalformedIpsAndStrings() {
        assertNull(BondServerProber.parseTarget(""))
        assertNull(BondServerProber.parseTarget("   "))
        assertNull(BondServerProber.parseTarget("999.999.999.999"))
        assertNull(BondServerProber.parseTarget("192.168.1.300"))
        assertNull(BondServerProber.parseTarget("192.168.1"))
        assertNull(BondServerProber.parseTarget("192.168.31.101:99999"))
        assertNull(BondServerProber.parseTarget("192.168.31.101:abc"))
        assertNull(BondServerProber.parseTarget("not a valid host"))
        assertNull(BondServerProber.parseTarget("ftp://192.168.31.101"))
    }

    @Test
    fun parseTargetAcceptsValidIpsAndUrls() {
        val lan = BondServerProber.parseTarget("192.168.31.101")
        assertNotNull(lan)
        assertEquals("192.168.31.101", lan!!.host)
        assertEquals(listOf("http://192.168.31.101:8080", "https://192.168.31.101"), lan.apiCandidates)
        assertTrue(BondServerProber.isPrivateIpv4(lan.host))

        val url = BondServerProber.parseTarget("https://vpn.example.com")
        assertNotNull(url)
        assertEquals("vpn.example.com", url!!.host)
        assertEquals(listOf("https://vpn.example.com"), url.apiCandidates)
        assertFalse(BondServerProber.isPrivateIpv4(url.host))
    }

    @Test
    fun verifyRejectsUnreachablePortAndNonNetFuseHttpServer() = runBlocking {
        // 1. Invalid syntax fails immediately
        val badSyntax = BondServerProber.verify("999.999.999.999", emptyList(), timeoutMs = 400)
        assertFalse(badSyntax.validSyntax)
        assertFalse(badSyntax.reachable)
        assertEquals("invalid_format", badSyntax.reasonCode)

        // 2. Closed port on localhost is never marked reachable/active
        val closedPort = ServerSocket(0).use { it.localPort }
        val closedReport = BondServerProber.verify("http://127.0.0.1:$closedPort", emptyList(), timeoutMs = 400)
        assertTrue(closedReport.validSyntax)
        assertFalse(closedReport.reachable)
        assertEquals("api_unreachable", closedReport.reasonCode)

        // 3. Random HTTP 200 server that is NOT NetFuse /healthz JSON is rejected as not_netfuse_api
        val fakeHttp = ServerSocket(0)
        val fakePort = fakeHttp.localPort
        val t = thread(isDaemon = true) {
            runCatching {
                fakeHttp.accept().use { sock ->
                    sock.getInputStream().read(ByteArray(512))
                    val out: OutputStream = sock.getOutputStream()
                    val body = "<html>hello world</html>"
                    out.write("HTTP/1.1 200 OK\r\nContent-Length: ${body.length}\r\nConnection: close\r\n\r\n$body".toByteArray())
                    out.flush()
                }
            }
        }
        try {
            val report = BondServerProber.verify("http://127.0.0.1:$fakePort", emptyList(), timeoutMs = 800)
            assertTrue(report.validSyntax)
            assertTrue(report.apiReachable)
            assertFalse(report.isNetFuseApi)
            assertFalse(report.reachable)
            assertEquals("not_netfuse_api", report.reasonCode)
        } finally {
            runCatching { fakeHttp.close() }
            t.join(500)
        }
    }
}
