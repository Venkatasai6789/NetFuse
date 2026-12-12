package com.netfuse.netfuse.boost

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ModeCoordinatorTest {
    @Test
    fun switchToOnDeviceStopsActiveVpnBeforePersisting() {
        val log = mutableListOf<String>()
        var vpnRunning = true
        var desiredConnected = true
        var boostJobsPaused = false
        var persistedMode = BoostAppMode.VPS_VPN

        val coordinator = ModeCoordinator(
            isVpnRunning = { vpnRunning },
            stopVpnSync = {
                desiredConnected = false
                vpnRunning = false
                log += "stopVpnSync"
            },
            pauseAllBoostJobs = {
                boostJobsPaused = true
                log += "pauseAllBoostJobs"
            },
            persistMode = { mode ->
                persistedMode = mode
                log += "persist:$mode"
            },
            initialMode = BoostAppMode.VPS_VPN,
        )

        val result = coordinator.switchMode(BoostAppMode.ON_DEVICE_BOOST)

        assertEquals(BoostAppMode.ON_DEVICE_BOOST, result)
        assertFalse(vpnRunning)
        assertFalse(desiredConnected)
        assertFalse(boostJobsPaused)
        assertEquals(BoostAppMode.ON_DEVICE_BOOST, persistedMode)
        assertEquals(listOf("stopVpnSync", "persist:ON_DEVICE_BOOST"), log)
    }

    @Test
    fun switchToVpsVpnPausesActiveBoostJobsFirst() {
        val log = mutableListOf<String>()
        var boostJobsPaused = false
        var persistedMode = BoostAppMode.ON_DEVICE_BOOST

        val coordinator = ModeCoordinator(
            isVpnRunning = { false },
            stopVpnSync = { log += "stopVpnSync" },
            pauseAllBoostJobs = {
                boostJobsPaused = true
                log += "pauseAllBoostJobs"
            },
            persistMode = { mode ->
                persistedMode = mode
                log += "persist:$mode"
            },
            initialMode = BoostAppMode.ON_DEVICE_BOOST,
        )

        val result = coordinator.switchMode(BoostAppMode.VPS_VPN)

        assertEquals(BoostAppMode.VPS_VPN, result)
        assertTrue(boostJobsPaused)
        assertEquals(BoostAppMode.VPS_VPN, persistedMode)
        assertEquals(listOf("pauseAllBoostJobs", "persist:VPS_VPN"), log)
    }

    @Test
    fun onVpnStartRequestedEnforcesOnDeviceShutdown() {
        var boostJobsPaused = false
        var persistedMode = BoostAppMode.ON_DEVICE_BOOST

        val coordinator = ModeCoordinator(
            isVpnRunning = { false },
            stopVpnSync = {},
            pauseAllBoostJobs = { boostJobsPaused = true },
            persistMode = { persistedMode = it },
            initialMode = BoostAppMode.ON_DEVICE_BOOST,
        )

        coordinator.prepareForVpnStart()

        assertTrue(boostJobsPaused)
        assertEquals(BoostAppMode.VPS_VPN, coordinator.currentMode())
        assertEquals(BoostAppMode.VPS_VPN, persistedMode)
    }
}
