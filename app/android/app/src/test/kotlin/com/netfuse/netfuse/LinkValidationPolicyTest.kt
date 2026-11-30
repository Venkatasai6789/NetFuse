package com.netfuse.netfuse

import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.net.LinkRegistry
import com.netfuse.netfuse.net.LinkValidationPolicy
import com.netfuse.netfuse.net.ManagedPath
import com.netfuse.netfuse.net.PathTransport
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LinkValidationPolicyTest {

    @Test
    fun transientValidatedDropDuringActiveVpnDoesNotBlockHealthyLink() {
        assertTrue(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = false,
                captivePortalCap = false,
                vpnActive = true,
                existingValidated = true,
                existingHasTransport = true,
            ),
        )
        assertTrue(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = false,
                captivePortalCap = false,
                vpnActive = true,
                existingValidated = true,
                existingHasTransport = false,
            ),
        )
        assertTrue(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = false,
                captivePortalCap = false,
                vpnActive = true,
                existingValidated = null,
                existingHasTransport = false,
            ),
        )
    }

    @Test
    fun genuineCaptivePortalAndPreTunnelUnvalidatedLinksStillBlock() {
        assertFalse(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = false,
                captivePortalCap = true,
                vpnActive = true,
                existingValidated = true,
                existingHasTransport = true,
            ),
        )
        assertFalse(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = true,
                captivePortalCap = true,
                vpnActive = false,
                existingValidated = true,
                existingHasTransport = false,
            ),
        )
        assertFalse(
            LinkValidationPolicy.isEffectiveValidated(
                validatedCap = false,
                captivePortalCap = false,
                vpnActive = false,
                existingValidated = false,
                existingHasTransport = false,
            ),
        )
    }

    @Test
    fun registryRetainsManagedPathIdentityAndTransport() {
        val registry = LinkRegistry()
        val dummyTransport = object : PathTransport {
            override val isCompatibilityMode: Boolean = false
            override fun send(frame: ByteArray, length: Int) = Unit
            override fun receive(buffer: ByteArray): Int = 0
            override fun close() = Unit
        }
        val path = ManagedPath(
            id = "wifi-1",
            pathId = 0,
            transport = LinkTransport.WIFI,
            network = null,
            displayName = "Wi-Fi",
            role = LinkRole.AGGREGATE,
            state = "ready",
            validated = true,
            unmetered = true,
            pathTransport = dummyTransport,
        )
        registry.put(path)
        val fetched = registry.get("wifi-1")
        assertSame(path, fetched)
        assertSame(dummyTransport, fetched?.pathTransport)
        assertEquals("ready", fetched?.state)
    }
}
